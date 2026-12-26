"""TICKET-31 static checks for top-level DDL. Database contracts remain mandatory."""
import re
import subprocess
import sys
from pathlib import Path

BASE = "ebb82f24ceccb403b1980baa9de0daa8ff376d9a"
DIRECTORY = Path("supabase/migrations")
TOKEN = re.compile(
    r"""\s+|--[^\r\n]*|/\*|[Ee]'(?:\\.|''|[^'\\])*'|'(?:''|[^'])*'|"""
    r'"(?:""|[^"])*"|(?P<tag>\$(?:[^\W\d]\w*)?\$)|[\w$]+|.', re.S)
COMMENT = re.compile(r"/\*|\*/")


def statements(sql):
    pos = 0
    tokens = []
    while pos < len(sql):
        match = TOKEN.match(sql, pos)
        word = match.group()
        pos = match.end()
        if word.isspace() or word.startswith("--"):
            continue
        if word == "/*":
            depth = 1
            for delimiter in COMMENT.finditer(sql, pos):
                depth += 1 if delimiter.group() == "/*" else -1
                if not depth:
                    pos = delimiter.end()
                    break
            if depth:
                raise ValueError("unterminated comment")
            continue
        if match.group("tag"):
            pos = sql.index(word, pos) + len(word)
            word = "<body>"
        if word == ";":
            if tokens:
                yield line, tokens
                tokens = []
            continue
        if not tokens:
            line = sql.count("\n", 0, match.start()) + 1
        if word.startswith('"'):
            word = word[1:-1].replace('""', '"')
            # Keep quoted identifiers distinct from keywords.
            word = '"' + word
        else:
            word = word.lower()
        tokens.append(word)
    if tokens:
        yield line, tokens


def object_key(tokens):
    # Policies and triggers are relation-scoped. Never reuse a drop on another table.
    kind, name = tokens[:2]
    # Trigger timing and events precede ON.
    table, *tail = tokens[tokens.index("on", 2) + 1:]
    key = [kind, name.removeprefix('"'), table.removeprefix('"')]
    if tail[:1] == ["."]:
        key.append(tail[1].removeprefix('"'))
    return tuple(key)


def lint(sql):
    drops = set()
    for line, words in statements(sql):
        if words[:2] in (["drop", "policy"], ["drop", "trigger"]):
            if words[2:4] == ["if", "exists"]:
                drops.add(object_key(words[1:2] + words[4:]))
            else:
                yield line, "use DROP ... IF EXISTS"
            continue
        if words[0] != "create":
            continue
        ddl = words[1:]
        if ddl[:2] == ["or", "replace"]:
            continue
        if ddl and ddl[0] in ("unique", "unlogged", "temp", "temporary", "constraint"):
            ddl = ddl[1:]
        if not ddl:
            continue
        kind = ddl[0]
        if kind in ("trigger", "policy"):
            key = object_key(ddl)
            if key not in drops:
                yield line, f"unguarded CREATE {kind.upper()} on {'.'.join(key[2:])}"
            drops.discard(key)
        elif kind in ("function", "procedure", "view"):
            yield line, f"review replay safety of CREATE {kind.upper()} (consider OR REPLACE)"
        elif kind in ("table", "index", "sequence", "schema", "extension"):
            offset = 2 if ddl[1:2] == ["concurrently"] else 1
            if ddl[offset:offset+3] != ["if", "not", "exists"]:
                yield line, f"unguarded CREATE {kind.upper()}"


def check(directory, historical):
    for name in sorted(historical):
        path = directory / name
        if path.is_symlink() or not path.is_file():
            yield f"{path}: missing or replaced historical migration"
    for path in sorted(directory.glob("*.sql")):
        if path.name in historical:
            continue
        if path.is_symlink() or not path.is_file():
            yield f"{path}: expected regular file"
            continue
        if path.name.split("_", 1)[0] <= max(historical).split("_", 1)[0]:
            yield f"{path}: new migrations must follow the baseline"
        try:
            for line, reason in lint(path.read_text(encoding="utf-8-sig")):
                yield f"{path}:{line}: {reason}"
        except (ValueError, IndexError) as error:
            yield f"{path}: cannot analyze SQL ({error})"


if __name__ == "__main__":
    # Compare tracked bytes, including renames/deletions, without grandfathering new files.
    subprocess.run(["git", "diff", "--exit-code", "--name-only", "--no-renames",
                    "--diff-filter=MDT", BASE, "--", str(DIRECTORY)], check=True)
    history = subprocess.check_output(
        ["git", "ls-tree", "--name-only", BASE + ":" + str(DIRECTORY)], text=True)
    names = {name for name in history.splitlines() if name.endswith(".sql")}
    errors = list(check(DIRECTORY, names))
    for error in errors:
        print(error, file=sys.stderr)
    print(f"Migration lint: {len(names)} historical files, {len(errors)} errors")
    sys.exit(bool(errors))
