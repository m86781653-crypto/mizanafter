# MIZAN AI — CC-04 Migration History Reconciliation (§11.1)

Date: 2026-12-16. Production: `dofteozulbjwnzofcfmo` — STRICT READ-ONLY. Repository: `m86781653-crypto/mizanafter`. Pinned main: `f6588ae48f6d2138f70b51043c5fbafdc0b13955`. Documentation branch: `feat/cc-04-migration-reconciliation`.

## 1. Baseline and scope

Prior session pre-flight: main matched pinned SHA; branch search returned no exact branch; baseline file `docs/g8/CONTRACT_CONFORMANCE_FINAL_2026-12-14.md`, blob `55bf44eda3ddadd24a1cdfad7198af755c1839ce`, line 251: §11.1 PARTIAL. Update 2: 49 CONFORMANT / 26 PARTIAL / 0 NON-CONFORMANT / 1 UNVERIFIED, 76 total. C/N/N/A labels not explicitly recorded. Prior session catalog columns: version text, statements ARRAY, name text, created_by text, idempotency_key text, rollback ARRAY.

Exact textual filename version versus production version only; no alias/supersession inferred. Matching version is not proof of execution, SQL body equivalence, semantic schema parity, or data effects.

## 2. Production evidence

```sql
SELECT version, name FROM supabase_migrations.schema_migrations ORDER BY version ASC;
SELECT version, count(*) AS dup_count FROM supabase_migrations.schema_migrations GROUP BY version HAVING count(*) > 1 OR version IS NULL OR trim(version) = '';
SELECT n.nspname AS schema_name, c.relname AS table_name, t.tgname, t.tgenabled FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace WHERE NOT t.tgisinternal AND n.nspname IN ('public', 'private') AND t.tgenabled <> 'O';
```

First SELECT returned 207 rows in final machine-comparison read. Same SELECT repeated twice to parse live data alongside Git tree; first replay hit a response-wrapper parsing error before any repository write. Separate duplicate/NULL/blank-version query returned `[]`; trigger query returned `[]` for noninternal public/private triggers whose tgenabled is not O. This does not establish trigger completeness or behavioral correctness. Reads not a single atomic snapshot. No production mutation.

## 3. Repository evidence and counting method

GitHub GET `https://api.github.com/repos/m86781653-crypto/mizanafter/git/trees/f6588ae48f6d2138f70b51043c5fbafdc0b13955?recursive=1` returned sha `f6588ae48f6d2138f70b51043c5fbafdc0b13955`, truncated=false, 602 total tree entries. Direct SQL blobs in supabase/migrations/ counted; filename validation uses numeric nonempty prefix + underscore + nonempty name + lowercase .sql (not calendar timestamp validation). Versions remain strings; no leading-zero stripping or aliases. Name differences compare exact suffix to production name on equal versions only. NULL names counted across all production rows and separately matched rows; combined count = all NULL production names + non-NULL mismatches on matched versions. External paths = SQL blobs with a parent directory whose name contains migration (case-insensitive), outside direct canonical SQL set, including nested migration paths; unrelated tests/SQL files not inferred as migrations. Non-14-digit versions disclosed separately; no unapproved timestamp-width restriction imposed.

| Metric | Exact result |
| --- | --- |
| repoSQL | 198 |
| repoValid | 198 |
| prodApplied | 207 |
| matched | 18 |
| repoOnly | 180 |
| prodOnly | 189 |
| repoDuplicates | 0 |
| prodDuplicates | 0 |
| nameNullAll | 0 |
| nameDiffMatched | 1 |
| nameNullMatched | 0 |
| nameNullOrDiff | 1 |
| invalidNonSQL | 0 |
| external | 0 |
| non14Digit | 3 |
| treeEntries | 602 |
| status | PARTIAL |
| ratio | 49/76 = 1225/19% |

Repo duplicates / invalid versions: [].
Production duplicates / invalid versions (machine comparison): [].
Identity checks: 198 = 18 + 180; 207 = 18 + 189.

## 4. Repo-only list (180)

- `supabase/migrations/20260919194212_001_core_schema.sql`
- `supabase/migrations/20260922131354_002_auth_and_project_isolation.sql`
- `supabase/migrations/20260923124051_003_sequences.sql`
- `supabase/migrations/20260923143121_004_project_sequences.sql`
- `supabase/migrations/20260925210000_reconcile_platform_admin_role_model.sql`
- `supabase/migrations/20260925212500_restore_tenant_hierarchy_prerequisites.sql`
- `supabase/migrations/20260925213200_restore_permission_catalog.sql`
- `supabase/migrations/20260925214100_enforce_update_write_boundaries.sql`
- `supabase/migrations/20260925214200_reconstruct_governed_database_objects.sql`
- `supabase/migrations/20260925214250_restore_role_catalog.sql`
- `supabase/migrations/20260925214275_restore_permission_catalog.sql`
- `supabase/migrations/20260925214300_lock_down_exposed_security_definer_rpc.sql`
- `supabase/migrations/20260925222100_revoke_postgis_catalog_dml_surface.sql`
- `supabase/migrations/20260925233000_govern_profile_roles.sql`
- `supabase/migrations/20260925233200_meter_readings_storage.sql`
- `supabase/migrations/20260925235900_service_interruptions_governance.sql`
- `supabase/migrations/20260926000000_rural_water_authority_main_tenant.sql`
- `supabase/migrations/20260926001000_service_interruptions_audit.sql`
- `supabase/migrations/20260926002000_lock_down_security_definer_function_execution.sql`
- `supabase/migrations/20260926003000_harden_profile_role_immutability_for_clients.sql`
- `supabase/migrations/20260926004000_lock_down_mizan_permission_helper_execution.sql`
- `supabase/migrations/20260926005000_critical_table_privilege_minimization.sql`
- `supabase/migrations/20260926006000_refactor_projects_update_authorization_kernel.sql`
- `supabase/migrations/20260926007000_lock_down_legacy_auth_helpers.sql`
- `supabase/migrations/20260926008000_lock_profile_provisioning_to_control_plane.sql`
- `supabase/migrations/20260926009000_lock_legacy_subtenant_rpc_to_control_plane.sql`
- `supabase/migrations/20260926010000_enforce_operational_rpc_write_boundaries.sql`
- `supabase/migrations/20260926011000_finalize_update_write_boundaries.sql`
- `supabase/migrations/20260926162000_bind_invoice_to_mrx_reading.sql`
- `supabase/migrations/20260926170000_fix_invoice_reading_baseline.sql`
- `supabase/migrations/20260926170800_lock_postgis_client_surface.sql`
- `supabase/migrations/20260926180000_maintenance_work_order_governance.sql`
- `supabase/migrations/20260926190000_production_operational_numbering_kernel.sql`
- `supabase/migrations/20260926193000_auto_work_order_from_fault.sql`
- `supabase/migrations/20260926193500_fix_operational_numbering_trigger_dispatch.sql`
- `supabase/migrations/20260926200000_remove_legacy_invoice_overload.sql`
- `supabase/migrations/20260926210000_finalize_invoice_source_and_tariff_write_boundary.sql`
- `supabase/migrations/20260926213000_invoice_uses_governed_tariff_engine.sql`
- `supabase/migrations/20260926230000_establish_central_governance_role_model.sql`
- `supabase/migrations/20260926233000_secure_subtenant_provisioning_without_service_role.sql`
- `supabase/migrations/20260927000500_preserve_project_manager_role_identity.sql`
- `supabase/migrations/20260927223000_grant_authenticated_profile_policy_helpers.sql`
- `supabase/migrations/20260928013000_lock_down_postgis_api_surface.sql`
- `supabase/migrations/20260928020000_align_subtenant_operational_role_invariant.sql`
- `supabase/migrations/20260928033000_enforce_subtenant_project_profile_tenancy.sql`
- `supabase/migrations/20260928035000_finalize_private_authorization_boundary.sql`
- `supabase/migrations/20260928050000_restore_authenticated_rls_helper_privileges.sql`
- `supabase/migrations/20260928060000_unify_customer_meter_intake.sql`
- `supabase/migrations/20260928060100_maintenance_memo_lifecycle.sql`
- `supabase/migrations/20260928060200_automate_interruption_and_asset_numbering.sql`
- `supabase/migrations/20260928180000_field_collection_billing_hardening.sql`
- `supabase/migrations/20260928183000_meter_identity_constraints.sql`
- `supabase/migrations/20260928184500_remove_manual_invoice_rpc_access.sql`
- `supabase/migrations/20260928190000_billing_maintenance_fk_indexes.sql`
- `supabase/migrations/20260928193000_revoke_postgis_client_surface.sql`
- `supabase/migrations/20260928194000_revoke_postgis_public_grants.sql`
- `supabase/migrations/20260928195000_enable_field_billing_realtime.sql`
- `supabase/migrations/20260928200000_restore_private_schema_boundary.sql`
- `supabase/migrations/20260928210000_fair_variable_period_billing.sql`
- `supabase/migrations/20260928211000_allow_recorded_reading_invoice_binding.sql`
- `supabase/migrations/20260928212000_billing_integrity_followup.sql`
- `supabase/migrations/20260928223000_root_security_write_boundaries.sql`
- `supabase/migrations/20260928223500_revoke_postgis_catalog_client_grants.sql`
- `supabase/migrations/20260928224000_revoke_legacy_financial_rpcs.sql`
- `supabase/migrations/20260928230000_production_fk_indexes.sql`
- `supabase/migrations/20260928231500_remove_duplicate_indexes_and_profile_policy.sql`
- `supabase/migrations/20260928232000_index_private_foreign_keys.sql`
- `supabase/migrations/20260929003000_automatic_customer_meter_link_date.sql`
- `supabase/migrations/20260929010000_repair_audit_logs_user_index.sql`
- `supabase/migrations/20260929015000_repair_audit_lineage_columns.sql`
- `supabase/migrations/20260929020000_meter_reading_quality_engine.sql`
- `supabase/migrations/20260929023000_meter_reading_quality_review_workflow.sql`
- `supabase/migrations/20260929030000_meter_readings_quality_reviewed_by_index.sql`
- `supabase/migrations/20260929182000_governed_tariff_creation.sql`
- `supabase/migrations/20260929210000_remove_service_role_language_from_profile_trigger.sql`
- `supabase/migrations/20260929221300_lock_maintenance_rpc_public_execution.sql`
- `supabase/migrations/20260929230000_water_production_measurement_kernel.sql`
- `supabase/migrations/20260929230500_water_production_measurement_rpc.sql`
- `supabase/migrations/20260929231000_four_operational_roles_provisioning.sql`
- `supabase/migrations/20260929231500_water_production_evidence_storage.sql`
- `supabase/migrations/20260929232000_water_production_authorization_hardening.sql`
- `supabase/migrations/20260929232500_central_governance_fourth_operational_role_scope.sql`
- `supabase/migrations/20260930150000_governed_operational_reporting.sql`
- `supabase/migrations/20260930160000_lock_mizan_security_definer_rpc_execution.sql`
- `supabase/migrations/20260930173000_production_operational_governance_final.sql`
- `supabase/migrations/20260930174500_production_operational_governance_meter_derivation.sql`
- `supabase/migrations/20260930175000_production_operational_governance_asset_write_boundary.sql`
- `supabase/migrations/20260930175500_retire_legacy_interruption_rpc_paths.sql`
- `supabase/migrations/20260930181000_production_performance_foreign_key_indexes.sql`
- `supabase/migrations/20260930182000_retire_legacy_operational_rpc_paths.sql`
- `supabase/migrations/20260930190000_fix_interruption_evidence_phase_and_server_timestamp.sql`
- `supabase/migrations/20260930190500_lock_interruption_evidence_to_maintenance_execution.sql`
- `supabase/migrations/20260930195500_harden_interruption_evidence_storage_boundary.sql`
- `supabase/migrations/20260930200500_revoke_service_role_operational_reporting.sql`
- `supabase/migrations/20260930210000_harden_production_measurement_capture_authority.sql`
- `supabase/migrations/20260930210100_harden_interruption_evidence_function.sql`
- `supabase/migrations/20260930210200_harden_interruption_evidence_grants.sql`
- `supabase/migrations/20260930210300_fix_water_balance_semantics.sql`
- `supabase/migrations/20260930210400_harden_postgis_metadata_dml_boundary.sql`
- `supabase/migrations/20260930210500_enforce_production_meter_physical_identity.sql`
- `supabase/migrations/20260930210600_align_four_operational_role_slots.sql`
- `supabase/migrations/20260930210700_govern_ai_log_write_path.sql`
- `supabase/migrations/20260930230000_revoke_postgis_estimatedextent_client_execution.sql`
- `supabase/migrations/20260930235000_revoke_public_structural_table_privileges.sql`
- `supabase/migrations/20260930240000_remove_legacy_service_role_provisioning_final.sql`
- `supabase/migrations/20261001013000_enforce_project_scoped_relationships.sql`
- `supabase/migrations/20261001014000_protect_password_state_update.sql`
- `supabase/migrations/20261001015000_align_yemen_business_day_reporting.sql`
- `supabase/migrations/20261001016000_govern_existing_customer_meter_creation.sql`
- `supabase/migrations/20261001017000_restore_authenticated_private_schema_usage_for_invoker_reports.sql`
- `supabase/migrations/20261001018000_fix_payment_recording_locking.sql`
- `supabase/migrations/20261001019000_fix_permission_resolution_parameter_collision.sql`
- `supabase/migrations/20261001150000_fix_profile_update_policy_recursion.sql`
- `supabase/migrations/20261017170000_require_active_project_tenant_for_access.sql`
- `supabase/migrations/20261017180000_preserve_customer_financial_history.sql`
- `supabase/migrations/20261018150000_add_meter_reading_client_capture_id.sql`
- `supabase/migrations/20261024150000_allow_operations_maintenance_profile_role.sql`
- `supabase/migrations/20261024170000_scope_payment_idempotency_replay.sql`
- `supabase/migrations/20261025120000_recover_idempotent_meter_capture_after_deactivation.sql`
- `supabase/migrations/20261025121000_restore_meter_business_date_contract.sql`
- `supabase/migrations/20261025122000_restore_audit_event_id_contract.sql`
- `supabase/migrations/20261025123000_use_tenant_timezone_for_mrx_billing.sql`
- `supabase/migrations/20261025124000_persist_production_reading_ocr_metadata.sql`
- `supabase/migrations/20261025125000_reconcile_subtenant_onboarding_claim_rpc.sql`
- `supabase/migrations/20261025130000_protect_invoice_customer_history.sql`
- `supabase/migrations/20261026120000_align_four_operational_role_invariant.sql`
- `supabase/migrations/20261026150000_revoke_client_execute_on_private_trigger_routines.sql`
- `supabase/migrations/20261027100000_revoke_service_role_customer_household_history.sql`
- `supabase/migrations/20261027120000_revoke_api_role_maintain_privileges.sql`
- `supabase/migrations/20261027130000_align_reference_admin_rls_helper.sql`
- `supabase/migrations/20261128160000_durable_interruption_evidence_upload_intents.sql`
- `supabase/migrations/20261128170000_enforce_intent_finalization_in_interruption_rpc.sql`
- `supabase/migrations/20261128180000_harden_intent_expiry_and_upload_gate.sql`
- `supabase/migrations/20261128190000_resolve_current_storage_object_metadata.sql`
- `supabase/migrations/20261128200000_add_claimed_staged_evidence_cleanup_rpc.sql`
- `supabase/migrations/20261128210000_preserve_cleanup_reference_conflict_state.sql`
- `supabase/migrations/20261128220000_make_cleanup_claim_retry_idempotent.sql`
- `supabase/migrations/20261128230000_add_owned_evidence_intent_lookup.sql`
- `supabase/migrations/20261128240000_recheck_references_at_storage_delete.sql`
- `supabase/migrations/20261128250000_block_multiversion_staged_cleanup.sql`
- `supabase/migrations/20261128260000_preserve_intent_audit_without_operational_delete_fks.sql`
- `supabase/migrations/20261128270000_revalidate_interruption_before_staged_upload.sql`
- `supabase/migrations/20261128280000_revoke_service_role_interruption_lifecycle_rpc_execution.sql`
- `supabase/migrations/20261129001000_fix_operational_numbering_record_dispatch.sql`
- `supabase/migrations/20261130120000_projects_select_authorization_kernel.sql`
- `supabase/migrations/20261130130000_profiles_select_authorization_kernel.sql`
- `supabase/migrations/20261201120000_a3_rls_migration_apply_and_verify.sql`
- `supabase/migrations/20261201130000_grant_legacy_helpers_transitional.sql`
- `supabase/migrations/20261204100000_wp01_water_balance_availability_and_observation_time.sql`
- `supabase/migrations/20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql`
- `supabase/migrations/20261205120000_wp06_payment_role_permission_alignment.sql`
- `supabase/migrations/20261205183000_wp07_tenant_metadata_select_rls.sql`
- `supabase/migrations/20261206182000_login_claim_schema_resolution_01.sql`
- `supabase/migrations/20261206190000_tenant_email_reservations.sql`
- `supabase/migrations/20261206193000_email_acceptance_boundaries.sql`
- `supabase/migrations/20261207001000_fix_handle_new_user_metadata_guard.sql`
- `supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql`
- `supabase/migrations/20261207210000_section6_project_period_closure.sql`
- `supabase/migrations/20261207223000_g7_security_hardening.sql`
- `supabase/migrations/20261208090000_g8_root_cause_remediation.sql`
- `supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql`
- `supabase/migrations/20261208180000_g8_contract_gap_closure.sql`
- `supabase/migrations/20261208200000_g8_reliability_and_accuracy.sql`
- `supabase/migrations/20261208213000_g8_tanks_iwa_invoice_pdf.sql`
- `supabase/migrations/20261209120000_wave2_infrastructure.sql`
- `supabase/migrations/20261209140000_wave3_billing_and_period_governance.sql`
- `supabase/migrations/20261209160000_wave4_supervisory_reporting.sql`
- `supabase/migrations/20261211010000_ops_fix_01_manual_work_order_authorization.sql`
- `supabase/migrations/20261211011000_ops_fix_02_work_order_assignee_identity.sql`
- `supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql`
- `supabase/migrations/20261211012500_ops_fix_05a_metrics_error_priority.sql`
- `supabase/migrations/20261215_radical_financial_continuity.sql`
- `supabase/migrations/20261216_invoice_cycle_fix.sql`
- `supabase/migrations/20261217010000_wp_sync_01_work_order_and_manifest.sql`
- `supabase/migrations/20261217020000_wp_sec_01_security_definer_and_duty_separation.sql`
- `supabase/migrations/20261217030000_wp_closure_and_baseline_governance.sql`
- `supabase/migrations/20261217040000_wp_metrics_offline_and_final_acceptance.sql`
- `supabase/migrations/20261220_platform_admin_d012_alignment.sql`
- `supabase/migrations/20261221000000_wp_deep_01_02_reporting_integrity.sql`
- `supabase/migrations/20261221001000_wp_deep_governed_reporting_snapshots.sql`

## 5. Prod-only list (189)

| version | name |
| --- | --- |
| 20260924191021 | api_privilege_hardening |
| 20260924191025 | rls_and_query_plan_hardening |
| 20260924192155 | lock_down_internal_auth_helpers |
| 20260924192232 | tighten_security_definer_search_path |
| 20260924192316 | lock_down_public_default_privileges |
| 20260924193943 | auth_provisioning_hardening |
| 20260924194019 | auth_provisioning_hardening_020 |
| 20260924194117 | tenant_policy_runtime_fix_021 |
| 20260924194157 | audit_writer_022 |
| 20260924194332 | audit_fk_immutability_023 |
| 20260924200401 | 024_critical_table_privilege_minimization |
| 20260924213814 | 025_mrx_meter_identity_verification |
| 20260924214229 | drop_legacy_mrx_capture_signature |
| 20260925134447 | mrx_idempotency_authorization_order_027 |
| 20260925134538 | restrict_postgis_estimatedextent_rpc_surface_028 |
| 20260925134551 | remove_postgis_estimatedextent_public_execute_028_fix |
| 20260925142316 | explicit_anon_rpc_hardening_029 |
| 20260925143834 | 030_subscriber_single_page_data_model |
| 20260925144036 | 031_meter_identity_and_active_link_integrity |
| 20260925150650 | hierarchical_tenant_governance |
| 20260925154833 | meter_readings_storage |
| 20260925185152 | govern_profile_roles |
| 20260925201000 | service_interruptions_governance |
| 20260925201333 | service_interruptions_audit_timestamps |
| 20260925201955 | enforce_subtenant_operational_roles |
| 20260925202453 | 032_service_interruptions_fk_indexes_and_profiles_rls_initplan |
| 20260925204608 | lock_down_security_definer_function_execution |
| 20260925204732 | harden_profile_role_immutability_for_clients |
| 20260925204926 | lock_down_mizan_has_permission_execution |
| 20260925205337 | critical_table_privilege_minimization_033 |
| 20260925211241 | enforce_operational_rpc_write_boundaries |
| 20260925212008 | 034_lock_operational_billing_rpc_execution |
| 20260925212307 | 035_enforce_update_write_boundaries |
| 20260925212821 | rural_water_authority_main_tenant |
| 20260925212824 | service_interruptions_audit |
| 20260925212832 | lock_down_security_definer_function_execution |
| 20260925212837 | harden_profile_role_immutability_for_clients |
| 20260925212840 | lock_down_mizan_permission_helper_execution |
| 20260925212843 | critical_table_privilege_minimization |
| 20260925212845 | refactor_projects_update_authorization_kernel |
| 20260925212859 | lock_down_legacy_auth_helpers |
| 20260925212902 | lock_profile_provisioning_to_control_plane |
| 20260925212905 | lock_legacy_subtenant_rpc_to_control_plane |
| 20260925212922 | enforce_operational_rpc_write_boundaries |
| 20260925212955 | lock_down_postgis_estimatedextent_execution |
| 20260925214158 | lock_down_exposed_security_definer_rpc |
| 20260925222144 | 20260925222100_revoke_postgis_catalog_dml_surface |
| 20260926150954 | 20260926190000_production_operational_numbering_kernel |
| 20260926151209 | 20260926193000_auto_work_order_from_fault |
| 20260926151233 | 20260926193500_fix_operational_numbering_trigger_dispatch |
| 20260926151718 | lock_down_postgis_estimatedextent_execute_final |
| 20260926152316 | lock_down_private_trigger_helpers_execute |
| 20260926161504 | fix_invoice_reading_baseline |
| 20260926161627 | bind_invoice_to_mrx_reading |
| 20260926161641 | bind_invoice_to_mrx_reading |
| 20260926163619 | harden_postgis_estimatedextent |
| 20260926164025 | harden_postgis_catalog_and_index_integrity |
| 20260926170628 | lock_postgis_client_surface |
| 20260926171655 | remove_legacy_invoice_overload_20260926200000 |
| 20260926172130 | finalize_invoice_source_and_tariff_write_boundary_20260926210000 |
| 20260926172628 | 20260926213000_invoice_uses_governed_tariff_engine |
| 20260926180910 | 20260926233000_secure_subtenant_provisioning_without_service_role |
| 20260926181010 | 20260926234500_finalize_subtenant_user_claim_flow |
| 20260926181141 | 20260926235500_complete_subtenant_project_baseline_provisioning |
| 20260926181230 | 20260927000500_preserve_project_manager_role_identity |
| 20260927190248 | fix_profiles_self_read_for_authenticated_users |
| 20260927190409 | restore_profiles_authenticated_select_grant |
| 20260927203014 | fix_subtenant_provision_extension_qualification |
| 20260927225124 | lock_down_postgis_api_surface |
| 20260928131226 | 20260928050000_restore_authenticated_rls_helper_privileges |
| 20260928134659 | 20260928062000_unified_subscriber_maintenance_workflows |
| 20260928134902 | 20260928063000_automatic_interruption_numbering |
| 20260928135219 | 20260928064000_fix_unified_meter_creation_flag |
| 20260928135631 | 20260928060000_unify_customer_meter_and_maintenance_records |
| 20260928135835 | 20260928060200_automate_interruption_and_asset_numbering |
| 20260928143526 | 20260928180000_field_collection_billing_hardening |
| 20260928143810 | 20260928183000_meter_identity_constraints |
| 20260928143907 | 20260928184500_remove_manual_invoice_rpc_access |
| 20260928143923 | 20260928190000_billing_maintenance_fk_indexes |
| 20260928144348 | 20260928193000_revoke_postgis_client_surface |
| 20260928144402 | 20260928194000_revoke_postgis_public_grants |
| 20260928145109 | 20260928200000_restore_private_schema_boundary |
| 20260928151529 | 20260928195000_enable_field_billing_realtime |
| 20260928154451 | fair_variable_period_billing_20260928 |
| 20260928154457 | fair_variable_period_billing_20260928_v2 |
| 20260928154607 | allow_recorded_reading_invoice_binding_20260928 |
| 20260928154647 | billing_integrity_followup_20260928 |
| 20260928161917 | root_security_write_boundaries_20260928 |
| 20260928161956 | revoke_postgis_catalog_client_grants_20260928 |
| 20260928162105 | revoke_legacy_financial_rpcs_20260928 |
| 20260928162200 | production_fk_indexes_20260928 |
| 20260928162453 | remove_duplicate_indexes_and_profile_policy_20260928 |
| 20260928162503 | index_private_foreign_keys_20260928 |
| 20260929142208 | meter_reading_quality_engine_20260929020000 |
| 20260929142236 | meter_reading_quality_review_workflow_20260929023000 |
| 20260929143405 | meter_readings_quality_reviewed_by_index_20260929030000 |
| 20260929145247 | 20260929160000_lock_postgis_client_surface_parity |
| 20260929145409 | 20260929160500_explicit_postgis_client_grants_lockdown |
| 20260929180957 | governed_tariff_creation |
| 20260929203258 | water_production_measurement_kernel |
| 20260929203318 | water_production_measurement_rpc |
| 20260929203348 | four_operational_roles_provisioning |
| 20260929203554 | water_production_evidence_storage |
| 20260929203800 | water_production_authorization_hardening |
| 20260929204037 | central_governance_fourth_operational_role_scope |
| 20260929210049 | remove_service_role_language_from_profile_trigger |
| 20260929211752 | revoke_anon_postgis_estimatedextent |
| 20260929212100 | revoke_postgis_estimatedextent_client_execution |
| 20260929215432 | remove_public_structural_privileges_final |
| 20260929215435 | remove_legacy_service_role_provisioning_final |
| 20260929215439 | revoke_postgis_extent_client_execution_final |
| 20260929221323 | lock_maintenance_rpc_public_execution |
| 20260930130330 | governed_operational_reporting |
| 20260930135345 | lock_mizan_security_definer_rpc_execution |
| 20260930144738 | production_operational_governance_final |
| 20260930144951 | production_operational_governance_meter_derivation |
| 20260930145036 | production_operational_governance_asset_write_boundary |
| 20260930145201 | retire_legacy_service_interruption_rpc_paths |
| 20260930145620 | production_performance_foreign_key_indexes |
| 20260930145941 | retire_legacy_operational_rpc_paths |
| 20260930152617 | retire_legacy_operational_rpc_paths_live |
| 20260930153848 | fix_interruption_evidence_phase_and_server_timestamp |
| 20260930154051 | lock_interruption_evidence_to_maintenance_execution |
| 20260930155105 | harden_interruption_evidence_storage_boundary |
| 20260930155933 | revoke_service_role_operational_reporting |
| 20260930174012 | harden_production_measurement_capture_authority |
| 20260930174030 | harden_interruption_evidence_function |
| 20260930174118 | harden_interruption_evidence_grants |
| 20260930174318 | harden_postgis_metadata_dml_boundary |
| 20260930174339 | align_operational_reporting_and_water_balance_semantics |
| 20260930174644 | enforce_production_meter_physical_identity |
| 20260930195012 | 20260930210000_harden_production_measurement_capture_authority |
| 20260930195019 | 20260930210100_harden_interruption_evidence_function |
| 20260930195026 | 20260930210200_harden_interruption_evidence_grants |
| 20260930195029 | 20260930210300_fix_water_balance_semantics |
| 20260930195034 | 20260930210400_harden_postgis_metadata_dml_boundary |
| 20260930195037 | 20260930210500_enforce_production_meter_physical_identity |
| 20260930195041 | 20260930210600_align_four_operational_role_slots |
| 20260930195045 | 20260930210700_govern_ai_log_write_path |
| 20260930232502 | 20261001013000_enforce_project_scoped_relationships |
| 20260930232506 | 20261001014000_protect_password_state_update |
| 20260930232511 | 20261001015000_align_yemen_business_day_reporting |
| 20260930232515 | 20261001016000_govern_existing_customer_meter_creation |
| 20260930234622 | 20261001017000_restore_authenticated_private_schema_usage_for_invoker_reports |
| 20261001131826 | 20261001019000_fix_permission_resolution_parameter_collision |
| 20261001144224 | 20261001018000_fix_payment_recording_locking |
| 20261001152927 | 20261001150000_fix_profile_update_policy_recursion |
| 20261025185250 | recover_idempotent_meter_capture_after_deactivation |
| 20261025185310 | restore_meter_business_date_contract |
| 20261025185317 | restore_audit_event_id_contract |
| 20261025185429 | use_tenant_timezone_for_mrx_billing |
| 20261025185514 | persist_production_reading_ocr_metadata |
| 20261025185526 | reconcile_subtenant_onboarding_claim_rpc |
| 20261025185532 | protect_invoice_customer_history |
| 20261025185628 | allow_operations_maintenance_profile_role |
| 20261026183644 | align_four_operational_role_invariant_20261026120000 |
| 20261026194339 | revoke_client_execute_on_private_trigger_routines |
| 20261026220523 | revoke_service_role_customer_household_history_20261027 |
| 20261027200209 | 20261027120000_revoke_api_role_maintain_privileges |
| 20261027200222 | 20261027130000_align_reference_admin_rls_helper |
| 20261205143507 | 20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite |
| 20261205210154 | 20261205120000_wp06_payment_role_permission_alignment |
| 20261205212104 | 20261205183000_wp07_tenant_metadata_select_rls |
| 20261206191026 | 20261206182000_login_claim_schema_resolution_01 |
| 20261206211718 | 20261206190000_tenant_email_reservations |
| 20261206211727 | 20261207001000_fix_handle_new_user_metadata_guard |
| 20261207165728 | a3_rls_compatibility_apply_and_verify |
| 20261207174402 | section6_project_period_closure |
| 20261207185627 | g7_security_hardening |
| 20261208140013 | g8_production_baseline_sync_and_remediation |
| 20261208145916 | g8_contract_gap_closure |
| 20261208194012 | g8_reliability_and_accuracy |
| 20261208202932 | g8_tanks_iwa_invoice_pdf |
| 20261209193932 | 20261209120000_wave2_infrastructure |
| 20261209200747 | 20261209140000_wave3_billing_and_period_governance |
| 20261209200802 | 20261209160000_wave4_supervisory_reporting |
| 20261211223148 | ops_fix_01_manual_work_order_authorization |
| 20261211223456 | ops_fix_02_work_order_assignee_identity |
| 20261211223720 | ops_fix_05_operational_report_authorization |
| 20261211224128 | ops_fix_05a_metrics_error_priority |
| 20261212203738 | 20261215_radical_financial_continuity |
| 20261212204203 | 20261216_invoice_cycle_fix |
| 20261214143918 | 20261217010000_wp_sync_01_work_order_and_manifest |
| 20261214143939 | 20261217020000_wp_sec_01_security_definer_and_duty_separation |
| 20261214144000 | 20261217030000_wp_closure_and_baseline_governance |
| 20261214144022 | 20261217040000_wp_metrics_offline_and_final_acceptance |
| 20261214194349 | 20261220_platform_admin_d012_alignment |
| 20261215175030 | 20261221000000_wp_deep_01_02_reporting_integrity |
| 20261215175038 | 20261221001000_wp_deep_governed_reporting_snapshots |

## 6. Matched list (18)

| version | repo path | production name |
| --- | --- | --- |
| 20260925212815 | supabase/migrations/20260925212815_enforce_subtenant_operational_roles.sql | enforce_subtenant_operational_roles |
| 20260925212818 | supabase/migrations/20260925212818_lock_down_sequence_counters.sql | lock_down_sequence_counters |
| 20260925213502 | supabase/migrations/20260925213502_bootstrap_security_kernel.sql | bootstrap_security_kernel |
| 20260926153906 | supabase/migrations/20260926153906_payment_approval_workflow.sql | payment_approval_workflow |
| 20260926154628 | supabase/migrations/20260926154628_root_harden_invoice_issuance.sql | root_harden_invoice_issuance |
| 20260926162649 | supabase/migrations/20260926162649_tariff_engine_integrity.sql | tariff_engine_integrity |
| 20260927200752 | supabase/migrations/20260927200752_fix_password_change_profile_completion.sql | fix_password_change_profile_completion |
| 20260927205223 | supabase/migrations/20260927205223_automate_subtenant_user_provisioning.sql | automate_subtenant_user_provisioning |
| 20260927205349 | supabase/migrations/20260927205349_fix_automatic_subtenant_profile_role_assignment.sql | fix_automatic_subtenant_profile_role_assignment |
| 20260927215459 | supabase/migrations/20260927215459_central_governance_user_administration.sql | central_governance_user_administration |
| 20260929205750 | supabase/migrations/20260929205750_remove_service_role_user_provisioning.sql | remove_service_role_user_provisioning |
| 20260929221120 | supabase/migrations/20260929221120_harden_maintenance_workflow_rpcs.sql | harden_maintenance_workflow_rpcs |
| 20260929221219 | supabase/migrations/20260929221219_add_governed_service_interruption_creation.sql | add_governed_service_interruption_creation |
| 20260930123211 | supabase/migrations/20260930123211_production_maintenance_lifecycle_final.sql | production_maintenance_lifecycle_final |
| 20260930123455 | supabase/migrations/20260930123455_maintenance_monthly_accounting_correction.sql | maintenance_monthly_accounting_correction |
| 20260930125751 | supabase/migrations/20260930125751_move_btree_gist_to_extensions_schema.sql | move_btree_gist_to_extensions_schema |
| 20261021130304 | supabase/migrations/20261021130304_enable_rls_on_private_operational_tables.sql | enable_rls_on_private_operational_tables |
| 20261206143244 | supabase/migrations/20261206143244_fix_claim_prevent_rebinding.sql | 20261206090000_fix_claim_prevent_rebinding |

## 7. Other findings

### Name NULL (0)
None.

### Non-NULL exact-name differences (1)
| version | repo suffix | production name |
| --- | --- | --- |
| 20261206143244 | fix_claim_prevent_rebinding | 20261206090000_fix_claim_prevent_rebinding |

### Invalid filename or non-SQL (0)
None (`[]`).

### External migration paths (0)
None (`[]`).

### Numeric prefix not 14 digits (3) — observation, not automatically invalid under stated grammar
- `supabase/migrations/20261215_radical_financial_continuity.sql`
- `supabase/migrations/20261216_invoice_cycle_fix.sql`
- `supabase/migrations/20261220_platform_admin_d012_alignment.sql`

## 8. Contract disposition

**§11.1: PARTIAL. Exact overall conformance: 49/76 = 1225/19%.** Owner rule: CONFORMANT only if Repo-only, Prod-only, Duplicates and Invalid/Non-SQL all equal zero; otherwise PARTIAL. No other clause reclassified. Version-set discrepancies are verified findings, not proof of missing execution or schema drift. Semantic schema drift: UNVERIFIED. No migration repair; no SQL changes; no merge, PR or manual deployment. Protected boundaries untouched by this operation.

Pre-write recheck: main SHA matched; exact target branch absent from branch-search result. Post-commit comparison and main recheck to be reported separately as live verification after commit, not claimed in advance.
