#!/bin/bash
set -e
CC=riscv64-unknown-elf-gcc
COMMON="$EXTRA $EXTRA -O2 -mabi=ilp32 -mno-relax -g -ffunction-sections -fdata-sections -DNDEBUG -I."
LINK="-nostartfiles -T linker.ld -Wl,--gc-sections -specs=nosys.specs"

cd "$(dirname "$0")"
mkdir -p build

# NEWLIB=<dir>: use an rv32i/ilp32 newlib bundle (include/ + lib/) with a toolchain that ships
# without a C library, e.g. Ubuntu's gcc-riscv64-unknown-elf. If NEWLIB is unset and the
# compiler has no newlib of its own, the bundled third_party/rv32-newlib.tgz is unpacked into build/.
if [ -z "$NEWLIB" ] && [ "$($CC -march=rv32i -mabi=ilp32 -print-file-name=nosys.specs)" = nosys.specs ]; then
  NEWLIB=$PWD/build/rv32-newlib
  [ -f "$NEWLIB/lib/nosys.specs" ] || tar -C build -xzf third_party/rv32-newlib.tgz
fi
if [ -n "$NEWLIB" ]; then
  if [ ! -f "$NEWLIB/lib/nosys.specs" ]; then
    echo "build.sh: NEWLIB=$NEWLIB has no lib/nosys.specs" >&2
    exit 1
  fi
  echo "using newlib from $NEWLIB"
  COMMON="$COMMON -isystem $NEWLIB/include"
  LINK="$LINK -B$NEWLIB/lib/ -L$NEWLIB/lib"
fi

python3 gen_payload.py payload.json payload.h

declare -A ARCH=( [base]=rv32i  [b]=rv32i_zba_zbb_zbs  [simd]=rv32i )   # or rv32i_zbb for a narrower B baseline

for tag in base b simd; do
  A=${ARCH[$tag]}
  $CC -march=$A $COMMON -DUSE_JSMN     -Ithird_party/jsmn     main.c crt0.S syscalls.c $LINK -o build/jsmn_$tag.elf
  $CC -march=$A $COMMON -DUSE_COREJSON -Ithird_party/coreJSON main.c corejson_src/core_json_$tag.c crt0.S syscalls.c $LINK -o build/corejson_$tag.elf
done
ls -l build/*.elf