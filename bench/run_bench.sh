#!/bin/bash
# Build the coreJSON variants for payload.json, run each under QEMU and
# report instructions + estimated riscv_cpu cycles (see cycles.py).
# The exec trace is streamed straight into cycles.py, so nothing large is
# written to disk.
#
# Usage: [EXTRA=-D...] ./run_bench.sh [ITERS] [VARIANT...]   e.g. ./run_bench.sh 1 base b simd
set -eo pipefail
cd "$(dirname "$0")"

ITERS=${1:-1}
shift || true
VARIANTS=${*:-base b simd}

EXTRA="-DITERS=$ITERS $EXTRA" bash build.sh > /dev/null
NBYTES=$(python3 -c "print(len(open('payload.json','rb').read().rstrip(b'\r\n')))")
echo "payload.json: $NBYTES bytes, $ITERS iteration(s)"

for v in $VARIANTS; do
    qemu-system-riscv32 -M virt -bios none -display none -serial none -monitor none \
        -accel tcg,one-insn-per-tb=on -kernel build/corejson_$v.elf \
        -d exec,nochain -D /dev/stdout \
      | python3 cycles.py build/corejson_$v.elf - "$ITERS" "$NBYTES"
done
