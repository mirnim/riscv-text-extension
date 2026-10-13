#!/bin/bash
set -e
CC=riscv64-unknown-elf-gcc
COMMON="$EXTRA $EXTRA -O2 -mabi=ilp32 -mno-relax -g -ffunction-sections -fdata-sections -DNDEBUG -I."
LINK="-nostartfiles -T linker.ld -Wl,--gc-sections -specs=nosys.specs"

python3 gen_payload.py payload.json payload.h

declare -A ARCH=( [base]=rv32i  [b]=rv32i_zba_zbb_zbs )   # or rv32i_zbb for a narrower B baseline

for tag in base b; do
  A=${ARCH[$tag]}
  $CC -march=$A $COMMON -DUSE_JSMN     -Ijsmn                 main.c crt0.S syscalls.c $LINK -o build/jsmn_$tag.elf
  $CC -march=$A $COMMON -DUSE_COREJSON -IcoreJSON/source/include main.c coreJSON/source/core_json_$tag.c crt0.S syscalls.c $LINK -o build/corejson_$tag.elf
done
ls -l build/*.elf