# bench

Runs small C libraries under QEMU (rv32) and estimates their cycle count on the
riscv_cpu 5-stage pipeline (`tools/cycles.py`). Each library is a *target* with
several *variants* of its source, so an edited copy can be compared with the original.

```bash
./run_bench.sh corejson            # all variants of one target, 1 iteration
./run_bench.sh corejson 5 base b   # chosen variants, 5 iterations
./run_bench.sh all                 # every target
./build.sh picohttpparser          # build only: build/picohttpparser/<variant>.elf
PAYLOAD=payload_wot_ventilator.json ./run_bench.sh corejson   # another payload file of the target
./run_bench.sh corejson core       # on the riscv_cpu RTL instead of QEMU (see below)
```

`qemu` (the default) runs under QEMU and estimates cycles with `tools/cycles.py`.
`core` builds for the riscv_cpu core (code at address 0, `common/linker_core.ld`,
`common/crt0_core.S`), writes each variant as `build/core/TARGET/VARIANT.hex`, and runs it in
Verilator on the core in `$CPU_DIR` (default `../../riscv_cpu`, next to this repo; the FPGA
copy works too). `common/core_sim.cpp` drives the `core` module (clock and reset only),
decodes the UART at the bit rate from the core's `constants.sv`, and prints the program's
`RESULT` line (pass and the core's cycle counter around the ITERS loop, i.e. the QEMU
estimate + 15) and how long the measure pin was high. Each variant runs in
`build/core/TARGET/run-VARIANT/` with its own `program_hex.txt` (plus the byte-lane files
when `$CPU_DIR` has `split_hex.py`); nothing is written to `$CPU_DIR`. The simulator is
built once per core in `build/core/sim-*`. `sp` is set to `CORE_STACK_TOP` (default 0x7FF0).
After `main`, 1 is stored at 0x7FFC, the last word of the core's 32 KB memory (`mem[8191]`
for `../../riscv_cpu/testbench.sv`, which `$finish`es on it). Core builds also define
`BENCH_CORE`: the harness then drives the core's I/O registers (below) and ends with the
`RESULT` line over the UART.

A variant that fails (parser rejected the payload, wrong decoded bytes) is
reported as `FAILED`; the others still run.

## Running on the FPGA

The FPGA build of the core (Tang Nano 20K) loads programs over UART instead of rebuilding the
bitstream: an ESP32-C6 sits between the PC and the FPGA, relays programs, and measures power
with an INA226 while the program's timed loop runs.

```bash
python3 tools/fpga_load.py --port COM6 run corejson insn payload_wot_ventilator.json --seconds 2
python3 tools/fpga_load.py --port COM6 sweep --seconds 2 --csv results.csv     # every target/variant/payload
python3 tools/fpga_load.py --port COM6 sweep --seconds 2 --variants base simd insn   # only what the bitstream runs
```

Each run builds with `RUNNER=core`, sends the image, and prints the result, e.g.
`RESULT corejson insn payload_wot_ventilator.json pass=1 cycles=... iters=2000 window_ms=... avg_mW=... idle_mW=...`.
`cycles` is the core's cycle counter around the ITERS loop (the simulation's timed count plus
about 10 cycles of call overhead); energy per run is `(avg_mW - idle_mW) * window_ms / iters`.
Give each run a window of 1 s or more (`--seconds`, or a fixed `--iters`): the INA226 averages
over about 35 ms per sample, and one iteration lasts only 0.02-2 ms at 27 MHz.

I/O registers (both cores; stores there don't reach the RAM):

| Address | Access | Register |
|---|---|---|
| 0x1000_0000 | write | UART transmit (byte) |
| 0x1000_0004 | read | UART status, bit 0 = busy |
| 0x1000_0008 | read | cycle counter (32 bits, free-running) |
| 0x1000_000C | write | measure pin (bit 0) |

Hardware configurations: `constants.sv` (both cores) has one switch per instruction group,
`ENABLE_MUL`, `ENABLE_DIV`, `ENABLE_ZBA`, `ENABLE_ZBB`, `ENABLE_ZBS`, `ENABLE_CTZ` (`ctz` alone,
which the `insn` variants use, for builds without Zbb) and `ENABLE_CUSTOM`. A disabled
instruction decodes as a no-op and its hardware is left out of synthesis. To compare energy
including the hardware's cost, build one bitstream per configuration and run each variant only
on its own: `base`/`simd` on RV32IM, `b` on RV32IM + Zba/Zbb/Zbs, `insn` on RV32IM + custom +
`ctz`. On other configurations a variant may hang, fail, or even pass through its fallback code
(a custom instruction that does nothing fails the code's check and the byte-at-a-time path
runs), so `pass=1` alone doesn't show the instructions were used.

The FPGA's loader (`program_loader.sv`) takes a frame `"RVLD"`, word count (u32 LE), the words,
and their sum mod 2^32 (u32 LE). It holds the core in reset, writes each word into both the
instruction and data memory, answers `OK` or `ERR` on its own line, and on `OK` restarts the core
at address 0. After `ERR` the core stays in reset until the next good frame. A frame may arrive
at any time, also while a program runs.

## Layout

```
common/            harness.c (timed loop), bench.h, crt0.S, syscalls.c, linker.ld
tools/             cycles.py, gen_payload.py, analyze*.py, fpga_load.py,
                   http_from_pcap.py (HTTP payloads from a pcap)
targets/<name>/
  bench.conf       which sources to build, payload file, -march per variant
  adapter.c        bench_run(): calls the library once on the payload
  payload*.*       input data, embedded into the ELF at build time.
                   All are published IoT/embedded data (SenML, AWS/Azure IoT docs, W3C WoT,
                   real device requests from the UNSW IoT traces):
                   payload_<source>_<name>. PAYLOAD_SOURCES.md gives the source, any change
                   and the license for each. Pick one with PAYLOAD=
  src/             one copy of the library source per variant (<file>_<variant>.c)
  include/         the library's headers
third_party/       rv32-newlib.tgz (C library for toolchains that ship without one)
build/             output, not committed
```

Variants default to `base` (rv32im), `b` (rv32im_zba_zbb_zbs), `simd` (rv32im) and
`insn` (rv32im plus the riscv_cpu core's custom instructions, below, and Zbb `ctz`).
Keep `*_base.c` as the unmodified upstream source and edit the others.
The riscv_cpu core implements RV32IM (division in a multi-cycle divider), Zba, Zbb, Zbs and its
custom-0 instructions, so every variant runs on it.

## SWAR variants

`*_simd.c` keeps the library's functions and control flow and replaces the
inner byte loops with SWAR ("SIMD within a register") code: each step loads a
32-bit word, classifies its 4 chars with plain ALU ops, and jumps to the first
char that needs the original per-char handling (which is left unchanged).
`*_b.c` is the same code with Zbb: `__builtin_ctz` finds that char, `orc.b`
(inline asm: GCC 13 has no builtin) gives exact byte compares where that is
shorter.

- Loads are 4-byte aligned only, and never touch a byte outside the input:
  where an aligned word would straddle either end of the buffer, only its
  in-buffer bytes are read, one by one. (picohttpparser's scanners don't know
  where the buffer starts: they test the 0-3 bytes before the first aligned word,
  and the 1-3 after the last, one at a time, which is cheaper than building a
  partial word from them.)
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

`*_insn.c` is the `*_simd.c` code with the masks replaced by the
core's custom-0 instructions (opcode 0x0B, funct7 0, emitted with `.insn r`):

| funct3 | name    | result |
|--------|---------|--------|
| 000    | TCOR    | bit i = lane i of rs1 is in the range rs2[7:0] (lo) .. rs2[15:8] (hi), which wraps past 0xFF when lo > hi, or equals rs2[23:16] or rs2[31:24] |
| 001    | TCORL   | TCOR, but 0xFF in each matching lane instead of one bit |
| 010    | UTF8SEQ | bit i = byte i of rs1 breaks a UTF-8 multi-byte sequence given the 3 bytes before it (rs2[31:8], the previous word): a continuation byte where none is expected or the reverse, or the byte after E0 / ED / F0 / F4 outside A0-BF / 80-9F / 90-BF / 80-8F |

- TCOR's mask has one exact bit per lane, so the first hit is Zbb `ctz` of it (standard
  encoding, emitted with inline asm; `-march` stays rv32im, so gcc adds no other Zbb ops).
  Build with `EXTRA=-DINSN_NO_ZBB` for a core without `ctz`: a 4-entry table lookup
  instead (`0x12131210 >> (m << 1) & 3`).
- A range with lo > hi wraps: `TCOR_PAT(0x80, 0x1F, ...)` is "< 0x20 or >= 0x80" (control
  chars or non-ASCII) in one TCOR. There is no empty range, so a pattern for one or two
  single chars repeats a char as the range, e.g. `TCOR_PAT('"', '"', '"', '"')`.
- coreJSON's `\uXXXX` hex digits are checked with TCORL and packed with shifts, as in
  `*_simd.c`; decimal digits are accumulated with `mul` (RV32IM).
- The parsers' scans keep TCOR: a 4-bit mask is what finding the first match needs.
- UTF8SEQ is stateless and checks only what needs the bytes before each lane; the bytes
  that are never valid (C0, C1, F5-FF) are one TCOR, `TCOR_PAT(0xF5, 0xFF, 0xC0, 0xC1)`.
  Strict validation is `err |= utf8seq(w, prev) | tcor(w, that)` over the words, then
  `utf8seq(0, last)` for a sequence cut off by the end of the input. custom_json uses it
  (`-DCJ_NO_UTF8SEQ` for the byte-at-a-time checker). coreJSON's `insn` uses it too: at
  the first non-ASCII char of a string, `skipUTF8Run()` checks the text a word at a time
  (one TCOR for the next control char, `"` or `\`, plus UTF8SEQ and the TCOR above) up to
  that char, instead of one multi-byte sequence per call. `b` and `simd` have no
  equivalent instruction and keep upstream's per-sequence check, as in custom_json.

QEMU does not know these instructions. `common/crt0.S` installs a trap handler that
emulates them, and `tools/cycles.py` leaves the handler out, so each one counts as a
1-cycle ALU op, as on the core. Any other trap ends the run with fail code 0x7F.

## custom_json (this repo's own parser)

`targets/custom_json` is a JSON validator and tokenizer written for this core, in two
stages like simdjson. It is this repo's code, not an upstream library; its variants share the
engine (`custom_json_impl.h`) and differ in how a word is classified and the next bit found:
`base` (rv32im, each byte through a 256-entry class table, bit-at-a-time search), `simd`
(rv32im, SWAR classification), `b` (the table plus Zbb `ctz`, no custom instructions: the fair
baseline for the custom ones) and `insn` (TCOR and UTF8SEQ, plus Zbb `ctz` unless
`-DINSN_NO_ZBB`). On this core the table beats SWAR, which needs several ALU ops per
class per word, so `b` is built on the table. `cj_parse()` writes jsmn-compatible tokens; `cj_validate()` only validates,
like coreJSON's `JSON_Validate()` (bench with `EXTRA=-DCJ_BENCH_VALIDATE`).

- Stage 1 classifies 32 bytes at a time: per word, one TCOR each for structural chars, quotes,
  and control chars or backslashes; the three 4-bit masks pack into 32-bit bitmaps. The
  string interior is the prefix XOR of the quote bitmap. A block whose strings hold a
  backslash or a control char takes a slow path (escapes, `\u` surrogate pairs, raw control
  chars); a block with a byte >= 0x80 is checked as UTF-8: in `insn` with UTF8SEQ and a TCOR,
  4 instructions per word (1.56x over the byte checker on Korean-heavy JSON, 10% on the
  pretty-printed payload, no change on ASCII), in the other variants byte by byte. Stage 1 runs a window of 8 blocks per call (`CJ_WINDOW`).
- Stage 2 walks the bitmaps (structural chars outside strings, and quotes) with a state machine.
  The gaps between bits must be whitespace, or a number or literal where a value is expected.
- Rules: RFC 8259 as coreJSON applies it (any value as the document, depth limit 32,
  `CJ_MAX_DEPTH`; shortest-form UTF-8 without surrogates). Nothing outside the buffer is read:
  aligned loads only, edge words built from their in-buffer bytes. No recursion.
- It accepts exactly what coreJSON accepts except where coreJSON is wrong: coreJSON also
  accepts a value followed by `{` or `[` without a comma, e.g. `{"a":5{}}`.

## picohttpparser

`targets/picohttpparser` is h2o/picohttpparser (`picohttpparser_base.c` is upstream). The
adapter runs `phr_parse_request()` on each payload; a run succeeds when the request line
and headers parse completely. picohttpparser returns where the headers end and leaves any
body to the application, so bodies in the payloads are not parsed. The variants replace
upstream's byte loops, where the SSE4.2 build calls `findchar_fast()`, with word scans,
the same in `b`, `simd` and `insn` apart from the masks:

- request target: skip to the first control char, SP or DEL.
- header values: skip to the next char that is not printable ASCII
  (`TCOR_PAT(0x80, 0x1F, 0x7F, 0x7F)`); that char goes through upstream's checks.
- method and header names: once aligned, skip letters and `-` (two TCORs); the chars
  before the first aligned word, and other token chars, go through upstream's table.

`parse_token()` and `get_token_to_eol()` are forced inline (`always_inline`): out of line,
every call would rebuild the scanners' constants.

