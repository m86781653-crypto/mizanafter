"""Local transport test for the existing worker; never publishes a listener."""
import http.client
import io
import json
import os
from pathlib import Path
import secrets
import ssl
import subprocess
import sys
import tempfile
from threading import Thread
from http.server import HTTPServer

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "supabase/scripts/meter-identity-worker"))
from worker import handler_for  # noqa: E402


def openssl(directory, *args):
    subprocess.run(["openssl", *args], cwd=directory, check=True, capture_output=True)


def fixture():
    image = Image.new("RGB", (850, 220), "white")
    draw = ImageDraw.Draw(image)
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 54)
    draw.text((24, 20), "SERIAL: METER-90816", fill="black", font=font)
    data = io.BytesIO()
    image.save(data, format="PNG")
    return data.getvalue()


def main():
    # Keep keys outside the checkout; never echo their contents or bearer token.
    os.umask(0o077)
    with tempfile.TemporaryDirectory(prefix="mizan-ocr-tls-") as directory:
        root = Path(directory)
        openssl(root, "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-sha256", "-days", "1",
                "-subj", "/CN=Mizan disposable test CA", "-addext",
                "basicConstraints=critical,CA:TRUE,pathlen:0", "-addext",
                "keyUsage=critical,keyCertSign,cRLSign", "-keyout", "ca.key", "-out", "ca.pem")
        openssl(root, "req", "-new", "-newkey", "rsa:2048", "-nodes", "-sha256",
                "-subj", "/CN=localhost", "-keyout", "tls.key", "-out", "tls.csr")
        (root / "extensions").write_text(
            "subjectAltName=DNS:localhost\n"
            "basicConstraints=critical,CA:FALSE\n"
            "keyUsage=critical,digitalSignature,keyEncipherment\n"
            "extendedKeyUsage=serverAuth\n", encoding="utf-8")
        openssl(root, "x509", "-req", "-in", "tls.csr", "-CA", "ca.pem", "-CAkey", "ca.key",
                "-CAcreateserial", "-days", "1", "-sha256", "-extfile", "extensions", "-out", "tls.pem")

        token = secrets.token_hex(32)
        server_context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        server_context.minimum_version = ssl.TLSVersion.TLSv1_2
        server_context.load_cert_chain(root / "tls.pem", root / "tls.key")
        trusted = ssl.create_default_context(cafile=str(root / "ca.pem"))
        with HTTPServer(("127.0.0.1", 0), handler_for(token)) as server:
            server.socket = server_context.wrap_socket(server.socket, server_side=True)
            thread = Thread(target=server.serve_forever, daemon=True)
            thread.start()

            def request(host, context, bearer):
                connection = http.client.HTTPSConnection(host, server.server_port, context=context, timeout=20)
                try:
                    connection.request("POST", "/v1/meter-serial", fixture(), {
                        "Authorization": "Bearer " + bearer, "Content-Type": "application/octet-stream",
                    })
                    response = connection.getresponse()
                    return response.status, json.loads(response.read())
                finally:
                    connection.close()

            try:
                assert request("localhost", trusted, token) == (200, {"serial": "METER90816"})
                assert request("localhost", trusted, secrets.token_hex(32))[0] == 401
                for host, context in (("localhost", ssl.create_default_context()), ("127.0.0.1", trusted)):
                    try:
                        request(host, context, token)
                    except ssl.SSLCertVerificationError:
                        pass
                    else:
                        raise AssertionError("TLS accepted an untrusted issuer or incorrect hostname")
            finally:
                server.shutdown()
                thread.join()
    print("Local OCR TLS smoke: trusted CA + correct hostname + bearer accepted; bad bearer, issuer and hostname rejected.")


if __name__ == "__main__":
    main()
