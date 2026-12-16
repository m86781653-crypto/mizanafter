# G8-P1-TICKET-06 — §4.6 Closure Evidence
Date: 2026-12-16
Status: CLOSED — VERIFIED IN PROD (§4.6 CONFORMANT)
Production project: dofteozulbjwnzofcfmo
Scope: public.customers governed-write boundary; not whole-system acceptance.
Conformance: **50/76 (1250/19%)** — owner-authorized score update, not a fresh audit of all 76 clauses.

## Authorization and isolated evidence
Owner explicitly authorized CI override and Expand → Deploy → Contract on 1c645abe770e532b000b783cf9c93a90e2340fc1.
Owner-attested (not independently rerun in this session): GitHub Actions billing block, pgTAP 095 24/24 PASS, 052 3/3 PASS, manifest 87 contracts PASS, vite build PASS, Expand-Contract rollback rehearsal PASS.
Previous preflight: all seven customer rows active; RPC and new constraint absent; no explicit column ACLs.

## Step 1 — Expand
Source: supabase/migrations/20261221001001_g8_p1_ticket_06_expand_customers_governed_rpc.sql
Blob: 3285885c6fce952c8044c168f0949ed0c777cdd6
apply_migration response:
```json
{"success":true}
```

Production SQL result (verbatim fields):
```json
{
  "rpc": {
    "proconfig": [
      "search_path=\"\""
    ],
    "prosecdef": true,
    "signature": "mizan_toggle_customer_status(uuid,uuid,text)",
    "anon_execute": false,
    "authenticated_execute": true
  },
  "audit": {
    "tgname": "trg_audit_customers",
    "tgenabled": "O"
  },
  "table_acl": [
    "postgres=arwdDxtm/postgres",
    "authenticated=arwdm/postgres",
    "service_role=arwdDxtm/postgres"
  ],
  "column_acl": [],
  "constraint": {
    "conname": "customers_status_valid",
    "contype": "c",
    "definition": "CHECK ((status = ANY (ARRAY['active'::text, 'inactive'::text, 'suspended'::text])))",
    "convalidated": true
  },
  "migration_records": [
    {
      "name": "g8_p1_ticket_06_expand_customers_governed_rpc",
      "version": "20261216173411"
    }
  ]
}
```

Table ACL unchanged from preflight.

## Step 2 — Merge and deployment
GitHub merge response:
```json
{
  "result": {
    "sha": "29f42a9f3354eb8c57fd87de9cf5350cc02cdad8",
    "merged": true,
    "message": "Pull Request successfully merged"
  }
}
```

GitHub combined status, target context:
```json
{
  "context": "Vercel – mizanafterv1",
  "state": "success",
  "target_url": "https://vercel.com/mofeed1/mizanafterv1/CTgJKohvjVgTUe1vwsBywDW6RAkX"
}
```

Vercel production deployment (verbatim selected fields):
```json
{
  "id": "dpl_CTgJKohvjVgTUe1vwsBywDW6RAkX",
  "name": "mizanafterv1",
  "url": "mizanafterv1-iidoamq2g-mofeed1.vercel.app",
  "state": "READY",
  "target": "production",
  "readyState": "READY",
  "alias": [
    "mizanafterv1.vercel.app",
    "mizanafterv1-mofeed1.vercel.app",
    "mizanafterv1-git-main-mofeed1.vercel.app"
  ],
  "meta": {
    "githubCommitRef": "main",
    "githubCommitSha": "29f42a9f3354eb8c57fd87de9cf5350cc02cdad8"
  }
}
```

Other GitHub Vercel contexts mizanafter-gojh and mizanafter returned failure; outside the authorized target, not remediated.

## Step 3 — Contract
Source: supabase/migrations/20261221001002_g8_p1_ticket_06_contract_customers_least_privilege.sql
Blob: 32d1b73b34ed63b826238f4bf61807f08e60c1f4
apply_migration response:
```json
{"success":true}
```

Production SQL verification (verbatim fields from immediate post-apply result):
```json
{
  "rpc": {
    "proconfig": [
      "search_path=\"\""
    ],
    "prosecdef": true,
    "signature": "mizan_toggle_customer_status(uuid,uuid,text)",
    "anon_execute": false,
    "authenticated_execute": true
  },
  "audit": {
    "tgname": "trg_audit_customers",
    "tgenabled": "O"
  },
  "column_acl": [],
  "constraint": {
    "conname": "customers_status_valid",
    "contype": "c",
    "definition": "CHECK ((status = ANY (ARRAY['active'::text, 'inactive'::text, 'suspended'::text])))",
    "convalidated": true
  },
  "migration_records": [
    {
      "name": "g8_p1_ticket_06_expand_customers_governed_rpc",
      "version": "20261216173411"
    },
    {
      "name": "g8_p1_ticket_06_contract_customers_least_privilege",
      "version": "20261216173600"
    }
  ],
  "anon_public_grants": 0,
  "authenticated_privileges": [
    "SELECT"
  ]
}
```

Independent targeted aclexplode query:
```sql
SELECT CASE WHEN a.grantee=0 THEN 'PUBLIC' ELSE a.grantee::regrole::text END AS grantee,a.privilege_type,a.is_grantable FROM pg_catalog.pg_class c CROSS JOIN LATERAL pg_catalog.aclexplode(c.relacl) a WHERE c.oid='public.customers'::regclass AND a.grantee IN (0,'anon'::regrole,'authenticated'::regrole) ORDER BY grantee,privilege_type;
```

Verbatim result:
```json
[{"grantee":"authenticated","privilege_type":"SELECT","is_grantable":false}]
```

No rollback triggered. Supabase recorded generated versions 20261216173411 and 20261216173600 rather than repository filename timestamps. No migration history repair authorized or performed.

## Rollback SQL (exact repository comment blocks)
### supabase/migrations/20261221001001_g8_p1_ticket_06_expand_customers_governed_rpc.sql
```sql
-- ROLLBACK SQL (static inverse; execution rehearsal still required).
-- If Contract was applied, reverse it first. Revert the dependent client before
-- dropping the RPC. Pre-existing trg_audit_customers and all table ACLs are untouched.
-- BEGIN;
-- DROP TRIGGER IF EXISTS trg_ticket06_customer_status_audit ON public.customers;
-- REVOKE ALL ON FUNCTION public.mizan_toggle_customer_status(uuid, uuid, text) FROM PUBLIC, anon, authenticated, service_role;
-- DROP FUNCTION public.mizan_toggle_customer_status(uuid, uuid, text);
-- ALTER TABLE public.customers DROP CONSTRAINT customers_status_valid;
-- COMMIT;

```

### supabase/migrations/20261221001002_g8_p1_ticket_06_contract_customers_least_privilege.sql
```sql
-- ROLLBACK SQL (static inverse of production ACL captured 2026-12-16;
-- authenticated=arwdm/postgres; no explicit column ACLs or anon/PUBLIC grants).
-- Reconfirm exact pre-cutover ACL and rehearse in isolation before application.
-- This rollback preserves Expand RPC, constraint and audit so both clients work.
-- BEGIN;
-- GRANT SELECT, INSERT, UPDATE, DELETE, MAINTAIN ON TABLE public.customers TO authenticated;
-- COMMIT;
-- Verify the restored explicit and effective ACLs against the fresh snapshot.

```

## Limits
Catalog and deployment verification establish the requested §4.6 closure gate; no live authenticated customer mutation, browser/offline client retirement test, or downtime measurement was performed in this session. Rollback rehearsal is owner-attested. Do not rerun these migrations through an unbounded db push; reconcile migration history under separately approved governance.
