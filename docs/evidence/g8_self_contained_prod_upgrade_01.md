# G8 self-contained production upgrade

Reference Git SHA `c76f0ecda66d5db636e8c59a390c0fe4f97b17af`. Gate G / Portfolio IWA remains **Blocked / Out of Scope**. Production was not connected during implementation or testing.

## Dependency inventory

| Consumer | Missing on the production shape reported by the owner | Supplied by the standalone file |
| --- | --- | --- |
| G8 storage upload policy and MaintenancePage staged capture | `public.interruption_evidence_upload_intents`, `private.mizan_interruption_evidence_upload_allowed(text)` and the lifecycle through 20261128280000 | Durable table and indexes, live eligibility gate, create/start/pending/get/cancel/finalize RPCs, object metadata resolver, capture RPC and transaction-bound trigger |
| `mizan-interruption-evidence-cleanup` Edge Function | Claim, complete and fail RPCs and the cleanup policy's internal helpers | Lease RPCs, object version count, reference checks and storage policy. No default retention interval is set |
| LossAnalysisPage and governed operational report | Five-column `mizan_water_balance`; WP-01 availability flags and production observation guards are absent from the supplied shape | Same first five columns and types, two appended flags, the G8 report and the two observation validation triggers |
| BillingPage and payment replay | Existing six-argument payment RPC performs unscoped normal and conflict lookups | Both queries use the project derived from the authorized invoice. The canonical partial unique index uses project and key, so another project's key cannot cause a cross-project collision or reveal its payment |
| Remaining G8 functions and frontend | Prior G8 transaction was rolled back | Project lifecycle helpers, evidence namespaces and bucket, server/device capture times, cycle boundaries, roster reads, receivables and invoicing |

Signatures, tables and column types for established Auth, MRX, project scope, reports, invoices, Storage and production measurements are prerequisites from the supported migration chain. The isolated rehearsal verifies that the reported gaps are present and the protected baseline exists, then runs the existing A3, §6, G7, payment and G8 contracts against the result. It tests the **reported** catalog gaps, since neither a complete production catalog export nor the serializer for the two supplied production fingerprints was available in Git. Endpoint reachability, deployment identity and production data are outside this local proof.

## Upgrade order

On the reported baseline with the earlier G8 transaction rolled back, apply **only** `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql` as this upgrade. The file is transactional and contains its prerequisites. The history remains available for clean development databases. Applying the file again preserves the result. If production reports any additional prerequisite or a conflicting schema, stop at the failed transaction and capture the error with the relevant catalog definition.

Capture the 98-policy production catalog and confirm the approved fingerprints `60a4175a5fc172f4f442926f63280893` and `3548b6ba994d10ab51b7c03fdda79210` using the original production audit's queries before and after applying. The repository rehearsal compares the entire serialized local `pg_policies` result, default privileges, the period closure ACL/triggers/functions, payment review and G7 function definitions and ACLs byte for byte. It adds no RLS policy in `public` and changes no global default privileges. Contract 032 verifies the historical defaults on the full chain. The standalone rehearsal verifies that the existing defaults are preserved and checks the grants of all ten lifecycle RPCs explicitly in contract 080.

Apply the approved database upgrade before deploying the matching frontend or enabling its cleanup Edge function. Previously committed evidence stays immutable, while only unreferenced staged objects with a valid cleanup lease are eligible for removal. The release does not itself schedule cleanup or set retention.
