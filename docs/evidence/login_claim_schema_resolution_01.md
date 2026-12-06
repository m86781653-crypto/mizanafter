# LOGIN-CLAIM-SCHEMA-RESOLUTION-01

Verified against local Supabase starting from main commit `873669d3cf3ccc316ffd01d79bf3a21c2cc77d2a`. The latest defining migration on that baseline is `20261206143244_fix_claim_prevent_rebinding.sql`. Its function body matches the local catalog definition captured in [the rollback reference](rollback_reference_login_claim_schema_resolution_01.sql).

The new migration uses `CREATE OR REPLACE FUNCTION` with a single schema qualification. Comparing the two `pg_get_functiondef` snapshots returned this only change.

```diff
-  WHERE s.token_hash = encode(digest(trim(p_onboarding_token), 'sha256'), 'hex')
+  WHERE s.token_hash = encode(extensions.digest(trim(p_onboarding_token), 'sha256'), 'hex')
```

The local catalog reported `prosecdef = true` and `search_path = ""` before and after. The raw `proacl` matched exactly, including the pre-existing extra grant retained by explicit decision. Authorization tests used the `authenticated` and `anon` database roles. Anonymous execution was denied. Tests 074 and 075 passed all 19 assertions, including a cross-project rebind denial and the accepted claim's profile, slot and audit writes.

## LOGIN-F08

- `src/context/AuthContext.tsx:9–10` sets a 15-second deadline for password sign-in. The timeout rejects and the handler at `src/context/AuthContext.tsx:17` returns the generic login message. `src/pages/LoginPage.tsx:21–27` displays returned errors and independently uses the same generic message if the handler throws. The Chromium test reproduces the timeout by holding the Auth response.
- `src/pages/OnboardingPage.tsx:34–40` saves the trimmed token in signup metadata. At `src/context/AuthContext.tsx:14`, a signed-in user with a token and no profile triggers the Claim RPC. A successful claim clears the token and reloads the profile. The Chromium test exercises this handoff through the password-change screen with mocked HTTP responses.
- A Claim error in `src/context/AuthContext.tsx:14` leaves the profile absent. During password sign-in, `src/context/AuthContext.tsx:17` returns the profile-specific error for that result. Signup errors are handled separately at `src/pages/OnboardingPage.tsx:55–56`.

The deferred A3 migration, contract 067, WP-05/06/07 and Phase 2 are outside this package. §6 remains OPEN for this package. Gate G remains Blocked / Out of Scope. All database checks ran locally.
