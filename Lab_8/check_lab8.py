"""Проверки реальных ASM-программ; игровые правила и ряд проверяются независимо."""
import ctypes
from decimal import Decimal, localcontext
import json
import os
from pathlib import Path
import re
import select
import socket
import subprocess
import threading

ROOT = Path(__file__).resolve().parent
LIBC = ctypes.CDLL(None)
RANKS = [6, 7, 8, 9, 10, 2, 3, 4, 11]


def reference_game(seed, commands):
    LIBC.srand(seed)
    deck = RANKS * 4

    def card():
        j = LIBC.rand() % len(deck)
        value = deck[j]
        deck[j] = deck[-1]
        deck.pop()
        return value

    player, dealer = card() + card(), card() + card()
    frames = []
    if player > 21:
        return [(player, dealer, 'LOSE')]
    frames.append((player, dealer, '?'))
    for action in commands + ['q']:
        if action == 'q':
            frames.append((player, dealer, 'BYE'))
            break
        if action == 'h':
            player += card()
            if player > 21:
                frames.append((player, dealer, 'LOSE'))
                break
            if player < 21:
                frames.append((player, dealer, '?'))
                continue
            action = 's'
        if action == 's':
            while dealer < 17:
                dealer += card()
            outcome = ('WIN' if dealer > 21 or player > dealer else
                       'DRAW' if player == dealer else 'LOSE')
            frames.append((player, dealer, outcome))
            break
        frames.append((player, dealer, '?'))
    return frames


def start_server(seed):
    p = subprocess.Popen([str(ROOT/'server'), str(seed)], text=True,
                         stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if not select.select([p.stdout], [], [], 5)[0]:
        p.kill()
        raise AssertionError('Server did not start')
    line = p.stdout.readline()
    if 'waiting for a player' not in line:
        p.kill()
        raise AssertionError((line, p.stderr.read()))
    return p, line


def run_game(seed, commands, address=False):
    server, ready = start_server(seed)
    try:
        args = [str(ROOT/'client')] + (['127.0.0.1'] if address else [])
        client = subprocess.run(args, input=''.join(c+'\n' for c in commands),
                                text=True, capture_output=True, timeout=5)
        assert client.returncode == 0 and not client.stderr, client
        assert server.wait(timeout=5) == 0, server.stderr.read()
        assert not server.stderr.read()
        frames = []
        for line in client.stdout.splitlines():
            m = re.fullmatch(r'([?!]) You: (\d{2}) Dealer: (\d{2}) \| (.+)', line)
            assert m, line
            state = '?' if m[1] == '?' else m[4]
            if state == '?':
                assert m[4] == 'h=hit s=stand q=quit'
            frames.append((int(m[2]), int(m[3]), state))
        assert frames == reference_game(seed, commands), (seed, commands, frames)
        return ready + client.stdout, frames
    finally:
        if server.poll() is None:
            server.kill()
            server.wait()


def main():
    os.chdir(ROOT)
    summary = []
    cases = {}
    # Find genuine games covering wins, losses, draws and taking a card.
    for seed in range(1, 200):
        for commands in [['s'], ['h', 's'], ['h']*12]:
            frames = reference_game(seed, commands)
            key = frames[-1][2]
            if key not in cases:
                cases[key] = (seed, commands)
        if all(k in cases for k in ['WIN','LOSE','DRAW']):
            break
    assert len(cases) == 3
    number = 0
    for seed in range(1, 17):
        for moves in [['s'], ['h','s'], ['h']*12, ['q'], ['x','s']]:
            run_game(seed, moves, address=(number % 2 == 0))
            number += 1
    for seed, moves in cases.values():
        run_game(seed, moves)
        number += 1
    run_game(11, [])  # EOF at stdin must finish the game with q.
    number += 1
    summary.append(f'TCP games against an independent rules model: {number} passed')

    # Disconnect an actual peer while the server is waiting for its command.
    server, _ = start_server(11)
    try:
        peer = socket.create_connection(('127.0.0.1',55555), timeout=5)
        reader = peer.makefile('rb')
        assert reader.readline().startswith(b'? You: ')
        reader.close()
        peer.close()
        assert server.wait(timeout=5) == 0
    finally:
        if server.poll() is None:
            server.kill()
            server.wait()
    summary.append('Client disconnect: passed')

    # Real client must assemble fragmented TCP messages and send one command.
    errors = []
    first = b'? You: 10 Dealer: 08 | h=hit s=stand q=quit\n'
    last = b'! You: 10 Dealer: 08 | BYE\n'
    with socket.socket() as listener:
        listener.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
        listener.bind(('127.0.0.1',55555))
        listener.listen(1)
        listener.settimeout(5)

        def fragment_peer():
            try:
                conn, _ = listener.accept()
                with conn:
                    conn.settimeout(5)
                    for byte in first:
                        conn.sendall(bytes([byte]))
                    assert conn.recv(1) == b'q'
                    for byte in last:
                        conn.sendall(bytes([byte]))
            except BaseException as e:
                errors.append(repr(e))

        t = threading.Thread(target=fragment_peer)
        t.start()
        client = subprocess.run(['./client'],input='q\n',text=True,
                                capture_output=True,timeout=5)
        t.join(timeout=5)
        assert not t.is_alive() and not errors, errors
        assert client.returncode == 0 and client.stdout.encode() == first+last, client
    summary.append('Fragmented TCP frames: passed')
    for args in [['./client'], ['./client','bad-address'], ['./client','127.0.0.1','extra'],
                 ['./server','1','extra']]:
        p = subprocess.run(args, text=True, capture_output=True,timeout=5)
        assert p.returncode == 1 and p.stderr, args
    summary.append('Connection and argument errors: passed')

    result = subprocess.run(['./series'],text=True,capture_output=True,timeout=5)
    assert result.returncode == 0 and not result.stderr
    rows = result.stdout.splitlines()[1:]
    assert len(rows) == 21
    with localcontext() as ctx:
        ctx.prec = 60
        for line in rows:
            x, eps, terms, value, reported_error = line.split()
            x, eps, value = Decimal(x), Decimal(eps), Decimal(value)
            y = x*x
            target = (1+2*y)*y.exp()
            partial = Decimal(1)
            power = Decimal(1)
            expected_terms = 1
            while abs(target-partial) > eps:
                power *= y/expected_terms
                partial += (2*expected_terms+1)*power
                expected_terms += 1
            assert int(terms) == expected_terms, line
            # Twelve printed decimals plus accumulated double rounding.
            rounding_bound = (Decimal('5.1e-13') + expected_terms *
                              Decimal(2)**-52 * max(abs(partial), Decimal(1)))
            assert abs(value-partial) <= rounding_bound, line
            assert abs(value-target) <= eps, line
            assert Decimal(reported_error) <= eps, line
    summary.append('Series: 21 rows, minimal term counts and 60-digit reference passed')
    (ROOT/'series_output.txt').write_text(result.stdout)
    (ROOT/'example_cases.json').write_text(json.dumps(cases,indent=2))
    text = '\n'.join(summary)+'\n'
    (ROOT/'verification.txt').write_text(text)
    print(text)
    print('Example game seeds:',cases)


if __name__ == '__main__':
    main()
