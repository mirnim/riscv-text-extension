import re, sys, subprocess, collections
elf, log = sys.argv[1], sys.argv[2]
nm = dict((l.split()[2], int(l.split()[0],16)) for l in subprocess.check_output(["riscv64-unknown-elf-nm", elf], text=True).splitlines() if len(l.split())==3)
begin, end = nm["bench_begin"], nm["bench_end"]
rx = re.compile(r"Trace \d+: 0x[0-9a-f]+ \[[0-9a-f]+/([0-9a-f]+)/")
pcs, active = collections.Counter(), False
for line in open(log):
    m = rx.match(line)
    if not m: continue
    pc = int(m.group(1), 16)
    if pc == begin: active = True
    elif pc == end: active = False
    if active: pcs[pc] += 1
addrs = sorted(pcs)
out = subprocess.check_output(["riscv64-unknown-elf-addr2line", "-f", "-i", "-a", "-e", elf] + [hex(a) for a in addrs], text=True).splitlines()
inner, i = {}, 0
while i < len(out):
    a = int(out[i], 16); inner[a] = out[i+1]; i += 1
    while i < len(out) and not out[i].startswith("0x"): i += 1
c = collections.Counter()
for a, n in pcs.items(): c[inner[a]] += n
tot = sum(c.values()); print(elf, tot)
for n, k in c.most_common(25): print(f"  {n:28s}{k:9d} {100*k/tot:5.1f}%")
