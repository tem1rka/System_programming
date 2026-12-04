"""Независимые проверки результатов ASM и запуска настоящих ЛР5/ЛР6."""
from pathlib import Path
import collections
import fcntl
import json
import os
import pty
import re
import select
import shutil
import struct
import subprocess
import tempfile
import termios
import time

ROOT = Path(__file__).resolve().parent


def expected(values):
    def prime(n):
        return n >= 2 and all(n % d for d in range(2, int(n**0.5)+1))
    freq = collections.Counter(''.join(map(str, values)))
    ordered = sorted(values)
    return {
        'multiples_of_5': sum(n % 5 == 0 for n in values),
        'prime_count': sum(map(prime, values)),
        'most_frequent_digit': min(range(10), key=lambda d: (-freq[str(d)], d)),
        'median_rounded': (ordered[357]+ordered[358]+1)//2,
    }


def check_result(output, values):
    got = {k: int(v) for k, v in re.findall(r'^(\w+) = (\d+)$', output, re.M)}
    assert got == expected(values), (got, expected(values))
    assert output.splitlines()[-1] == 'all_threads_finished'
    assert len(output.splitlines()) == 5


def terminal_check():
    import pyte
    from pyte.graphics import BG_ANSI
    from PIL import Image, ImageDraw, ImageFont
    master, slave = pty.openpty()
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack('HHHH', 12, 64, 0, 0))
    original = termios.tcgetattr(slave)
    env = dict(os.environ, TERM='xterm-256color', LC_ALL='C')
    env.pop('LINES', None)
    env.pop('COLUMNS', None)
    p = subprocess.Popen([str(ROOT/'launcher')], cwd=ROOT,
                         stdin=slave, stdout=slave, stderr=slave, env=env)
    screen = pyte.Screen(64, 12)
    stream = pyte.ByteStream(screen)
    data = bytearray()

    def wait_for(predicate):
        end = time.monotonic()+6
        while time.monotonic() < end:
            if predicate():
                return
            if select.select([master], [], [], .02)[0]:
                block = os.read(master, 65536)
                data.extend(block)
                stream.feed(block)
        raise AssertionError(bytes(data)[-1000:])
    try:
        wait_for(lambda: b'lab7> ' in data)
        os.write(master, b'spiral\n')
        wait_for(lambda: '90 ms' in screen.display[0])
        os.write(master, b'l')
        wait_for(lambda: '30 ms' in screen.display[0] and
                 sum(screen.buffer[r][c].bg == BG_ANSI[47]
                     for r in range(1, 12) for c in range(64)) >= 18)
        image = Image.new('RGB', (732, 320), '#191919')
        draw = ImageDraw.Draw(image)
        font = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf', 17)
        palette = {BG_ANSI[47]: '#eeeeee', BG_ANSI[43]: '#f2d253', 'black': '#191919'}
        for r in range(12):
            for col in range(64):
                cell = screen.buffer[r][col]
                x, y = 14+col*11, 14+r*24
                draw.rectangle((x, y, x+10, y+23), fill=palette.get(cell.bg, '#191919'))
                if cell.data != ' ':
                    draw.text((x, y), cell.data, font=font, fill='#eeeeee')
        image.save(ROOT/'launcher_screen.png')
        data.clear()
        os.write(master, b'j')
        wait_for(lambda: b'lab7> ' in data)
        os.write(master, b'quit\n')
        assert p.wait(timeout=3) == 0
        assert termios.tcgetattr(slave) == original
    finally:
        if p.poll() is None:
            p.kill()
            p.wait()
        os.close(master)
        os.close(slave)


def main():
    with tempfile.TemporaryDirectory(prefix='lab7-') as td:
        work = Path(td)
        sample = None
        for i in range(12):
            target = work/f'array{i}.bin'
            output = subprocess.check_output([str(ROOT/'workers'), str(target)], text=True, timeout=5)
            values = list(struct.unpack('<716I', target.read_bytes()))
            assert all(0 <= n <= 9999 for n in values)
            check_result(output, values)
            if sample is None:
                sample = output
        print('$ ./workers array.bin\n'+sample, end='')
        print('12 случайных массивов: 716 чисел, 4 результата сверены с Python — OK')

        # Контрольные массивы: меняем только источник данных в тестовой сборке.
        source = (ROOT/'workers.asm').read_text()
        before, tail = source.split('    mov rsi, [base]\n    mov edx, BYTES\n.random:', 1)
        _, after = tail.split('.normalize:', 1)
        fixture_source = (before + '    mov rsi, fixture\n    mov rdi, [base]\n'
                          '    mov ecx, BYTES\n    cld\n    rep movsb\n.normalize:' + after +
                          "\nsection '.data' writable\nfixture file 'fixture.bin'\n")
        (work/'fixture.asm').write_text(fixture_source)
        fixtures = [[0]*716, [2]*716, [0]*358+[1]*358,
                    [1]*358+[2]*358, [9999]*716]
        for values in fixtures:
            (work/'fixture.bin').write_bytes(struct.pack('<716I', *values))
            subprocess.run(['fasm','fixture.asm','fixture.o'], cwd=work, check=True, stdout=subprocess.DEVNULL)
            subprocess.run(['ld','fixture.o','-o','fixture'], cwd=work, check=True)
            output = subprocess.check_output([str(work/'fixture')], text=True, timeout=5)
            check_result(output, values)
        print('Нули, простые, равные частоты, медиана x.5: 5 контрольных массивов — OK')

        a, b, text = work/'a.txt', work/'b.txt', work/'text.txt'
        a.write_bytes(b'abc123XYZ')
        b.write_bytes(b'Xb2a!')
        text.write_bytes(b'Order 12, room 003. End 9')
        common, numbers = work/'common.txt', work/'numbers.txt'
        commands = f'task8 {a} {b} {common}\ntask9 {text} {numbers}\nquit\n'
        r = subprocess.run([str(ROOT/'launcher')], input=commands, cwd=ROOT,
                           text=True, capture_output=True, timeout=5)
        assert r.returncode == 0, r
        assert common.read_bytes() == b'2Xab'
        assert numbers.read_bytes() == b'12\n003\n9\n'
        assert 'All children completed.' in r.stdout
        print('$ ./launcher\n'+r.stdout, end='')
        print('fork + execve: task8 и task9 создали правильные файлы — OK')
        r = subprocess.run([str(ROOT/'launcher')], input='unknown\nquit\n',
                           cwd=ROOT, text=True, capture_output=True, timeout=5)
        assert 'Unknown command' in r.stdout and r.returncode == 0
        r = subprocess.run([str(ROOT/'launcher')],
                           input=f'task9 {work}/missing.txt {work}/unused.txt\nquit\n',
                           cwd=ROOT, text=True, capture_output=True, timeout=5)
        assert r.returncode == 1 and not (work/'unused.txt').exists()
        print('Ошибочные команды и ошибка дочернего процесса — OK')
        standalone = work/'Lab_7'
        standalone.mkdir()
        shutil.copy2(ROOT/'launcher', standalone/'launcher')
        r = subprocess.run([str(standalone/'launcher')], input='task9 a b\nquit\n',
                           cwd=standalone, text=True, capture_output=True, timeout=5)
        assert r.returncode == 1 and 'execve failed' in r.stdout
        print('Ошибка execve: ребёнок завершился, родитель собрал статус — OK')

    terminal_check()
    print('ЛР6 через launcher: ncurses, клавиши l/j, возврат к lab7>, восстановление терминала — OK')
    print('Все проверки седьмой лабораторной пройдены.')


if __name__ == '__main__':
    main()
