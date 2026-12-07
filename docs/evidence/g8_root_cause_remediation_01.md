# G8 root-cause remediation

Baseline Git commit `928fdf38eb5bf538fb12f85ee850fd02d32879ae`. The migration is `20261208090000_g8_root_cause_remediation.sql`. Apply it before deploying the corresponding frontend. The loss analysis page uses the explicit coverage columns and the migration appends them on a compatible five-column water-balance view.

| Change | Verification |
| --- | --- |
| Active project and tenant checks, including the active parent for central supervision | Contracts 046 and 079, A3 authorization integration |
| Subscriber and production object paths with separate read permissions. Interruption uploads require the authorized staged intent and existing cleanup rules | Contract 079, interruption evidence integration and operational cycle browser test |
| Server capture time controls cycle boundaries. The device timestamp is optional context | Contract 079 and operational cycle browser test with trusted historical fixtures for both sides of midnight in Aden |
| Current receivables use each invoice's new charge and approved credits once, plus an opening balance from the first invoice when present | Contract 079 with two rolled invoices and approved partial payments on both the latest and earlier invoice |
| Realtime sets the verified session token before it joins a project channel | G8 browser test inspects the first join and logout |
| Measurement flags, exclusive maintenance report bounds and Arabic maintenance memo | G8 browser tests; pinned local Cairo assets keep text renderable when the browser has no system fonts or font CDN access |
| Parent-scoped card and read-only manager team view | A3 operational cycle browser test and 079 RPC checks |

The migration retains historical production readings and posted invoices. Its cycle RPC signatures retain the legacy time parameters for existing callers. New cycles derive both boundaries from their linked server-stamped readings. The period-closure snapshots and their opening balances retain the approved §6 rules and recorded values. Storage updates and ordinary deletes remain unavailable to clients, with staged deletion governed by the existing cleanup claim. The new bucket limit is 10 MiB and accepts JPEG, PNG and WebP.

CI installs Playwright from the same lockfile as the application. A second install without the lockfile was reproduced upgrading Supabase JS from 2.57.4 to 2.120.0 after the build, and changing the default Realtime protocol from Phoenix 1.0 to 2.0. Build and browser tests now use the same locked dependencies.

Use an isolated database for the contracts and Auth and Storage tests. Review deployed view columns and grants before an owner-authorized production rollout. Record the production migration and verify the tenant scopes, accepted file types and report coverage through authorized operational flows before accepting G8. Gate G remains **Blocked / Out of Scope**.
