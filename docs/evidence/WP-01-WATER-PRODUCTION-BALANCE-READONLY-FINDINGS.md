# WP-01 — Water Production & Water Balance Read-Only Findings

**Date:** 2026-12-04  
**Repository:** `m86781653-crypto/mizanafter`  
**Branch:** `docs/delivery-closure-pack`  
**Inspected HEAD:** `91a4decb8a531c295a243da4f60e74c69fd7508a`  
**CI:** Run `47357793437`, commit `91a4decb8a531c295a243da4f60e74c69fd7508a`, conclusion `success`  
**Scope:** WP-01 only. Read-only source inspection; no database, Production, migration, application, A3, test 067, §6, Gate G, PR #128, or `main` changes.

## 1. Evidence inspected

| Area | Repository path | Blob SHA |
|---|---|---|
| Production UI | `src/pages/WaterProductionPage.tsx` | `82043c01178aa2438797ad050d8a3eda3a381897` |
| Loss analysis UI | `src/pages/LossAnalysisPage.tsx` | `1d57ac6d5411453239a2ad9d8e38dc1869049965` |
| Production capture/start/stop RPCs | `supabase/migrations/20260929230500_water_production_measurement_rpc.sql` | `2f10ae35380f4507dce003ce0e98dc9fe6f7d6d2` |
| Yemen business-day view/report | `supabase/migrations/20261001015000_align_yemen_business_day_reporting.sql` | `1a7df0a085bf95f75b87fa1e82bfffedf5c631e5` |
| MRX time and business-date handling | `supabase/migrations/20261025123000_use_tenant_timezone_for_mrx_billing.sql` | `f446d6d883511708098f9214f28e263da0766b88` |
| Production structural contract | `supabase/tests/029_water_production_measurement_contract.test.sql` | `3d2f901647c24d4546adfe0be8680f63f64f619f` |
| Reporting structural contract | `supabase/tests/034_governed_operational_reporting_contract.test.sql` | `9cf6741628044828131b9006fa779603bea5976d` |
| MRX retry contracts | `supabase/tests/048_mrx_idempotent_retry_state_order.test.sql`, `049_mrx_retry_after_deactivation_behavior.test.sql` | `d9318fb7167e2fad4b56cbd23efecd0043363f1f`, `8a3a52e7bcb97407a77646fa3eda4311d77f1d38` |
| MRX date/time contracts | `supabase/tests/051_meter_business_date_contract.test.sql`, `054_mrx_tenant_timezone_consistency.test.sql` | `5d8ac7caa064528dfae67d5b761b1c1d65ec2776`, `b32dda4e99d98516db7fde280470cf3be7397949` |
| Production OCR contract | `supabase/tests/057_production_reading_ocr_metadata_contract.test.sql` | `ccd92f6cb875970b7ab5c23356c332d0e2777d5a` |
| Full UI cycle E2E source | `tests/e2e/operational-cycle.spec.ts` | `fa06275447cbd2927041794f0585927c46c05d73` |
| Core Database Contract workflow | `.github/workflows/database-contract.yml` | `3a7185265a919ad98bf5eb46a2dc6476e6f8cd58` |
| Application CI workflow | `.github/workflows/mizan-ci.yml` | `f14f530c69a1d1c180be4902d5fc9a8d0d35fb63` |

Product behavior references reviewed: `docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md`, especially workflow definitions for water-production events, field meter capture, and consumption entitlement. It requires source/time/evidence context, validation, and downstream state updates; it does not define an authoritative algorithm for allocating interval consumption over daily water-balance buckets or a complete-data coverage threshold.

## 2. End-to-end source map

### 2.1 Production capture and cycle

- `WaterProductionPage` uploads the evidence image to the `meter-readings` bucket with `upsert: false`.
- It calls `mizan_capture_water_production_reading`, then either `mizan_start_pump_operation_cycle` or `mizan_stop_pump_operation_cycle`.
- The UI passes `new Date().toISOString()` as `p_captured_at`, `p_started_at`, and `p_stopped_at`. It does not expose a separate operator-entered original observation time or an offline queue for this production-cycle form.
- The capture RPC accepts a timestamp and persists `captured_at`; start/stop RPCs accept separate event timestamps. Stop computes the cumulative difference and rejects a lower stop reading and a stop timestamp earlier than the cycle start.
- The UI has a read-only reconciliation lookup after ambiguous RPC errors. A missing lookup result is treated as failure; a failed lookup remains unknown and does not trigger blind retry.

**Classification:** production start/stop and evidence capture are implemented in repository; support for delayed/offline production capture through this UI is not evidenced. The current E2E source covers a normal image-driven cycle with readings 1000 → 1125 and checks a result of 125 m³; it does not cover delayed timestamps, a zero delta, or missing evidence cases.

### 2.2 Accepted MRX consumption

- The MRX capture function accepts `p_reading_date`, derives the business date using the project tenant timezone (fallback `Asia/Aden`), and supports `p_client_capture_id` for idempotent retry.
- The billing function uses the previous and current reading dates to define the billing interval and creates the invoice from the accepted reading's consumption.
- The water-balance view and operational report include only reading rows whose `quality_review_status` is one of `not_required`, `confirmed`, `accepted`, or `approved`.
- Existing MRX tests cover retry state order, retry after meter deactivation, business-date uniqueness, tenant timezone use, and production OCR metadata. They do not establish a full reconciliation of a reading interval crossing a water-balance reporting boundary.

### 2.3 Water balance and operational report

- `mizan_water_balance` groups completed production by `stopped_at` business date in `Asia/Aden`.
- It groups accepted MRX consumption by `reading_date` business date in `Asia/Aden`.
- The view builds the union of dates present in either source and applies `COALESCE(..., 0)` to each source amount.
- The view does not return per-source availability flags.
- `mizan_operational_report` uses the same business timezone and source filters. It returns `water_balance_has_production`, `water_balance_has_consumption`, and `data_quality.water_balance_is_comparable`. Its comparability predicate currently requires at least one completed production cycle and at least one accepted reading somewhere in the requested period; it does not test daily overlap, interval coverage, or completeness.
- `LossAnalysisPage` reads up to 366 rows from the view, sums them, and sets `comparable` only when both aggregate production and aggregate consumption are strictly greater than zero. It does not call the operational report or consume its availability flags.

## 3. Expected / actual case matrix

“Expected” below records the WP-01 owner request to distinguish measured facts from missing evidence. It does not invent a new business allocation formula.

| Case | Expected representation | Actual implementation | Finding |
|---|---|---|---|
| Delayed production capture | Preserve observation time separately from submission/sync time; reject or flag inconsistent cycle event chronology; retain evidence and source | RPC accepts `p_captured_at`, but UI supplies submission-time `new Date()`; no delayed/offline control is exposed in this form. Start/stop event times are separate RPC inputs. | **Observation / Requires Further Evidence.** Delayed capture via RPC is technically expressible; end-user workflow and chronology invariants are not proven. |
| Date with no accepted reading | Represent unavailable evidence distinctly from a measured zero | The view coalesces absent consumption to 0 and returns no `has_consumption` flag; Loss Analysis renders the numeric zero. | **Verified Finding.** Missing and zero are indistinguishable in the view/UI output. |
| Measured zero | Preserve value 0 while indicating that an actual source record exists | A completed zero-production cycle or accepted zero-consumption reading produces 0; but the view has no presence flag. Loss Analysis also treats zero totals as not comparable. | **Verified Finding.** Zero is not reliably distinguishable from missing evidence; positive-total comparability also misclassifies a measured zero. |
| Different time periods | Compare quantities on a defined common interval and expose the interval/source basis | Production is bucketed by stop business date; MRX consumption is bucketed by the date of the current reading, although the billing function defines consumption over a previous-to-current reading interval. | **Observation / Requires Owner Decision.** The current attribution rule is explicit, but the product references do not specify how interval consumption should be allocated across reporting boundaries. |
| Non-comparable periods | Mark non-comparable when the required evidence/period alignment is absent; never infer comparability from positive totals | Report comparability means “some completed production and some accepted consumption somewhere in the requested period.” Loss Analysis instead checks only whether both aggregate totals are > 0. Neither checks daily/interval alignment or completeness. | **Verified Finding** about the coarse predicates; exact threshold for comparability requires a business rule decision. |

## 4. CI evidence and limits

Run `47357793437` concluded `success`. The job executed and passed:
- migration ordering and deferred A3 isolation;
- local Supabase startup;
- the water production measurement SQL contract (`029`);
- the production OCR metadata SQL contract (`057`);
- the governed operational reporting SQL contract (`034`);
- the listed MRX retry/date/timezone contracts;
- other core database contracts;
- local Supabase shutdown and deferred A3 restoration.

The passing `029` contract is structural/authorization-oriented (RPC presence, RLS, permissions, no direct client inserts, view security-invoker). The `034` contract checks report/view definitions, security-invoker and business-date expressions. They do not exercise the five data scenarios in §3 with behavioral fixtures.

The full UI test `tests/e2e/operational-cycle.spec.ts` exists and contains a normal production start/stop flow, but it is not invoked by `.github/workflows/database-contract.yml`. The separate `mizan-ci.yml` invokes MRX E2E and unit tests including `water-balance-context.test.ts`; that unit test concerns the Copilot context guard, not the SQL view or Loss Analysis UI. Therefore Run `47357793437` does not establish behavioral acceptance for delayed production capture, missing-vs-zero balance rows, period-boundary allocation, or non-comparability.

## 5. WP-01 disposition

**No functional code or SQL change was made in this round.** This is deliberate, not a claim that the gaps are acceptable.

A safe root repair for missing-versus-zero requires carrying source-availability metadata through the SQL view and displaying it in the Loss Analysis UI. However, changing the balance/reporting semantics to allocate MRX interval consumption across dates, define required daily coverage, or mark periods non-comparable requires a confirmed product rule. The existing references specify measurement provenance and downstream validation but do not settle those details. Implementing a guessed formula would risk changing operational indicators.

The local environment did not have the Supabase CLI available (`npx supabase@3.5.0 --version` did not complete), and no remote SQL execution was attempted. No database changes were attempted.

### Next bounded action

Obtain the owner-approved definition for water-balance period semantics:
1. Is consumption attributed wholly to the accepted MRX reading's business date, or allocated across its previous-to-current reading interval?
2. What evidence coverage makes a period comparable (both sources present at least once, matching days, or another explicit rule)?

Once decided, implement an additive availability-preserving view change and UI rendering change with behavioral SQL tests for missing, measured zero, delayed reading, and boundary-crossing intervals. Run only on disposable local Supabase and the isolated core CI branch. Keep A3/067, §6, Gate G, PR #128, `main`, and Production untouched.
