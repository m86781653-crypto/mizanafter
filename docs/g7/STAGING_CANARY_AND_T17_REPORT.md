# G7.C — Local Full-Stack Canary and T17

**Local result: Canary 7/7 PASS. T17 in Chromium 6/6 PASS.**

Branch `ops/g6-implementation` at `81534e8f7684667a1475fc22fd4092668e14b595`, with the local G6/G7 changes. The disposable Supabase project `mizan-ops-g7c` used actual GoTrue, PostgREST and PostgreSQL with M1–M3. The final canary ran the built app with Realtime enabled. The browser and API endpoints were on loopback. Production evidence came from the Owner and was recorded separately.

## Canary

| # | Status | Observed result |
|---|---|---|
| 1 | PASS | Verified all three migration versions, zero work orders at fixture setup, two active subtenants with one active project each, and four synthetic accounts, PM_A, OM_A, PM_B and OM_B. |
| 2 | PASS | PM_A signed in through the browser, created a work order and assigned OM_A in the modal. PostgreSQL showed the OM_A UUID, `in_progress`, and one `WORK_ORDER_ASSIGNED` audit row. |
| 3 | PASS | OM_A signed in through the browser and executed that work order. PostgreSQL showed `completed` and one `WORK_ORDER_EXECUTED` audit row. |
| 4 | PASS | The PM_A Reports page called the full report with HTTP 200. The same RPC for the same project and dates in the OM_A session returned HTTP 403, SQLSTATE `42501`, `REPORT_ACCESS_FORBIDDEN`. |
| 5 | PASS | The OM_A dashboard RPC returned seven keys. All seven values matched the PM_A report for the identical project and dates. No financial keys were returned by the dashboard. |
| 6 | PASS | PM_B received the scoped assignment denial `WORK_ORDER_ASSIGN_FORBIDDEN` (42501). The target work order was unchanged. |
| 7 | PASS | Final built-app Chromium canary had 0 console errors and 0 HTTP 5xx. |

## T17 in Chromium

| Case | Status | Observed result |
|---|---|---|
| T17.1 | PASS | The staging QA harness switched project context while the live A request was pending. The open modal and its draft date input disappeared before delivery of the A response. |
| T17.2 | PASS | With a real PM_B session, project B returned only OM_B and the date input was empty. The genuine delayed HTTP 200 response from project A did not replace that result. |
| T17.3 | PASS | Two activations of the submit control in immediate succession produced one HTTP assignment request and one audit row. |
| T17.4 | PASS | Chromium offline emulation produced the Arabic assignee-load error. After reconnecting and reopening, the live assignee list loaded. |
| T17.5 | PASS | The work order was marked cancelled in the fixture while its assignment modal was open. The real RPC returned `WORK_ORDER_ALREADY_CLOSED`. The Arabic alert appeared and the modal stayed open. |
| T17.6 | PASS | OM_A had zero renderings of the create control, including hidden elements. The corresponding direct RPC returned HTTP 403, SQLSTATE `42501`, `WORK_ORDER_CREATE_FORBIDDEN_MANUAL`. |

## Test setup and scope

- The first runtime pass exposed deployment-of-test-environment issues: Vite dev refused symlinked font assets and the local stack had omitted Realtime. A build served the font assets normally, and enabling the local Realtime service removed the WebSocket handshake errors. The repeated canary scoped the execute button to the newly created work order.
- An intercepted QA HTML document triggered Chromium loopback access restrictions. T17.1 and T17.2 then used an actual local Vite-served QA page. It controlled the component's project context since PM project switching is unavailable in the shipped UI. The sessions used GoTrue and the request delay forwarded the original PostgREST response unchanged. Vite dev still logged the known font asset errors on the QA login route. Canary 7 covers the final built-app run.
- T17.4 and T17.5 intentionally produced a browser network failure and an RPC error. These negative UI cases were measured separately from Canary 7.
- The platform_admin real UI path is unavailable: [page access](../../src/lib/page-access.ts#L7) permits Projects and Settings only, and [application navigation](../../src/App.tsx#L91) enforces that list. The T17.1/T17.2 results apply to the harness only. Owner acceptance is pending.
- Firefox status: Deferred to post-deploy manual verification / post-deploy monitoring (Owner decision required).
- Process note: G7.C local full-stack tests were executed prior to explicit staging authorization; local-only, zero production impact.
- Production-shaped staging, backup restoration and deployment approval remain pending.

## Cleanup

Stopped the disposable `mizan-ops-g7c` stack and deleted its local volumes, removing the test accounts, work orders and audit fixtures. Confirmed that no containers or volumes for this project remained. Removed the temporary QA page and credential files. No production access, production deployment or Git push occurred.
