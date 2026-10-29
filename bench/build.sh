#!/bin/bash
# Build the variants of one benchmark target into build/TARGET/VARIANT.elf.
# Settings come from targets/TARGET/bench.conf (see README.md).
#
# Usage: [EXTRA=-D...] [NEWLIB=dir] [PAYLOAD=file] ./build.sh TARGET [VARIANT...]
#   PAYLOAD overrides bench.conf's payload, e.g. PAYLOAD=payload_iot.json
set -e
cd "$(dirname "$0")"

TARGET=$1
if [ -z "$TARGET" ] || [ ! -f "targets/$TARGET/bench.conf" ]; then
  echo "usage: ./build.sh TARGET [VARIANT...]   targets: $(ls targets | tr '\n' ' ')" >&2
  exit 1
fi
shift
T=targets/$TARGET
PAYLOAD_OVERRIDE=$PAYLOAD
OUT=build/$TARGET

# Defaults; bench.conf may override any of them.
VARIANTS="base b simd"
ARCH_base=rv32im
ARCH_b=rv32im_zba_zbb_zbs    # or rv32im_zbb for a narrower B baseline
ARCH_simd=rv32im
SRC=                         # sources relative to $T, single-quoted so $V expands per variant
PAYLOAD=payload.txt
KEEP_NEWLINE=0               # 1: keep the payload's trailing newline
CFLAGS=
. "$T/bench.conf"
[ -n "$PAYLOAD_OVERRIDE" ] && PAYLOAD=$PAYLOAD_OVERRIDE
[ $# -gt 0 ] && VARIANTS="$*"

CC=riscv64-unknown-elf-gcc
COMMON="$EXTRA -O2 -mabi=ilp32 -mno-relax -g -ffunction-sections -fdata-sections -DNDEBUG"
LINK="-nostartfiles -T common/linker.ld -Wl,--gc-sections -specs=nosys.specs"

mkdir -p "$OUT"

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

KEEP=; [ "$KEEP_NEWLINE" = 1 ] && KEEP=--keep-newline
python3 tools/gen_payload.py $KEEP "$T/$PAYLOAD" "$OUT/payload.h"

for V in $VARIANTS; do
  arch=ARCH_$V
  A=${!arch:-rv32im}
  srcs=
  for s in $(eval echo "$SRC"); do srcs="$srcs $T/$s"; done
  $CC -march=$A $COMMON $CFLAGS -I"$OUT" -Icommon -I"$T/include" \
      common/harness.c "$T/adapter.c" $srcs common/crt0.S common/syscalls.c $LINK -o "$OUT/$V.elf"
done
echo "$VARIANTS" > "$OUT/variants"
ls -l "$OUT"/*.elf
