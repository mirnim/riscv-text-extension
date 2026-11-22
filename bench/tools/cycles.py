"""Estimate cycles on the riscv_cpu 5-stage pipeline from a QEMU exec trace.

Usage: cycles.py ELF LOG ITERS NBYTES   (same arguments as analyze.py;
       LOG may be "-" to stream the trace from stdin instead of a file)

Timing model, taken from riscv_cpu's RTL:
  * 1 cycle per instruction (no cache or memory stalls; all ALU ops 1 cycle,
    including any B-extension ones).
  * Branches/jumps resolve in EX and flush IF/ID + ID/EX: a taken branch, jal
    or jalr costs 2 extra cycles. Not-taken branches cost nothing.
  * Load-use (hazard_unit.sv): an instruction in ID stalls while a load whose
    rd matches its raw rs1/rs2 *fields* is in EX (one bubble; the result is
    then forwarded from WB), i.e. it can enter EX no earlier than 2 cycles
    after the load did. The fields are compared for
    every opcode, so I-type immediates can cause false stalls too.
  * div/divu/rem/remu (divider.sv) hold EX for 34 cycles, so the next
    instruction enters EX 33 cycles later than it otherwise would. A divisor
    of 0 finishes at once on the core, but the trace has no register values,
    so every division is counted at the full cost.
  * The core's custom-0 instructions (TCOR, TCORL, PACK6, UTF8SEQ) are 1-cycle
    ALU ops. QEMU traps on them and common/crt0.S emulates them; the trace of
    that emulator (__insn_emu_start..__insn_emu_end) is not counted.
"""
import re, sys, bisect, subprocess, collections

elf, log, iters, nbytes = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])

syms = []
for line in subprocess.check_output(
        ["riscv64-unknown-elf-nm", "-n", "--defined-only", elf], text=True).splitlines():
    a, t, n = line.split()[:3]
    if t in "tTwW" and not n.startswith("$"):
        syms.append((int(a, 16), n))
addrs = [a for a, _ in syms]
by_name = {n: a for a, n in syms}
def func(pc): return syms[bisect.bisect_right(addrs, pc) - 1][1]

OP_LOAD, OP_BRANCH, OP_JAL, OP_JALR, OP_OP = 0x03, 0x63, 0x6F, 0x67, 0x33
DIV_EXTRA = 33

# pc -> (function, opcode, rd, rs1, rs2, is_control_transfer, is_divide)
decoded = {}
rx_dis = re.compile(r"^\s*([0-9a-f]+):\s+([0-9a-f]{8})\s")
for line in subprocess.check_output(["riscv64-unknown-elf-objdump", "-d", elf], text=True).splitlines():
    m = rx_dis.match(line)
    if m:
        pc, w = int(m.group(1), 16), int(m.group(2), 16)
        op = w & 0x7F
        is_div = op == OP_OP and (w >> 25) == 1 and ((w >> 12) & 7) >= 4
        decoded[pc] = (func(pc), op, (w >> 7) & 0x1F, (w >> 15) & 0x1F, (w >> 20) & 0x1F,
                       op in (OP_BRANCH, OP_JAL, OP_JALR), is_div)

rx = re.compile(r"Trace \d+: 0x[0-9a-f]+ \[[0-9a-f]+/([0-9a-f]+)/")
begin, end = by_name["bench_begin"], by_name["bench_end"]
emu_lo, emu_hi = by_name.get("__insn_emu_start", 0), by_name.get("__insn_emu_end", 0)

t = -1                     # cycle in which the previous instruction entered EX
ready = [0] * 32           # earliest EX cycle for a reader of each load rd
prev_pc, prev_ctl = None, False
total = n_branch_pen = n_load_pen = n_div_pen = 0
per_func = collections.Counter()
active = False

for line in (sys.stdin if log == "-" else open(log)):
    m = rx.match(line)
    if not m: continue
    pc = int(m.group(1), 16)
    if emu_lo <= pc < emu_hi: continue          # emulating a custom instruction
    if pc == begin: active = True
    elif pc == end: active = False
    if not active: continue
    fn, op, rd, rs1, rs2, ctl, is_div = decoded[pc]
    if fn == "bench_begin": continue

    start = t + 1
    if prev_ctl and pc != prev_pc + 4:          # taken branch / jump
        start += 2
        n_branch_pen += 2
    need = max(ready[rs1], ready[rs2])
    if need > start:
        n_load_pen += need - start
        start = need

    if is_div:
        start += DIV_EXTRA
        n_div_pen += DIV_EXTRA
    per_func[fn] += start - t
    t = start
    total += 1
    if op == OP_LOAD and rd != 0:
        ready[rd] = t + 2
    prev_pc, prev_ctl = pc, ctl

cycles = t + 1
print(f"{elf}: {cycles} cycles, {total} instrs, CPI {cycles/total:.3f}, {cycles/(iters*nbytes):.2f} cycles/byte")
print(f"  taken-branch penalty {n_branch_pen:8d}   load-use stalls {n_load_pen:8d}   divide stalls {n_div_pen:8d}")
for n, c in per_func.most_common(12):
    print(f"  {n:32s} {c:10d}  {100*c/cycles:5.1f}%")
