# bench

Runs small C libraries under QEMU (rv32) and estimates their cycle count on the
riscv_cpu 5-stage pipeline (`tools/cycles.py`). Each library is a *target* with
several *variants* of its source, so an edited copy can be compared with the original.

```bash
./run_bench.sh corejson            # all variants of one target, 1 iteration
./run_bench.sh libb64 5 base b     # chosen variants, 5 iterations
./run_bench.sh all                 # every target
./build.sh picohttpparser          # build only: build/picohttpparser/<variant>.elf
PAYLOAD=payload_iot.json ./run_bench.sh jsmn   # another payload file of the target
```

A variant that fails (parser rejected the payload, wrong round-trip result) is
reported as `FAILED`; the others still run.

## Layout

```
common/            harness.c (timed loop), bench.h, crt0.S, syscalls.c, linker.ld
tools/             cycles.py, gen_payload.py, analyze*.py
targets/<name>/
  bench.conf       which sources to build, payload file, -march per variant
  adapter.c        bench_run(): calls the library once on the payload
  payload.*        input data, embedded into the ELF at build time
  payload_iot.*    larger, IoT-style input (pretty-printed JSON with Korean text,
                   a ~900-byte HTTP request, ~1 KB of text to base64); pick it with PAYLOAD=
  src/             one copy of the library source per variant (<file>_<variant>.c)
  include/         the library's headers
third_party/       rv32-newlib.tgz (C library for toolchains that ship without one)
build/             output, not committed
```

Variants default to `base` (rv32im), `b` (rv32im_zba_zbb_zbs) and `simd` (rv32im).
Keep `*_base.c` as the unmodified upstream source and edit the others.

## SWAR variants

`*_simd.c` keeps the library's functions and control flow and replaces the
inner byte loops with SWAR ("SIMD within a register") code: each step loads a
32-bit word, classifies its 4 chars with plain ALU ops, and jumps to the first
char that needs the original per-char handling (which is left unchanged).
`*_b.c` is the same code with Zbb: `__builtin_ctz` finds that char, `orc.b`
(inline asm: GCC 13 has no builtin) gives exact byte compares where that is
shorter, `__builtin_bswap32` (`rev8`) splits base64 groups.

- Loads are 4-byte aligned only. Unaligned data is shifted out of the aligned
  word(s) that hold it. The aligned word holding the first/last byte can reach
  up to 3 bytes outside the buffer; those lanes are ignored, and an aligned
  word never crosses a page/PMP boundary.
- Masks put 0x80 in each matching lane. Most are "first-exact": a borrow out of
  a matching lane may also flag lanes above it, never below, so the lowest
  flagged lane is always right.
- Word mode only pays off past a few chars on rv32im (mask constants plus
  finding the first flagged lane cost ~20 instructions), so each scanner was
  tuned on both payloads: e.g. jsmn keeps primitives bytewise, coreJSON skips
  runs of blanks with a plain word compare.

## Adding a target

1. Clone the library somewhere (`bench/<clone>/` is fine, add it to `.gitignore`).
2. `mkdir -p targets/NAME/src targets/NAME/include`, copy its headers into `include/`
   and its `.c` files into `src/` once per variant, as `<file>_base.c`, `<file>_b.c`, ...
   Copy the LICENSE too.
3. Write `targets/NAME/bench.conf`:
   ```bash
   SRC='src/foo_$V.c src/bar_$V.c'   # single quotes: $V is the variant
   PAYLOAD=payload.txt
   # optional: VARIANTS="base b", ARCH_b=rv32im_zbb, KEEP_NEWLINE=1, CFLAGS=-DFOO
   ```
4. Write `targets/NAME/adapter.c` with `int bench_run(const char *buf, size_t len)`
   (return 1 on success), and optionally `int bench_check(void)` to verify the
   result outside the timed region. `#include "bench.h"` gives `payload[]` and
   `PAYLOAD_LEN`. The library must not use the heap.
5. Add the payload file and run `./run_bench.sh NAME`.

## Toolchain

Needs `riscv64-unknown-elf-gcc`/`nm`/`objdump`, `qemu-system-riscv32` and `python3`.
With Ubuntu's `gcc-riscv64-unknown-elf` (no C library), `build.sh` unpacks
`third_party/rv32-newlib.tgz` into `build/` automatically, or set `NEWLIB=<dir>`.
Different GCC versions give different counts: compare variants built by the same compiler.
