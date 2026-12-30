#!/bin/bash
# Build KCDGrassWater.asi (x64, no C runtime) and the Wine test harness into src/out/.
# Needs mingw-w64 (x86_64-w64-mingw32-gcc, -windres, -objdump).
# usage: ./build.sh                     build from the committed sig.h and water/sig.h
#        ./build.sh /path/to/WHGame.dll first regenerate both from your own stock WHGame.dll
#                                       (Steam 1.9.8, build 22623230; also needs gcc, objcopy, python3 with capstone and pefile:
#                                       PYTHON=/path/to/python3 picks another one)
set -eu
cd "$(dirname "$0")"
mkdir -p out
if [ $# -ge 1 ]; then
  gcc -c cave.S -o out/cave.o                              # the 124 bytes of new code (host gcc, ELF object)
  objcopy -O binary -j .text out/cave.o out/cave.bin
  "${PYTHON:-python3}" -I gen_sig.py "$1" out/cave.bin 6d sig.h          # 0x6d = offset of the return jump in cave.bin
  "${PYTHON:-python3}" -I water/gen_sig.py "$1" water/sig.h
fi
x86_64-w64-mingw32-windres version.rc -O coff -o out/version.res
x86_64-w64-mingw32-gcc -O2 -s -Wall -Wextra -ffreestanding -fno-builtin -fno-strict-aliasing -fno-stack-protector \
  -fasynchronous-unwind-tables -fno-tree-loop-distribute-patterns -fno-ident -mno-stack-arg-probe \
  -shared -nostdlib -nostartfiles -Wl,-e,DllMain -Wl,--dynamicbase,--nxcompat,--high-entropy-va \
  -Wl,--no-insert-timestamp -Wl,--exclude-all-symbols -o out/KCDGrassWater.asi plugin.c water/kcd_water.c out/version.res -lkernel32
x86_64-w64-mingw32-gcc -O1 -Wall -static -o out/test_asi.exe test_asi.c
ls -l out/KCDGrassWater.asi out/test_asi.exe; sha256sum out/KCDGrassWater.asi
x86_64-w64-mingw32-objdump -p out/KCDGrassWater.asi | grep "DLL Name"
