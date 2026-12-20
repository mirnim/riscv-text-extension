#!/bin/bash
# Synthesize the core once per benchmark variant's hardware (Yosys, sky130 by default) and
# print one table per variant: area, the area added over RV32IM, the ALU and decoder, timing.
#
# Usage: [LIB=sky130|nangate45] [YOSYS_EXPECT=0.71] [YOSYS=...] synth/synth_variants.sh
#
# Variant -> hardware (the bench's build.sh variants and riscv_cpu's set_isa.py options):
#   base, simd  rv32im     RV32IM
#   b           imb        RV32IM + Zba/Zbb/Zbs
#   insn        imcustom   RV32IM + TCOR + UTF8SEQ
#   insn-tcor   imtcor     RV32IM + TCOR
#   insn-utf8   imutf8     RV32IM + UTF8SEQ
# The synthesis itself is synth.sh (same settings: 27 MHz target, Booth multiplier,
# hierarchical mapping, memory as a black box); its per-config results stay in
# synth/build/<LIB>/.
#
# Output: the table on stdout and synth/build/<LIB>/variants.csv. Columns:
#   area_um2, d_area_um2/d_area_pct  whole core, and the difference to rv32im
#   gate_equiv                       area / the smallest NAND2
#   alu_um2, d_alu_um2               the ALU (where the extensions are), and its difference
#   decode_um2                       instruction_decode
#   fmax_mhz, slack_ns               worst flop-to-flop path (no wires) against the target
#   yosys                            the Yosys version that produced the row
# Yosys versions map the same RTL to different areas (0.70 -> 0.71 moved every config by
# about 3%), so compare rows from one run only. The script warns if the version is not
# YOSYS_EXPECT.
set -eo pipefail
cd "$(dirname "$0")"
LIB=${LIB:-sky130}
YOSYS_EXPECT=${YOSYS_EXPECT:-0.71}
OUT=build/$LIB

LIB=$LIB bash ./synth.sh rv32im imb imcustom imtcor imutf8 > /dev/null

python3 - "$OUT" "$YOSYS_EXPECT" <<'PY'
import csv, re, sys
out, expect = sys.argv[1], sys.argv[2]
variants = [("base", "rv32im"), ("simd", "rv32im"), ("b", "imb"), ("insn", "imcustom"),
            ("insn-tcor", "imtcor"), ("insn-utf8", "imutf8")]
res = {r["config"]: r for r in csv.DictReader(open(f"{out}/results.csv"))}
mods = {r["config"]: r for r in csv.DictReader(open(f"{out}/modules.csv"))}

def yosys_version(cfg):
    m = re.search(r"Yosys (\d+\.\d+)", open(f"{out}/{cfg}/log.txt").read())
    return m.group(1) if m else "?"

ref = res["rv32im"]
ref_area, ref_alu = float(ref["area_um2"]), float(mods["rv32im"]["alu"])
rows = []
for v, cfg in variants:
    r, m = res[cfg], mods[cfg]
    area, alu = float(r["area_um2"]), float(m["alu"])
    rows.append({
        "variant": v, "hardware": cfg,
        "area_um2": f"{area:.0f}", "d_area_um2": f"{area - ref_area:+.0f}",
        "d_area_pct": f"{100 * (area - ref_area) / ref_area:+.2f}",
        "gate_equiv": r["gate_equiv_nand2"],
        "alu_um2": f"{alu:.0f}", "d_alu_um2": f"{alu - ref_alu:+.0f}",
        "decode_um2": m["instruction_decode"],
        "fmax_mhz": r["fmax_mhz"], "slack_ns": r["slack_ns"],
        "yosys": yosys_version(cfg),
    })
with open(f"{out}/variants.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0]))
    w.writeheader(); w.writerows(rows)

cols = list(rows[0])
width = {c: max(len(c), *(len(r[c]) for r in rows)) for c in cols}
print("  ".join(c.ljust(width[c]) for c in cols))
for r in rows:
    print("  ".join(r[c].ljust(width[c]) for c in cols))
print(f"\n{out}/variants.csv; per-module areas in {out}/modules.csv")
versions = {r["yosys"] for r in rows}
if len(versions) > 1:
    print(f"WARNING: rows come from different Yosys versions {sorted(versions)}; do not compare them", file=sys.stderr)
elif versions != {expect}:
    print(f"WARNING: Yosys {versions.pop()}, not {expect} (YOSYS_EXPECT): areas will not match earlier runs", file=sys.stderr)
PY
