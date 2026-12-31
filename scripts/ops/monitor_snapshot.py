"""Evaluate an authorized, complete local snapshot. This program sends no mail."""
import argparse
from datetime import datetime
import json
from pathlib import Path
import re

LABEL = re.compile(r"[a-zA-Z0-9_-]{1,80}\Z")
STEPS = ("delivered", "acknowledged", "resolved")
SYNC_ERRORS = {"unresolved", "rejected_durable", "conflict_review"}


def label(value):
    if not isinstance(value, str) or not LABEL.fullmatch(value):
        raise ValueError("invalid identifier")
    return value


def number(value, minimum=0, maximum=None):
    if type(value) is not int or value < minimum or (maximum is not None and value > maximum):
        raise ValueError("invalid numeric sample")
    return value


def utc(value):
    if not isinstance(value, str) or not value.endswith("Z"):
        raise ValueError("UTC timestamp required")
    return datetime.fromisoformat(value[:-1] + "+00:00")


def samples(value):
    if value is not None and not isinstance(value, list):
        raise ValueError("array or null required")
    return value


def state(value, limit):
    return "unknown" if value is None else "alert" if value > limit else "ok"


def evaluate(snapshot):
    now = utc(snapshot["as_of"])
    limits = snapshot["limits"]
    if not re.fullmatch(r"[A-Z]{3}", snapshot["currency"]):
        raise ValueError("unsupported currency")
    ceilings = {key: number(limits[key]) for key in ("freshness_s", "sync_errors", "p95_ms", "cost_minor")}
    result = {"as_of": now.isoformat(), "currency": snapshot["currency"], "scopes": {}}
    alerts = {}
    for scope, data in sorted(snapshot["scopes"].items()):
        label(scope)
        fresh = None if data["last_success"] is None else utc(data["last_success"])
        if fresh is not None and fresh > now:
            raise ValueError("future source sample")
        age = None if fresh is None else int((now - fresh).total_seconds())
        statuses = samples(data["sync_outcomes"])
        if statuses is not None and any(x not in SYNC_ERRORS | {"synced"} for x in statuses):
            raise ValueError("unknown sync outcome")
        errors = None if statuses is None else sum(x in SYNC_ERRORS for x in statuses)
        latencies = sorted(number(x) for x in samples(data["latency_ms"]) or [])
        p95 = latencies[(95 * len(latencies) + 99) // 100 - 1] if latencies else None
        cost = data["cost_minor"]
        if cost is not None:
            number(cost)
        values = dict(zip(ceilings, (age, errors, p95, cost)))
        result["scopes"][scope] = {k: {"value": v, "state": state(v, ceilings[k])} for k, v in values.items()}

    # A null stream means missing evidence. A complete stream includes the prior non-5xx
    # boundary or starts at the beginning of the route's event history.
    stream = samples(snapshot["gateway"])
    result["gateway"] = "unknown" if stream is None else "evaluated"
    events = {}
    for row in stream or []:
        event_id, route, status, observed = (
            label(row["id"]), label(row["route"]), number(row["status"], 100, 599), utc(row["at"])
        )
        if observed > now:
            raise ValueError("future event")
        sequence = row.get("source_sequence")
        if sequence is not None:
            number(sequence)
        event = (observed, route, status, sequence)
        if events.setdefault(event_id, event) != event:
            raise ValueError("conflicting event identifier")
    slots = {}
    for observed, route, _, sequence in events.values():
        positions = slots.setdefault((observed, route), set())
        if positions and (sequence is None or None in positions or sequence in positions):
            raise ValueError("ambiguous same-route event order")
        positions.add(sequence)
    streak = {}
    def register(kind, event_id, route, observed):
        alert_id = f"{kind}:{event_id}"
        alerts[alert_id] = {"id": alert_id, "route": route, "at": observed.isoformat(), "state": "pending"}
    ordered = sorted(events.items(), key=lambda item: (item[1][0], item[1][1], item[1][3] or 0))
    for event_id, (observed, route, status, _) in ordered:
        if status < 500:
            streak[route] = 0
            continue
        streak[route] = streak.get(route, 0) + 1
        register("5xx", event_id, route, observed)
        if streak[route] == 6:
            register("escalation", event_id, route, observed)

    for alert_id, records in snapshot["follow_up"].items():
        alert = alerts.get(alert_id)
        if alert is None or not isinstance(records, list) or not 1 <= len(records) <= len(STEPS):
            raise ValueError("invalid follow-up target")
        previous = datetime.fromisoformat(alert["at"])
        trail = []
        for expected, record in zip(STEPS, records):
            observed = utc(record["at"])
            if record["state"] != expected or not previous <= observed <= now:
                raise ValueError("invalid follow-up sequence")
            trail.append({"state": expected, "at": observed.isoformat(), "ref": label(record["ref"])})
            previous = observed
        alert["state"] = trail[-1]["state"]
        alert["follow_up"] = trail
    result["alerts"] = list(alerts.values())
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("snapshot", type=Path)
    args = parser.parse_args()
    try:
        result = evaluate(json.loads(args.snapshot.read_text(encoding="utf-8")))
    except (OSError, ValueError, TypeError, KeyError, AttributeError):
        parser.exit(2, "Invalid monitoring snapshot\n")
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
