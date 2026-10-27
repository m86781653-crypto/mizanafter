# Security Governance Decision — PR #116 Rejected

- **Decision date:** 2026-10-27
- **Decision:** Rejected / Invalid. PR #116 was closed without merging.
- **Scope rejected:** blanket revocation of `service_role` table privileges from application tables in `public`, plus changes to default privileges.
- **Reason:** server-side Edge Functions and administrative flows may legitimately use the service-role client to perform privileged operations. Passing SQL-only CI does not prove application compatibility or establish that those service-side callers no longer need the grants. Applying the proposed migration could break production workflows.
- **Production status:** PR #116's migration was not applied to production. Do not merge or apply it.
- **Forward rule:** do not pursue blanket `service_role` revocation on `public` tables. Any future least-privilege reduction must first map each server-side caller, replace broad access with a verified authorization boundary, and test all affected workflows.
- **Audit trail:** [PR #116](https://github.com/m86781653-crypto/mizanafter/pull/116) was closed with a formal rejection comment.

This decision does not waive least-privilege review. It requires scoped, compatibility-preserving controls rather than an indiscriminate grant removal.
