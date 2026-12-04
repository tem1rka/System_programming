#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
for name in launcher workers; do
    fasm "$name.asm" "$name.o"
    ld "$name.o" -o "$name"
done
cd ../Lab_5
for name in task8 task9; do
    fasm "$name.asm" "$name.o"
    ld "$name.o" -o "$name"
done
cd ../Lab_6
fasm spiral.asm spiral.o
gcc -no-pie -Wl,-z,noexecstack spiral.o -lncurses -o spiral
