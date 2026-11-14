# MIZAN AI — Owner Direction: Automation and End-User Effort

**Record date:** 2026-11-14  
**Authority:** Explicit owner direction in the MIZAN AI project conversation on 2026-11-14.  
**Status:** Owner direction recorded; not a numbered Decision Log entry.  
**Scope:** Product intent and requirement interpretation for G1 traceability and later architecture/design work.  
**Authority boundary:** This record does not amend D-001–D-012, create a new numbered decision, approve a technical design, or prove implementation.

## 1. Owner direction

The owner states that a core goal of MIZAN is for the system to be automated and to reduce, to the greatest practical extent, the work required from end users.

## 2. Interpretation bounded by existing approved references

Apply this direction consistently with the existing owner references:

- Automate work when the rule is clear, deterministic, and the resulting impact is safe.
- Reuse information already available to the system rather than requiring users to enter it again.
- Keep field workflows short and clear, minimizing typing; prefer evidence capture, selection, and simple readings over long forms where these satisfy the approved workflow.
- Use the simplest suitable mechanism: deterministic rules for clear rules, known algorithms for known calculations, predictive models only where suitable data exists, and generative AI for language/document/image understanding or explanation.
- Do not use AI merely because it is available, and do not allow AI output or model confidence to become an unverified source of truth.
- Retain human judgment, authorization, or accountability for decisions that require it or where risk demands it.
- Preserve evidence, source, context, traceability, authorization, and recovery behavior when automating.
- Do not silently automate unresolved business rules, thresholds, formulas, role permissions, or exception handling.

## 3. Source anchors

- Owner Master Product Reference v1.0, §7 “AI and Automation”, page 7: choose the simplest suitable technology; deterministic rules for clear rules; do not use AI merely because available; preserve source/extraction/verification status; minimize unnecessary AI reprocessing.
- Owner Master Product Reference v1.0, §9 “UX and Interaction”, page 8: field-first workflows should be short, clear, and completable with little typing; image, selection, and simple readings are preferred over long forms where sufficient.
- Owner Master Product Reference v1.0, §12 “Governing Principles”, page 12: automate where rules are clear and impact is safe; human decisions for cases requiring judgment.
- Owner Decision Log v0.2, D-003: information should be usable across authorized levels without re-entry.
- Owner Decision Log v0.2, D-007: automate clear, verifiable work; use human judgment for decisions requiring judgment or responsibility, with risk-based human-in-the-loop.
- Owner Decision Log v0.2, D-010: do not re-enter information if the system can reuse it; reduce effort, error, and record inconsistency.

## 4. Relationship to existing requirements

This direction is cross-cutting. It is not a new P0/P1 requirement and does not change the 37 owner-ratified acceptance criteria. Its requirement traceability and measurable acceptance coverage are assessed in the companion Automation and End-User Effort Crosswalk v1.0.

## 5. Explicit exclusions

This direction does not authorize:
- unattended approval of consequential, financial, safety, access-control, or other high-impact outcomes;
- inventing missing business rules, thresholds, formulas, or permissions;
- bypassing evidence, authorization, validation, audit, or exception handling;
- application/database/production changes, PR merge, or deployment.

It does not establish that any current MIZAN workflow is automated or that user effort has already been reduced. Those claims require implementation and behavioral evidence.
