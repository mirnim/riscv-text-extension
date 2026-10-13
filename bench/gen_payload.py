import sys
src, dst = sys.argv[1], sys.argv[2]

data = open(src, "rb").read().rstrip(b"\r\n")

def esc(b):
    if b in b'\\"': return "\\" + chr(b)
    if 0x20 <= b < 0x7f and b != ord("?"): return chr(b)
    return f"\\{b:03o}"   # 3-digit octal: fixed width, unlike \x

with open(dst, "w") as f:
    f.write(f"/* generated from {src} by gen_payload.py -- do not edit */\n")
    f.write('static const char json[] = "' + "".join(map(esc, data)) + '";\n')
    f.write("#define JSON_LEN (sizeof(json)-1)\n")

print(f"{dst}: {len(data)} bytes")
