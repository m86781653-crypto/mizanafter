# MIZAN-FOUNDATION-01 — Owner Decisions & Engineering Specifications

**Status:** Documentation package — Draft for owner review  
**Baseline:** `main@14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`  
**Working branch:** `docs/mizan-foundation-01-owner-specs-20261125`  
**Scope:** Documentation/specifications only. No code, database, tests, permissions, merge or deployment changes.

## Package

1. [Owner decisions](01-owner-decisions.md)
2. [Governance and roles](02-governance-and-roles.md)
3. [FIX-03](03-FIX-03-meter-quality.md)
4. [FIX-04](04-FIX-04-offline-identity.md)
5. [Full Operating Cycle, Period Closure & Continuity](05-full-operating-cycle.md)
6. [Traceability and conflicts](06-traceability-and-conflicts.md)
7. [Future test, acceptance and rollback plan](07-test-acceptance-rollback.md)

## Evidence vocabulary

- **Verified repository fact:** directly observed in the named repository file/ref.
- **Historical evidence:** prior dated evidence, not current production proof.
- **Owner decision:** explicit owner direction; not evidence of implementation.
- **Requires further evidence / Unverified / Blocked:** insufficient proof or a stated dependency.

Code presence is not behavioral proof; migrations and PRs are not proof of production application; CI definitions are not proof of execution or production success.

## Authority

The live `main` ref was read immediately before branch creation and resolved to SHA `14c83a06ccf477253f6b2d1e2435d6e1c9d1af46`, dated 2026-11-05T18:36:24Z. The repository default branch is `main`.

Required reading order and precedence are defined in:
- `docs/mizanbaseline/README.md`
- `docs/mizanbaseline/MIZAN_REFERENCE_AUTHORITY_INDEX_v1.0.md`
- Owner-maintained Decision Log and explicit newer owner decisions
- `docs/mizanbaseline/MIZAN_REFERENCE_GOVERNANCE_CLOSURE_REGISTER_v1.0.md`
- `docs/mizanbaseline/MIZAN_REFERENCE_PARITY_AUDIT_v1.0.md`
- Product Reference DOCX/Markdown, subject to the open semantic-parity caveat
- `docs/mizanbaseline/MIZAN_Agent_Execution_Contract_v1.0.md`
- `docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md`, within scope and subject to explicit owner decisions

Repository extracts are not byte-identical replacements for owner-maintained DOCX sources. Product Reference DOCX/Markdown semantic parity remains open. This package does not close reference governance.

## Review boundary

This package is a design and traceability artifact. It does not authorize implementation, migration execution, database changes, account/seat creation, state-changing tests, merge or deployment. Open conflicts remain open until explicitly decided.
