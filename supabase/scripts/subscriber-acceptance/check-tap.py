"""Check rollback-only acceptance output for a complete, passing TAP plan."""
import re
import sys


def check(lines):
    plan = None
    passed = 0
    for raw in lines:
        line = raw.strip()
        if re.match(r"(?i)^(bail out!|not ok\b|# looks like)", line):
            raise ValueError(line)
        if line.startswith("1.."):
            match = re.fullmatch(r"1\.\.([1-9][0-9]*)", line)
            if plan is not None or not match:
                raise ValueError("duplicate, invalid or skipped TAP plan")
            plan = int(match[1])
        if line.startswith("ok "):
            match = re.match(r"ok ([1-9][0-9]*)(?:\s|$)", line)
            if not match or int(match[1]) != passed + 1:
                raise ValueError("missing, duplicate or out-of-order TAP result")
            if re.search(r"(?i)#\s*(skip|todo)\b", line):
                raise ValueError("acceptance fixture skipped or deferred an assertion")
            passed += 1
    if plan is None or passed != plan:
        raise ValueError(f"TAP is incomplete: planned {plan}, passed {passed}")
    return passed


if __name__ == "__main__":
    try:
        count = check(sys.stdin)
        print(f"TAP verified: {count} assertions passed")
    except ValueError as error:
        print(f"TAP verification failed: {error}", file=sys.stderr)
        sys.exit(1)
