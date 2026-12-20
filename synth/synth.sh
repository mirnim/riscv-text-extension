#!/bin/bash
# Logic synthesis of the core for a standard-cell library with Yosys, to compare the area
# of ISA configurations (the ENABLE_* switches in constants.sv).
#
# Usage: [LIB=sky130|nangate45] [PERIOD_NS=37.037] [BOOTH=1] [YOSYS=yosys] synth/synth.sh [CONFIG...]
#   CONFIG  rv32im          RV32IM
#           imb             RV32IM + Zba/Zbb/Zbs
#           imcustom        RV32IM + custom-0 (TCOR, UTF8SEQ)
#           imtcor          RV32IM + TCOR only
#           imutf8          RV32IM + UTF8SEQ only
#           full            everything
#           nomul           RV32IM without the multiplier (rv32im minus this = the multiplier)
#           default: rv32im imb imcustom nomul
#   LIB        sky130 (SkyWater 130 nm, sky130_fd_sc_hd, tt 25C 1.8V; default) or
#              nangate45 (NanGate 45 nm Open Cell Library, typical). Downloaded from
#              OpenROAD-flow-scripts into synth/lib/ on first use.
#   PERIOD_NS  clock period given to ABC as its delay target (default 37.037 = 27 MHz)
#   BOOTH      1 (default): multipliers as Booth-encoded trees (synth -booth); 0: Yosys's default
#   FLATTEN    0 (default): each module mapped on its own; 1: the whole core as one netlist
#              (a little smaller, but ABC then maps unchanged logic differently between configs)
#   YOSYS      the yosys binary; default the first of yosys and yowasp-yosys
#              (pip install yowasp-yosys) that is new enough (Ubuntu's 0.33 is not; tested with 0.70)
#
# Output: synth/build/<LIB>/<CONFIG>/ (stat.txt, log.txt, netlist.v) and a table on stdout,
# also in synth/build/<LIB>/results.csv.
#
# What is synthesized: module core with everything in files.f except testbench.sv. The 32 KB
# memory (memory.sv) is a black box: on silicon it is an SRAM macro, the same in every
# configuration. The sources are copied to the work folder and rewritten there for Yosys's
# parser (the `import constants::*;` in module headers and the package wrapper are dropped, so
# the package's contents are at file scope); the logic is unchanged.
#
# Numbers are after logic synthesis only (no placement, routing or clock tree). Timing comes
# from sta() below: the worst flop-to-flop path (clock-to-q + logic + setup) from the Liberty
# delay tables, without wire delay; the memory is a black box, so paths through its
# combinational read are cut at it. Each config folder's timing.txt has the details.
# Columns: gate_equiv_nand2 = area / the smallest NAND2's area; comb/seq = logic vs flip-flops.
set -eo pipefail
cd "$(dirname "$0")"
SYNTH=$PWD
CPU=$(cd .. && pwd)

LIB=${LIB:-sky130}
PERIOD_NS=${PERIOD_NS:-37.037}
BOOTH=${BOOTH:-1}
FLATTEN=${FLATTEN:-0}
CONFIGS=${*:-rv32im imb imcustom nomul}

# A Yosys that parses multi-dimensional packed arrays (alu.sv) and has synth -booth and
# abc -dont_use; Ubuntu's 0.33 has none of them. Tested with 0.70.
yosys_ok() {
  local probe=$SYNTH/build/probe
  mkdir -p "$probe"
  printf 'module t(input logic [15:0] x, output logic [7:0] y);\n    wire [1:0][7:0] b = x;\n    assign y = b[1];\nendmodule\n' > "$probe/t.sv"
  (cd "$probe" && "$1" -p "read_verilog -sv t.sv; synth -top t -booth; help abc" 2> /dev/null | grep -q -- '-dont_use')
}
if [ -n "$YOSYS" ]; then
  yosys_ok "$YOSYS" || { echo "synth.sh: YOSYS=$YOSYS is too old ($("$YOSYS" -V 2>/dev/null)); tested with 0.70" >&2; exit 1; }
else
  for y in yosys yowasp-yosys; do
    if command -v $y > /dev/null && yosys_ok $y; then YOSYS=$y; break; fi
    command -v $y > /dev/null && echo "synth.sh: skipping $y ($($y -V 2>/dev/null | head -1)): too old" >&2
  done
  [ -n "$YOSYS" ] || { echo "synth.sh: needs a newer Yosys (tested with 0.70): pip install yowasp-yosys, or set YOSYS" >&2; exit 1; }
fi

ORFS=https://raw.githubusercontent.com/The-OpenROAD-Project/OpenROAD-flow-scripts/master/flow/platforms
case $LIB in
  sky130)
    LIBFILE=sky130_fd_sc_hd__tt_025C_1v80.lib; URL=$ORFS/sky130hd/lib/$LIBFILE
    NAND2=sky130_fd_sc_hd__nand2_1; DRIVER=sky130_fd_sc_hd__buf_2; LOAD=0.01      # pF
    DONT_USE='sky130_fd_sc_hd__lpflow_* sky130_fd_sc_hd__probe*' ;;
  nangate45)
    LIBFILE=NangateOpenCellLibrary_typical.lib; URL=$ORFS/nangate45/lib/$LIBFILE
    NAND2=NAND2_X1; DRIVER=BUF_X2; LOAD=7                                          # fF
    DONT_USE='TAPCELL_X1 FILLCELL_X1 AOI211_X1 OAI211_X1' ;;
  *) echo "synth.sh: LIB must be sky130 or nangate45" >&2; exit 1 ;;
esac
mkdir -p lib
[ -f "lib/$LIBFILE" ] || { echo "downloading $LIBFILE"; curl -sSfL -o "lib/$LIBFILE" "$URL"; }

flags() {
  # ZBA ZBB ZBS TCOR UTF8SEQ MUL
  case $1 in
    rv32im)   echo "0 0 0 0 0 1" ;;
    imb)      echo "1 1 1 0 0 1" ;;
    imcustom) echo "0 0 0 1 1 1" ;;
    imtcor)   echo "0 0 0 1 0 1" ;;
    imutf8)   echo "0 0 0 0 1 1" ;;
    full)     echo "1 1 1 1 1 1" ;;
    nomul)    echo "0 0 0 0 0 0" ;;
    *) return 1 ;;
  esac
}
for c in $CONFIGS; do flags "$c" > /dev/null || { echo "synth.sh: unknown config $c" >&2; exit 1; }; done

SRCS=$(grep -v '^\s*$' "$CPU/files.f" | tr -d '\r' | grep -v '^testbench\.sv$')
PERIOD_PS=$(awk -v p="$PERIOD_NS" 'BEGIN { printf "%d", p * 1000 }')
OUT=$SYNTH/build/$LIB
mkdir -p "$OUT"

# Static timing of the mapped netlist (Yosys's ABC log hides its own timing report): Liberty
# NLDM tables, the worse of rise and fall at every arc, slews propagated, no wires; ideal clock.
# Startpoints: flop outputs (clock-to-q), inputs and black-box outputs (arrival 0).
# Endpoints: flop data inputs (setup), outputs and black-box inputs.
sta() {
  python3 -I - "$@" << 'PY'
import re, sys
from collections import defaultdict, deque

lib_path, blif_path, period, out_load = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4])

text = open(lib_path).read()
text = re.sub(r"/\*.*?\*/", "", text, flags=re.S).replace("\\\n", " ")
tokens = re.findall(r'"[^"]*"|[^\s{}():;,"]+|[{}():;,]', text)
pos = 0

def group():
    """Parse the body of a group up to its '}' into (attrs, [(type, args, body)])."""
    global pos
    attrs, groups = {}, []
    while pos < len(tokens) and tokens[pos] != "}":
        name = tokens[pos]; pos += 1
        if tokens[pos] == ":":
            attrs[name] = tokens[pos + 1].strip('"'); pos += 2
            if tokens[pos] == ";": pos += 1
        elif tokens[pos] == "(":
            pos += 1; args = []
            while tokens[pos] != ")":
                if tokens[pos] != ",": args.append(tokens[pos].strip('"'))
                pos += 1
            pos += 1
            if pos < len(tokens) and tokens[pos] == "{":
                pos += 1; body = group(); pos += 1
                groups.append((name, args, body))
            else:
                attrs.setdefault(name, []).append(args) if name in ("index_1", "index_2", "values") else attrs.__setitem__(name, args)
                if pos < len(tokens) and tokens[pos] == ";": pos += 1
        else:
            pos += 1
    return attrs, groups

pos = tokens.index("{") + 1
lib_attrs, lib_groups = group()
templates = {}
for t, args, (a, g) in lib_groups:
    if t.endswith("template"):
        templates[args[0]] = a

def nums(s): return [float(x) for x in s.replace('"', "").split(",") if x.strip()]

class Table:
    def __init__(self, tmpl, a):
        tp = templates.get(tmpl, {})
        self.vars = [tp.get("variable_1"), tp.get("variable_2")]
        i1 = a["index_1"][0][0] if "index_1" in a else (tp["index_1"][0][0] if "index_1" in tp else None)
        i2 = a["index_2"][0][0] if "index_2" in a else (tp["index_2"][0][0] if "index_2" in tp else None)
        self.i1 = nums(i1) if i1 else [0.0]
        self.i2 = nums(i2) if i2 else None
        rows = [nums(v) for v in a["values"][0]]
        self.v = rows if self.i2 else [[x] for x in rows[0]] if len(rows) == 1 and len(self.i1) > 1 else rows
    @staticmethod
    def interp(xs, x):
        if len(xs) == 1: return 0, 0, 0.0
        i = 0
        while i < len(xs) - 2 and x > xs[i + 1]: i += 1
        return i, i + 1, (x - xs[i]) / (xs[i + 1] - xs[i])
    def look(self, **kv):
        x1 = kv.get(self.vars[0], 0.0); x2 = kv.get(self.vars[1], 0.0) if self.vars[1] else 0.0
        a, b, f = self.interp(self.i1, x1)
        if not self.i2:
            col = [r[0] for r in self.v] if len(self.v) > 1 else self.v[0]
            return col[a] + (col[b] - col[a]) * f
        c, d, g = self.interp(self.i2, x2)
        r0 = self.v[a][c] + (self.v[a][d] - self.v[a][c]) * g
        r1 = self.v[b][c] + (self.v[b][d] - self.v[b][c]) * g
        return r0 + (r1 - r0) * f

cells = {}
for t, args, (a, g) in lib_groups:
    if t != "cell": continue
    pins, arcs, seq = {}, [], any(x[0] in ("ff", "latch", "ff_bank", "statetable") for x in g)
    for pt, pargs, (pa, pg) in g:
        if pt != "pin": continue
        pin = pargs[0]
        pins[pin] = (pa.get("direction"), float(pa.get("capacitance", 0) or 0))
        for tt, _, (ta, tg) in pg:
            if tt != "timing": continue
            tabs = {k: Table(targs[0] if targs else "scalar", tb[0]) for k, targs, tb in tg}
            for rp in ta.get("related_pin", "").split():
                arcs.append((rp, pin, ta.get("timing_type", "combinational"), tabs))
    cells[args[0]] = (pins, arcs, seq)

# netlist
alias, insts, inputs, outputs = {}, [], [], []
lines = open(blif_path).read().replace("\\\n", " ").split("\n")
i = 0
while i < len(lines):
    f = lines[i].split()
    if not f: i += 1; continue
    if f[0] == ".inputs": inputs += f[1:]
    elif f[0] == ".outputs": outputs += f[1:]
    elif f[0] == ".names" and len(f) == 3 and i + 1 < len(lines) and lines[i + 1].strip() == "1 1":
        alias[f[2]] = f[1]; i += 1
    elif f[0] == ".subckt":
        insts.append((f[1], dict(c.split("=", 1) for c in f[2:])))
    i += 1
def canon(n):
    while n in alias: n = alias[n]
    return n

load = defaultdict(float)
sinks = defaultdict(list)
for k, (cell, conn) in enumerate(insts):
    pins = cells.get(cell, ({}, [], False))[0]
    for p, n in conn.items():
        n = canon(n)
        if pins.get(p, ("output",))[0] == "input":
            load[n] += pins[p][1]; sinks[n].append(k)
for n in outputs: load[canon(n)] += out_load

clock_slew = min(min(tb.i1) for c in cells.values() for _, _, ty, tabs in c[1] if ty.startswith("rising") for tb in tabs.values())
arr, slew, prev = {}, {}, {}
def setnet(n, t, s, frm):
    if t > arr.get(n, -1e9): arr[n], slew[n], prev[n] = t, s, frm
for n in inputs: setnet(canon(n), 0.0, clock_slew, None)

combo, indeg = [], {}
for k, (cell, conn) in enumerate(insts):
    if cell not in cells:                       # black box (the memory): its outputs start paths
        continue
    pins, arcs, seq = cells[cell]
    if seq:
        for rp, op, ty, tabs in arcs:
            if ty.startswith("rising") or ty.startswith("falling"):
                n = canon(conn.get(op, ""))
                if not n: continue
                L = load[n]
                d = max(tb.look(input_net_transition=clock_slew, total_output_net_capacitance=L) for kk, tb in tabs.items() if kk.startswith("cell_"))
                s = max([tb.look(input_net_transition=clock_slew, total_output_net_capacitance=L) for kk, tb in tabs.items() if kk.endswith("transition")] or [clock_slew])
                setnet(n, d, s, (k, rp))
    else:
        combo.append(k)

drivers = {}
for k in combo:
    cell, conn = insts[k]
    for p, n in conn.items():
        if cells[cell][0].get(p, ("input",))[0] == "output": drivers[canon(n)] = k
deps = {k: set() for k in combo}
users = defaultdict(set)
for k in combo:
    cell, conn = insts[k]
    for p, n in conn.items():
        if cells[cell][0].get(p, ("output",))[0] == "input" and canon(n) in drivers:
            deps[k].add(drivers[canon(n)]); users[drivers[canon(n)]].add(k)
q = deque(k for k in combo if not deps[k])
order = []
while q:
    k = q.popleft(); order.append(k)
    for u in users[k]:
        deps[u].discard(k)
        if not deps[u]: q.append(u)
if len(order) != len(combo): print("warning: combinational loop, %d cells not timed" % (len(combo) - len(order)))

for k in order:
    cell, conn = insts[k]
    pins, arcs, _ = cells[cell]
    for rp, op, ty, tabs in arcs:
        if ty not in ("combinational", "combinational_rise", "combinational_fall"): continue
        ni, no = canon(conn.get(rp, "")), canon(conn.get(op, ""))
        if not no: continue
        ti, si = arr.get(ni, 0.0), slew.get(ni, clock_slew)
        L = load[no]
        d = max(tb.look(input_net_transition=si, total_output_net_capacitance=L) for kk, tb in tabs.items() if kk.startswith("cell_"))
        s = max([tb.look(input_net_transition=si, total_output_net_capacitance=L) for kk, tb in tabs.items() if kk.endswith("transition")] or [si])
        setnet(no, ti + d, s, (k, ni))

worst, endp = None, None
for k, (cell, conn) in enumerate(insts):
    if cell not in cells or not cells[cell][2]: continue
    for rp, cp, ty, tabs in cells[cell][1]:
        if not ty.startswith("setup"): continue
        n = canon(conn.get(cp, ""))
        su = max(tb.look(related_pin_transition=clock_slew, constrained_pin_transition=slew.get(n, clock_slew)) for tb in tabs.values())
        need = arr.get(n, 0.0) + su
        if worst is None or need > worst: worst, endp = need, (k, cp, n)
io = max([arr.get(canon(n), 0.0) for n in outputs] + [0.0])
bb = 0.0
for cell, conn in insts:
    if cell not in cells:
        for p, n in conn.items():
            bb = max(bb, arr.get(canon(n), 0.0))

path, n = [], endp[2]
while n in prev and prev[n] is not None and len(path) < 500:
    k, frm = prev[n]; path.append(insts[k][0]); n = frm if isinstance(frm, str) and frm in arr else None
print("flop-to-flop worst path incl. clock-to-q and setup: %.3f ns" % worst)
print("slack at %.3f ns: %.3f ns" % (period, period - worst))
print("cells on that path: %d" % len(path))
print("endpoint: %s.%s" % (insts[endp[0]][0], endp[1]))
print("worst arrival at outputs: %.3f ns, at black-box (memory) inputs: %.3f ns" % (io, bb))
PY
}

run() {
  local cfg=$1 dir=$OUT/$1
  read -r zba zbb zbs tcor utf8 mul < <(flags "$cfg")
  rm -rf "$dir"; mkdir -p "$dir"
  for f in $SRCS; do cp "$CPU/$f" "$dir/"; done
  cp "lib/$LIBFILE" "$dir/"
  cd "$dir"
  cat > memory.sv << 'EOF'
(* blackbox *)
module memory(
    input logic clk,
    input logic [31:0] fetch_address,
    output logic [31:0] instruction,
    input logic write_enable,
    input logic [3:0] byte_enable,
    input logic [31:0] address,
    input logic [31:0] write_data,
    output logic [31:0] read_data
);
endmodule
EOF
  sed -i -E 's/^(module [A-Za-z0-9_]+) import constants::\*; *\(/\1 (/' $SRCS
  sed -i -E 's/^package constants;//; s/^endpackage.*//' constants.sv
  sed -i -E "s/ENABLE_MUL = [01]/ENABLE_MUL = $mul/; s/ENABLE_ZBA = [01]/ENABLE_ZBA = $zba/;
             s/ENABLE_ZBB = [01]/ENABLE_ZBB = $zbb/; s/ENABLE_ZBS = [01]/ENABLE_ZBS = $zbs/;
             s/ENABLE_CUSTOM = [01]/ENABLE_CUSTOM = 0/" constants.sv
  # constants.sv has one switch for both custom instructions; here is_custom only covers the
  # disabled ones, so TCOR and UTF8SEQ can be left out separately.
  sed -i -E "s/is_custom = \(op == ALU_TCOR\) \|\| \(op == ALU_UTF8_SEQ\);/is_custom = ((op == ALU_TCOR) \&\& !1'b$tcor) || ((op == ALU_UTF8_SEQ) \&\& !1'b$utf8);/" constants.sv
  grep -q "!1'b$tcor) || ((op == ALU_UTF8_SEQ) && !1'b$utf8)" constants.sv ||
    { echo "synth.sh: constants.sv's is_custom line has changed; update the rewrite" >&2; exit 1; }
  # core.sv gates the EX stage's alu_op with alu_op_enabled(); repeat that inside alu and divider
  # so each module drops the disabled ops when synthesized on its own (same behaviour).
  for m in alu.sv divider.sv; do
    sed -i -E '/^\);/,$ s/\balu_op\b/alu_op_g/g' $m
    sed -i -E '0,/^\);/ s/^\);/);\n    wire alu_op_enum alu_op_g = alu_op_enabled(alu_op) ? alu_op : ALU_NONE;/' $m
  done
  printf 'set_driving_cell %s\nset_load %s\n' "$DRIVER" "$LOAD" > abc.constr
  local booth=; [ "$BOOTH" = 1 ] && booth=-booth
  local du=; for c in $DONT_USE; do du="$du -dont_use $c"; done
  # Yosys runs in this folder with relative paths only (yowasp-yosys can't see other folders).
  # Each module is mapped on its own (FLATTEN=1: as one), so a module that doesn't change between
  # configs maps to the same cells; ABC's heuristics otherwise shift the rest of the core.
  local flat=; [ "$FLATTEN" = 1 ] && flat=-flatten
  $YOSYS -q -l log.txt -p "read_verilog -sv $(echo $SRCS); synth -top core $flat $booth;
      dfflibmap $du -liberty $LIBFILE; abc -D $PERIOD_PS -constr abc.constr $du -liberty $LIBFILE;
      opt_clean; tee -q -o modules.txt stat -liberty $LIBFILE; flatten; opt_clean;
      tee -q -o stat.txt stat -liberty $LIBFILE; write_verilog -noattr netlist.v;
      write_blif -impltf netlist.blif" > /dev/null
  rm -f "$LIBFILE"
  sta "$SYNTH/lib/$LIBFILE" netlist.blif "$PERIOD_NS" "$LOAD" > timing.txt
}

pids=()
for c in $CONFIGS; do ( run "$c" ) > "$OUT/$c.err" 2>&1 & pids+=($!); done
fail=0
for i in "${!pids[@]}"; do
  wait "${pids[$i]}" || { c=$(echo $CONFIGS | cut -d' ' -f$((i + 1))); echo "synth.sh: $c failed:"; tail -5 "$OUT/$c.err"; fail=1; }
done
[ $fail = 0 ] || exit 1
rm -f "$OUT"/*.err

# Cell areas and which cells are flip-flops/latches, from the liberty file.
awk '
  /^[ \t]*cell[ \t]*\(/ { name = $0; sub(/.*cell[ \t]*\([ \t]*"?/, "", name); sub(/"?[ \t]*\).*/, "", name); cur = name; seq[cur] = 0 }
  cur != "" && /^[ \t]*area[ \t]*:/ { a = $0; sub(/.*:[ \t]*/, "", a); sub(/[ \t]*;.*/, "", a); area[cur] = a }
  cur != "" && /^[ \t]*(ff|latch|ff_bank|statetable)[ \t]*\(/ { seq[cur] = 1 }
  END { for (c in area) print c, area[c], seq[c] + 0 }
' "lib/$LIBFILE" > "$OUT/cells.txt"
NAND2_AREA=$(awk -v n="$NAND2" '$1 == n { print $2 }' "$OUT/cells.txt")

{
  echo "config,area_um2,gate_equiv_nand2,cells,comb_cells,seq_cells,comb_area_um2,seq_area_um2,worst_path_ns,slack_ns,fmax_mhz,path_cells"
  for c in $CONFIGS; do
    d=$OUT/$c
    worst=$(sed -n 's/^flop-to-flop worst path.*: \([0-9.]*\) ns$/\1/p' "$d/timing.txt")
    ncell=$(sed -n 's/^cells on that path: //p' "$d/timing.txt")
    awk -v cfg="$c" -v nand2="$NAND2_AREA" -v worst="$worst" -v ncell="$ncell" -v period="$PERIOD_NS" '
      FNR == NR { area[$1] = $2; seq[$1] = $3; next }
      $2 in area && $1 ~ /^[0-9]+$/ {
        n = $1; a = n * area[$2]
        if (seq[$2]) { sc += n; sa += a } else { cc += n; ca += a }
      }
      END { t = ca + sa
            printf "%s,%.1f,%.0f,%d,%d,%d,%.1f,%.1f,%.2f,%.2f,%.1f,%d\n", cfg, t, t / nand2, cc + sc, cc, sc, ca, sa,
                   worst, period - worst, 1000 / worst, ncell }
    ' "$OUT/cells.txt" <(awk '{ print $1, $NF }' "$d/stat.txt")
  done
} > "$OUT/results.csv"

# Area per module (um2), from the hierarchical stat before flattening.
{
  mods=$(awk '/^=== .* ===$/ { print $2 }' "$OUT/$(echo $CONFIGS | cut -d' ' -f1)/modules.txt" | grep -v '^design$\|^memory$')
  echo "config,$(echo $mods | tr ' ' ',')"
  for c in $CONFIGS; do
    printf '%s' "$c"
    for m in $mods; do
      printf ',%s' "$(awk -v m="$m" '$0 == "=== " m " ===" { f = 1 } f && /Chip area for module/ { printf "%.0f", $NF; exit }' "$OUT/$c/modules.txt")"
    done
    echo
  done
} > "$OUT/modules.csv"

echo "$LIB, clock target $PERIOD_NS ns, Booth multipliers: $BOOTH, flattened: $FLATTEN  ($OUT)"
column -s, -t "$OUT/results.csv"
echo
echo "area per module (um2):"
column -s, -t "$OUT/modules.csv"
