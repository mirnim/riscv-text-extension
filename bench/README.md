# bench

Runs small C libraries under QEMU (rv32) and estimates their cycle count on the
riscv_cpu 5-stage pipeline (`tools/cycles.py`). Each library is a *target* with
several *variants* of its source, so an edited copy can be compared with the original.

```bash
./run_bench.sh corejson            # all variants of one target, 1 iteration
./run_bench.sh libb64 5 base b     # chosen variants, 5 iterations
./run_bench.sh all                 # every target
./build.sh picohttpparser          # build only: build/picohttpparser/<variant>.elf
PAYLOAD=payload_iot.json ./run_bench.sh corejson   # another payload file of the target
./run_bench.sh corejson core       # on the riscv_cpu RTL instead of QEMU (see below)
```

`qemu` (the default) runs under QEMU and estimates cycles with `tools/cycles.py`.
`core` builds for the riscv_cpu core (code at address 0, `common/linker_core.ld`,
`common/crt0_core.S`), writes each variant as `build/core/TARGET/VARIANT.hex`, copies it
to `$CPU_DIR/program_hex.txt` (default `../../riscv_cpu`, next to this repo) and runs the
Verilator testbench like `../verilog_test.sh`, printing its output. The simulator is
built once per run. `main`'s result (0 = pass) is stored at `bench_result`, then
1 is stored at address 4096 (the testbench's `mem[1024]`) to end the simulation; the
addresses of `bench_begin`/`bench_end` (the timed region) are printed per variant.
`sp` is left as the core resets it, as with `../start.s`; set `CORE_STACK_TOP=0x...`
to initialise it.

A variant that fails (parser rejected the payload, wrong decoded bytes) is
reported as `FAILED`; the others still run.

## Layout

```
common/            harness.c (timed loop), bench.h, crt0.S, syscalls.c, linker.ld
tools/             cycles.py, gen_payload.py, analyze*.py
targets/<name>/
  bench.conf       which sources to build, payload file, -march per variant
  adapter.c        bench_run(): calls the library once on the payload
  payload.*        input data, embedded into the ELF at build time (libb64 embeds
                   its base64 text and decodes it: PAYLOAD_BASE64=1 in bench.conf)
  payload_iot.*    larger, IoT-style input (pretty-printed JSON with Korean text,
                   a ~900-byte HTTP request, ~1 KB of text for base64); pick it with PAYLOAD=
  payload_emb_*    typical embedded traffic: compact JSON (MQTT telemetry, AWS IoT
                   shadow, device config), device HTTP requests (telemetry POST, OTA
                   range GET), base64 of Basic-auth credentials, a 48-byte key, an
                   800-byte certificate-sized blob
  src/             one copy of the library source per variant (<file>_<variant>.c)
  include/         the library's headers
third_party/       rv32-newlib.tgz (C library for toolchains that ship without one)
build/             output, not committed
```

Variants default to `base` (rv32im), `b` (rv32im_zba_zbb_zbs), `simd` (rv32im) and
`insn` (rv32i plus the riscv_cpu core's custom instructions, below).
Keep `*_base.c` as the unmodified upstream source and edit the others.
On the core, only `insn` built with `-DINSN_NO_ZBB` matches what it decodes today:
RV32I and custom-0, no M or Zbb (`insn` also needs Zbb `ctz`).
`base` and `simd` currently contain no M instructions, so they run there too; `b` does not.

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

## Custom-instruction variants

`*_insn.c` is the `*_simd.c` code with the masks and packing replaced by the
core's custom-0 instructions (opcode 0x0B, funct7 0, emitted with `.insn r`):

| funct3 | name  | result |
|--------|-------|--------|
| 000    | TCOR  | bit i = lane i of rs1 is in [rs2[7:0], rs2[15:8]] or equals rs2[23:16] or rs2[31:24] |
| 001    | PACK6 | bits [5:0] of lanes 0-3 (lane 0 first) as a 24-bit string, its 3 bytes in lanes 0-2 in memory order |
| 010    | PACK4 | bits [3:0] of lanes 0-3, lane 0 highest (`"D83D"` gives 0xD83D after the hex-digit fix-up) |
| 011    | MAC10 | rs1 * 10 + rs2[3:0] |
| 100    | TCORL | TCOR, but 0xFF in each matching lane instead of one bit |

- TCOR's mask has one exact bit per lane, so the first hit is Zbb `ctz` of it (standard
  encoding, emitted with inline asm; `-march` stays rv32i, so gcc adds no other Zbb ops).
  The riscv_cpu core does not decode `ctz` yet: build with `EXTRA=-DINSN_NO_ZBB` to use
  a 4-entry table lookup instead (`0x12131210 >> (m << 1) & 3`). Flipping bit 7 first (`x ^ 0x80808080`)
  turns "< 0x20 or >= 0x80" into the single range 0x00-0x9F.
- libb64's decoder stores PACK6's 3 bytes as they are, and selects each lane's mod-64
  offset with TCORL lane masks (one AND per char class) instead of SWAR bit tricks.
- PACK4 gives `\uXXXX` values in natural order, so coreJSON's surrogate checks are the
  upstream `0xD800`-`0xDBFF` comparisons in every variant.
- The parsers' scans keep TCOR: a 4-bit mask is what finding the first match needs.
- MAC10 is used for coreJSON array indices (`JSON_Search`) and picohttpparser's status code.

QEMU does not know these instructions. `common/crt0.S` installs a trap handler that
emulates them, and `tools/cycles.py` leaves the handler out, so each one counts as a
1-cycle ALU op, as on the core. Any other trap ends the run with fail code 0x7F.

## custom_json (this repo's own parser)

`targets/custom_json` is a JSON validator and tokenizer written for this core, in two
stages like simdjson. Its variants are `rv32i` (SWAR classification), `b` (the same plus Zbb
`ctz`, no custom instructions: the fair baseline for TCOR) and `insn` (TCOR, plus Zbb `ctz`
unless `-DINSN_NO_ZBB`); there is no upstream `base`, so compare it with coreJSON. `cj_parse()` writes jsmn-compatible tokens; `cj_validate()` only validates,
like coreJSON's `JSON_Validate()` (bench with `EXTRA=-DCJ_BENCH_VALIDATE`).

- Stage 1 classifies 32 bytes at a time: per word, one TCOR each for structural chars, quotes,
  and control chars or backslashes; the three 4-bit masks pack into 32-bit bitmaps. The
  string interior is the prefix XOR of the quote bitmap. A block whose strings hold a
  backslash or a control char takes a slow path (escapes, `\u` surrogate pairs, raw control
  chars); a block with a byte >= 0x80 is checked as UTF-8. Stage 1 runs a window of 8 blocks
  per call (`CJ_WINDOW`).
- Stage 2 walks the bitmaps (structural chars outside strings, and quotes) with a state machine.
  The gaps between bits must be whitespace, or a number or literal where a value is expected.
- Rules: RFC 8259 as coreJSON applies it (any value as the document, depth limit 32,
  `CJ_MAX_DEPTH`; shortest-form UTF-8 without surrogates). Nothing outside the buffer is read:
  aligned loads only, edge words built from their in-buffer bytes. No recursion.
- It accepts exactly what coreJSON accepts except where coreJSON is wrong: coreJSON also
  accepts a value followed by `{` or `[` without a comma, e.g. `{"a":5{}}`.
- On the core, `-DCJ_BENCH_TOKENS=160` keeps the token array inside the 16 KB data memory.

A two-stage HTTP parser was not added: per byte, stage 1 would cost about what
picohttpparser's `insn` variant already spends in total (header values are long and
have few events), for an estimated 1.1x.

