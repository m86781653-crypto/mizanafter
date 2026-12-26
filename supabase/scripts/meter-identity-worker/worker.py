"""Private, bounded OCR worker for independent meter observations."""
import argparse
import csv
import hmac
import io
import json
import os
import re
import subprocess
from collections import defaultdict
from http.server import BaseHTTPRequestHandler, HTTPServer

from PIL import Image, ImageOps

MAX_BYTES = 10 * 1024 * 1024
MAX_PIXELS = 16_000_000
LABEL = re.compile(
    r"^(?:S\s*/\s*N|SN|SERIAL(?:\s+(?:NUMBER|NO\.?))?)(?:\s*[:#]\s*|\s+|$)",
    re.IGNORECASE | re.ASCII,
)
VALUE = re.compile(r"[A-Za-z0-9]+(?:[/._-][A-Za-z0-9]+)*", re.ASCII)


READING_LABEL = re.compile(r"^READING(?:\s*[:#]\s*|\s+)", re.IGNORECASE | re.ASCII)
READING_VALUE = re.compile(r"[0-9]{1,15}(?:\.[0-9]{1,6})?(?:\s*(?:m3|m³))?", re.IGNORECASE | re.ASCII)

def recognized_lines(tsv):
    lines = defaultdict(list)
    for row in csv.DictReader(io.StringIO(tsv), delimiter="\t"):
        word = (row.get("text") or "").strip()
        if row.get("level") != "5" or not word:
            continue
        line = tuple(row[column] for column in ("page_num", "block_num", "par_num", "line_num"))
        lines[line].append((word, float(row["conf"])))

    return list(lines.values())

def recognized_serial(tsv):
    values = set()
    for words in recognized_lines(tsv):
        text = " ".join(word for word, _ in words)
        match = LABEL.match(text)
        if not match:
            continue
        serial = text[match.end():].strip()
        if not VALUE.fullmatch(serial) or len(serial) > 80 or min(conf for _, conf in words) < 70:
            return None
        values.add(re.sub(r"[^A-Z0-9]", "", serial.upper()))
    return next(iter(values)) if len(values) == 1 else None


def recognized_reading(tsv):
    # Fail closed: do not derive a value from the client, serial line, or
    # several plausible counters. This deliberately limited parser is not
    # field-layout calibration. Only a single explicitly labeled READING line is eligible. A
    # bare number may be a printed specification, not the counter.
    candidates = []
    unlabeled_numeric = False
    for words in recognized_lines(tsv):
        text = " ".join(word for word, _ in words)
        if LABEL.match(text):
            continue
        label = READING_LABEL.match(text)
        candidate = text[label.end():].strip() if label else text
        if READING_VALUE.fullmatch(candidate):
            if not label:
                unlabeled_numeric = True
                continue
            if min(conf for _, conf in words) < 70:
                return None
            candidates.append(re.match(r"[0-9]+(?:\.[0-9]+)?", candidate).group())
        elif label:
            return None
    return candidates[0] if len(candidates) == 1 and not unlabeled_numeric else None


def read_observation(evidence):
    if not 0 < len(evidence) <= MAX_BYTES:
        raise ValueError("unsupported image size")
    with Image.open(io.BytesIO(evidence), formats=("JPEG", "PNG", "WEBP")) as source:
        if source.width * source.height > MAX_PIXELS or getattr(source, "n_frames", 1) != 1:
            raise ValueError("unsupported image dimensions or frame count")
        image = ImageOps.exif_transpose(source).convert("L")
        raster = io.BytesIO()
        image.save(raster, format="PNG")
    process = subprocess.run(
        ["/usr/bin/tesseract", "stdin", "stdout", "-l", "eng", "--psm", "11", "tsv"],
        input=raster.getvalue(), stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
        env={"OMP_THREAD_LIMIT": "1", "LANG": "C.UTF-8"}, timeout=15, check=True,
    )
    tsv = process.stdout.decode("utf-8", errors="strict")
    return {"serial": recognized_serial(tsv), "reading": recognized_reading(tsv)}


def read_serial(evidence):
    return read_observation(evidence)["serial"]


def handler_for(token):
    # Compare lengths through hmac.compare_digest and keep the worker private.
    expected = ("Bearer " + token).encode()
    class IdentityHandler(BaseHTTPRequestHandler):
        def setup(self):
            self.request.settimeout(20)
            super().setup()

        def log_message(self, *_args):
            # Do not log headers, request bodies or extracted serials.
            pass

        def send_json(self, status, payload):
            body = json.dumps(payload).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_POST(self):
            if self.path != "/v1/meter-serial":
                return self.send_json(404, {"error": "NOT_FOUND"})
            if not hmac.compare_digest(self.headers.get("Authorization", "").encode(), expected):
                return self.send_json(401, {"error": "AUTH_REQUIRED"})
            try:
                if self.headers.get("Transfer-Encoding") or len(self.headers.get_all("Content-Length") or []) != 1:
                    raise ValueError("unsupported framing")
                length = int(self.headers["Content-Length"])
                if not 0 < length <= MAX_BYTES:
                    raise ValueError("unsupported length")
                payload = self.rfile.read(length)
                if len(payload) != length:
                    raise ValueError("incomplete image")
                observation = read_observation(payload)
            except (subprocess.SubprocessError, UnicodeError, TimeoutError):
                return self.send_json(503, {"error": "OCR_UNAVAILABLE"})
            except (ValueError, OSError, Image.DecompressionBombError):
                return self.send_json(422, {"error": "INVALID_IMAGE"})
            return self.send_json(200, observation)
    return IdentityHandler


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", type=int, default=57892)
    arguments = parser.parse_args()
    token = os.environ.get("MIZAN_IDENTITY_WORKER_TOKEN", "")
    if not re.fullmatch(r"[a-f0-9]{64}", token):
        parser.error("MIZAN_IDENTITY_WORKER_TOKEN must be 32 random bytes encoded as lowercase hex")
    # One in-flight decoder/OCR subprocess per worker. Bind only to loopback.
    with HTTPServer(("127.0.0.1", arguments.port), handler_for(token)) as server:
        server.serve_forever()


if __name__ == "__main__":
    main()
