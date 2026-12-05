# Local Database Contracts — Owner Runbook

## Scope and safety

- Run from the repository root on branch `docs/delivery-closure-pack`.
- Uses Docker + Supabase CLI **3.4.0**, matching `.github/workflows/database-contract.yml` (the workflow pins `supabase/setup-cli@v2`, `version: 3.4.0`).
- Operates on the local Supabase stack only. The script verifies that `DB_URL` resolves to loopback before executing SQL.
- Does not call `supabase link`, use `service_role`, access Production, invoke CI, or change the remote project.
- Requires `psql` and Git in addition to Docker and Supabase CLI. It does not print database credentials.
- The A3 migration is moved temporarily to `supabase/migrations_pending/` and restored on success, failure, or interruption. The script refuses to overwrite a pre-existing pending copy or move a locally modified A3 file.
- The script does not run `supabase db reset`. If the local database already records migration `20261201120000`, it fails closed; moving the file alone cannot undo an already-applied migration. Use a clean, disposable local database before rerunning.
- The two requested GRANT statements are executed against the verified loopback `DB_URL` only. The same transitional grants also appear in migration `20261201130000_grant_legacy_helpers_transitional.sql`; reapplying them locally is idempotent.

## Run

```bash
chmod +x scripts/run-local-db-tests.sh
./scripts/run-local-db-tests.sh
```

No timeout, test skip, assertion change, or retry policy is added. The script runs the single requested `supabase test db` command, preserves its exit status, prints contract result lines emitted by pg_prove when available, then restores A3 and stops local Supabase through an EXIT cleanup handler.

## Expected contract outcomes

The inventory below is the 56-file `*.test.sql` inventory present on `main` at `9cdda86cefc2863ef59ee3cf9817bd865b839807`. “PASS مستهدف” is the expected healthy baseline, **not a test result**. Actual PASS/FAIL must be read from the owner's local execution log.

| العقد | النتيجة المتوقعة |
|---|---|
| `supabase/tests/013_authorization_surface_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/014_update_write_boundary_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/015_privilege_minimization_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/016_billing_tariff_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/017_tariff_engine_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/018_payment_approval_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/019_central_governance_user_administration_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/020_subtenant_production_role_invariant.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/021_fair_variable_period_billing.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/021_field_collection_billing_integrity.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/021_subtenant_production_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/022_authenticated_rls_helper_privilege_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/023_root_security_write_boundaries.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/024_production_integrity_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/025_customer_meter_link_date_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/026_meter_identity_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/027_meter_reading_quality_engine_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/028_meter_reading_quality_review_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/029_governed_tariff_creation_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/029_water_production_measurement_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/030_no_service_role_application_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/031_maintenance_workflow_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/032_maintenance_lifecycle_final_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/033_extension_schema_security_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/034_governed_operational_reporting_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/035_mizan_security_definer_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/036_production_operational_governance_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/037_ai_audit_write_path_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/038_project_scoped_relationship_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/039_password_state_authority_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/040_existing_customer_meter_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/041_invoker_report_schema_usage_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/042_permission_resolution_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/043_profile_update_policy_recursion.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/044_payment_recording_lock_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/045_project_lifecycle_access_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/046_project_lifecycle_access_behavior.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/047_customer_history_delete_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/048_mrx_idempotent_retry_state_order.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/049_mrx_retry_after_deactivation_behavior.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/051_meter_business_date_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/052_audit_event_id_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/053_mrx_manual_exception_behavior.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/054_mrx_tenant_timezone_consistency.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/055_postgis_api_surface_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/056_profile_role_provisioning_alignment.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/057_production_reading_ocr_metadata_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/058_operations_maintenance_profile_role.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/059_payment_idempotency_payload_scope.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/060_four_operational_role_invariant.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/061_private_trigger_routine_acl_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/065_api_role_maintain_acl_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/065_reference_admin_rls_helper_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/066_operational_numbering_trigger_dispatch.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/066_profiles_select_authorization_contract.test.sql` | PASS مستهدف؛ النتيجة الفعلية يحددها التشغيل |
| `supabase/tests/067_a3_rls_policy_catalog_contract.test.sql` | FAIL متوقع عند عزل A3 (يجب أن يبقى الاختبار منفذاً) |

### A3-specific known outcome

`067_a3_rls_policy_catalog_contract.test.sql` contains 11 TAP assertions and asserts that the 67 named A3 policies exist (first assertion: expected count 67). Since this run intentionally removes `20261201120000_a3_rls_migration_apply_and_verify.sql` from the migration chain, this contract is expected to fail unless another retained migration independently creates the full expected policy set. It is **not skipped**, altered, or treated as a passing result. A non-zero suite result is therefore expected under this A3-isolated scope; record the actual output rather than masking it.

## Expected run sequence

| المرحلة | المتوقع |
|---|---|
| Prerequisites | Docker daemon available; Supabase CLI reports 3.4.0; psql and git available |
| A3 isolation | Exact migration moved to `supabase/migrations_pending/`; no edit to its contents |
| Local startup | `supabase start` completes successfully using remaining migrations |
| Local grants | Both EXECUTE grants succeed against loopback DB_URL |
| DB contracts | Every discovered DB test is run by `supabase test db`; each TAP result is retained in console/log |
| A3 restoration | Exact migration file returned to `supabase/migrations/` |
| Local shutdown | `supabase stop --no-backup` completes |
| Final status | PASS only if the CLI returns 0; otherwise FAIL with original CLI exit code preserved |

## Evidence and limits

- Supabase CLI pin: `.github/workflows/database-contract.yml`, step “Setup Supabase CLI”, version `3.4.0`.
- Transitional local GRANT migration: `supabase/migrations/20261201130000_grant_legacy_helpers_transitional.sql`.
- A3 migration intentionally isolated: `supabase/migrations/20261201120000_a3_rls_migration_apply_and_verify.sql`.
- A3 contract: `supabase/tests/067_a3_rls_policy_catalog_contract.test.sql`.
- This runbook does not establish Production behavior, execute A3, change PR #128, or authorize any later merge/deployment.
