"""Download an inventory of current meter-reading objects into a private archive."""
import hashlib
import json
import os
import shutil
import sys
from pathlib import Path
from urllib.parse import quote, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        raise ValueError("Storage redirects are not allowed")


def download(inventory_path, output):
    source = urlsplit(os.environ["SUPABASE_URL"])
    if (source.scheme != "https" or not source.hostname or source.username
            or source.password or source.path not in ("", "/") or source.query or source.fragment):
        raise ValueError("Expected an HTTPS Supabase project origin")
    inventory = json.loads(inventory_path.read_text())
    if len({row["name"] for row in inventory}) != len(inventory):
        raise ValueError("Ambiguous active Storage inventory")
    key = os.environ["SUPABASE_SERVICE_ROLE_KEY"]
    headers = {"Authorization": "Bearer " + key, "apikey": key,
               "Accept-Encoding": "identity"}
    opener = build_opener(NoRedirect())
    (output / "objects").mkdir(parents=True)
    for index, row in enumerate(inventory):
        parts = row["name"].split("/")
        if any(part in ("", ".", "..") for part in parts):
            raise ValueError("Invalid Storage object path")
        url = f"https://{source.netloc}/storage/v1/object/authenticated/meter-readings/{quote(row['name'], safe='/')}"
        relative = f"objects/{index:012d}"
        target = output / relative
        with opener.open(Request(url, headers=headers), timeout=60) as response, target.open("wb") as file:
            if response.status != 200:
                raise ValueError("Storage download did not return a complete object")
            shutil.copyfileobj(response, file)
        if target.stat().st_size != row["size"]:
            raise ValueError("Storage size differs from catalog")
        row["archive_file"] = relative
    (output / "inventory.json").write_text(json.dumps(inventory, ensure_ascii=False) + "\n")


def main():
    if sys.argv[1] == "download":
        download(Path(sys.argv[2]), Path(sys.argv[3]))
    elif sys.argv[1] == "fixture":
        output = Path(sys.argv[2])
        (output / "objects").mkdir(parents=True)
        sample = b"synthetic meter-reading evidence\n"
        (output / "objects/000000000000").write_bytes(sample)
        (output / "inventory.json").write_text(json.dumps([{
            "name": "fixture/evidence.bin", "archive_file": "objects/000000000000",
            "size": len(sample), "mimetype": "application/octet-stream",
        }]) + "\n")
    elif sys.argv[1] == "verify-fixture":
        assert hashlib.sha256((Path(sys.argv[2]) / "objects/000000000000").read_bytes()).digest() == (
            hashlib.sha256(b"synthetic meter-reading evidence\n").digest()
        )
    else:
        raise ValueError("Unknown Storage backup command")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError, AssertionError):
        # Do not put bucket keys, request URLs or authentication headers in CI logs.
        sys.exit("Storage backup or restore verification failed.")
