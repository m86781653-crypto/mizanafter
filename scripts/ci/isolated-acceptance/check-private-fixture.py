#!/usr/bin/env python3
"""Check private CI fixture without outputting content; write only on explicit request."""
import argparse, base64, hashlib, os, pathlib, sys
SHA = "04a23a10f4f631c7b186af2b2c4cb439e05d17611feda198223d2ef77958f6e8"
def main():
    arg = argparse.ArgumentParser()
    arg.add_argument("--materialize", type=pathlib.Path)
    a = arg.parse_args()
    raw = os.environ.get("MIZAN_ISOLATED_BASELINE_B64", "")
    if not raw:
        print("BLOCKED: approved private fixture not configured")
        return 2
    try:
        data = base64.b64decode(raw, validate=True)
    except (ValueError, TypeError):
        print("BLOCKED: invalid private fixture encoding")
        return 3
    if hashlib.sha256(data).hexdigest() != SHA:
        print("BLOCKED: private fixture fingerprint mismatch")
        return 3
    if a.materialize:
        # Exclusive create, never overwrite a pre-existing file.
        flags = os.O_WRONLY | os.O_CREAT | os.O_EXCL
        if hasattr(os, "O_NOFOLLOW"):
            flags |= os.O_NOFOLLOW
        with os.fdopen(os.open(a.materialize, flags, 0o600), "wb") as f:
            f.write(data)
    print("Private prerequisite fingerprint verified")
    return 0
if __name__ == "__main__":
    sys.exit(main())
