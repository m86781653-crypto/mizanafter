# EVID-OPS-428 — Greenfield Production Baseline

Source: production baseline supplied by the Owner for G7.C.

| Measure | Baseline |
|---|---|
| Tenants | 7 total, 3 active and 4 archived |
| Active projects | 3 total, 2 under active tenants and 1 under an archived tenant |
| Profiles | 10 total |
| Work orders | 0 |
| Function statistics | `track_functions = none` (OBS-01) |

The 10 profiles comprise 2 PM, 2 OM, 2 meter_reader, 2 collection_officer, 1 central_governance and 1 viewer.

**OBS-02.** Active project `9e7a82a3-25d0-4930-bb4d-dad77e2fb2c0` belongs to an archived tenant and has no users.

**OBS-01.** PostgreSQL function counters cannot establish historical RPC call volumes. The monitoring plan uses service logs and recorded audit events.

G7.C recorded the supplied result without connecting to production.
