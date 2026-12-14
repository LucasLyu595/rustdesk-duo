#!/usr/bin/env python3
"""Check the M4 RustDesk server through the Cloudflare Tunnel (see docs/DUO.md, Remote access).

Does a real WebSocket handshake on /ws/id (hbbs) and /ws/relay (hbbr). Both must answer
"101 Switching Protocols". curl with hand-made Upgrade headers is not a valid test: it gets 502.
"""
import base64, os, socket, ssl, sys

host = sys.argv[1] if len(sys.argv) > 1 else "rustdesk-ws.lucasagenda.dpdns.org"
ok = True
for path in ("/ws/id", "/ws/relay"):
    try:
        s = socket.create_connection((host, 443), timeout=10)
        s = ssl.create_default_context().wrap_socket(s, server_hostname=host)
        key = base64.b64encode(os.urandom(16)).decode()
        s.sendall((f"GET {path} HTTP/1.1\r\nHost: {host}\r\nUpgrade: websocket\r\n"
                   f"Connection: Upgrade\r\nSec-WebSocket-Key: {key}\r\n"
                   "Sec-WebSocket-Version: 13\r\n\r\n").encode())
        status = s.recv(200).split(b"\r\n")[0].decode(errors="replace")
        s.close()
    except OSError as e:
        status = f"error: {e}"
    print(path, status)
    ok = ok and " 101 " in status
sys.exit(0 if ok else 1)
