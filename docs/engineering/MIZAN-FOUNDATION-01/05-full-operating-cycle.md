# Full Operating Cycle, Period Closure & Continuity

**Status:** Product/engineering specification candidate. Owner review required.  
**Scope:** Full water-project operating cycle; not a standalone financial cycle or merely a close-and-carry-balance operation.

## Governing model

A water project operates continuously. Events, measurements, service states and operational results update during the period when valid information becomes available. Period closure fixes a historical result; it does not stop live operations. The next period opens from the previous close plus explicitly classified continuing states and open work, with provenance to prior evidence.

## Cycle coverage

1. Opening state, project context, assets/meters, opening quantities and balances, open cases and governance.
2. Water sources, wells, production meters and pump cycles.
3. Tanks, storage and distribution/movement events.
4. Subscribers, consumption readings, validation, accepted consumption and service status.
5. Tariffs, billing, invoices, payment recording, collection and approved balances.
6. Assets, faults, work orders, maintenance, interruptions and restoration.
7. Operational events, exceptions, decisions and human approvals.
8. Period-aware reports and indicators with definitions, scope, freshness and source lineage.
9. Live current-state updates during the period.
10. Period close and historical fixation.
11. Classification/carry-forward and next-period opening.

This is a business coverage model, not proof that every component is implemented or active in production.

## Non-negotiable distinctions

- **Production:** measured independently; the Delivery Contract identifies `pump_operation_cycles.production_m3` derived from start/stop production-meter readings as the production authority.
- **Distribution/movement:** water movement through storage/distribution paths, where measured/evidenced.
- **Consumption:** valid subscriber consumption under the governed reading lifecycle.

These quantities are not assumed equal. A water-balance gap is not automatically proven water loss/NRW. Potential affected production is an estimate, not actual loss.

Operational water accounting (physical quantities, movement, stocks and service) is conceptually separate from financial accounting (obligations, invoices, receipts and balances). Link only at approved business events; never derive a monetary posting from a water quantity without an approved rule.

Preserve event time, local capture time, server receipt, validation/review and acceptance time distinctly. Late-arriving evidence and period attribution require explicit rules.

## Opening state

The opening state is a traceable baseline containing, where applicable: project/period identity and boundaries; assets and meter identities; measured opening quantities/stocks; approved continuing financial balances; open faults/interruption/work orders/exceptions; carried service states; prior close ID/version; source evidence; and unresolved limitations.

Each value must be labeled measured, calculated, imported, estimated or manually approved, with source and time. The existence of a listed category does not prove data is available.

## Live operation

Valid events update current state during the period. Period reports use consistent boundaries and disclose freshness/coverage. Corrections to an open period are auditable. Later current-state changes do not silently rewrite a closed historical result. AI output remains distinguishable from source evidence and verified facts.

## Close and fixation

Future close behavior must specify approved period boundaries/timezone, eligibility/completeness, late evidence, unresolved exceptions/Safe Hold, snapshot/versioning, authorized closer/reviewer, audit trail and reproducibility. Any correction/reopen must be a new versioned event, not silent history rewrite.

No universal close calendar, numeric tolerance, zero-open-items condition or financial settlement rule is invented here.

## Carry-forward classification

| Classification | Treatment |
|---|---|
| Ended in period | Remains history; not active next period |
| Continuing quantity/stock/balance | Becomes next opening value only under approved derivation |
| Open case requiring follow-up | Remains open and linked to next period |
| Historical fact/evidence | Retained; not copied as a new event |
| Non-continuing indicator | Recomputed, not carried as a balance absent an approved rule |
| Unresolved item | Remains explicitly flagged; no fabricated resolution |

The next opening references prior close/version, identifies each carried item and derivation rule, preserves evidence lineage, and reconciles intervening events. It is not a blind copy of prior records.

## Future end-to-end proof

Trace a representative project from opening through production, movement, consumption, service, billing/collection and maintenance where applicable, reports, close, carry-forward and next opening. Include negative/failure cases and prove historical stability.

## Owner decisions still required

- Period boundary/timezone and late-evidence policy.
- Close eligibility, completeness criteria and authorized roles.
- Closed-period correction/reopen/versioning policy.
- Carry-forward rules for each continuing quantity/balance/state.
- Water stock/transfer measurement and reconciliation rules.
- Events that create financial effects and their approved accounting/tariff rules.
- Unresolved exception treatment at close, including FTR Safe Hold.
- KPI definitions, source and freshness requirements.

Until approved, these items remain Requires Owner Decision / Requires Further Evidence. No implementation or calculation rules are authorized.
