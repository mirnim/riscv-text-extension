#!/bin/bash
set -e
CC=riscv64-unknown-elf-gcc
COMMON="$EXTRA $EXTRA -O2 -mabi=ilp32 -mno-relax -g -ffunction-sections -fdata-sections -DNDEBUG -I."
LINK="-nostartfiles -T linker.ld -Wl,--gc-sections -specs=nosys.specs"

# NEWLIB=<dir>: use an rv32i/ilp32 newlib bundle (include/ + lib/) with a toolchain that ships
# without a C library, e.g. Ubuntu's gcc-riscv64-unknown-elf.
if [ -n "$NEWLIB" ]; then
  COMMON="$COMMON -isystem $NEWLIB/include"
  LINK="$LINK -B$NEWLIB/lib/ -L$NEWLIB/lib"
fi

mkdir -p build
python3 gen_payload.py payload.json payload.h

declare -A ARCH=( [base]=rv32i  [b]=rv32i_zba_zbb_zbs  [simd]=rv32i )   # or rv32i_zbb for a narrower B baseline

for tag in base b simd; do
  A=${ARCH[$tag]}
  $CC -march=$A $COMMON -DUSE_JSMN     -Ithird_party/jsmn     main.c crt0.S syscalls.c $LINK -o build/jsmn_$tag.elf
  $CC -march=$A $COMMON -DUSE_COREJSON -Ithird_party/coreJSON main.c corejson_src/core_json_$tag.c crt0.S syscalls.c $LINK -o build/corejson_$tag.elf
done
ls -l build/*.elf