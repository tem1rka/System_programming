"""Три настоящие TCP-партии для запуска в Colab без двух терминалов."""
from pathlib import Path
import select
import subprocess

root = Path(__file__).resolve().parent
for seed, commands in [(1, 's\n'), (1, 'h\ns\n'), (26, 'h\ns\n')]:
    print(f'$ ./server {seed}')
    server = subprocess.Popen([str(root/'server'), str(seed)], text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    try:
        if not select.select([server.stdout], [], [], 5)[0]:
            raise RuntimeError('Server startup timeout')
        line = server.stdout.readline()
        print(line, end='')
        if 'waiting for a player' not in line:
            raise RuntimeError(line)
        print('$ ./client')
        print('Commands:', ', '.join(commands.split()))
        client = subprocess.run([str(root/'client')], input=commands, text=True,
                                capture_output=True, timeout=5)
        print(client.stdout, end='')
        if client.returncode:
            raise RuntimeError(client.stderr)
        if server.wait(timeout=5):
            raise RuntimeError(server.stdout.read())
        print()
    finally:
        if server.poll() is None:
            server.kill()
            server.wait()
