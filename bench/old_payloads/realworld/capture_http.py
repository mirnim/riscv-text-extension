# Records the bytes of one HTTP request: python3 capture_http.py PORT OUT_FILE
# (used for payload_aws_publish.http, see PAYLOAD_SOURCES.md in this folder)
import socket, sys
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
s.bind(("127.0.0.1", int(sys.argv[1]))); s.listen(1)
c, _ = s.accept(); data = b""
c.settimeout(2)
try:
    while b"\r\n\r\n" not in data or len(data) < data.index(b"\r\n\r\n") + 4 + 64:
        chunk = c.recv(4096)
        if not chunk: break
        data += chunk
except socket.timeout:
    pass
open(sys.argv[2], "wb").write(data)
c.sendall(b"HTTP/1.1 200 OK\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"); c.close()
