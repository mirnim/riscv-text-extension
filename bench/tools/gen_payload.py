"""Turn a payload file into a C header.

Usage: gen_payload.py [--keep-newline] SRC DST
A trailing newline is stripped unless --keep-newline is given (HTTP requests need
their final CRLF CRLF). The harness defines payload[] (PAYLOAD_DEFINE); everyone
else just sees the extern declaration and PAYLOAD_LEN.
"""
import sys

args = sys.argv[1:]
keep = "--keep-newline" in args
src, dst = [a for a in args if a != "--keep-newline"]

data = open(src, "rb").read()
if not keep:
    data = data.rstrip(b"\r\n")

def esc(b):
    if b in b'\\"': return "\\" + chr(b)
    if 0x20 <= b < 0x7f and b != ord("?"): return chr(b)
    return f"\\{b:03o}"   # 3-digit octal: fixed width, unlike \x

with open(dst, "w") as f:
    f.write(f"/* generated from {src} by gen_payload.py -- do not edit */\n")
    f.write(f"#define PAYLOAD_LEN {len(data)}\n")
    f.write("extern const char payload[PAYLOAD_LEN + 1];\n")
    f.write("#ifdef PAYLOAD_DEFINE\n")
    f.write('const char payload[PAYLOAD_LEN + 1] = "' + "".join(map(esc, data)) + '";\n')
    f.write("#endif\n")

print(f"{dst}: {len(data)} bytes")
