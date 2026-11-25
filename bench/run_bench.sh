#!/bin/bash
# Build a target's variants and run each one.
#   qemu (default): under QEMU, reporting instructions + estimated riscv_cpu
#     cycles (see tools/cycles.py).  The exec trace is streamed straight into
#     cycles.py, so nothing large is written to disk.
#   core: on the riscv_cpu RTL in Verilator (CPU_DIR, default ../../riscv_cpu; the FPGA
#     copy works too). common/core_sim.cpp drives the core and prints the RESULT line the
#     program sends over the UART. Each variant runs in its own folder under
#     build/core/TARGET/ with its program_hex.txt (and, if CPU_DIR has split_hex.py, the
#     byte-lane files it makes); nothing is written to CPU_DIR.
#
# Usage: [EXTRA=-D...] [PAYLOAD=file] [CPU_DIR=dir] ./run_bench.sh TARGET|all [qemu|core] [ITERS] [VARIANT...]
#   e.g. ./run_bench.sh corejson          all variants, 1 iteration, QEMU
#        ./run_bench.sh corejson core     the same on the core
#        PAYLOAD=payload_wot_ventilator.json ./run_bench.sh corejson   another payload of the target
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
  echo "usage: ./run_bench.sh TARGET|all [qemu|core] [ITERS] [VARIANT...]   targets: $(ls targets | tr '\n' ' ')" >&2
  exit 1
fi
RUNNER=qemu
case $1 in qemu|core) RUNNER=$1; shift ;; esac
ITERS=${1:-1}
shift || true

EXTRA="-DITERS=$ITERS $EXTRA" RUNNER=$RUNNER bash build.sh "$TARGET" "$@" > /dev/null
OUT=build/$TARGET
[ $RUNNER = core ] && OUT=build/core/$TARGET
NBYTES=$(sed -n 's/^#define PAYLOAD_LEN \([0-9]*\)$/\1/p' "$OUT/payload.h")
echo "$TARGET: $NBYTES-byte payload, $ITERS iteration(s), on $RUNNER"

if [ $RUNNER = core ]; then
  CPU_DIR=${CPU_DIR:-../../riscv_cpu}
  if [ ! -f "$CPU_DIR/files.f" ]; then
    echo "run_bench.sh: no riscv_cpu checkout at $CPU_DIR (set CPU_DIR)" >&2
    exit 1
  fi
  CPU_DIR=$(cd "$CPU_DIR" && pwd)
  # UART bit time in clocks, from the core's constants.sv (UART_CLK_HZ / UART_BAUD)
  num() { sed -n "s/.*$1 *= *\([0-9_]*\).*/\1/p" "$CPU_DIR/constants.sv" | head -1 | tr -d _; }
  CLK_HZ=$(num UART_CLK_HZ); BAUD=$(num UART_BAUD)
  UART_BIT=$(( ${CLK_HZ:-27000000} / ${BAUD:-1000000} ))
  # Build the harness once per core: files.f without the SystemVerilog testbench, top `core`.
  SIM_DIR=$PWD/build/core/sim-$(basename "$CPU_DIR")-$(echo "$CPU_DIR" | md5sum | cut -c1-8)
  srcs=$(grep -v '^\s*$' "$CPU_DIR/files.f" | grep -v '^testbench\.sv' | sed "s|^|$CPU_DIR/|")
  # shellcheck disable=SC2086
  verilator --cc --exe --build -j 0 --top-module core -Wno-fatal -CFLAGS -O2 \
      -Mdir "$SIM_DIR" -o Vcore_bench $srcs "$PWD/common/core_sim.cpp" > "$SIM_DIR.log" 2>&1 ||
    { tail -20 "$SIM_DIR.log"; echo "run_bench.sh: building the core simulator failed (log: $SIM_DIR.log)" >&2; exit 1; }
  status=0
  for v in $(cat "$OUT/variants"); do
    elf=$OUT/$v.elf
    addr() { riscv64-unknown-elf-nm "$elf" | awk -v s="$1" '$3 == s { print "0x" $1 }'; }
    echo "$elf: $(wc -l < "$OUT/$v.hex") words; bench_begin $(addr bench_begin), bench_end $(addr bench_end)"
    run=$OUT/run-$v
    mkdir -p "$run"
    cp "$OUT/$v.hex" "$run/program_hex.txt"
    [ -f "$CPU_DIR/split_hex.py" ] && python3 -I "$CPU_DIR/split_hex.py" "$run/program_hex.txt" > /dev/null
    (cd "$run" && "$SIM_DIR/Vcore_bench" "+uart-bit=$UART_BIT") 2>&1 | sed 's/^/  /' ||
      { echo "  ^ FAILED: exit ${PIPESTATUS[0]} (1 = the program reported pass=0, 2 = no RESULT line)"; status=1; }
  done
  exit $status
fi
if [ -z "$TARGET" ] || [ ! -f "targets/$TARGET/bench.conf" ]; then
  echo "usage: ./run_bench.sh TARGET|all [qemu|core] [ITERS] [VARIANT...]   targets: $(ls targets | tr '\n' ' ')" >&2
  exit 1
fi
RUNNER=qemu
case $1 in qemu|core) RUNNER=$1; shift ;; esac
ITERS=${1:-1}
shift || true

EXTRA="-DITERS=$ITERS $EXTRA" RUNNER=$RUNNER bash build.sh "$TARGET" "$@" > /dev/null
OUT=build/$TARGET
[ $RUNNER = core ] && OUT=build/core/$TARGET
NBYTES=$(sed -n 's/^#define PAYLOAD_LEN \([0-9]*\)$/\1/p' "$OUT/payload.h")
echo "$TARGET: $NBYTES-byte payload, $ITERS iteration(s), on $RUNNER"

if [ $RUNNER = core ]; then
  CPU_DIR=${CPU_DIR:-../../riscv_cpu}
  if [ ! -f "$CPU_DIR/files.f" ]; then
    echo "run_bench.sh: no riscv_cpu checkout at $CPU_DIR (set CPU_DIR)" >&2
    exit 1
  fi
  CPU_DIR=$(cd "$CPU_DIR" && pwd)
  # Build the simulator once (as ../verilog_test.sh); each variant only swaps program_hex.txt.
  (cd "$CPU_DIR" && verilator --binary --timing --top-module testbench -f files.f --trace > /dev/null)
  status=0
  for v in $(cat "$OUT/variants"); do
    elf=$OUT/$v.elf
    addr() { riscv64-unknown-elf-nm "$elf" | awk -v s="$1" '$3 == s { print "0x" $1 }'; }
    echo "$elf: $(wc -l < "$OUT/$v.hex") words; bench_begin $(addr bench_begin), bench_end $(addr bench_end)," \
         "result (0 = pass) stored at $(addr bench_result)"
    cp "$OUT/$v.hex" "$CPU_DIR/program_hex.txt"
    (cd "$CPU_DIR" && ./obj_dir/Vtestbench) 2>&1 | sed 's/^/  /' || { echo "  ^ FAILED: simulator exit ${PIPESTATUS[0]}"; status=1; }
  done
  exit $status
fi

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
