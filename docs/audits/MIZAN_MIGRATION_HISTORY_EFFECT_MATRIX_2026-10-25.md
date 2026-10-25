# MIZAN AI — Migration History Name/Effect Reconciliation Matrix

**Snapshot:** 2026-10-25  
**Production project:** `dofteozulbjwnzofcfmo`  
**Repository base:** `main`  
**Method:** read-only Supabase migration-ledger retrieval plus GitHub tree inventory. No migration, schema, data, or history mutation was performed.

## Summary

- Production migration-history rows: **164**.
- Repository migration files on `main`: **132**.
- Live rows with one normalized repository filename match: **102**.
- Live rows with multiple normalized filename matches: **0**.
- Live rows with no normalized filename match: **62**.
- Repository files with no normalized live-name match: **41**.
- Latest live ledger row: `20261021130304 — enable_rls_on_private_operational_tables`.

### Normalization rule

For name comparison only, both names are lowercased, punctuation is removed, a leading 14-digit timestamp and optional numeric migration prefix are stripped, and the `.sql` suffix is removed. This is a heuristic for finding candidate pairs; it is not a canonical migration identity.

**Important:** Supabase's migration ledger records version and name, not the historical SQL body. A filename match is not proof that the SQL body was identical, executed successfully, or produced the expected live effect. An unmatched name is not proof that its effect is absent; a differently named migration may have implemented the same effect. No migration may be applied, skipped, deleted, or marked repaired based on this name matrix alone.

## A. Live migration rows mapped to repository candidates

| Live version | Live name | Repository candidate(s) | Name classification |
|---|---|---|---|
| 20260924191021 | api_privilege_hardening | — | NO_NORMALIZED_NAME_MATCH |
| 20260924191025 | rls_and_query_plan_hardening | — | NO_NORMALIZED_NAME_MATCH |
| 20260924192155 | lock_down_internal_auth_helpers | — | NO_NORMALIZED_NAME_MATCH |
| 20260924192232 | tighten_security_definer_search_path | — | NO_NORMALIZED_NAME_MATCH |
| 20260924192316 | lock_down_public_default_privileges | — | NO_NORMALIZED_NAME_MATCH |
| 20260924193943 | auth_provisioning_hardening | — | NO_NORMALIZED_NAME_MATCH |
| 20260924194019 | auth_provisioning_hardening_020 | — | NO_NORMALIZED_NAME_MATCH |
| 20260924194117 | tenant_policy_runtime_fix_021 | — | NO_NORMALIZED_NAME_MATCH |
| 20260924194157 | audit_writer_022 | — | NO_NORMALIZED_NAME_MATCH |
| 20260924194332 | audit_fk_immutability_023 | — | NO_NORMALIZED_NAME_MATCH |
| 20260924200401 | 024_critical_table_privilege_minimization | `20260926005000_critical_table_privilege_minimization.sql` | NAME_MATCH_ONLY |
| 20260924213814 | 025_mrx_meter_identity_verification | — | NO_NORMALIZED_NAME_MATCH |
| 20260924214229 | drop_legacy_mrx_capture_signature | — | NO_NORMALIZED_NAME_MATCH |
| 20260925134447 | mrx_idempotency_authorization_order_027 | — | NO_NORMALIZED_NAME_MATCH |
| 20260925134538 | restrict_postgis_estimatedextent_rpc_surface_028 | — | NO_NORMALIZED_NAME_MATCH |
| 20260925134551 | remove_postgis_estimatedextent_public_execute_028_fix | — | NO_NORMALIZED_NAME_MATCH |
| 20260925142316 | explicit_anon_rpc_hardening_029 | — | NO_NORMALIZED_NAME_MATCH |
| 20260925143834 | 030_subscriber_single_page_data_model | — | NO_NORMALIZED_NAME_MATCH |
| 20260925144036 | 031_meter_identity_and_active_link_integrity | — | NO_NORMALIZED_NAME_MATCH |
| 20260925150650 | hierarchical_tenant_governance | — | NO_NORMALIZED_NAME_MATCH |
| 20260925154833 | meter_readings_storage | `20260925233200_meter_readings_storage.sql` | NAME_MATCH_ONLY |
| 20260925185152 | govern_profile_roles | `20260925233000_govern_profile_roles.sql` | NAME_MATCH_ONLY |
| 20260925201000 | service_interruptions_governance | `20260925235900_service_interruptions_governance.sql` | NAME_MATCH_ONLY |
| 20260925201333 | service_interruptions_audit_timestamps | — | NO_NORMALIZED_NAME_MATCH |
| 20260925201955 | enforce_subtenant_operational_roles | `20260925212815_enforce_subtenant_operational_roles.sql` | NAME_MATCH_ONLY |
| 20260925202453 | 032_service_interruptions_fk_indexes_and_profiles_rls_initplan | — | NO_NORMALIZED_NAME_MATCH |
| 20260925204608 | lock_down_security_definer_function_execution | `20260926002000_lock_down_security_definer_function_execution.sql` | NAME_MATCH_ONLY |
| 20260925204732 | harden_profile_role_immutability_for_clients | `20260926003000_harden_profile_role_immutability_for_clients.sql` | NAME_MATCH_ONLY |
| 20260925204926 | lock_down_mizan_has_permission_execution | — | NO_NORMALIZED_NAME_MATCH |
| 20260925205337 | critical_table_privilege_minimization_033 | — | NO_NORMALIZED_NAME_MATCH |
| 20260925211241 | enforce_operational_rpc_write_boundaries | `20260926010000_enforce_operational_rpc_write_boundaries.sql` | NAME_MATCH_ONLY |
| 20260925212008 | 034_lock_operational_billing_rpc_execution | — | NO_NORMALIZED_NAME_MATCH |
| 20260925212307 | 035_enforce_update_write_boundaries | `20260925214100_enforce_update_write_boundaries.sql` | NAME_MATCH_ONLY |
| 20260925212815 | enforce_subtenant_operational_roles | `20260925212815_enforce_subtenant_operational_roles.sql` | NAME_MATCH_ONLY |
| 20260925212818 | lock_down_sequence_counters | `20260925212818_lock_down_sequence_counters.sql` | NAME_MATCH_ONLY |
| 20260925212821 | rural_water_authority_main_tenant | `20260926000000_rural_water_authority_main_tenant.sql` | NAME_MATCH_ONLY |
| 20260925212824 | service_interruptions_audit | `20260926001000_service_interruptions_audit.sql` | NAME_MATCH_ONLY |
| 20260925212832 | lock_down_security_definer_function_execution | `20260926002000_lock_down_security_definer_function_execution.sql` | NAME_MATCH_ONLY |
| 20260925212837 | harden_profile_role_immutability_for_clients | `20260926003000_harden_profile_role_immutability_for_clients.sql` | NAME_MATCH_ONLY |
| 20260925212840 | lock_down_mizan_permission_helper_execution | `20260926004000_lock_down_mizan_permission_helper_execution.sql` | NAME_MATCH_ONLY |
| 20260925212843 | critical_table_privilege_minimization | `20260926005000_critical_table_privilege_minimization.sql` | NAME_MATCH_ONLY |
| 20260925212845 | refactor_projects_update_authorization_kernel | `20260926006000_refactor_projects_update_authorization_kernel.sql` | NAME_MATCH_ONLY |
| 20260925212859 | lock_down_legacy_auth_helpers | `20260926007000_lock_down_legacy_auth_helpers.sql` | NAME_MATCH_ONLY |
| 20260925212902 | lock_profile_provisioning_to_control_plane | `20260926008000_lock_profile_provisioning_to_control_plane.sql` | NAME_MATCH_ONLY |
| 20260925212905 | lock_legacy_subtenant_rpc_to_control_plane | `20260926009000_lock_legacy_subtenant_rpc_to_control_plane.sql` | NAME_MATCH_ONLY |
| 20260925212922 | enforce_operational_rpc_write_boundaries | `20260926010000_enforce_operational_rpc_write_boundaries.sql` | NAME_MATCH_ONLY |
| 20260925212955 | lock_down_postgis_estimatedextent_execution | — | NO_NORMALIZED_NAME_MATCH |
| 20260925213502 | bootstrap_security_kernel | `20260925213502_bootstrap_security_kernel.sql` | NAME_MATCH_ONLY |
| 20260925214158 | lock_down_exposed_security_definer_rpc | `20260925214300_lock_down_exposed_security_definer_rpc.sql` | NAME_MATCH_ONLY |
| 20260925222144 | 20260925222100_revoke_postgis_catalog_dml_surface | `20260925222100_revoke_postgis_catalog_dml_surface.sql` | NAME_MATCH_ONLY |
| 20260926150954 | 20260926190000_production_operational_numbering_kernel | `20260926190000_production_operational_numbering_kernel.sql` | NAME_MATCH_ONLY |
| 20260926151209 | 20260926193000_auto_work_order_from_fault | `20260926193000_auto_work_order_from_fault.sql` | NAME_MATCH_ONLY |
| 20260926151233 | 20260926193500_fix_operational_numbering_trigger_dispatch | `20260926193500_fix_operational_numbering_trigger_dispatch.sql` | NAME_MATCH_ONLY |
| 20260926151718 | lock_down_postgis_estimatedextent_execute_final | — | NO_NORMALIZED_NAME_MATCH |
| 20260926152316 | lock_down_private_trigger_helpers_execute | — | NO_NORMALIZED_NAME_MATCH |
| 20260926153906 | payment_approval_workflow | `20260926153906_payment_approval_workflow.sql` | NAME_MATCH_ONLY |
| 20260926154628 | root_harden_invoice_issuance | `20260926154628_root_harden_invoice_issuance.sql` | NAME_MATCH_ONLY |
| 20260926161504 | fix_invoice_reading_baseline | `20260926170000_fix_invoice_reading_baseline.sql` | NAME_MATCH_ONLY |
| 20260926161627 | bind_invoice_to_mrx_reading | `20260926162000_bind_invoice_to_mrx_reading.sql` | NAME_MATCH_ONLY |
| 20260926161641 | bind_invoice_to_mrx_reading | `20260926162000_bind_invoice_to_mrx_reading.sql` | NAME_MATCH_ONLY |
| 20260926162649 | tariff_engine_integrity | `20260926162649_tariff_engine_integrity.sql` | NAME_MATCH_ONLY |
| 20260926163619 | harden_postgis_estimatedextent | — | NO_NORMALIZED_NAME_MATCH |
| 20260926164025 | harden_postgis_catalog_and_index_integrity | — | NO_NORMALIZED_NAME_MATCH |
| 20260926170628 | lock_postgis_client_surface | `20260926170800_lock_postgis_client_surface.sql` | NAME_MATCH_ONLY |
| 20260926171655 | remove_legacy_invoice_overload_20260926200000 | — | NO_NORMALIZED_NAME_MATCH |
| 20260926172130 | finalize_invoice_source_and_tariff_write_boundary_20260926210000 | — | NO_NORMALIZED_NAME_MATCH |
| 20260926172628 | 20260926213000_invoice_uses_governed_tariff_engine | `20260926213000_invoice_uses_governed_tariff_engine.sql` | NAME_MATCH_ONLY |
| 20260926180910 | 20260926233000_secure_subtenant_provisioning_without_service_role | `20260926233000_secure_subtenant_provisioning_without_service_role.sql` | NAME_MATCH_ONLY |
| 20260926181010 | 20260926234500_finalize_subtenant_user_claim_flow | — | NO_NORMALIZED_NAME_MATCH |
| 20260926181141 | 20260926235500_complete_subtenant_project_baseline_provisioning | — | NO_NORMALIZED_NAME_MATCH |
| 20260926181230 | 20260927000500_preserve_project_manager_role_identity | `20260927000500_preserve_project_manager_role_identity.sql` | NAME_MATCH_ONLY |
| 20260927190248 | fix_profiles_self_read_for_authenticated_users | — | NO_NORMALIZED_NAME_MATCH |
| 20260927190409 | restore_profiles_authenticated_select_grant | — | NO_NORMALIZED_NAME_MATCH |
| 20260927200752 | fix_password_change_profile_completion | `20260927200752_fix_password_change_profile_completion.sql` | NAME_MATCH_ONLY |
| 20260927203014 | fix_subtenant_provision_extension_qualification | — | NO_NORMALIZED_NAME_MATCH |
| 20260927205223 | automate_subtenant_user_provisioning | `20260927205223_automate_subtenant_user_provisioning.sql` | NAME_MATCH_ONLY |
| 20260927205349 | fix_automatic_subtenant_profile_role_assignment | `20260927205349_fix_automatic_subtenant_profile_role_assignment.sql` | NAME_MATCH_ONLY |
| 20260927215459 | central_governance_user_administration | `20260927215459_central_governance_user_administration.sql` | NAME_MATCH_ONLY |
| 20260927225124 | lock_down_postgis_api_surface | `20260928013000_lock_down_postgis_api_surface.sql` | NAME_MATCH_ONLY |
| 20260928131226 | 20260928050000_restore_authenticated_rls_helper_privileges | `20260928050000_restore_authenticated_rls_helper_privileges.sql` | NAME_MATCH_ONLY |
| 20260928134659 | 20260928062000_unified_subscriber_maintenance_workflows | — | NO_NORMALIZED_NAME_MATCH |
| 20260928134902 | 20260928063000_automatic_interruption_numbering | — | NO_NORMALIZED_NAME_MATCH |
| 20260928135219 | 20260928064000_fix_unified_meter_creation_flag | — | NO_NORMALIZED_NAME_MATCH |
| 20260928135631 | 20260928060000_unify_customer_meter_and_maintenance_records | — | NO_NORMALIZED_NAME_MATCH |
| 20260928135835 | 20260928060200_automate_interruption_and_asset_numbering | `20260928060200_automate_interruption_and_asset_numbering.sql` | NAME_MATCH_ONLY |
| 20260928143526 | 20260928180000_field_collection_billing_hardening | `20260928180000_field_collection_billing_hardening.sql` | NAME_MATCH_ONLY |
| 20260928143810 | 20260928183000_meter_identity_constraints | `20260928183000_meter_identity_constraints.sql` | NAME_MATCH_ONLY |
| 20260928143907 | 20260928184500_remove_manual_invoice_rpc_access | `20260928184500_remove_manual_invoice_rpc_access.sql` | NAME_MATCH_ONLY |
| 20260928143923 | 20260928190000_billing_maintenance_fk_indexes | `20260928190000_billing_maintenance_fk_indexes.sql` | NAME_MATCH_ONLY |
| 20260928144348 | 20260928193000_revoke_postgis_client_surface | `20260928193000_revoke_postgis_client_surface.sql` | NAME_MATCH_ONLY |
| 20260928144402 | 20260928194000_revoke_postgis_public_grants | `20260928194000_revoke_postgis_public_grants.sql` | NAME_MATCH_ONLY |
| 20260928145109 | 20260928200000_restore_private_schema_boundary | `20260928200000_restore_private_schema_boundary.sql` | NAME_MATCH_ONLY |
| 20260928151529 | 20260928195000_enable_field_billing_realtime | `20260928195000_enable_field_billing_realtime.sql` | NAME_MATCH_ONLY |
| 20260928154451 | fair_variable_period_billing_20260928 | — | NO_NORMALIZED_NAME_MATCH |
| 20260928154457 | fair_variable_period_billing_20260928_v2 | — | NO_NORMALIZED_NAME_MATCH |
| 20260928154607 | allow_recorded_reading_invoice_binding_20260928 | — | NO_NORMALIZED_NAME_MATCH |
| 20260928154647 | billing_integrity_followup_20260928 | — | NO_NORMALIZED_NAME_MATCH |
| 20260928161917 | root_security_write_boundaries_20260928 | — | NO_NORMALIZED_NAME_MATCH |
| 20260928161956 | revoke_postgis_catalog_client_grants_20260928 | — | NO_NORMALIZED_NAME_MATCH |
| 20260928162105 | revoke_legacy_financial_rpcs_20260928 | — | NO_NORMALIZED_NAME_MATCH |
| 20260928162200 | production_fk_indexes_20260928 | — | NO_NORMALIZED_NAME_MATCH |
| 20260928162453 | remove_duplicate_indexes_and_profile_policy_20260928 | — | NO_NORMALIZED_NAME_MATCH |
| 20260928162503 | index_private_foreign_keys_20260928 | — | NO_NORMALIZED_NAME_MATCH |
| 20260929142208 | meter_reading_quality_engine_20260929020000 | — | NO_NORMALIZED_NAME_MATCH |
| 20260929142236 | meter_reading_quality_review_workflow_20260929023000 | — | NO_NORMALIZED_NAME_MATCH |
| 20260929143405 | meter_readings_quality_reviewed_by_index_20260929030000 | — | NO_NORMALIZED_NAME_MATCH |
| 20260929145247 | 20260929160000_lock_postgis_client_surface_parity | — | NO_NORMALIZED_NAME_MATCH |
| 20260929145409 | 20260929160500_explicit_postgis_client_grants_lockdown | — | NO_NORMALIZED_NAME_MATCH |
| 20260929180957 | governed_tariff_creation | `20260929182000_governed_tariff_creation.sql` | NAME_MATCH_ONLY |
| 20260929203258 | water_production_measurement_kernel | `20260929230000_water_production_measurement_kernel.sql` | NAME_MATCH_ONLY |
| 20260929203318 | water_production_measurement_rpc | `20260929230500_water_production_measurement_rpc.sql` | NAME_MATCH_ONLY |
| 20260929203348 | four_operational_roles_provisioning | `20260929231000_four_operational_roles_provisioning.sql` | NAME_MATCH_ONLY |
| 20260929203554 | water_production_evidence_storage | `20260929231500_water_production_evidence_storage.sql` | NAME_MATCH_ONLY |
| 20260929203800 | water_production_authorization_hardening | `20260929232000_water_production_authorization_hardening.sql` | NAME_MATCH_ONLY |
| 20260929204037 | central_governance_fourth_operational_role_scope | `20260929232500_central_governance_fourth_operational_role_scope.sql` | NAME_MATCH_ONLY |
| 20260929205750 | remove_service_role_user_provisioning | `20260929205750_remove_service_role_user_provisioning.sql` | NAME_MATCH_ONLY |
| 20260929210049 | remove_service_role_language_from_profile_trigger | `20260929210000_remove_service_role_language_from_profile_trigger.sql` | NAME_MATCH_ONLY |
| 20260929211752 | revoke_anon_postgis_estimatedextent | — | NO_NORMALIZED_NAME_MATCH |
| 20260929212100 | revoke_postgis_estimatedextent_client_execution | `20260930230000_revoke_postgis_estimatedextent_client_execution.sql` | NAME_MATCH_ONLY |
| 20260929215432 | remove_public_structural_privileges_final | — | NO_NORMALIZED_NAME_MATCH |
| 20260929215435 | remove_legacy_service_role_provisioning_final | `20260930240000_remove_legacy_service_role_provisioning_final.sql` | NAME_MATCH_ONLY |
| 20260929215439 | revoke_postgis_extent_client_execution_final | — | NO_NORMALIZED_NAME_MATCH |
| 20260929221120 | harden_maintenance_workflow_rpcs | `20260929221120_harden_maintenance_workflow_rpcs.sql` | NAME_MATCH_ONLY |
| 20260929221219 | add_governed_service_interruption_creation | `20260929221219_add_governed_service_interruption_creation.sql` | NAME_MATCH_ONLY |
| 20260929221323 | lock_maintenance_rpc_public_execution | `20260929221300_lock_maintenance_rpc_public_execution.sql` | NAME_MATCH_ONLY |
| 20260930123211 | production_maintenance_lifecycle_final | `20260930123211_production_maintenance_lifecycle_final.sql` | NAME_MATCH_ONLY |
| 20260930123455 | maintenance_monthly_accounting_correction | `20260930123455_maintenance_monthly_accounting_correction.sql` | NAME_MATCH_ONLY |
| 20260930125751 | move_btree_gist_to_extensions_schema | `20260930125751_move_btree_gist_to_extensions_schema.sql` | NAME_MATCH_ONLY |
| 20260930130330 | governed_operational_reporting | `20260930150000_governed_operational_reporting.sql` | NAME_MATCH_ONLY |
| 20260930135345 | lock_mizan_security_definer_rpc_execution | `20260930160000_lock_mizan_security_definer_rpc_execution.sql` | NAME_MATCH_ONLY |
| 20260930144738 | production_operational_governance_final | `20260930173000_production_operational_governance_final.sql` | NAME_MATCH_ONLY |
| 20260930144951 | production_operational_governance_meter_derivation | `20260930174500_production_operational_governance_meter_derivation.sql` | NAME_MATCH_ONLY |
| 20260930145036 | production_operational_governance_asset_write_boundary | `20260930175000_production_operational_governance_asset_write_boundary.sql` | NAME_MATCH_ONLY |
| 20260930145201 | retire_legacy_service_interruption_rpc_paths | — | NO_NORMALIZED_NAME_MATCH |
| 20260930145620 | production_performance_foreign_key_indexes | `20260930181000_production_performance_foreign_key_indexes.sql` | NAME_MATCH_ONLY |
| 20260930145941 | retire_legacy_operational_rpc_paths | `20260930182000_retire_legacy_operational_rpc_paths.sql` | NAME_MATCH_ONLY |
| 20260930152617 | retire_legacy_operational_rpc_paths_live | — | NO_NORMALIZED_NAME_MATCH |
| 20260930153848 | fix_interruption_evidence_phase_and_server_timestamp | `20260930190000_fix_interruption_evidence_phase_and_server_timestamp.sql` | NAME_MATCH_ONLY |
| 20260930154051 | lock_interruption_evidence_to_maintenance_execution | `20260930190500_lock_interruption_evidence_to_maintenance_execution.sql` | NAME_MATCH_ONLY |
| 20260930155105 | harden_interruption_evidence_storage_boundary | `20260930195500_harden_interruption_evidence_storage_boundary.sql` | NAME_MATCH_ONLY |
| 20260930155933 | revoke_service_role_operational_reporting | `20260930200500_revoke_service_role_operational_reporting.sql` | NAME_MATCH_ONLY |
| 20260930174012 | harden_production_measurement_capture_authority | `20260930210000_harden_production_measurement_capture_authority.sql` | NAME_MATCH_ONLY |
| 20260930174030 | harden_interruption_evidence_function | `20260930210100_harden_interruption_evidence_function.sql` | NAME_MATCH_ONLY |
| 20260930174118 | harden_interruption_evidence_grants | `20260930210200_harden_interruption_evidence_grants.sql` | NAME_MATCH_ONLY |
| 20260930174318 | harden_postgis_metadata_dml_boundary | `20260930210400_harden_postgis_metadata_dml_boundary.sql` | NAME_MATCH_ONLY |
| 20260930174339 | align_operational_reporting_and_water_balance_semantics | — | NO_NORMALIZED_NAME_MATCH |
| 20260930174644 | enforce_production_meter_physical_identity | `20260930210500_enforce_production_meter_physical_identity.sql` | NAME_MATCH_ONLY |
| 20260930195012 | 20260930210000_harden_production_measurement_capture_authority | `20260930210000_harden_production_measurement_capture_authority.sql` | NAME_MATCH_ONLY |
| 20260930195019 | 20260930210100_harden_interruption_evidence_function | `20260930210100_harden_interruption_evidence_function.sql` | NAME_MATCH_ONLY |
| 20260930195026 | 20260930210200_harden_interruption_evidence_grants | `20260930210200_harden_interruption_evidence_grants.sql` | NAME_MATCH_ONLY |
| 20260930195029 | 20260930210300_fix_water_balance_semantics | `20260930210300_fix_water_balance_semantics.sql` | NAME_MATCH_ONLY |
| 20260930195034 | 20260930210400_harden_postgis_metadata_dml_boundary | `20260930210400_harden_postgis_metadata_dml_boundary.sql` | NAME_MATCH_ONLY |
| 20260930195037 | 20260930210500_enforce_production_meter_physical_identity | `20260930210500_enforce_production_meter_physical_identity.sql` | NAME_MATCH_ONLY |
| 20260930195041 | 20260930210600_align_four_operational_role_slots | `20260930210600_align_four_operational_role_slots.sql` | NAME_MATCH_ONLY |
| 20260930195045 | 20260930210700_govern_ai_log_write_path | `20260930210700_govern_ai_log_write_path.sql` | NAME_MATCH_ONLY |
| 20260930232502 | 20261001013000_enforce_project_scoped_relationships | `20261001013000_enforce_project_scoped_relationships.sql` | NAME_MATCH_ONLY |
| 20260930232506 | 20261001014000_protect_password_state_update | `20261001014000_protect_password_state_update.sql` | NAME_MATCH_ONLY |
| 20260930232511 | 20261001015000_align_yemen_business_day_reporting | `20261001015000_align_yemen_business_day_reporting.sql` | NAME_MATCH_ONLY |
| 20260930232515 | 20261001016000_govern_existing_customer_meter_creation | `20261001016000_govern_existing_customer_meter_creation.sql` | NAME_MATCH_ONLY |
| 20260930234622 | 20261001017000_restore_authenticated_private_schema_usage_for_invoker_reports | `20261001017000_restore_authenticated_private_schema_usage_for_invoker_reports.sql` | NAME_MATCH_ONLY |
| 20261001131826 | 20261001019000_fix_permission_resolution_parameter_collision | `20261001019000_fix_permission_resolution_parameter_collision.sql` | NAME_MATCH_ONLY |
| 20261001144224 | 20261001018000_fix_payment_recording_locking | `20261001018000_fix_payment_recording_locking.sql` | NAME_MATCH_ONLY |
| 20261001152927 | 20261001150000_fix_profile_update_policy_recursion | `20261001150000_fix_profile_update_policy_recursion.sql` | NAME_MATCH_ONLY |
| 20261021130304 | enable_rls_on_private_operational_tables | — | NO_NORMALIZED_NAME_MATCH |

## B. Repository files with no normalized live-name match

| Repository migration file | Normalized name | Disposition |
|---|---|---|
| `20260919194212_001_core_schema.sql` | `coreschema` | No normalized live-name match; SQL effect not inferred |
| `20260922131354_002_auth_and_project_isolation.sql` | `authandprojectisolation` | No normalized live-name match; SQL effect not inferred |
| `20260923124051_003_sequences.sql` | `sequences` | No normalized live-name match; SQL effect not inferred |
| `20260923143121_004_project_sequences.sql` | `projectsequences` | No normalized live-name match; SQL effect not inferred |
| `20260925210000_reconcile_platform_admin_role_model.sql` | `reconcileplatformadminrolemodel` | No normalized live-name match; SQL effect not inferred |
| `20260925212500_restore_tenant_hierarchy_prerequisites.sql` | `restoretenanthierarchyprerequisites` | No normalized live-name match; SQL effect not inferred |
| `20260925213200_restore_permission_catalog.sql` | `restorepermissioncatalog` | No normalized live-name match; SQL effect not inferred |
| `20260925214200_reconstruct_governed_database_objects.sql` | `reconstructgoverneddatabaseobjects` | No normalized live-name match; SQL effect not inferred |
| `20260925214250_restore_role_catalog.sql` | `restorerolecatalog` | No normalized live-name match; SQL effect not inferred |
| `20260925214275_restore_permission_catalog.sql` | `restorepermissioncatalog` | No normalized live-name match; SQL effect not inferred |
| `20260926011000_finalize_update_write_boundaries.sql` | `finalizeupdatewriteboundaries` | No normalized live-name match; SQL effect not inferred |
| `20260926180000_maintenance_work_order_governance.sql` | `maintenanceworkordergovernance` | No normalized live-name match; SQL effect not inferred |
| `20260926200000_remove_legacy_invoice_overload.sql` | `removelegacyinvoiceoverload` | No normalized live-name match; SQL effect not inferred |
| `20260926210000_finalize_invoice_source_and_tariff_write_boundary.sql` | `finalizeinvoicesourceandtariffwriteboundary` | No normalized live-name match; SQL effect not inferred |
| `20260926230000_establish_central_governance_role_model.sql` | `establishcentralgovernancerolemodel` | No normalized live-name match; SQL effect not inferred |
| `20260927223000_grant_authenticated_profile_policy_helpers.sql` | `grantauthenticatedprofilepolicyhelpers` | No normalized live-name match; SQL effect not inferred |
| `20260928020000_align_subtenant_operational_role_invariant.sql` | `alignsubtenantoperationalroleinvariant` | No normalized live-name match; SQL effect not inferred |
| `20260928033000_enforce_subtenant_project_profile_tenancy.sql` | `enforcesubtenantprojectprofiletenancy` | No normalized live-name match; SQL effect not inferred |
| `20260928035000_finalize_private_authorization_boundary.sql` | `finalizeprivateauthorizationboundary` | No normalized live-name match; SQL effect not inferred |
| `20260928060000_unify_customer_meter_intake.sql` | `unifycustomermeterintake` | No normalized live-name match; SQL effect not inferred |
| `20260928060100_maintenance_memo_lifecycle.sql` | `maintenancememolifecycle` | No normalized live-name match; SQL effect not inferred |
| `20260928210000_fair_variable_period_billing.sql` | `fairvariableperiodbilling` | No normalized live-name match; SQL effect not inferred |
| `20260928211000_allow_recorded_reading_invoice_binding.sql` | `allowrecordedreadinginvoicebinding` | No normalized live-name match; SQL effect not inferred |
| `20260928212000_billing_integrity_followup.sql` | `billingintegrityfollowup` | No normalized live-name match; SQL effect not inferred |
| `20260928223000_root_security_write_boundaries.sql` | `rootsecuritywriteboundaries` | No normalized live-name match; SQL effect not inferred |
| `20260928223500_revoke_postgis_catalog_client_grants.sql` | `revokepostgiscatalogclientgrants` | No normalized live-name match; SQL effect not inferred |
| `20260928224000_revoke_legacy_financial_rpcs.sql` | `revokelegacyfinancialrpcs` | No normalized live-name match; SQL effect not inferred |
| `20260928230000_production_fk_indexes.sql` | `productionfkindexes` | No normalized live-name match; SQL effect not inferred |
| `20260928231500_remove_duplicate_indexes_and_profile_policy.sql` | `removeduplicateindexesandprofilepolicy` | No normalized live-name match; SQL effect not inferred |
| `20260928232000_index_private_foreign_keys.sql` | `indexprivateforeignkeys` | No normalized live-name match; SQL effect not inferred |
| `20260929003000_automatic_customer_meter_link_date.sql` | `automaticcustomermeterlinkdate` | No normalized live-name match; SQL effect not inferred |
| `20260929010000_repair_audit_logs_user_index.sql` | `repairauditlogsuserindex` | No normalized live-name match; SQL effect not inferred |
| `20260929015000_repair_audit_lineage_columns.sql` | `repairauditlineagecolumns` | No normalized live-name match; SQL effect not inferred |
| `20260929020000_meter_reading_quality_engine.sql` | `meterreadingqualityengine` | No normalized live-name match; SQL effect not inferred |
| `20260929023000_meter_reading_quality_review_workflow.sql` | `meterreadingqualityreviewworkflow` | No normalized live-name match; SQL effect not inferred |
| `20260929030000_meter_readings_quality_reviewed_by_index.sql` | `meterreadingsqualityreviewedbyindex` | No normalized live-name match; SQL effect not inferred |
| `20260930175500_retire_legacy_interruption_rpc_paths.sql` | `retirelegacyinterruptionrpcpaths` | No normalized live-name match; SQL effect not inferred |
| `20260930235000_revoke_public_structural_table_privileges.sql` | `revokepublicstructuraltableprivileges` | No normalized live-name match; SQL effect not inferred |
| `20261017170000_require_active_project_tenant_for_access.sql` | `requireactiveprojecttenantforaccess` | No normalized live-name match; SQL effect not inferred |
| `20261017180000_preserve_customer_financial_history.sql` | `preservecustomerfinancialhistory` | No normalized live-name match; SQL effect not inferred |
| `20261018150000_add_meter_reading_client_capture_id.sql` | `addmeterreadingclientcaptureid` | No normalized live-name match; SQL effect not inferred |

## C. Confirmed live-effect checks (stronger than name matching)

| Requirement/effect | Repository candidate | Live evidence on 2026-10-25 | Disposition |
|---|---|---|---|
| Direct project access must require active project and active child tenant | `20261017170000_require_active_project_tenant_for_access.sql` | `private.mizan_can_access_project(uuid)` direct-tenant branch lacks active project/tenant predicates | **Effect mismatch confirmed**; no migration applied |
| Customer financial history must not cascade-delete with a customer | `20261017180000_preserve_customer_financial_history.sql` | `invoices_customer_id_fkey ON DELETE CASCADE` remains beside project-scoped `NO ACTION` FK | **Effect mismatch confirmed**; no migration applied |
| Production OCR identity/confidence/model must persist | PR #100 migration `20261019150000_persist_production_reading_ocr_metadata.sql` | Live `water_production_readings` lacks all three columns; live capture RPC does not persist `ai_detected_serial_number` | **Effect gap confirmed**; migration remains unmerged |
| Fourth approved operational role must be accepted | PR #105 migration `20261024150000_allow_operations_maintenance_profile_role.sql` | Live `profiles_role_allowed_chk` omits `operations_maintenance`, while `profiles_role_check` includes it | **Constraint inconsistency confirmed**; migration remains unmerged |
| Payment replay must reject changed payload/key reuse | PR #106 migration `20261024170000_scope_payment_idempotency_replay.sql` | Live six-argument payment RPC lacks `PAYMENT_IDEMPOTENCY_KEY_REUSED` and `PAYMENT_REFERENCE_REUSED` guards | **Effect gap confirmed**; migration remains unmerged |
| PostGIS client privilege boundary must be closed | PR #101 PostGIS-related changes | Live extension remains in `public`; all three `st_estimatedextent` overloads remain executable by `anon`, `authenticated`, and `PUBLIC`; `spatial_ref_sys` remains client-readable | **Security blocker remains**; ordinary-role REVOKE is not accepted as a root fix |

## D. Required effect-level reconciliation workflow

1. For each live row and each repository-only file, identify the intended schema/function/policy/constraint/index effect from the repository SQL source and tests.
2. For security- and data-integrity-sensitive effects, compare current live catalog/function definitions with the intended effect, including ownership, ACLs, RLS, policies, constraints, indexes, and trigger/function behavior.
3. Record the classification as one of: `MATCH_CONFIRMED`, `MISMATCH_CONFIRMED`, `NOT_PRESENT_CONFIRMED`, `AMBIGUOUS`, or `NOT_CHECKED`; attach the exact query/test evidence.
4. Resolve duplicate or differently named migrations by effect equivalence, not by rewriting `supabase_migrations.schema_migrations` or replaying historical SQL blindly.
5. Validate the complete clean migration chain in isolated CI and rehearse restoration/rollback before any production operation.
6. Keep production migration application blocked until the project owner approves a precise plan and the backup/restore and rollback gates pass.

## E. Explicit limitations

- This matrix reconciles names and records verified live effects for the six critical items above. It does **not** claim all 164 historical migration effects have been semantically reconciled.
- The migration ledger cannot reconstruct historical SQL bodies.
- No isolated Supabase branch is currently available; a prior branch creation attempt required cost confirmation. No branch or paid resource was created.
- No production writes, DDL, grant changes, migration applications, merges, or deployments occurred during this work.
