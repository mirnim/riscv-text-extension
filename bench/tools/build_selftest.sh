#!/bin/bash
# Build tools/insn_selftest.c for the riscv_cpu core: build/core/insn_selftest.{elf,bin,hex}.
# Run it on the board with: python3 tools/fpga_load.py --port COM6 load build/core/insn_selftest.bin
# or in simulation with:    tools/build_selftest.sh sim [CPU_DIR]
set -e
cd "$(dirname "$0")/.."
CC=${CC:-riscv64-unknown-elf-gcc}
OUT=build/core
mkdir -p "$OUT"
$CC -march=rv32im -mabi=ilp32 -O2 -ffunction-sections -fdata-sections -DCORE_STACK_TOP=0x7FF0 \
    -nostartfiles -nostdlib -T common/linker_core.ld -Wl,--gc-sections \
    common/crt0_core.S tools/insn_selftest.c -lgcc -o "$OUT/insn_selftest.elf"
riscv64-unknown-elf-objcopy -O binary "$OUT/insn_selftest.elf" "$OUT/insn_selftest.bin"
python3 -c "import sys; d=open(sys.argv[1],'rb').read(); d+=bytes(-len(d)%4); print('\n'.join(d[i:i+4][::-1].hex() for i in range(0,len(d),4)))" \
    "$OUT/insn_selftest.bin" > "$OUT/insn_selftest.hex"
echo "$OUT/insn_selftest.bin: $(stat -c %s "$OUT/insn_selftest.bin") bytes"
if [ "$1" = sim ]; then
  CPU_DIR=$(cd "${2:-../../riscv_cpu}" && pwd)
  SIM=$PWD/$(ls -d build/core/sim-"$(basename "$CPU_DIR")"-*/Vcore_bench 2>/dev/null | head -1)
  [ -f "$SIM" ] && [ -x "$SIM" ] || { echo "no simulator for $CPU_DIR yet: run ./run_bench.sh <target> core with CPU_DIR=$CPU_DIR once"; exit 1; }
  run=$OUT/run-selftest; mkdir -p "$run"; cp "$OUT/insn_selftest.hex" "$run/program_hex.txt"
  [ -f "$CPU_DIR/split_hex.py" ] && python3 -I "$CPU_DIR/split_hex.py" "$run/program_hex.txt" > /dev/null
  (cd "$run" && "$SIM" +uart-bit=27 +max-cycles=200000000)
fi
