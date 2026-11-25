"""List (and optionally dump) complete HTTP requests sent by the UNSW IoT devices in a pcap.

Usage: http_from_pcap.py PCAP DEVICES_TXT OUTDIR
Writes OUTDIR/catalog.tsv and every request as OUTDIR/req_<n>.http (bytes as captured).
TCP: client->server bytes of each connection are reassembled in sequence order (duplicates
dropped); a request is a request line + headers + CRLFCRLF + its body (Content-Length or
chunked). UDP: every datagram to/from port 1900 (SSDP) is one message.
"""
import os, re, struct, sys, collections

pcap, devices, out = sys.argv[1:4]
os.makedirs(out, exist_ok=True)

names = {}
for line in open(devices):
    m = re.search(r"([0-9a-f]{2}(?::[0-9a-f]{2}){5})", line)
    if m:
        name = line[:m.start()].strip() or prev
        names[m.group(1)] = name
        prev = name
non_iot = {"Samsung Galaxy Tab", "Android Phone", "Laptop", "MacBook", "IPhone", "MacBook/Iphone",
           "TPLink Router Bridge LAN (Gateway)", "HP Printer"}
iot = {mac: n for mac, n in names.items() if n not in non_iot}

def packets(path):
    """Ethernet frames from a pcap or pcapng file."""
    f = open(path, "rb")
    magic = f.read(4)
    if magic == b"\x0a\x0d\x0d\x0a":
        f.seek(0)
        e, links = "<", []
        while True:
            h = f.read(8)
            if len(h) < 8:
                return
            if h[:4] == b"\x0a\x0d\x0d\x0a":
                bom = f.read(4); e = "<" if bom == b"\x4d\x3c\x2b\x1a" else ">"; links = []
                blen = struct.unpack(e + "I", h[4:])[0]; f.seek(blen - 12, 1); continue
            btype, blen = struct.unpack(e + "II", h)
            body = f.read(blen - 8)
            if btype == 1:
                links.append(struct.unpack(e + "H", body[:2])[0])
            elif btype == 6:
                iface, _, _, caplen, _ = struct.unpack(e + "IIIII", body[:20])
                if links[iface] == 1:
                    yield body[20:20 + caplen]
            elif btype == 3:
                yield body[4:-4]
    else:
        e = "<" if magic in (b"\xd4\xc3\xb2\xa1", b"\x4d\x3c\xb2\xa1") else ">"
        linktype = struct.unpack(e + "HHiIII", f.read(20))[5]
        assert linktype == 1, linktype
        while True:
            hdr = f.read(16)
            if len(hdr) < 16:
                return
            incl = struct.unpack(e + "IIII", hdr)[2]
            yield f.read(incl)

flows = collections.defaultdict(dict)   # (smac, sip, sport, dip, dport) -> {seq: payload}
udp = []
n_pkts = 0
for pkt in packets(pcap):
    n_pkts += 1
    if len(pkt) < 14 + 20:
        continue
    smac = ":".join("%02x" % b for b in pkt[6:12])
    if smac not in iot or pkt[12:14] != b"\x08\x00":
        continue
    ip = pkt[14:]
    ihl = (ip[0] & 15) * 4
    total = struct.unpack(">H", ip[2:4])[0]
    proto = ip[9]
    sip, dip = ".".join(map(str, ip[12:16])), ".".join(map(str, ip[16:20]))
    l4 = ip[ihl:total]
    if proto == 6 and len(l4) >= 20:
        sport, dport, seq = struct.unpack(">HHI", l4[:8])
        off = (l4[12] >> 4) * 4
        data = l4[off:]
        if data:
            flows[(smac, sip, sport, dip, dport)].setdefault(seq, data)
    elif proto == 17 and len(l4) >= 8:
        sport, dport = struct.unpack(">HH", l4[:4])
        if 1900 in (sport, dport):
            udp.append((smac, sip, sport, dip, dport, l4[8:]))

req_line = re.compile(rb"(?m)^(GET|POST|PUT|HEAD|DELETE|OPTIONS|PATCH|NOTIFY|M-SEARCH|SUBSCRIBE|UNSUBSCRIBE) \S+ HTTP/1\.[01]\r\n")
rows = []
def add(smac, where, msg):
    i = len(rows)
    open(os.path.join(out, "req_%04d.http" % i), "wb").write(msg)
    head = msg.split(b"\r\n\r\n", 1)[0]
    first = head.split(b"\r\n", 1)[0].decode("latin1")
    rows.append((i, iot[smac], where, len(msg), head.count(b"\r\n"), len(msg) - len(head) - 4,
                 sum(b > 127 for b in msg), first[:100]))

for key, segs in flows.items():
    seqs = sorted(segs)
    stream, nxt = b"", None
    for s in seqs:
        d = segs[s]
        if nxt is not None and s < nxt:
            d = d[nxt - s:] if s + len(d) > nxt else b""
        stream += d
        nxt = s + len(segs[s]) if nxt is None else max(nxt, s + len(segs[s]))
    pos = 0
    while True:
        m = req_line.search(stream, pos)
        if not m:
            break
        end = stream.find(b"\r\n\r\n", m.start())
        if end < 0:
            break
        head = stream[m.start():end + 4]
        cl = re.search(rb"(?im)^content-length:\s*(\d+)\r$", head)
        body_end = end + 4
        if cl:
            body_end += int(cl.group(1))
        elif re.search(rb"(?im)^transfer-encoding:\s*chunked\r$", head):
            p = end + 4
            while True:
                le = stream.find(b"\r\n", p)
                if le < 0:
                    p = -1; break
                size = int(stream[p:le].split(b";")[0] or b"0", 16)
                p = le + 2 + size + 2
                if size == 0:
                    break
            body_end = p if p > 0 else len(stream) + 1
        if body_end <= len(stream):
            add(key[0], "tcp %s:%d->%s:%d" % key[1:], stream[m.start():body_end])
        pos = m.start() + 1
for smac, sip, sport, dip, dport, data in udp:
    if req_line.match(data):
        add(smac, "udp %s:%d->%s:%d" % (sip, sport, dip, dport), data)

with open(os.path.join(out, "catalog.tsv"), "w") as c:
    c.write("id\tdevice\tflow\tbytes\theader_lines\tbody\tnonascii\trequest_line\n")
    for r in rows:
        c.write("\t".join(map(str, r)) + "\n")
print(n_pkts, "packets,", len(rows), "requests from IoT devices")
