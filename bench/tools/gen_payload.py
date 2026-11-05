"""Turn a payload file into a C header.

Usage: gen_payload.py [--keep-newline] [--base64] SRC DST
A trailing newline is stripped unless --keep-newline is given (HTTP requests need
their final CRLF CRLF). With --base64, payload[] is the file's base64 text (one line,
no newline) and payload_raw[]/PAYLOAD_RAW_LEN the file itself, to check a decoder.
The harness defines the arrays (PAYLOAD_DEFINE); everyone else just sees the extern
declarations and the lengths.
"""
import base64
import sys

args = sys.argv[1:]
keep = "--keep-newline" in args
b64 = "--base64" in args
src, dst = [a for a in args if a not in ("--keep-newline", "--base64")]

data = open(src, "rb").read()
if not keep:
    data = data.rstrip(b"\r\n")
raw = data
if b64:
    data = base64.b64encode(raw)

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
    if b64:
        f.write(f"#define PAYLOAD_RAW_LEN {len(raw)}\n")
        f.write("extern const char payload_raw[PAYLOAD_RAW_LEN + 1];\n")
        f.write("#ifdef PAYLOAD_DEFINE\n")
        f.write('const char payload_raw[PAYLOAD_RAW_LEN + 1] = "' + "".join(map(esc, raw)) + '";\n')
        f.write("#endif\n")

print(f"{dst}: {len(data)} bytes" + (f" (base64 of {len(raw)})" if b64 else ""))
