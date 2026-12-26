"""CI-only HTTPS wrapper for the real OCR worker on an internal Docker bridge."""
import os, ssl, sys
from http.server import HTTPServer
from pathlib import Path
sys.path.insert(0,'/opt/mizan-worker')
from worker import handler_for
root=Path('/run/mizan-ocr')
token=(root/'worker-token').read_text().strip()
if len(token)!=64: raise RuntimeError('ephemeral worker token missing')
ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
ctx.minimum_version=ssl.TLSVersion.TLSv1_2
ctx.load_cert_chain(root/'tls.pem',root/'tls.key')
with HTTPServer(('0.0.0.0',57892),handler_for(token)) as server:
    server.socket=ctx.wrap_socket(server.socket,server_side=True)
    server.serve_forever()
