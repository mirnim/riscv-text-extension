#!/bin/bash
# Compile a C program for riscv_cpu and write ../riscv_cpu/program_hex.txt.
#
# Usage: ./program_compile.sh NAME [ARCH_EXT] [GCC_ARGS...]
#   NAME      NAME.c holds main(); NAME.elf and NAME.bin are written next to it
#   ARCH_EXT  appended to rv32i: m, m_zbb, _zba_zbb_zbs, ... ("" for plain rv32i)
#   GCC_ARGS  passed on to gcc: -I<dir> for your headers, the .c files that go
#             with them, -D<macro>, ...
# e.g. ./program_compile.sh jsmn m
#      ./program_compile.sh my_test m -Ibench/targets/corejson/include bench/targets/corejson/src/core_json_simd.c
#      (bench harness: cd bench && ./build.sh corejson first, for build/corejson/payload.h)
#      ./program_compile.sh bench/common/harness "" -DITERS=1 -Ibench/common -Ibench/build/corejson \
#          -Ibench/targets/corejson/include bench/targets/corejson/adapter.c bench/targets/corejson/src/core_json_simd.c
#
# C library headers (string.h, assert.h, ...) and functions (memcpy, ...) come
# from the newlib bundle in bench/, unpacked on first use; libgcc provides
# multiply/divide on rv32i.  -DNDEBUG turns assert() off: on this core it
# would have nowhere to print.
set -e
cd "$(dirname "$0")"
NAME=$1
ARCH=rv32i$2
shift
[ $# -gt 0 ] && shift

NEWLIB=${NEWLIB:-bench/build/rv32-newlib}
if [ ! -f "$NEWLIB/lib/libc.a" ]; then
  mkdir -p bench/build
  tar -C bench/build -xzf bench/third_party/rv32-newlib.tgz
fi

riscv64-unknown-elf-gcc -march="$ARCH" -mabi=ilp32 -O3 -ffreestanding -DNDEBUG \
    -I. -isystem "$NEWLIB/include" "$@" \
    -nostdlib -nostartfiles -T linker.ld start.s "$NAME.c" \
    -L"$NEWLIB/lib" -Wl,--start-group -lc -lgcc -Wl,--end-group -o "$NAME.elf"
riscv64-unknown-elf-objcopy -O binary "$NAME.elf" "$NAME.bin"
python3 -c "d=open('$NAME.bin','rb').read(); print('\n'.join(d[i:i+4][::-1].hex() for i in range(0,len(d),4)))" > program_hex.txt
mv program_hex.txt ../riscv_cpu/program_hex.txt
