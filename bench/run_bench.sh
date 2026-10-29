#!/bin/bash
# Build a target's variants, run each under QEMU and report instructions +
# estimated riscv_cpu cycles (see tools/cycles.py).
# The exec trace is streamed straight into cycles.py, so nothing large is
# written to disk.
#
# Usage: [EXTRA=-D...] [PAYLOAD=file] ./run_bench.sh TARGET|all [ITERS] [VARIANT...]
#   e.g. ./run_bench.sh corejson          all variants, 1 iteration
#        PAYLOAD=payload_iot.json ./run_bench.sh jsmn   another payload of the target
#        ./run_bench.sh libb64 5 base b   two variants, 5 iterations
set -eo pipefail
cd "$(dirname "$0")"

TARGET=$1
shift || true
if [ "$TARGET" = all ]; then
  status=0
  for t in $(ls targets); do "$0" "$t" "$@" || status=1; echo; done
  exit $status
fi
if [ -z "$TARGET" ] || [ ! -f "targets/$TARGET/bench.conf" ]; then
  echo "usage: ./run_bench.sh TARGET|all [ITERS] [VARIANT...]   targets: $(ls targets | tr '\n' ' ')" >&2
  exit 1
fi
ITERS=${1:-1}
shift || true

EXTRA="-DITERS=$ITERS $EXTRA" bash build.sh "$TARGET" "$@" > /dev/null
OUT=build/$TARGET
NBYTES=$(sed -n 's/^#define PAYLOAD_LEN \([0-9]*\)$/\1/p' "$OUT/payload.h")
echo "$TARGET: $NBYTES-byte payload, $ITERS iteration(s)"

status=0
for v in $(cat "$OUT/variants"); do
    # A failed run makes QEMU exit non-zero; report it and keep going with the other variants.
    qemu-system-riscv32 -M virt -bios none -display none -serial none -monitor none \
        -accel tcg,one-insn-per-tb=on -kernel "$OUT/$v.elf" \
        -d exec,nochain -D /dev/stdout \
      | python3 tools/cycles.py "$OUT/$v.elf" - "$ITERS" "$NBYTES" \
      || { echo "  ^ FAILED: bench_run/bench_check reported an error (or QEMU/cycles.py failed), exit ${PIPESTATUS[0]}/${PIPESTATUS[1]}"; status=1; }
done
exit $status
