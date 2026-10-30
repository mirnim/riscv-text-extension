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
./run_bench.sh corejson core       # on the riscv_cpu RTL instead of QEMU (see below)
```

`qemu` (the default) runs under QEMU and estimates cycles with `tools/cycles.py`.
`core` builds for the riscv_cpu core (code at address 0, `common/linker_core.ld`,
`common/crt0_core.S`), writes each variant as `build/core/TARGET/VARIANT.hex`, copies it
to `$CPU_DIR/program_hex.txt` (default `../../riscv_cpu`, next to this repo) and runs the
Verilator testbench like `../verilog_test.sh`, printing its output. The simulator is
built once per run. `main`'s result (0 = pass) is stored at `bench_result`; the
addresses of `bench_begin`/`bench_end` (the timed region) are printed per variant.
`sp` is left as the core resets it, as with `../start.s`; set `CORE_STACK_TOP=0x...`
to initialise it.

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

- Loads are 4-byte aligned only, and never touch a byte outside the input:
  where an aligned word would straddle either end of the buffer, only its
  in-buffer bytes are read, one by one. (picohttpparser's scanners don't know
  where the buffer starts, so they do this for every unaligned scan start.)
- Masks put 0x80 in each matching lane. Most are "first-exact": a borrow out of
  a matching lane may also flag lanes above it, never below, so the lowest
  flagged lane is always right.
- Every scan loop is SWAR, including short ones (whitespace runs, numbers and
  literals) where it costs more than the byte loop on rv32im, so a version with
  custom instructions can replace the masks like for like. One deliberate
  exception: inside a coreJSON string, after an escape or a non-ASCII char, up
  to `STRING_PLAIN_RUN` (4) plain chars are checked bytewise, since text like
  Korean has only short ASCII gaps between multibyte chars.
