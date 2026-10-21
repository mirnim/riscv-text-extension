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

rx = re.compile(r"Trace \d+: 0x[0-9a-f]+ \[[0-9a-f]+/([0-9a-f]+)/")
begin, end = by_name["bench_begin"], by_name["bench_end"]
counts, active = collections.Counter(), False
for line in open(log):
    m = rx.match(line)
    if not m: continue
    pc = int(m.group(1), 16)
    if pc == begin: active = True
    elif pc == end: active = False
    if active and func(pc) != "bench_begin":
        counts[func(pc)] += 1

total = sum(counts.values())
print(f"{elf}: {total} instrs, {total/(iters*nbytes):.2f} instrs/byte")
for n, c in counts.most_common(15):
    print(f"  {n:32s} {c:10d}  {100*c/total:5.1f}%")