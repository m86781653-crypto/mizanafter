#!/usr/bin/env python3
"""Offline-only CI preparation. Never calls a database, GitHub or Vercel.
Requires the independently saved private baseline fixture (not distributed here).
Produces three separate directories from immutable migration inputs.
"""
import argparse
import hashlib
import json
import pathlib
import shutil
import sys

TARGET = "20261221001006_g8_finding_c_empty_search_path.sql"
DEFERRED = "20261201120000_a3_rls_migration_apply_and_verify.sql"
FIXTURE_SHA = "04a23a10f4f631c7b186af2b2c4cb439e05d17611feda198223d2ef77958f6e8"
TARGET_SHA = "bca830d28c8aeb1ce1c632806162b041156882f9aa0e6b9b349b8438f8fa1ffa"

def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--migrations", required=True, type=pathlib.Path)
    ap.add_argument("--fixture", required=True, type=pathlib.Path)
    ap.add_argument("--output", required=True, type=pathlib.Path)
    a = ap.parse_args()
    src, out = a.migrations.resolve(), a.output.resolve()
    if not a.fixture.is_file() or digest(a.fixture) != FIXTURE_SHA:
        ap.error("BLOCKED: missing or mismatched private prerequisite")
    if out.exists() or src in out.parents or out in src.parents:
        ap.error("output must be a new separate location outside the source tree")
    files = sorted(src.glob("*.sql"))
    if len(files) != 213 or not (src / DEFERRED).is_file() or not (src / TARGET).is_file():
        ap.error("unexpected migration set")
    if digest(src / TARGET) != TARGET_SHA:
        ap.error("historical target hash differs")
    if any(p.is_symlink() or not p.is_file() for p in files):
        ap.error("unexpected migration file type")
    groups = {"before": [], "pending": [], "deferred": []}
    for p in files:
        k = "deferred" if p.name == DEFERRED else "before" if p.name < TARGET else "pending"
        groups[k].append(p)
    if tuple(map(len,groups.values())) != (202,10,1):
        ap.error("unexpected migration partition")
    out.mkdir(mode=0o700)
    records = []
    for k, paths in groups.items():
        (out/k).mkdir(mode=0o700)
        for p in paths:
            q = out/k/p.name
            shutil.copyfile(p,q)
            h = digest(p)
            if digest(q) != h:
                raise RuntimeError("copy integrity mismatch")
            records.append(dict(phase=k,file=p.name,sha256=h))
    (out/"partition.json").write_text(json.dumps(dict(
        counts={k:len(v) for k,v in groups.items()}, fixture_sha256=FIXTURE_SHA,
        fixture_copied=False, migrations=records),indent=2)+"\n")
    print("PREPARED before=202 pending=10 deferred=1; fixture not copied")

if __name__ == "__main__":
    main()
