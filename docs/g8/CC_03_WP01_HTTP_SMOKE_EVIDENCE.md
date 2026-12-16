# CC03-WP01 — Deployment Identity & HTTP Smoke Evidence

**Evidence date:** 2026-12-17 (Aden)
**Identity inspection baseline:** main @ 748535496af18ee90ee99a7e6fad8c1ea5a6d71a
**Documentation base:** main @ 549116f335bcc37ff0cf3ed35320aaa2a08759f7 (after PR #150)
**Production origin:** https://mizanafterv1.vercel.app
**Production project:** dofteozulbjwnzofcfmo
**Status:** PARTIAL — deployment identity verified; HTTP smoke and served runtime evidence pending.
**Scope:** historical evidence recorded from the preceding WP01 inspection; no production database access, HTTP retry, or new deployment initiated in this documentation round.

## 1. Deployment identity — verified in preceding WP01 inspection

Selected literal fields returned by Vercel production alias lookup:

```json
{
  "id": "dpl_DuqWQFbLKN7bCECGKDhhcWwAVXfz",
  "name": "mizanafterv1",
  "state": "READY",
  "readyState": "READY",
  "target": "production",
  "alias": [
    "mizanafterv1.vercel.app",
    "mizanafterv1-mofeed1.vercel.app",
    "mizanafterv1-git-main-mofeed1.vercel.app"
  ],
  "meta": {
    "githubCommitRef": "main",
    "githubCommitSha": "748535496af18ee90ee99a7e6fad8c1ea5a6d71a",
    "githubCommitMessage": "docs(g8): OBS-T06-05 partial closure + TICKET-07 + CC-03 discovery (#149)",
    "githubRepo": "mizanafter",
    "githubOrg": "m86781653-crypto"
  },
  "aliasError": null
}
```

Requested earlier deployment lookup, selected literal fields:

```json
{
  "id": "dpl_CTgJKohvjVgTUe1vwsBywDW6RAkX",
  "name": "mizanafterv1",
  "state": "READY",
  "readyState": "READY",
  "target": "production",
  "meta": {
    "githubCommitRef": "main",
    "githubCommitSha": "29f42a9f3354eb8c57fd87de9cf5350cc02cdad8"
  }
}
```

The alias lookup establishes deployment identity at the time of the preceding inspection, not after PR #150 or this documentation merge. READY does not independently establish live HTTP availability, browser behavior or served asset identity.

## 2. Source code parity — verified documentation-only range

GitHub comparison, selected literal fields:

```json
{
  "base": "29f42a9f3354eb8c57fd87de9cf5350cc02cdad8",
  "head": "748535496af18ee90ee99a7e6fad8c1ea5a6d71a",
  "status": "ahead",
  "ahead_by": 2,
  "behind_by": 0,
  "total_commits": 2
}
```

Individual commit inspection:

| Commit | Changed paths |
|---|---|
| e7546f3ab46c1737ead0c48658ac01cec49956c3 | docs/g8/G8_P1_BACKLOG.md; docs/g8/TICKET_06_CLOSURE_EVIDENCE.md |
| 748535496af18ee90ee99a7e6fad8c1ea5a6d71a | docs/g8/CC_03_DISCOVERY_PLAN.md; docs/g8/G8_P1_BACKLOG.md; docs/g8/TICKET_06_CLOSURE_EVIDENCE.md |

Both commits documentation-only; zero src/ or supabase/ changes in this range. Source parity is not a proof of identical build bytes.

## 3. HTTP smoke — tool environment limitation

The preceding WP01 execution report recorded the following curl outputs. These are carried forward as reported evidence, not fresh HTTP observations in this documentation round.

CC03-WP01-BLK-01 — application hostname resolution:

```text
HTTP_CODE=000
curl: (6) Could not resolve host: mizanafterv1.vercel.app
```

Reported affected routes: /, /login, /dashboard, /customers, /water-production, /billing, /reports, /index.html.

CC03-WP01-BLK-02 — Supabase hostname resolution:

```text
HTTP_CODE=000
curl: (6) Could not resolve host: dofteozulbjwnzofcfmo.supabase.co
```

Reported affected endpoints: /auth/v1/health and /rest/v1/.

Classification: UNVERIFIED_TOOL_LIMITATION — external DNS resolution unavailable in the agent sandbox for the reported attempts. The precise cause of DNS failure is not independently established. 000 is a curl no-response marker, not an HTTP response status. No production outage, HTTP rejection or missing security header is established.

Pending: GET/HEAD from an environment with working external DNS/HTTPS; capture actual route statuses, content-type, cache-control, x-vercel-id, strict-transport-security, x-content-type-options, x-frame-options and referrer-policy; fetch referenced JS/CSS and check for mizan_toggle_customer_status; verify public Supabase reachability. CC03-WP01-BLK-03 (served asset evidence) remains open.

## 4. PR #150 — separate test-only merge context

PR: https://github.com/m86781653-crypto/mizanafter/pull/150
Head: fb3e4b63759da9baeaa8a05192afd177fb1e94d1
Base: 748535496af18ee90ee99a7e6fad8c1ea5a6d71a

Verbatim changed-file result:

```json
{"result":{"filenames":["tests/integration/customer-write-boundary.test.ts"]}}
```

Verbatim squash merge result:

```json
{"result":{"sha":"549116f335bcc37ff0cf3ed35320aaa2a08759f7","merged":true,"message":"Pull Request successfully merged"}}
```

PR description: "Local Playwright: 3 passed, 2 skipped." Owner-authorized CI override; no independent rerun in this documentation round. Test scope is a dedicated local stack. No production write tests authorized. The merge does not close the WP01 HTTP evidence gaps.

## 5. Acceptance and accounting

- Deployment identity: VERIFIED at preceding inspection baseline.
- Source code parity for the two documentation commits: VERIFIED.
- HTTP smoke, security headers, served JS/CSS, Supabase HTTP reachability: UNVERIFIED.
- CC03-WP01: PARTIAL_TOOL_LIMITATION; no new closure.
- Existing §12.2 conformance retained as already counted in the discovery plan. No double count.
- Conformance retained: 50/76 (1250/19%).
- CC_03_DISCOVERY_PLAN.md and protected components unchanged in this documentation round.
- Next: complete non-mutating HTTP evidence and runtime checks from an authorized network-capable environment.
