#!/bin/bash
# Build the variants of one benchmark target into build/TARGET/VARIANT.elf.
# Settings come from targets/TARGET/bench.conf (see README.md).
#
# Usage: [EXTRA=-D...] [NEWLIB=dir] [PAYLOAD=file] [RUNNER=qemu|core] ./build.sh TARGET [VARIANT...]
#   PAYLOAD overrides bench.conf's payload, e.g. PAYLOAD=payload_wot_ventilator.json
#   RUNNER=core builds for the riscv_cpu core instead of QEMU: code at address 0,
#   output in build/core/TARGET/, plus VARIANT.hex in program_hex.txt format.
#   CORE_STACK_TOP=0x... sets sp at start-up (default 0x7FF0, just below the done flag at
#   0x7FFC, the last word of the core's 32 KB memory;
#   set it even though the core's registers start at 0: a program loaded over UART starts
#   with whatever the previous program left in them). Core builds also get -DBENCH_CORE,
#   which makes the harness toggle the measure pin and print a RESULT line over the UART.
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
RUNNER=${RUNNER:-qemu}
case $RUNNER in
  qemu) OUT=build/$TARGET ;;
  core) OUT=build/core/$TARGET ;;
  *) echo "build.sh: RUNNER must be qemu or core" >&2; exit 1 ;;
esac

# Defaults; bench.conf may override any of them.
VARIANTS="base b simd insn insn-tcor insn-utf8"
ARCH_base=rv32im
ARCH_b=rv32im_zba_zbb_zbs    # or rv32im_zbb for a narrower B baseline
ARCH_simd=rv32im
ARCH_insn=rv32im             # the riscv_cpu core's ISA: RV32IM + its custom-0 instructions
# A variant can build another variant's source (SRCV_x) with extra flags (DEFS_x); x is the
# variant's name with - as _. insn-tcor / insn-utf8: the insn source for a core with only TCOR
# / only UTF8SEQ (riscv_cpu's set_isa.py tcor / utf8), which uses plain RV32IM code instead.
SRCV_insn_tcor=insn
DEFS_insn_tcor=-DINSN_UTF8=0
SRCV_insn_utf8=insn
DEFS_insn_utf8=-DINSN_TCOR=0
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
CRT0=common/crt0.S
if [ "$RUNNER" = core ]; then
  LINK="-nostartfiles -T common/linker_core.ld -Wl,--gc-sections -specs=nosys.specs"
  CRT0=common/crt0_core.S
  COMMON="$COMMON -DCORE_STACK_TOP=${CORE_STACK_TOP:-0x7FF0} -DBENCH_CORE"
fi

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
  key=${V//-/_}
  arch=ARCH_$key srcv=SRCV_$key defs=DEFS_$key
  A=${!arch:-rv32im}
  srcs=
  for s in $(V=${!srcv:-$V}; eval echo "$SRC"); do srcs="$srcs $T/$s"; done
  $CC -march=$A $COMMON $CFLAGS ${!defs} -I"$OUT" -Icommon -I"$T/include" "-DBENCH_NAME=\"$TARGET $V $PAYLOAD\"" \
      common/harness.c "$T/adapter.c" $srcs $CRT0 common/syscalls.c $LINK -o "$OUT/$V.elf"
  if [ "$RUNNER" = core ]; then
    # program_hex.txt format (as ../program_compile.sh): one little-endian 32-bit word per line
    riscv64-unknown-elf-objcopy -O binary "$OUT/$V.elf" "$OUT/$V.bin"
    python3 -c "import sys; d=open(sys.argv[1],'rb').read(); print('\n'.join(d[i:i+4][::-1].hex() for i in range(0,len(d),4)))" \
        "$OUT/$V.bin" > "$OUT/$V.hex"
  fi
done
echo "$VARIANTS" > "$OUT/variants"
ls -l "$OUT"/*.elf
