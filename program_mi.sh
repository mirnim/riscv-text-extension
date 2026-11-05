#!/bin/bash
# Convert program_hex.txt (one 32-bit hex word per line, as written by
# ./program_compile.sh) into a Gowin memory initialization file (.mi).
#
# Usage: [DEPTH=n] ./program_mi.sh [IN] [OUT]
#   IN     default ../riscv_cpu/program_hex.txt
#   OUT    default IN with .txt replaced by .mi
#   DEPTH  words in the memory (default 4096: the core's 16 KB instruction and
#          data memories); the file is zero-padded to it
# Short lines (the last, partial word of the image) are zero-extended, as
# $readmemh reads them.
set -e
cd "$(dirname "$0")"
IN=${1:-../riscv_cpu/program_hex.txt}
OUT=${2:-${IN%.txt}.mi}
python3 - "$IN" "$OUT" "${DEPTH:-4096}" <<'EOF'
import re, sys
src, dst, depth = sys.argv[1], sys.argv[2], int(sys.argv[3])
words = []
for n, line in enumerate(open(src), 1):
    w = line.split("//")[0].strip()
    if not w:
        continue
    if not re.fullmatch(r"[0-9a-fA-F]{1,8}", w):
        sys.exit(f"{src}:{n}: not a 32-bit hex word: {w!r}")
    words.append(w.lower().zfill(8))
if len(words) > depth:
    sys.exit(f"{src}: {len(words)} words do not fit in DEPTH={depth}")
with open(dst, "w") as f:
    f.write(f"#File_format=Hex\n#Address_depth={depth}\n#Data_width=32\n")
    f.write("\n".join(words + ["00000000"] * (depth - len(words))) + "\n")
print(f"{dst}: {len(words)} words, padded to {depth}")
EOF
