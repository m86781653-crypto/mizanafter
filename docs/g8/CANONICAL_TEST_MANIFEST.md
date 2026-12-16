# Canonical test manifest — WP-ACCEPTANCE-01A / WP-SYNC-01 / WP-SEC-01 / WP-CLOSURE-01 / WP-BASELINE-01 / WP-METRICS-01 / WP-OFFLINE-01 / WP-ACCEPTANCE-01

Run `node scripts/ci/check-contract-manifest.mjs` after `npm ci`. Use `--write` to regenerate after review.
Each full filename identifies a separate contract under `supabase/tests/`, including repeated numbers and the unnumbered ACL suite.
Inventory 001–093 contains 87 files, with 86 active core contracts.
No matching numbered file exists for 001, 002, 003, 004, 005, 006, 007, 008, 009, 010, 011, 012, 050, 062, 063, 064. These gaps carry no PASS result.

## Execution paths

- **Core** runs in `.github/workflows/database-contract.yml` → `postgres-contract` via `supabase test db supabase/tests/<filename>`. The runtime interruption fixture provisions the project used by 066 numbering.
- **G8** also runs in `database-contract.yml` → `g8-production-baseline` via `scripts/ci/test-g8-production-baseline.sh` after the historical checks and successor replay.
- **Independent A3** also runs in `.github/workflows/a3-rls-independent-contract.yml`.
- **Historical 067** remains protected and unchanged. Run `supabase test db supabase/tests/067_a3_rls_policy_catalog_contract.test.sql` for historical diagnostics. The active replacement is `068_a3_rls_compatibility_contract.test.sql`. Preserve historical failures separately from the active gate.

## DEC-RM-09 — interruption evidence cleanup

Keep `mizan-interruption-evidence-cleanup` disabled in production. Do not deploy, enable, schedule or invoke it in production. The local `supabase functions serve` integration in `postgres-contract` is isolated. A new owner decision is required to change this exception.

## DEC-RM-10 — BLK-05 closed by owner decision

WP-SEC-01 is closed (100%). Contracts 022, 068 and 089 preserve exactly these 15 authenticated helper signatures for RLS and its existing invoker dependencies. No direct frontend calls to private functions. No additional private grants to application roles. See [local definer inventory](WP_SEC_01_DEFINER_AUDIT.md).

- `private._mizan_operational_metrics(uuid,date,date)`
- `private.mizan_can_access_project(uuid)`
- `private.mizan_can_write_project(uuid,text,text)`
- `private.mizan_clear_must_change_password(uuid)`
- `private.mizan_current_receivables(uuid)`
- `private.mizan_evidence_project_id(text)`
- `private.mizan_has_permission(text)`
- `private.mizan_interruption_evidence_cleanup_allowed(text)`
- `private.mizan_interruption_evidence_upload_allowed(text)`
- `private.mizan_is_platform_admin()`
- `private.mizan_tank_storage_delta(uuid,timestamp with time zone,timestamp with time zone)`
- `private.mizan_user_must_change_password()`
- `private.mizan_user_project_id()`
- `private.mizan_user_role()`
- `private.mizan_user_tenant_id()`

## Contract inventory

| File under `supabase/tests/` | Required execution path or protected status |
|---|---|
| `013_authorization_surface_contract.test.sql` | Core |
| `014_update_write_boundary_contract.test.sql` | Core |
| `015_privilege_minimization_contract.test.sql` | Core |
| `016_billing_tariff_contract.test.sql` | Core |
| `017_tariff_engine_contract.test.sql` | Core |
| `018_payment_approval_contract.test.sql` | Core |
| `019_central_governance_user_administration_contract.test.sql` | Core |
| `020_subtenant_production_role_invariant.test.sql` | Core |
| `021_fair_variable_period_billing.test.sql` | Core |
| `021_field_collection_billing_integrity.test.sql` | Core |
| `021_subtenant_production_contract.test.sql` | Core |
| `022_authenticated_rls_helper_privilege_contract.test.sql` | Core |
| `023_root_security_write_boundaries.test.sql` | Core |
| `024_production_integrity_contract.test.sql` | Core |
| `025_customer_meter_link_date_contract.test.sql` | Core |
| `026_meter_identity_contract.test.sql` | Core |
| `027_meter_reading_quality_engine_contract.test.sql` | Core |
| `028_meter_reading_quality_review_contract.test.sql` | Core |
| `029_governed_tariff_creation_contract.test.sql` | Core |
| `029_water_production_measurement_contract.test.sql` | Core |
| `030_no_service_role_application_contract.test.sql` | Core |
| `031_maintenance_workflow_contract.test.sql` | Core |
| `032_maintenance_lifecycle_final_contract.test.sql` | Core |
| `033_extension_schema_security_contract.test.sql` | Core |
| `034_governed_operational_reporting_contract.test.sql` | Core |
| `035_mizan_security_definer_contract.test.sql` | Core |
| `036_production_operational_governance_contract.test.sql` | Core |
| `037_ai_audit_write_path_contract.test.sql` | Core |
| `038_project_scoped_relationship_contract.test.sql` | Core |
| `039_password_state_authority_contract.test.sql` | Core |
| `040_existing_customer_meter_contract.test.sql` | Core |
| `041_invoker_report_schema_usage_contract.test.sql` | Core |
| `042_permission_resolution_contract.test.sql` | Core |
| `043_profile_update_policy_recursion.test.sql` | Core |
| `044_payment_recording_lock_contract.test.sql` | Core |
| `045_project_lifecycle_access_contract.test.sql` | Core |
| `046_project_lifecycle_access_behavior.test.sql` | Core |
| `047_customer_history_delete_contract.test.sql` | Core |
| `048_mrx_idempotent_retry_state_order.test.sql` | Core |
| `049_mrx_retry_after_deactivation_behavior.test.sql` | Core |
| `051_meter_business_date_contract.test.sql` | Core |
| `052_audit_event_id_contract.test.sql` | Core |
| `053_mrx_manual_exception_behavior.test.sql` | Core |
| `054_mrx_tenant_timezone_consistency.test.sql` | Core |
| `055_postgis_api_surface_contract.test.sql` | Core |
| `056_profile_role_provisioning_alignment.test.sql` | Core |
| `057_production_reading_ocr_metadata_contract.test.sql` | Core |
| `058_operations_maintenance_profile_role.test.sql` | Core |
| `059_payment_idempotency_payload_scope.test.sql` | Core + G8 |
| `060_four_operational_role_invariant.test.sql` | Core |
| `061_private_trigger_routine_acl_contract.test.sql` | Core |
| `065_api_role_maintain_acl_contract.test.sql` | Core |
| `065_reference_admin_rls_helper_contract.test.sql` | Core |
| `066_operational_numbering_trigger_dispatch.test.sql` | Core |
| `066_profiles_select_authorization_contract.test.sql` | Core |
| `067_a3_rls_policy_catalog_contract.test.sql` | Historical 067 |
| `068_a3_rls_compatibility_contract.test.sql` | Core + G8 + Independent A3 |
| `068_wp01_water_balance_availability_contract.test.sql` | Core |
| `069_wp01_water_balance_behavioral_isolation.test.sql` | Core |
| `070_wp05_field_tasks_rls_behavior.test.sql` | Core |
| `071_wp04_fixed_fee_finite_contract.test.sql` | Core |
| `072_wp06_four_role_tenant_authorization_behavior.test.sql` | Core |
| `073_wp07_copilot_rls_project_isolation.test.sql` | Core |
| `074_claim_prevent_rebinding_contract.test.sql` | Core |
| `075_login_claim_schema_resolution.test.sql` | Core |
| `076_tenant_email_uniqueness.test.sql` | Core |
| `077_project_period_closure_contract.test.sql` | Core + G8 |
| `078_g7_security_hardening_contract.test.sql` | Core + G8 |
| `079_g8_root_cause_remediation_contract.test.sql` | Core + G8 |
| `080_g8_production_baseline_upgrade_contract.test.sql` | Core + G8 |
| `081_g8_contract_gap_closure_contract.test.sql` | Core + G8 |
| `082_g8_reliability_and_accuracy_contract.test.sql` | Core + G8 |
| `083_g8_tank_storage_invoice_contract.test.sql` | Core + G8 |
| `084_wave4_supervisory_contract.test.sql` | Core |
| `085_aud01_collector_billing.test.sql` | Core |
| `086_radical_financial_continuity.test.sql` | Core |
| `087_invoice_cycle_fix.test.sql` | Core |
| `088_wp_sync_01_targeted_work_order_contract.test.sql` | Core |
| `089_wp_sec_01_security_hardening_contract.test.sql` | Core |
| `090_wp_closure_and_baseline_contract.test.sql` | Core |
| `091_platform_admin_role_alignment.test.sql` | Core |
| `091_wp_metrics_offline_and_acceptance_contract.test.sql` | Core |
| `092_wp_deep_reporting_maintenance_contract.test.sql` | Core |
| `093_wp_deep_reporting_snapshot_contract.test.sql` | Core |
| `094_cc01_authorization_matrix.test.sql` | Core |
| `095_customers_governed_write_contract.test.sql` | Core |
| `ops_work_order_acl_contract.test.sql` | Core |
