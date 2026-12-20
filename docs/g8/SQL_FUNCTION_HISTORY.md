# §10.3 declaration history and §3.6 public function review

Regenerate with `python3 scripts/ci/audit-function-history.py` from the repository root (pglast 8.9). Locations are relative to `supabase/migrations/`.

202 migration files, 351 CREATE / CREATE OR REPLACE declarations, 164 distinct input signatures, 24 ALTER / DROP actions.
- SET search_path TO '' — 325
- SET search_path TO 'pg_catalog', 'public' — 20
- SET search_path TO 'public' — 6

Each row is the declaration at that line, including replaced, retired and deferred SQL.
Signatures normalize timestamp with time zone to timestamptz.
EMPTY concerns the declared path only. The qualified column lists review candidates
from PostgreSQL tokens in bodies (relation positions, row types and calls). A no flag
result means no candidate in that scan. It does not certify casts, operator lookup,
dynamic SQL, every nested reference or the installed catalog. PostgreSQL built-ins
use implicit pg_catalog. Bare digest/gen_random_bytes are extension calls to review.
Current grants, production installation and live behavior are NOT VERIFIED.

| function | file:line | search_path | qualified | status |
|---|---|---|---|---|
| public.is_super_admin() | 20260922131354_002_auth_and_project_isolation.sql:52 | SET search_path TO 'public' | no flag | PATH REVIEW |
| public.get_user_project_id() | 20260922131354_002_auth_and_project_isolation.sql:65 | SET search_path TO 'public' | no flag | PATH REVIEW |
| public.handle_new_user() | 20260922131354_002_auth_and_project_isolation.sql:100 | SET search_path TO 'public' | no flag | PATH REVIEW |
| public.next_seq_number(text) | 20260923124051_003_sequences.sql:39 | SET search_path TO 'public' | no flag | PATH REVIEW |
| public.next_project_seq_number(text, uuid) | 20260923143121_004_project_sequences.sql:45 | SET search_path TO 'public' | no flag | PATH REVIEW |
| private.mizan_user_tenant_id() | 20260925213502_bootstrap_security_kernel.sql:4 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_user_role() | 20260925213502_bootstrap_security_kernel.sql:8 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_is_platform_admin() | 20260925213502_bootstrap_security_kernel.sql:19 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_has_permission(text) | 20260925213502_bootstrap_security_kernel.sql:23 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_access_project(uuid) | 20260925213502_bootstrap_security_kernel.sql:30 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_write_project(uuid, text, text) | 20260925213502_bootstrap_security_kernel.sql:40 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_touch_updated_at() | 20260925213502_bootstrap_security_kernel.sql:66 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_write_audit(uuid, text, text, uuid, jsonb, jsonb, text, text) | 20260925213502_bootstrap_security_kernel.sql:70 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_audit_row_change() | 20260925213502_bootstrap_security_kernel.sql:83 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_block_audit_mutation() | 20260925213502_bootstrap_security_kernel.sql:95 | SET search_path TO '' | no flag | EMPTY |
| public.is_super_admin() | 20260925213502_bootstrap_security_kernel.sql:99 | SET search_path TO 'public' | no flag | PATH REVIEW |
| public.mizan_create_invoice(uuid, uuid, uuid, numeric, date, date) | 20260925214200_reconstruct_governed_database_objects.sql:31 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_payment(uuid, numeric, text, text, text) | 20260925214200_reconstruct_governed_database_objects.sql:104 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_capture_meter_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text) | 20260925214200_reconstruct_governed_database_objects.sql:154 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_subtenant(text, text, text) | 20260925214200_reconstruct_governed_database_objects.sql:242 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_write_project(uuid, text, text) | 20260925235900_service_interruptions_governance.sql:55 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_touch_updated_at() | 20260926001000_service_interruptions_audit.sql:1 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_invoice(uuid, uuid, uuid, numeric, date, date) | 20260926010000_enforce_operational_rpc_write_boundaries.sql:5 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_payment(uuid, numeric, text, text, text) | 20260926010000_enforce_operational_rpc_write_boundaries.sql:28 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_capture_meter_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text) | 20260926010000_enforce_operational_rpc_write_boundaries.sql:48 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_payment(uuid, numeric, text, text, text) | 20260926153906_payment_approval_workflow.sql:48 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_review_payment(uuid, text, text) | 20260926153906_payment_approval_workflow.sql:200 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_invoice(uuid, uuid, uuid, date, date) | 20260926154628_root_harden_invoice_issuance.sql:2 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_bind_invoice_source_reading() | 20260926162000_bind_invoice_to_mrx_reading.sql:10 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_sync_meter_after_invoice() | 20260926162000_bind_invoice_to_mrx_reading.sql:34 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_calculate_consumption_fee(uuid, numeric) | 20260926162649_tariff_engine_integrity.sql:16 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_invoice(uuid, uuid, uuid, date, date) | 20260926162649_tariff_engine_integrity.sql:38 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_invoice(uuid, uuid, uuid, date, date) | 20260926170000_fix_invoice_reading_baseline.sql:6 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_work_order(uuid, text, text, text, text, date, uuid, uuid, uuid, uuid) | 20260926180000_maintenance_work_order_governance.sql:2 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_update_work_order_status(uuid, text) | 20260926180000_maintenance_work_order_governance.sql:53 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_next_project_code(uuid, text, text) | 20260926190000_production_operational_numbering_kernel.sql:3 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_assign_operational_number() | 20260926190000_production_operational_numbering_kernel.sql:31 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_fault_to_work_order() | 20260926193000_auto_work_order_from_fault.sql:1 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_assign_well_number() | 20260926193500_fix_operational_numbering_trigger_dispatch.sql:16 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_assign_pump_number() | 20260926193500_fix_operational_numbering_trigger_dispatch.sql:17 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_assign_tank_number() | 20260926193500_fix_operational_numbering_trigger_dispatch.sql:18 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_assign_asset_number() | 20260926193500_fix_operational_numbering_trigger_dispatch.sql:19 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_assign_customer_number() | 20260926193500_fix_operational_numbering_trigger_dispatch.sql:20 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_assign_meter_number() | 20260926193500_fix_operational_numbering_trigger_dispatch.sql:21 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_assign_fault_number() | 20260926193500_fix_operational_numbering_trigger_dispatch.sql:22 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_assign_work_order_number() | 20260926193500_fix_operational_numbering_trigger_dispatch.sql:23 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_assign_field_task_number() | 20260926193500_fix_operational_numbering_trigger_dispatch.sql:24 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_assign_invoice_number() | 20260926193500_fix_operational_numbering_trigger_dispatch.sql:25 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_create_invoice(uuid, uuid, uuid, date, date) | 20260926210000_finalize_invoice_source_and_tariff_write_boundary.sql:5 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_invoice(uuid, uuid, uuid, date, date) | 20260926213000_invoice_uses_governed_tariff_engine.sql:2 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_write_project(uuid, text, text) | 20260926230000_establish_central_governance_role_model.sql:63 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_subtenant(text, text, text) | 20260926230000_establish_central_governance_role_model.sql:145 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_provision_subtenant(text, text, text, text, text, text, numeric, text, jsonb) | 20260926233000_secure_subtenant_provisioning_without_service_role.sql:28 | SET search_path TO '' | digest, gen_random_bytes | EMPTY / REVIEW |
| public.handle_new_user() | 20260926233000_secure_subtenant_provisioning_without_service_role.sql:190 | SET search_path TO '' | digest | EMPTY / REVIEW |
| private.mizan_user_role() | 20260927000500_preserve_project_manager_role_identity.sql:1 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_clear_must_change_password(uuid) | 20260927200752_fix_password_change_profile_completion.sql:1 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_complete_password_change() | 20260927200752_fix_password_change_profile_completion.sql:21 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_provision_subtenant_auto(uuid, text, text, text, text, text, text, numeric, text, text, integer, numeric, numeric, text, date, uuid, jsonb) | 20260927205223_automate_subtenant_user_provisioning.sql:1 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_provision_subtenant_auto(uuid, text, text, text, text, text, text, numeric, text, text, integer, numeric, numeric, text, date, uuid, jsonb) | 20260927205349_fix_automatic_subtenant_profile_role_assignment.sql:3 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_manage_project_user(uuid) | 20260927215459_central_governance_user_administration.sql:40 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_customer_with_meter(uuid, text, text, text, text, text, integer, date, text, text, text, integer, text) | 20260928060000_unify_customer_meter_intake.sql:5 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_mark_work_order_memo_issued(uuid) | 20260928060100_maintenance_memo_lifecycle.sql:6 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_assign_operational_number() | 20260928060200_automate_interruption_and_asset_numbering.sql:1 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| private.mizan_issue_invoice_for_reading(uuid, date, date) | 20260928180000_field_collection_billing_hardening.sql:19 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_invoice(uuid, uuid, uuid, date, date) | 20260928180000_field_collection_billing_hardening.sql:108 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_capture_meter_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text) | 20260928180000_field_collection_billing_hardening.sql:128 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_payment(uuid, numeric, text, text, text, uuid) | 20260928180000_field_collection_billing_hardening.sql:217 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_household_history_sync() | 20260928210000_fair_variable_period_billing.sql:48 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_household_members_for_date(uuid, date) | 20260928210000_fair_variable_period_billing.sql:147 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_calculate_consumption_fee_for_period(uuid, numeric, integer) | 20260928210000_fair_variable_period_billing.sql:170 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_issue_invoice_for_reading(uuid, date, date) | 20260928210000_fair_variable_period_billing.sql:249 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_capture_meter_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text) | 20260928210000_fair_variable_period_billing.sql:586 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_invoice(uuid, uuid, uuid, date, date) | 20260928210000_fair_variable_period_billing.sql:730 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_bind_invoice_source_reading() | 20260928211000_allow_recorded_reading_invoice_binding.sql:4 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_capture_meter_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text) | 20260928212000_billing_integrity_followup.sql:8 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_write_project(uuid, text, text) | 20260928223000_root_security_write_boundaries.sql:8 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_customer_with_meter(uuid, text, text, text, text, text, integer, text, text, text, integer, text) | 20260929003000_automatic_customer_meter_link_date.sql:7 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_assess_meter_reading_quality() | 20260929020000_meter_reading_quality_engine.sql:13 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_sync_meter_reading_quality_review_status() | 20260929023000_meter_reading_quality_review_workflow.sql:23 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_review_meter_reading(uuid, text, text) | 20260929023000_meter_reading_quality_review_workflow.sql:62 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_tariff_with_tiers(uuid, text, text, numeric, numeric, numeric, integer, jsonb) | 20260929182000_governed_tariff_creation.sql:2 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_list_project_users(uuid) | 20260929205750_remove_service_role_user_provisioning.sql:9 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_manage_project_user_profile(uuid, text, text, boolean) | 20260929205750_remove_service_role_user_provisioning.sql:54 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_validate_profile_role_change() | 20260929210000_remove_service_role_language_from_profile_trigger.sql:1 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_report_fault(uuid, text, text, text, uuid, uuid, uuid) | 20260929221120_harden_maintenance_workflow_rpcs.sql:1 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_update_fault_status(uuid, text, text) | 20260929221120_harden_maintenance_workflow_rpcs.sql:18 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_work_order(uuid, text, text, text, text, date, uuid, uuid, uuid, uuid) | 20260929221120_harden_maintenance_workflow_rpcs.sql:39 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_update_work_order_status(uuid, text, text) | 20260929221120_harden_maintenance_workflow_rpcs.sql:59 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_update_service_interruption_status(uuid, text, text) | 20260929221120_harden_maintenance_workflow_rpcs.sql:79 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_report_service_interruption(uuid, text, text, text, text, text, timestamptz, integer, numeric) | 20260929221219_add_governed_service_interruption_creation.sql:1 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_validate_production_measurement_scope() | 20260929230500_water_production_measurement_rpc.sql:1 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_register_water_production_meter(uuid, uuid, uuid, text, text, numeric, date, text) | 20260929230500_water_production_measurement_rpc.sql:17 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_water_production_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, text) | 20260929230500_water_production_measurement_rpc.sql:33 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_start_pump_operation_cycle(uuid, uuid, timestamptz, text) | 20260929230500_water_production_measurement_rpc.sql:49 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_stop_pump_operation_cycle(uuid, uuid, timestamptz, text) | 20260929230500_water_production_measurement_rpc.sql:64 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_provision_subtenant(text, text, text, text, text, text, numeric, text, text, integer, numeric, numeric, text, date, uuid, jsonb) | 20260929231000_four_operational_roles_provisioning.sql:4 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_provision_subtenant_auto(uuid, text, text, text, text, text, text, numeric, text, text, integer, numeric, numeric, text, date, uuid, jsonb) | 20260929231000_four_operational_roles_provisioning.sql:36 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_water_production_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, text) | 20260929232000_water_production_authorization_hardening.sql:3 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_manage_project_user(uuid) | 20260929232500_central_governance_fourth_operational_role_scope.sql:1 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_fault_to_work_order() | 20260930123211_production_maintenance_lifecycle_final.sql:4 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_assign_work_order(uuid, text, date) | 20260930123211_production_maintenance_lifecycle_final.sql:31 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_work_order_execution(uuid, numeric, text, numeric, text) | 20260930123211_production_maintenance_lifecycle_final.sql:51 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_close_work_order(uuid, text) | 20260930123211_production_maintenance_lifecycle_final.sql:72 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_update_work_order_status(uuid, text, text) | 20260930123211_production_maintenance_lifecycle_final.sql:92 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_update_fault_status(uuid, text, text) | 20260930123211_production_maintenance_lifecycle_final.sql:111 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_monthly_maintenance_report(uuid, date) | 20260930123211_production_maintenance_lifecycle_final.sql:133 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_close_work_order(uuid, text) | 20260930123455_maintenance_monthly_accounting_correction.sql:6 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_monthly_maintenance_report(uuid, date) | 20260930123455_maintenance_monthly_accounting_correction.sql:26 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operational_report(uuid, date, date) | 20260930150000_governed_operational_reporting.sql:1 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_report_fault_with_impact(uuid, text, text, text, uuid, uuid, uuid, boolean, text, timestamptz, text, text, text, uuid, numeric) | 20260930173000_production_operational_governance_final.sql:60 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text) | 20260930173000_production_operational_governance_final.sql:103 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_restore_service_interruption(uuid, uuid, numeric) | 20260930173000_production_operational_governance_final.sql:127 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_maintenance_report(uuid, date, date) | 20260930173000_production_operational_governance_final.sql:160 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_register_asset(uuid, text, text, text, text, text, text, text, numeric, numeric, date, date) | 20260930173000_production_operational_governance_final.sql:191 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text) | 20260930174500_production_operational_governance_meter_derivation.sql:4 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_report_fault_with_impact(uuid, text, text, text, uuid, uuid, uuid, boolean, text, timestamptz, text, text, text, uuid, numeric) | 20260930174500_production_operational_governance_meter_derivation.sql:32 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text) | 20260930190000_fix_interruption_evidence_phase_and_server_timestamp.sql:1 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text) | 20260930190500_lock_interruption_evidence_to_maintenance_execution.sql:1 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_water_production_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, text, text, numeric, text) | 20260930210000_harden_production_measurement_capture_authority.sql:3 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text, text, numeric, text) | 20260930210100_harden_interruption_evidence_function.sql:3 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operational_report(uuid, date, date) | 20260930210300_fix_water_balance_semantics.sql:17 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_register_water_production_meter(uuid, uuid, uuid, text, text, numeric, date, text) | 20260930210500_enforce_production_meter_physical_identity.sql:3 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_log_ai_interaction(uuid, text, text, text, boolean, text) | 20260930210700_govern_ai_log_write_path.sql:2 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operational_report(uuid, date, date) | 20261001015000_align_yemen_business_day_reporting.sql:30 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_maintenance_report(uuid, date, date) | 20261001015000_align_yemen_business_day_reporting.sql:76 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_add_meter_to_customer(uuid, uuid, text, text, integer, text) | 20261001016000_govern_existing_customer_meter_creation.sql:3 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_payment(uuid, numeric, text, text, text, uuid) | 20261001018000_fix_payment_recording_locking.sql:3 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_has_permission(text) | 20261001019000_fix_permission_resolution_parameter_collision.sql:7 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_user_project_id() | 20261001150000_fix_profile_update_policy_recursion.sql:3 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_user_must_change_password() | 20261001150000_fix_profile_update_policy_recursion.sql:13 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_access_project(uuid) | 20261017170000_require_active_project_tenant_for_access.sql:3 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_payment(uuid, numeric, text, text, text, uuid) | 20261024170000_scope_payment_idempotency_replay.sql:4 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_capture_meter_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text) | 20261025120000_recover_idempotent_meter_capture_after_deactivation.sql:4 | SET search_path TO '' | no flag | EMPTY |
| public.set_meter_reading_business_date() | 20261025121000_restore_meter_business_date_contract.sql:7 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_capture_meter_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text) | 20261025123000_use_tenant_timezone_for_mrx_billing.sql:4 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_issue_invoice_for_reading(uuid, date, date) | 20261025123000_use_tenant_timezone_for_mrx_billing.sql:163 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_water_production_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, text, text, numeric, text) | 20261025124000_persist_production_reading_ocr_metadata.sql:23 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_claim_subtenant_user_slot(text) | 20261025125000_reconcile_subtenant_onboarding_claim_rpc.sql:7 | SET search_path TO '' | digest | EMPTY / REVIEW |
| private.mizan_interruption_evidence_upload_allowed(text) | 20261128160000_durable_interruption_evidence_upload_intents.sql:68 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_cleanup_allowed(text) | 20261128160000_durable_interruption_evidence_upload_intents.sql:88 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_interruption_evidence_upload_intent(uuid, text, uuid, bigint, text, numeric, text, numeric, text, numeric, numeric, numeric) | 20261128160000_durable_interruption_evidence_upload_intents.sql:157 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_mark_interruption_evidence_upload_started(uuid) | 20261128160000_durable_interruption_evidence_upload_intents.sql:286 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_get_pending_interruption_evidence_upload(uuid, text) | 20261128160000_durable_interruption_evidence_upload_intents.sql:326 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_cancel_interruption_evidence_upload_intent(uuid) | 20261128160000_durable_interruption_evidence_upload_intents.sql:379 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_finalize_interruption_evidence_upload_intent(uuid) | 20261128160000_durable_interruption_evidence_upload_intents.sql:415 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_commit_interruption_evidence_intent() | 20261128160000_durable_interruption_evidence_upload_intents.sql:524 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text, text, numeric, text) | 20261128170000_enforce_intent_finalization_in_interruption_rpc.sql:5 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_commit_interruption_evidence_intent() | 20261128170000_enforce_intent_finalization_in_interruption_rpc.sql:126 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_upload_allowed(text) | 20261128180000_harden_intent_expiry_and_upload_gate.sql:4 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_get_pending_interruption_evidence_upload(uuid, text) | 20261128180000_harden_intent_expiry_and_upload_gate.sql:24 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text, text, numeric, text) | 20261128180000_harden_intent_expiry_and_upload_gate.sql:78 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_object_metadata(text) | 20261128190000_resolve_current_storage_object_metadata.sql:4 | SET search_path TO '' | dynamic SQL | EMPTY / REVIEW |
| public.mizan_get_pending_interruption_evidence_upload(uuid, text) | 20261128190000_resolve_current_storage_object_metadata.sql:44 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_finalize_interruption_evidence_upload_intent(uuid) | 20261128190000_resolve_current_storage_object_metadata.sql:94 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text, text, numeric, text) | 20261128190000_resolve_current_storage_object_metadata.sql:199 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_commit_interruption_evidence_intent() | 20261128190000_resolve_current_storage_object_metadata.sql:317 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_claim_interruption_evidence_upload_cleanup(uuid) | 20261128200000_add_claimed_staged_evidence_cleanup_rpc.sql:5 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_complete_interruption_evidence_upload_cleanup(uuid, uuid) | 20261128200000_add_claimed_staged_evidence_cleanup_rpc.sql:84 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_fail_interruption_evidence_upload_cleanup(uuid, uuid, text) | 20261128200000_add_claimed_staged_evidence_cleanup_rpc.sql:148 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_complete_interruption_evidence_upload_cleanup(uuid, uuid) | 20261128210000_preserve_cleanup_reference_conflict_state.sql:4 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_claim_interruption_evidence_upload_cleanup(uuid) | 20261128220000_make_cleanup_claim_retry_idempotent.sql:2 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_get_interruption_evidence_upload_intent(uuid) | 20261128230000_add_owned_evidence_intent_lookup.sql:4 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_cleanup_allowed(text) | 20261128240000_recheck_references_at_storage_delete.sql:4 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_object_version_count(text) | 20261128250000_block_multiversion_staged_cleanup.sql:4 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_cleanup_allowed(text) | 20261128250000_block_multiversion_staged_cleanup.sql:19 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_claim_interruption_evidence_upload_cleanup(uuid) | 20261128250000_block_multiversion_staged_cleanup.sql:46 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_upload_allowed(text) | 20261128270000_revalidate_interruption_before_staged_upload.sql:4 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_assign_operational_number() | 20261129001000_fix_operational_numbering_record_dispatch.sql:6 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_operational_report(uuid, date, date) | 20261204100000_wp01_water_balance_availability_and_observation_time.sql:39 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_validate_production_observation_time() | 20261204100000_wp01_water_balance_availability_and_observation_time.sql:106 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_validate_production_cycle_observation_order() | 20261204100000_wp01_water_balance_availability_and_observation_time.sql:125 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_claim_subtenant_user_slot(text) | 20261206143244_fix_claim_prevent_rebinding.sql:2 | SET search_path TO '' | digest | EMPTY / REVIEW |
| public.mizan_claim_subtenant_user_slot(text) | 20261206182000_login_claim_schema_resolution_01.sql:1 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_refresh_email(text, boolean) | 20261206190000_tenant_email_reservations.sql:21 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_slot_email_changed() | 20261206190000_tenant_email_reservations.sql:120 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_profile_email_changed() | 20261206190000_tenant_email_reservations.sql:149 | SET search_path TO '' | no flag | EMPTY |
| public.handle_new_user() | 20261206190000_tenant_email_reservations.sql:169 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_auth_email_changed() | 20261206190000_tenant_email_reservations.sql:194 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_slot_project_scope(uuid) | 20261206190000_tenant_email_reservations.sql:244 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_expire_slots(uuid, text, text) | 20261206190000_tenant_email_reservations.sql:265 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_create_slot(uuid, uuid, text, text, text, uuid) | 20261206190000_tenant_email_reservations.sql:280 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_issue_subtenant_user_slot(uuid, text, text, text) | 20261206190000_tenant_email_reservations.sql:321 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_revoke_subtenant_user_slot(uuid, uuid) | 20261206190000_tenant_email_reservations.sql:331 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_reissue_subtenant_user_slot(uuid, uuid) | 20261206190000_tenant_email_reservations.sql:354 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_list_subtenant_user_slots(uuid) | 20261206190000_tenant_email_reservations.sql:374 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_provision_subtenant(text, text, text, text, text, text, numeric, text, text, integer, numeric, numeric, text, date, uuid, jsonb) | 20261206190000_tenant_email_reservations.sql:400 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_provision_subtenant(text, text, text, text, text, text, numeric, text, jsonb) | 20261206190000_tenant_email_reservations.sql:437 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_before_auth_user_created(jsonb) | 20261206193000_email_acceptance_boundaries.sql:6 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_auth_email_changed() | 20261206193000_email_acceptance_boundaries.sql:30 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_list_subtenant_user_slots(uuid) | 20261206193000_email_acceptance_boundaries.sql:78 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_restricted_signup_role(jsonb, jsonb) | 20261207001000_fix_handle_new_user_metadata_guard.sql:4 | SET search_path TO '' | no flag | EMPTY |
| public.handle_new_user() | 20261207001000_fix_handle_new_user_metadata_guard.sql:17 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_before_auth_user_created(jsonb) | 20261207001000_fix_handle_new_user_metadata_guard.sql:40 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_reject_period_closure_mutation() | 20261207210000_section6_project_period_closure.sql:28 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_close_project_period(uuid, date, date) | 20261207210000_section6_project_period_closure.sql:40 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| public.mizan_get_project_period_closure(uuid, date) | 20261207210000_section6_project_period_closure.sql:148 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| private.mizan_can_access_project(uuid) | 20261208090000_g8_root_cause_remediation.sql:3 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_write_project(uuid, text, text) | 20261208090000_g8_root_cause_remediation.sql:35 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_evidence_project_id(text) | 20261208090000_g8_root_cause_remediation.sql:138 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_water_production_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, text, text, numeric, text) | 20261208090000_g8_root_cause_remediation.sql:206 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_start_pump_operation_cycle(uuid, uuid, timestamptz, text) | 20261208090000_g8_root_cause_remediation.sql:236 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_stop_pump_operation_cycle(uuid, uuid, timestamptz, text) | 20261208090000_g8_root_cause_remediation.sql:249 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_current_receivables(uuid) | 20261208090000_g8_root_cause_remediation.sql:304 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operational_report(uuid, date, date) | 20261208090000_g8_root_cause_remediation.sql:324 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_list_project_users(uuid) | 20261208090000_g8_root_cause_remediation.sql:390 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_issue_invoice_for_reading(uuid, date, date) | 20261208090000_g8_root_cause_remediation.sql:438 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_access_project(uuid) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:7 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_write_project(uuid, text, text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:39 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_upload_allowed(text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:210 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_object_version_count(text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:244 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_cleanup_allowed(text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:257 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_interruption_evidence_upload_intent(uuid, text, uuid, bigint, text, numeric, text, numeric, text, numeric, numeric, numeric) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:281 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_mark_interruption_evidence_upload_started(uuid) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:410 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_get_pending_interruption_evidence_upload(uuid, text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:450 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_cancel_interruption_evidence_upload_intent(uuid) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:500 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_finalize_interruption_evidence_upload_intent(uuid) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:536 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_commit_interruption_evidence_intent() | 20261208100000_g8_production_baseline_sync_and_remediation.sql:641 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text, text, numeric, text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:694 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_object_metadata(text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:813 | SET search_path TO '' | dynamic SQL | EMPTY / REVIEW |
| public.mizan_claim_interruption_evidence_upload_cleanup(uuid) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:850 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_complete_interruption_evidence_upload_cleanup(uuid, uuid) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:951 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_fail_interruption_evidence_upload_cleanup(uuid, uuid, text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1015 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_get_interruption_evidence_upload_intent(uuid) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1057 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_evidence_project_id(text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1145 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_water_production_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, text, text, numeric, text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1219 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_start_pump_operation_cycle(uuid, uuid, timestamptz, text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1249 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_stop_pump_operation_cycle(uuid, uuid, timestamptz, text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1262 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_current_receivables(uuid) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1317 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operational_report(uuid, date, date) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1337 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_list_project_users(uuid) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1403 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_issue_invoice_for_reading(uuid, date, date) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1451 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_validate_production_observation_time() | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1822 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_validate_production_cycle_observation_order() | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1841 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_guard_committed_interruption_intent() | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1888 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_guard_accepted_production_evidence() | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1905 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_reject_evidence_truncate() | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1933 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_payment(uuid, numeric, text, text, text, uuid) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1969 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_water_production_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, text, text, numeric, text) | 20261208180000_g8_contract_gap_closure.sql:24 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text, text, numeric, text) | 20261208180000_g8_contract_gap_closure.sql:61 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operational_report(uuid, date, date) | 20261208180000_g8_contract_gap_closure.sql:178 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_calculate_consumption_fee_for_period(uuid, numeric, integer) | 20261208200000_g8_reliability_and_accuracy.sql:4 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_issue_invoice_for_reading(uuid, date, date) | 20261208200000_g8_reliability_and_accuracy.sql:76 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operational_report(uuid, date, date) | 20261208200000_g8_reliability_and_accuracy.sql:425 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_guard_measured_tank_level() | 20261208213000_g8_tanks_iwa_invoice_pdf.sql:29 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_tank_level_reading(uuid, uuid, timestamptz, uuid, numeric, numeric, text) | 20261208213000_g8_tanks_iwa_invoice_pdf.sql:46 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_list_tank_level_readings(uuid, uuid, integer, timestamptz) | 20261208213000_g8_tanks_iwa_invoice_pdf.sql:106 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_tank_storage_delta(uuid, timestamptz, timestamptz) | 20261208213000_g8_tanks_iwa_invoice_pdf.sql:126 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_guard_print_identity_snapshot() | 20261208213000_g8_tanks_iwa_invoice_pdf.sql:154 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_invoice_tier_snapshot(uuid, numeric, integer, integer) | 20261208213000_g8_tanks_iwa_invoice_pdf.sql:169 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operational_report(uuid, date, date) | 20261208213000_g8_tanks_iwa_invoice_pdf.sql:226 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_issue_invoice_for_reading(uuid, date, date) | 20261208213000_g8_tanks_iwa_invoice_pdf.sql:306 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_next_project_code(uuid, text, text) | 20261209120000_wave2_infrastructure.sql:3 | SET search_path TO 'pg_catalog', 'public' | dynamic SQL | PATH REVIEW / REVIEW |
| public.mizan_register_water_production_meter(uuid, uuid, uuid, text, text, numeric, date, text) | 20261209120000_wave2_infrastructure.sql:51 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_payment(uuid, numeric, text, text, text, uuid) | 20261209120000_wave2_infrastructure.sql:75 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_targeted_work_order(uuid, text, text, text, text, date, uuid, text, uuid) | 20261209120000_wave2_infrastructure.sql:274 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_issue_invoice_for_reading(uuid, date, date) | 20261209140000_wave3_billing_and_period_governance.sql:4 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_guard_invoice_calculation_snapshot() | 20261209140000_wave3_billing_and_period_governance.sql:390 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_review_payment(uuid, text, text) | 20261209140000_wave3_billing_and_period_governance.sql:412 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_assert_billing_date_open(uuid, timestamptz) | 20261209140000_wave3_billing_and_period_governance.sql:563 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_guard_closed_billing_period() | 20261209140000_wave3_billing_and_period_governance.sql:584 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_guard_pending_period_receipts() | 20261209140000_wave3_billing_and_period_governance.sql:637 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_central_supervisory_report(date, date, uuid, uuid) | 20261209160000_wave4_supervisory_reporting.sql:30 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operations_dashboard(uuid, date, date) | 20261209160000_wave4_supervisory_reporting.sql:87 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_provision_taiz_subtenant(text, text, text, text, text, text, numeric, text, text, integer, numeric, text, date, uuid, jsonb) | 20261209160000_wave4_supervisory_reporting.sql:103 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_billed_consumption(uuid, date, date) | 20261209160000_wave4_supervisory_reporting.sql:129 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_central_admin_activity(uuid) | 20261209160000_wave4_supervisory_reporting.sql:143 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_work_order(uuid, text, text, text, text, date, uuid, uuid, uuid, uuid) | 20261211010000_ops_fix_01_manual_work_order_authorization.sql:3 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_targeted_work_order(uuid, text, text, text, text, date, uuid, text, uuid) | 20261211010000_ops_fix_01_manual_work_order_authorization.sql:81 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_assign_work_order(uuid, text, date) | 20261211011000_ops_fix_02_work_order_assignee_identity.sql:26 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_assign_work_order(uuid, uuid, date) | 20261211011000_ops_fix_02_work_order_assignee_identity.sql:41 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_work_order_execution(uuid, numeric, text, numeric, text) | 20261211011000_ops_fix_02_work_order_assignee_identity.sql:122 | SET search_path TO '' | no flag | EMPTY |
| private._mizan_operational_metrics(uuid, date, date) | 20261211012000_ops_fix_05_operational_report_authorization.sql:3 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operations_dashboard(uuid, date, date) | 20261211012000_ops_fix_05_operational_report_authorization.sql:74 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operational_report(uuid, date, date) | 20261211012000_ops_fix_05_operational_report_authorization.sql:96 | SET search_path TO '' | no flag | EMPTY |
| private._mizan_operational_metrics(uuid, date, date) | 20261211012500_ops_fix_05a_metrics_error_priority.sql:3 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_sync_meter_reading_quality_review_status() | 20261215_radical_financial_continuity.sql:13 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_bind_invoice_source_reading() | 20261215_radical_financial_continuity.sql:48 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_sync_meter_after_invoice() | 20261215_radical_financial_continuity.sql:90 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_bill_reviewed_reading() | 20261215_radical_financial_continuity.sql:106 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_capture_meter_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text) | 20261215_radical_financial_continuity.sql:126 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_review_meter_reading(uuid, text, text) | 20261215_radical_financial_continuity.sql:287 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_guard_payment_invoice() | 20261215_radical_financial_continuity.sql:367 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_payment(uuid, numeric, text, text, text, uuid) | 20261215_radical_financial_continuity.sql:396 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_guard_pending_readings(uuid, date, date) | 20261216_invoice_cycle_fix.sql:7 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_receivables_as_of_date(uuid, uuid, date) | 20261216_invoice_cycle_fix.sql:30 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_previous_billable_reading(uuid, uuid, timestamptz) | 20261216_invoice_cycle_fix.sql:62 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_meter_opening_value(uuid, uuid) | 20261216_invoice_cycle_fix.sql:80 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_guard_reading_chain() | 20261216_invoice_cycle_fix.sql:96 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_close_project_period(uuid, date, date) | 20261216_invoice_cycle_fix.sql:130 | SET search_path TO 'pg_catalog', 'public' | no flag | PATH REVIEW |
| private.mizan_issue_invoice_for_reading(uuid, date, date) | 20261216_invoice_cycle_fix.sql:249 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_capture_meter_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text) | 20261216_invoice_cycle_fix.sql:630 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_targeted_work_order(uuid, text, text, text, text, date, uuid, text, uuid) | 20261217010000_wp_sync_01_work_order_and_manifest.sql:3 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_require_project_manager(text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:90 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_access_project(uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:118 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_can_write_project(uuid, text, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:150 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_cleanup_allowed(text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:248 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_interruption_evidence_object_metadata(text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:272 | SET search_path TO '' | dynamic SQL | EMPTY / REVIEW |
| public.mizan_assign_work_order(uuid, text, date) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:308 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_assign_work_order(uuid, uuid, date) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:322 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_cancel_interruption_evidence_upload_intent(uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:393 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text, text, numeric, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:433 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_central_admin_activity(uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:551 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_claim_interruption_evidence_upload_cleanup(uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:586 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_close_work_order(uuid, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:692 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_complete_interruption_evidence_upload_cleanup(uuid, uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:715 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_interruption_evidence_upload_intent(uuid, text, uuid, bigint, text, numeric, text, numeric, text, numeric, numeric, numeric) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:778 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_targeted_work_order(uuid, text, text, text, text, date, uuid, text, uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:895 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_work_order(uuid, text, text, text, text, date, uuid, uuid, uuid, uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:944 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_fail_interruption_evidence_upload_cleanup(uuid, uuid, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1005 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_finalize_interruption_evidence_upload_intent(uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1045 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_log_ai_interaction(uuid, text, text, text, boolean, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1156 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_mark_interruption_evidence_upload_started(uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1204 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_work_order_execution(uuid, numeric, text, numeric, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1248 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_restore_service_interruption(uuid, uuid, numeric) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1347 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_review_payment(uuid, text, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1387 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_review_meter_reading(uuid, text, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1538 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_period_end_receivables(uuid, date) | 20261217030000_wp_closure_and_baseline_governance.sql:6 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_authorize_period_close(uuid) | 20261217030000_wp_closure_and_baseline_governance.sql:32 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_check_period_closure_readiness(uuid, date, date) | 20261217030000_wp_closure_and_baseline_governance.sql:45 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_check_period_closure_readiness(uuid, date) | 20261217030000_wp_closure_and_baseline_governance.sql:96 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_close_project_period(uuid, date, date) | 20261217030000_wp_closure_and_baseline_governance.sql:104 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_get_project_period_closure(uuid, date) | 20261217030000_wp_closure_and_baseline_governance.sql:221 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_issue_invoice_for_reading(uuid, date, date) | 20261217030000_wp_closure_and_baseline_governance.sql:256 | SET search_path TO '' | no flag | EMPTY |
| public.mrx_capture_meter_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text) | 20261217030000_wp_closure_and_baseline_governance.sql:642 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_bill_reviewed_reading() | 20261217030000_wp_closure_and_baseline_governance.sql:783 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_restore_service_interruption(uuid, uuid, numeric) | 20261217030000_wp_closure_and_baseline_governance.sql:825 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_guard_fault_restoration(uuid, uuid) | 20261217030000_wp_closure_and_baseline_governance.sql:872 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_close_work_order(uuid, text) | 20261217030000_wp_closure_and_baseline_governance.sql:901 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operational_report(uuid, date, date) | 20261217040000_wp_metrics_offline_and_final_acceptance.sql:5 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_central_supervisory_report(date, date, uuid, uuid) | 20261217040000_wp_metrics_offline_and_final_acceptance.sql:137 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_signal_completed_cycle() | 20261217040000_wp_metrics_offline_and_final_acceptance.sql:234 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_work_order(uuid, text, text, text, text, date, uuid, uuid, uuid, uuid) | 20261220_platform_admin_d012_alignment.sql:7 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_create_targeted_work_order(uuid, text, text, text, text, date, uuid, text, uuid) | 20261220_platform_admin_d012_alignment.sql:68 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_assign_work_order(uuid, uuid, date) | 20261220_platform_admin_d012_alignment.sql:117 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_record_work_order_execution(uuid, numeric, text, numeric, text) | 20261220_platform_admin_d012_alignment.sql:188 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_maintenance_report(uuid, date, date) | 20261221000000_wp_deep_01_02_reporting_integrity.sql:8 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operational_report(uuid, date, date) | 20261221000000_wp_deep_01_02_reporting_integrity.sql:55 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_central_supervisory_report(date, date, uuid, uuid) | 20261221000000_wp_deep_01_02_reporting_integrity.sql:189 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_reporting_meter_coverage(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:7 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_operational_report(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:48 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_maintenance_report(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:194 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_live_report_snapshot(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:242 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_close_project_period(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:303 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_get_project_period_closure(uuid, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:418 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_get_certified_report(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:454 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_governed_report(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:497 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_list_reporting_cycles(uuid) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:514 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_central_supervisory_report(date, date, uuid, uuid) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:546 | SET search_path TO '' | no flag | EMPTY |
| public.mizan_toggle_customer_status(uuid, uuid, text) | 20261221001001_g8_p1_ticket_06_expand_customers_governed_rpc.sql:78 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_signal_dashboard_change() | 20261221001003_cc03_realtime_dashboard_signals.sql:21 | SET search_path TO '' | no flag | EMPTY |
| private.mizan_reject_period_closure_mutation() | 20261221001004_harden_period_closure_mutation_search_path.sql:4 | SET search_path TO '' | no flag | EMPTY |

## Subsequent ALTER and DROP actions

| function | file:line | setting |
|---|---|---|
| public.mizan_create_invoice(uuid, uuid, uuid, numeric, date, date) | 20260926200000_remove_legacy_invoice_overload.sql:3 | DROP |
| public.mizan_create_customer_with_meter(uuid, text, text, text, text, text, integer, date, text, text, text, integer, text) | 20260929003000_automatic_customer_meter_link_date.sql:5 | DROP |
| public.mizan_provision_subtenant_auto(uuid, text, text, text, text, text, text, numeric, text, text, integer, numeric, numeric, text, date, uuid, jsonb) | 20260929205750_remove_service_role_user_provisioning.sql:5 | DROP |
| public.mizan_capture_water_production_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, text) | 20260930210000_harden_production_measurement_capture_authority.sql:1 | DROP |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text) | 20260930210100_harden_interruption_evidence_function.sql:1 | DROP |
| public.mizan_provision_subtenant_auto(uuid, text, text, text, text, text, text, numeric, text, text, integer, numeric, numeric, text, date, uuid, jsonb) | 20260930240000_remove_legacy_service_role_provisioning_final.sql:3 | DROP |
| public.get_user_project_id() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:5 | SET search_path TO '' |
| public.is_super_admin() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:6 | SET search_path TO '' |
| public.mizan_assign_asset_number() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:7 | SET search_path TO '' |
| public.mizan_assign_customer_number() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:8 | SET search_path TO '' |
| public.mizan_assign_fault_number() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:9 | SET search_path TO '' |
| public.mizan_assign_field_task_number() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:10 | SET search_path TO '' |
| public.mizan_assign_invoice_number() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:11 | SET search_path TO '' |
| public.mizan_assign_meter_number() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:12 | SET search_path TO '' |
| public.mizan_assign_operational_number() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:13 | SET search_path TO '' |
| public.mizan_assign_pump_number() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:14 | SET search_path TO '' |
| public.mizan_assign_tank_number() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:15 | SET search_path TO '' |
| public.mizan_assign_well_number() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:16 | SET search_path TO '' |
| public.mizan_assign_work_order_number() | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:17 | SET search_path TO '' |
| public.mizan_close_project_period(uuid, date, date) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:18 | SET search_path TO '' |
| public.mizan_get_project_period_closure(uuid, date) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:19 | SET search_path TO '' |
| public.mizan_next_project_code(uuid, text, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:20 | SET search_path TO '' |
| public.next_project_seq_number(text, uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:21 | SET search_path TO '' |
| public.next_seq_number(text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:22 | SET search_path TO '' |

## Remaining path exceptions after textual CREATE, ALTER and DROP replay


## Public non-trigger candidates by input signature

77 candidates after explicit drops in filename order, including technical and
revoked functions. The ACL column records the last direct top-level statement naming
authenticated. Dynamic, inherited and PUBLIC privileges require catalog checks.
Markers are direct references only. A dash requires inspection of grants,
delegation or function-specific checks. Project access and permission checks alone
do not prove denial. See [the §3.6 review](PLATFORM_ADMIN_REVIEW.md) for interpretation.

| function | file:line | guard references | authenticated |
|---|---|---|---|
| public.get_user_project_id() | 20260922131354_002_auth_and_project_isolation.sql:65 | — | GRANT 20261201130000_grant_legacy_helpers_transitional.sql:11 |
| public.is_super_admin() | 20260925213502_bootstrap_security_kernel.sql:99 | mizan_is_platform_admin | GRANT 20261201130000_grant_legacy_helpers_transitional.sql:10 |
| public.mizan_add_meter_to_customer(uuid, uuid, text, text, integer, text) | 20261001016000_govern_existing_customer_meter_creation.sql:3 | mizan_can_write_project | GRANT 20261001016000_govern_existing_customer_meter_creation.sql:65 |
| public.mizan_assign_work_order(uuid, text, date) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:308 | mizan_is_platform_admin | GRANT 20260930123211_production_maintenance_lifecycle_final.sql:49 |
| public.mizan_assign_work_order(uuid, uuid, date) | 20261220_platform_admin_d012_alignment.sql:117 | mizan_can_access_project, mizan_require_project_manager | GRANT 20261211011000_ops_fix_02_work_order_assignee_identity.sql:120 |
| public.mizan_before_auth_user_created(jsonb) | 20261207001000_fix_handle_new_user_metadata_guard.sql:40 | — | REVOKE 20261207223000_g7_security_hardening.sql:8 |
| public.mizan_billed_consumption(uuid, date, date) | 20261209160000_wave4_supervisory_reporting.sql:129 | mizan_can_access_project, mizan_user_role | GRANT 20261209160000_wave4_supervisory_reporting.sql:141 |
| public.mizan_cancel_interruption_evidence_upload_intent(uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:393 | actor_user_id, mizan_can_access_project | GRANT 20261208100000_g8_production_baseline_sync_and_remediation.sql:1798 |
| public.mizan_capture_interruption_meter_reading(uuid, numeric, timestamptz, text, numeric, numeric, numeric, text, text, text, numeric, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:433 | mizan_can_access_project, mizan_has_permission | GRANT 20261208100000_g8_production_baseline_sync_and_remediation.sql:1812 |
| public.mizan_capture_water_production_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, text, text, numeric, text) | 20261208180000_g8_contract_gap_closure.sql:24 | mizan_can_access_project, mizan_has_permission | GRANT 20261208100000_g8_production_baseline_sync_and_remediation.sql:1820 |
| public.mizan_central_admin_activity(uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:551 | mizan_user_role | GRANT 20261209160000_wave4_supervisory_reporting.sql:173 |
| public.mizan_central_supervisory_report(date, date, uuid, uuid) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:546 | mizan_user_role | GRANT 20261217040000_wp_metrics_offline_and_final_acceptance.sql:218 |
| public.mizan_check_period_closure_readiness(uuid, date) | 20261217030000_wp_closure_and_baseline_governance.sql:96 | — | GRANT 20261217030000_wp_closure_and_baseline_governance.sql:102 |
| public.mizan_check_period_closure_readiness(uuid, date, date) | 20261217030000_wp_closure_and_baseline_governance.sql:45 | mizan_authorize_period_close | GRANT 20261217030000_wp_closure_and_baseline_governance.sql:93 |
| public.mizan_claim_interruption_evidence_upload_cleanup(uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:586 | actor_user_id, mizan_can_access_project, mizan_has_permission | GRANT 20261208100000_g8_production_baseline_sync_and_remediation.sql:1802 |
| public.mizan_claim_subtenant_user_slot(text) | 20261206182000_login_claim_schema_resolution_01.sql:1 | — | GRANT 20261206143244_fix_claim_prevent_rebinding.sql:88 |
| public.mizan_close_project_period(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:303 | mizan_authorize_period_close | GRANT 20261217030000_wp_closure_and_baseline_governance.sql:219 |
| public.mizan_close_work_order(uuid, text) | 20261217030000_wp_closure_and_baseline_governance.sql:901 | mizan_require_project_manager | GRANT 20261217030000_wp_closure_and_baseline_governance.sql:927 |
| public.mizan_complete_interruption_evidence_upload_cleanup(uuid, uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:715 | actor_user_id, mizan_can_access_project, mizan_has_permission | GRANT 20261208100000_g8_production_baseline_sync_and_remediation.sql:1804 |
| public.mizan_complete_password_change() | 20260927200752_fix_password_change_profile_completion.sql:21 | — | GRANT 20260927200752_fix_password_change_profile_completion.sql:31 |
| public.mizan_create_customer_with_meter(uuid, text, text, text, text, text, integer, text, text, text, integer, text) | 20260929003000_automatic_customer_meter_link_date.sql:7 | mizan_can_write_project | GRANT 20260929003000_automatic_customer_meter_link_date.sql:60 |
| public.mizan_create_interruption_evidence_upload_intent(uuid, text, uuid, bigint, text, numeric, text, numeric, text, numeric, numeric, numeric) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:778 | mizan_can_access_project, mizan_has_permission | GRANT 20261208100000_g8_production_baseline_sync_and_remediation.sql:1792 |
| public.mizan_create_invoice(uuid, uuid, uuid, date, date) | 20260928210000_fair_variable_period_billing.sql:730 | mizan_can_write_project | REVOKE 20260928224000_revoke_legacy_financial_rpcs.sql:6 |
| public.mizan_create_subtenant(text, text, text) | 20260926230000_establish_central_governance_role_model.sql:145 | mizan_has_permission, mizan_user_role | REVOKE 20260928035000_finalize_private_authorization_boundary.sql:20 |
| public.mizan_create_targeted_work_order(uuid, text, text, text, text, date, uuid, text, uuid) | 20261220_platform_admin_d012_alignment.sql:68 | mizan_can_write_project, mizan_require_project_manager | GRANT 20261217010000_wp_sync_01_work_order_and_manifest.sql:66 |
| public.mizan_create_tariff_with_tiers(uuid, text, text, numeric, numeric, numeric, integer, jsonb) | 20260929182000_governed_tariff_creation.sql:2 | mizan_can_write_project | GRANT 20260929182000_governed_tariff_creation.sql:160 |
| public.mizan_create_work_order(uuid, text, text, text, text, date, uuid, uuid, uuid, uuid) | 20261220_platform_admin_d012_alignment.sql:7 | mizan_can_write_project, mizan_require_project_manager | GRANT 20260929221300_lock_maintenance_rpc_public_execution.sql:9 |
| public.mizan_fail_interruption_evidence_upload_cleanup(uuid, uuid, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1005 | actor_user_id, mizan_can_access_project, mizan_has_permission | GRANT 20261208100000_g8_production_baseline_sync_and_remediation.sql:1806 |
| public.mizan_finalize_interruption_evidence_upload_intent(uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1045 | actor_user_id, mizan_can_access_project, mizan_has_permission | GRANT 20261208100000_g8_production_baseline_sync_and_remediation.sql:1800 |
| public.mizan_get_certified_report(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:454 | mizan_can_access_project, mizan_has_permission, mizan_user_role | GRANT 20261221001000_wp_deep_governed_reporting_snapshots.sql:495 |
| public.mizan_get_interruption_evidence_upload_intent(uuid) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1057 | actor_user_id, mizan_can_access_project, mizan_has_permission | GRANT 20261208100000_g8_production_baseline_sync_and_remediation.sql:1809 |
| public.mizan_get_pending_interruption_evidence_upload(uuid, text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:450 | actor_user_id, mizan_can_access_project, mizan_has_permission | GRANT 20261208100000_g8_production_baseline_sync_and_remediation.sql:1796 |
| public.mizan_get_project_period_closure(uuid, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:418 | mizan_can_access_project, mizan_has_permission, mizan_user_role | GRANT 20261217030000_wp_closure_and_baseline_governance.sql:254 |
| public.mizan_governed_report(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:497 | mizan_user_role | GRANT 20261221001000_wp_deep_governed_reporting_snapshots.sql:512 |
| public.mizan_issue_subtenant_user_slot(uuid, text, text, text) | 20261206190000_tenant_email_reservations.sql:321 | mizan_slot_project_scope | GRANT 20261206190000_tenant_email_reservations.sql:396 |
| public.mizan_list_project_users(uuid) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1403 | mizan_can_access_project, mizan_has_permission, mizan_user_role | GRANT 20260929205750_remove_service_role_user_provisioning.sql:52 |
| public.mizan_list_reporting_cycles(uuid) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:514 | mizan_can_access_project, mizan_has_permission, mizan_user_role | GRANT 20261221001000_wp_deep_governed_reporting_snapshots.sql:544 |
| public.mizan_list_subtenant_user_slots(uuid) | 20261206193000_email_acceptance_boundaries.sql:78 | mizan_slot_project_scope | GRANT 20261206190000_tenant_email_reservations.sql:396 |
| public.mizan_list_tank_level_readings(uuid, uuid, integer, timestamptz) | 20261208213000_g8_tanks_iwa_invoice_pdf.sql:106 | mizan_can_access_project, mizan_has_permission | GRANT 20261208213000_g8_tanks_iwa_invoice_pdf.sql:150 |
| public.mizan_live_report_snapshot(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:242 | mizan_can_access_project, mizan_has_permission, mizan_user_role | GRANT 20261221001000_wp_deep_governed_reporting_snapshots.sql:301 |
| public.mizan_log_ai_interaction(uuid, text, text, text, boolean, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1156 | mizan_can_access_project, mizan_user_role | GRANT 20260930210700_govern_ai_log_write_path.sql:57 |
| public.mizan_maintenance_report(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:194 | mizan_can_access_project, mizan_user_role | GRANT 20260930200500_revoke_service_role_operational_reporting.sql:3 |
| public.mizan_manage_project_user_profile(uuid, text, text, boolean) | 20260929205750_remove_service_role_user_provisioning.sql:54 | mizan_has_permission, mizan_user_role | GRANT 20260929205750_remove_service_role_user_provisioning.sql:124 |
| public.mizan_mark_interruption_evidence_upload_started(uuid) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1204 | actor_user_id, mizan_can_access_project, mizan_has_permission | GRANT 20261208100000_g8_production_baseline_sync_and_remediation.sql:1794 |
| public.mizan_mark_work_order_memo_issued(uuid) | 20260928060100_maintenance_memo_lifecycle.sql:6 | mizan_can_write_project | GRANT 20260928060100_maintenance_memo_lifecycle.sql:25 |
| public.mizan_monthly_maintenance_report(uuid, date) | 20260930123455_maintenance_monthly_accounting_correction.sql:26 | mizan_can_access_project | REVOKE 20260930182000_retire_legacy_operational_rpc_paths.sql:5 |
| public.mizan_next_project_code(uuid, text, text) | 20261209120000_wave2_infrastructure.sql:3 | — | REVOKE 20260926190000_production_operational_numbering_kernel.sql:28 |
| public.mizan_operational_report(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:48 | mizan_can_access_project, mizan_user_role | GRANT 20261217040000_wp_metrics_offline_and_final_acceptance.sql:135 |
| public.mizan_operations_dashboard(uuid, date, date) | 20261211012000_ops_fix_05_operational_report_authorization.sql:74 | mizan_user_role | GRANT 20261209160000_wave4_supervisory_reporting.sql:101 |
| public.mizan_provision_subtenant(text, text, text, text, text, text, numeric, text, jsonb) | 20261206190000_tenant_email_reservations.sql:437 | — | GRANT 20261207223000_g7_security_hardening.sql:13 |
| public.mizan_provision_subtenant(text, text, text, text, text, text, numeric, text, text, integer, numeric, numeric, text, date, uuid, jsonb) | 20261206190000_tenant_email_reservations.sql:400 | mizan_has_permission, mizan_user_role | GRANT 20260930160000_lock_mizan_security_definer_rpc_execution.sql:35 |
| public.mizan_provision_taiz_subtenant(text, text, text, text, text, text, numeric, text, text, integer, numeric, text, date, uuid, jsonb) | 20261209160000_wave4_supervisory_reporting.sql:103 | mizan_user_role | GRANT 20261209160000_wave4_supervisory_reporting.sql:128 |
| public.mizan_record_payment(uuid, numeric, text, text, text) | 20260926153906_payment_approval_workflow.sql:48 | mizan_can_write_project, mizan_has_permission | REVOKE 20260928224000_revoke_legacy_financial_rpcs.sql:9 |
| public.mizan_record_payment(uuid, numeric, text, text, text, uuid) | 20261215_radical_financial_continuity.sql:396 | mizan_can_write_project, mizan_has_permission | GRANT 20261208100000_g8_production_baseline_sync_and_remediation.sql:2163 |
| public.mizan_record_tank_level_reading(uuid, uuid, timestamptz, uuid, numeric, numeric, text) | 20261208213000_g8_tanks_iwa_invoice_pdf.sql:46 | mizan_can_access_project, mizan_can_write_project, mizan_has_permission | GRANT 20261208213000_g8_tanks_iwa_invoice_pdf.sql:148 |
| public.mizan_record_work_order_execution(uuid, numeric, text, numeric, text) | 20261220_platform_admin_d012_alignment.sql:188 | mizan_can_access_project, mizan_has_permission, mizan_is_platform_admin | GRANT 20260930123211_production_maintenance_lifecycle_final.sql:70 |
| public.mizan_register_asset(uuid, text, text, text, text, text, text, text, numeric, numeric, date, date) | 20260930173000_production_operational_governance_final.sql:191 | mizan_can_write_project | GRANT 20260930173000_production_operational_governance_final.sql:212 |
| public.mizan_register_water_production_meter(uuid, uuid, uuid, text, text, numeric, date, text) | 20261209120000_wave2_infrastructure.sql:51 | mizan_can_access_project, mizan_has_permission, mizan_user_role | GRANT 20260930210500_enforce_production_meter_physical_identity.sql:25 |
| public.mizan_reissue_subtenant_user_slot(uuid, uuid) | 20261206190000_tenant_email_reservations.sql:354 | mizan_slot_project_scope | GRANT 20261206190000_tenant_email_reservations.sql:396 |
| public.mizan_report_fault(uuid, text, text, text, uuid, uuid, uuid) | 20260929221120_harden_maintenance_workflow_rpcs.sql:1 | mizan_can_write_project | REVOKE 20260930182000_retire_legacy_operational_rpc_paths.sql:2 |
| public.mizan_report_fault_with_impact(uuid, text, text, text, uuid, uuid, uuid, boolean, text, timestamptz, text, text, text, uuid, numeric) | 20260930174500_production_operational_governance_meter_derivation.sql:32 | mizan_can_write_project | GRANT 20260930174500_production_operational_governance_meter_derivation.sql:71 |
| public.mizan_report_service_interruption(uuid, text, text, text, text, text, timestamptz, integer, numeric) | 20260929221219_add_governed_service_interruption_creation.sql:1 | mizan_can_write_project | REVOKE 20260930175500_retire_legacy_interruption_rpc_paths.sql:2 |
| public.mizan_reporting_meter_coverage(uuid, date, date) | 20261221001000_wp_deep_governed_reporting_snapshots.sql:7 | mizan_can_access_project, mizan_has_permission, mizan_user_role | GRANT 20261221001000_wp_deep_governed_reporting_snapshots.sql:46 |
| public.mizan_restore_service_interruption(uuid, uuid, numeric) | 20261217030000_wp_closure_and_baseline_governance.sql:825 | mizan_require_project_manager | GRANT 20261217030000_wp_closure_and_baseline_governance.sql:869 |
| public.mizan_review_payment(uuid, text, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1387 | mizan_can_write_project, mizan_has_permission, mizan_is_platform_admin, mizan_require_project_manager, mizan_user_role | GRANT 20260926153906_payment_approval_workflow.sql:350 |
| public.mizan_revoke_subtenant_user_slot(uuid, uuid) | 20261206190000_tenant_email_reservations.sql:331 | mizan_slot_project_scope | GRANT 20261206190000_tenant_email_reservations.sql:396 |
| public.mizan_start_pump_operation_cycle(uuid, uuid, timestamptz, text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1249 | mizan_can_access_project, mizan_has_permission | GRANT 20260930160000_lock_mizan_security_definer_rpc_execution.sql:21 |
| public.mizan_stop_pump_operation_cycle(uuid, uuid, timestamptz, text) | 20261208100000_g8_production_baseline_sync_and_remediation.sql:1262 | mizan_can_access_project, mizan_has_permission | GRANT 20260930160000_lock_mizan_security_definer_rpc_execution.sql:28 |
| public.mizan_toggle_customer_status(uuid, uuid, text) | 20261221001001_g8_p1_ticket_06_expand_customers_governed_rpc.sql:78 | mizan_can_write_project | GRANT 20261221001001_g8_p1_ticket_06_expand_customers_governed_rpc.sql:117 |
| public.mizan_update_fault_status(uuid, text, text) | 20260930123211_production_maintenance_lifecycle_final.sql:111 | mizan_can_write_project, mizan_is_platform_admin, mizan_user_role | REVOKE 20260930182000_retire_legacy_operational_rpc_paths.sql:3 |
| public.mizan_update_service_interruption_status(uuid, text, text) | 20260929221120_harden_maintenance_workflow_rpcs.sql:79 | mizan_can_write_project | REVOKE 20260930175500_retire_legacy_interruption_rpc_paths.sql:3 |
| public.mizan_update_work_order_status(uuid, text) | 20260926180000_maintenance_work_order_governance.sql:53 | mizan_can_write_project | GRANT 20260926180000_maintenance_work_order_governance.sql:78 |
| public.mizan_update_work_order_status(uuid, text, text) | 20260930123211_production_maintenance_lifecycle_final.sql:92 | mizan_can_write_project | REVOKE 20260930182000_retire_legacy_operational_rpc_paths.sql:4 |
| public.mrx_capture_meter_reading(uuid, numeric, timestamptz, text, text, numeric, numeric, numeric, numeric, numeric, text, text, uuid, text) | 20261217030000_wp_closure_and_baseline_governance.sql:642 | mizan_can_write_project, mizan_has_permission | GRANT 20261217030000_wp_closure_and_baseline_governance.sql:781 |
| public.mrx_review_meter_reading(uuid, text, text) | 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:1538 | mizan_can_access_project, mizan_require_project_manager | GRANT 20260929023000_meter_reading_quality_review_workflow.sql:139 |
| public.next_project_seq_number(text, uuid) | 20260923143121_004_project_sequences.sql:45 | — | REVOKE 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:84 |
| public.next_seq_number(text) | 20260923124051_003_sequences.sql:39 | — | REVOKE 20261217020000_wp_sec_01_security_definer_and_duty_separation.sql:85 |
