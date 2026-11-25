# MIZAN-FOUNDATION-01 — Owner Decisions & Engineering Specifications

**Status:** Documentation package — owner-approved as a preliminary working reference; role-governance read-only reconciliation appended 2026-11-25.  
**Repository baseline:** main@14c83a06ccf477253f6b2d1e2435d6e1c9d1af46  
**Working branch:** docs/mizan-foundation-01-owner-specs-20261125  
**Latest documentation commit:** 181b5715d29ad2a765a7e4d8d93c3fda1bd7167d  
**Scope of this update:** Read-only GitHub/Supabase inspection and documentation changes on this working branch only. No application code, database, tests, permissions, account/seat, production slot, merge or deployment changes.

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
- **Verified production catalog fact:** directly observed by read-only production catalog/data query; not proof of runtime behavior.
- **Verified Control:** a control is present in source/catalog; behavioral effectiveness still requires tests.
- **Historical evidence:** prior dated evidence, not current production proof.
- **Owner decision:** explicit owner direction; not evidence of implementation.
- **Requires Further Evidence / Unverified / Blocked:** insufficient proof or a stated dependency.

Code presence is not behavioral proof; migrations and PRs are not proof of production behavior; migration ledger entries alone do not prove semantic equivalence; CI definitions/results do not prove production success.

## Authority and current baseline

The live GitHub default ref was re-read and resolved to SHA 14c83a06ccf477253f6b2d1e2435d6e1c9d1af46, dated 2026-11-05T18:36:24Z. The repository default branch is main. The SHA matched the previous baseline reference. No main ref update was performed.

The production Supabase project was read-only inspected on 2026-11-25 and reported ACTIVE_HEALTHY, PostgreSQL 17.11.0.003. Production migration ledger, schema constraints/indexes, role catalog/permissions, selected RPC bodies, RLS policies and deployed Edge Function sources were inspected. These reads do not establish E2E or authorization behavior.

Role-specific branch reconciliation found PR #105 still open/Draft/unmerged, while its role migration/test blobs are already identical to files on main. PR #112 is merged; its four-role unique-index migration/test blobs are also identical to main. No branch or PR was merged, cherry-picked or reused.

Required reading order and precedence are defined in:
- docs/mizanbaseline/README.md
- docs/mizanbaseline/MIZAN_REFERENCE_AUTHORITY_INDEX_v1.0.md
- Owner-maintained Decision Log and explicit newer owner decisions
- docs/mizanbaseline/MIZAN_REFERENCE_GOVERNANCE_CLOSURE_REGISTER_v1.0.md
- docs/mizanbaseline/MIZAN_REFERENCE_PARITY_AUDIT_v1.0.md
- Product Reference DOCX/Markdown, subject to the open semantic-parity caveat
- docs/mizanbaseline/MIZAN_Agent_Execution_Contract_v1.0.md
- docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md, within scope and subject to explicit owner decisions

Repository extracts are not byte-identical replacements for owner-maintained DOCX sources. Product Reference DOCX/Markdown semantic parity remains open. This package does not close reference governance.

## Review boundary

This package remains a design, traceability and read-only reconciliation artifact. It does not authorize implementation, migration execution, database changes, permission changes, account/seat/slot creation, state-changing tests, merge or deployment. Open findings and owner decisions remain open until explicitly resolved.
