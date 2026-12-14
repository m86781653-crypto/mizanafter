# MIZAN AI — Contract Conformance Update / Evidence Closure

**Date:** 2026-12-14 (UTC/Aden)  
**Environment:** Production `dofteozulbjwnzofcfmo`; SELECT and get_advisors only.  
**Repository baseline:** `main @ 0d85c81817bb44092d79dc00b14ec161724a5a91`.  
**Decision:** Evidence collection/reporting completed for the documented scope; CC-01 and CC-04 remain PARTIAL. Institutional G8 delivery remains OPEN. No production DB write, no new migration, no code/config edit.

## 1. Authority and method

- Production Delivery Contract: docs/MIZAN-PRODUCTION-DELIVERY-CONTRACT.md, blob 0de32b61dbfdaaeebedc8af3e2fb0c5a15714b1d, L109–138. Audit IDs below are generated in original report, not official clause numbering changes.
- Master Product Reference v1.0: docs/mizanbaseline/MIZAN_Master_Product_Reference_v1.0.md L244–272 (evidence before claim, isolation, least privilege). Execution Contract: docs/mizanbaseline/MIZAN_Agent_Execution_Contract_v1.0.md L206–218.
- Original matrix: CONTRACT_CONFORMANCE_2026-12-14.md L142–219, L221–239; actual 76 rows recounted; baseline 44 C, 27 P, 3 NC, 2 U. Preserve its unweighted calculation C/76 and unchanged judgments outside new evidence.
- CC_05_COMPLETION_2026-12-14.md L13–37,39–56,58–79: approved closure evidence, no repeated CC-05 SQL or HTTP test. WP_SEC_01_DEFINER_AUDIT.md L5–18,20–40: local 124 definer signatures, not a production snapshot. FINAL_RELEASE_READINESS_REPORT.md L3–5,37–61: local results only, 952 pgTAP/106 Bun/43 Chromium; CC-05 report L10,74 records 964/964 pgTAP as Codex/owner-reported, not rerun. DELIVERY_PACK.md L93: scoped accepted PostGIS constraint; L94–97: backup/restore drill and field acceptance remain separate.
- Current repository tree: 586 entries, non-truncated. Read-only catalog/advisor inventories were exported in this round for complete row-level documentation; no rerun of earlier closed behavioral work. An initial oversized source-scan attempt hit tool call limits; recovered via six disjoint batches. No incomplete index-search result was used to claim source coverage. One local parsing failure recovered without DB side effects.

## 2. Recalculation

| Metric | Before | After | Delta |
| --- | --- | --- | --- |
| CONFORMANT | 44 (57.89%) | 47 (61.84%) | +3 |
| PARTIAL | 27 (35.53%) | 26 (34.21%) | -1 |
| NON-CONFORMANT | 3 (3.95%) | 2 (2.63%) | -1 |
| UNVERIFIED | 2 (2.63%) | 1 (1.32%) | -1 |

**57.89% (44/76) → 61.84% (47/76); +3 clauses, +3.95 percentage points.** This is contract evidence conformance, not product completion, security certification, or institutional acceptance.

### Upgraded clauses (only)

| ID | Before | After | Evidence |
| --- | --- | --- | --- |
| §11.3 | NON-CONFORMANT | CONFORMANT | Baseline D5: CONTRACT_CONFORMANCE_2026-12-14.md:211,633 records four operational roles for each of the two actually active projects; OBS-02 was the third active project under archived tenant. CC_05_COMPLETION_2026-12-14.md:18–20,67–76 verifies archival and zero active projects under archived tenants. Contract current L123–124 explicitly records CC-05 acceptance. |
| §11.7 | UNVERIFIED | CONFORMANT | Current production get_advisors security and performance snapshots reviewed and all findings/dispositions recorded below. Contract L128 requires review, not zero findings. Outstanding notices remain open. |
| §12.2 | PARTIAL | CONFORMANT | CC_05_COMPLETION_2026-12-14.md:5–6,39–56,67–79 records merged PR #141 at 679be375, Vercel target success and authoritative owner independent HTTP 200/app/login attestation. Accepted by owner; no independent agent HTTP trace or full authenticated runtime test. |

## 3. CC-01 — production catalog matrix

### 3.1 RLS and ACL

35 ordinary public tables, 34 application tables RLS enabled, no FORCE RLS in these 35. No anon SELECT/INSERT on application tables; 22 application tables deny all three authenticated I/U/D grants; 12 have those grants. spatial_ref_sys is the single non-RLS platform table and falls under DELIVERY_PACK.md L93. ACL grants do not establish actual RLS authorization; absence of FORCE RLS does not establish an exploit. No authenticated cross-tenant behavioral matrix executed.

| Table | RLS | FORCE | anon SELECT | anon INSERT | auth INSERT | auth UPDATE | auth DELETE |
| --- | --- | --- | --- | --- | --- | --- | --- |
| ai_logs | true | false | false | false | false | false | false |
| assets | true | false | false | false | false | false | false |
| audit_logs | true | false | false | false | false | false | false |
| customers | true | false | false | false | true | true | true |
| districts | true | false | false | false | true | true | true |
| faults | true | false | false | false | false | false | false |
| field_tasks | true | false | false | false | true | true | true |
| interruption_evidence_upload_intents | true | false | false | false | false | false | false |
| invoices | true | false | false | false | false | false | false |
| kpi_snapshots | true | false | false | false | true | true | true |
| maintenance_work_orders | true | false | false | false | false | false | false |
| meter_readings | true | false | false | false | false | false | false |
| meters | true | false | false | false | false | false | false |
| mizan_permissions | true | false | false | false | false | false | false |
| mizan_role_catalog | true | false | false | false | false | false | false |
| mizan_role_permissions | true | false | false | false | false | false | false |
| notifications | true | false | false | false | true | true | true |
| organizations | true | false | false | false | true | true | true |
| payments | true | false | false | false | false | false | false |
| profiles | true | false | false | false | true | true | true |
| project_seq_counters | true | false | false | false | false | false | false |
| projects | true | false | false | false | true | true | true |
| pump_operation_cycles | true | false | false | false | false | false | false |
| pumps | true | false | false | false | true | true | true |
| regions | true | false | false | false | true | true | true |
| seq_counters | true | false | false | false | false | false | false |
| service_interruptions | true | false | false | false | false | false | false |
| spatial_ref_sys | false | false | true | true | true | true | true |
| tanks | true | false | false | false | true | true | true |
| tariff_tiers | true | false | false | false | false | false | false |
| tariffs | true | false | false | false | false | false | false |
| tenants | true | false | false | false | false | false | false |
| water_production_meters | true | false | false | false | false | false | false |
| water_production_readings | true | false | false | false | false | false | false |
| wells | true | false | false | false | true | true | true |

### 3.2 Policy inventory (98)

All returned public policies are authenticated/permissive. The inventory is names/roles/commands, not proof of predicate behavior. Complete governed table→RPC→direct write denial matrix remains open (§4.6). No role elevation or mutation used.

| Table | Policy | Permissive | Roles | Command |
| --- | --- | --- | --- | --- |
| ai_logs | ins_ailogs | PERMISSIVE | {authenticated} | INSERT |
| ai_logs | sel_ailogs | PERMISSIVE | {authenticated} | SELECT |
| assets | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| assets | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| assets | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| assets | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| audit_logs | ins_audit | PERMISSIVE | {authenticated} | INSERT |
| audit_logs | sel_audit | PERMISSIVE | {authenticated} | SELECT |
| customers | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| customers | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| customers | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| customers | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| districts | del_districts | PERMISSIVE | {authenticated} | DELETE |
| districts | ins_districts | PERMISSIVE | {authenticated} | INSERT |
| districts | sel_districts | PERMISSIVE | {authenticated} | SELECT |
| districts | upd_districts | PERMISSIVE | {authenticated} | UPDATE |
| faults | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| faults | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| faults | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| faults | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| field_tasks | del_ftasks | PERMISSIVE | {authenticated} | DELETE |
| field_tasks | ins_ftasks | PERMISSIVE | {authenticated} | INSERT |
| field_tasks | sel_ftasks | PERMISSIVE | {authenticated} | SELECT |
| field_tasks | upd_ftasks | PERMISSIVE | {authenticated} | UPDATE |
| invoices | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| invoices | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| invoices | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| invoices | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| kpi_snapshots | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| kpi_snapshots | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| kpi_snapshots | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| kpi_snapshots | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| maintenance_work_orders | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| maintenance_work_orders | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| maintenance_work_orders | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| maintenance_work_orders | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| meter_readings | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| meter_readings | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| meter_readings | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| meter_readings | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| meters | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| meters | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| meters | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| meters | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| mizan_permissions | mizan_permissions_read | PERMISSIVE | {authenticated} | SELECT |
| mizan_role_catalog | role_catalog_authenticated_read | PERMISSIVE | {authenticated} | SELECT |
| mizan_role_permissions | mizan_role_permissions_read | PERMISSIVE | {authenticated} | SELECT |
| notifications | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| notifications | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| notifications | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| notifications | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| organizations | del_orgs | PERMISSIVE | {authenticated} | DELETE |
| organizations | ins_orgs | PERMISSIVE | {authenticated} | INSERT |
| organizations | sel_orgs | PERMISSIVE | {authenticated} | SELECT |
| organizations | upd_orgs | PERMISSIVE | {authenticated} | UPDATE |
| payments | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| payments | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| payments | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| payments | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| profiles | delete_profile_admin | PERMISSIVE | {authenticated} | DELETE |
| profiles | select_own_profile | PERMISSIVE | {authenticated} | SELECT |
| profiles | update_own_profile | PERMISSIVE | {authenticated} | UPDATE |
| projects | del_projects | PERMISSIVE | {authenticated} | DELETE |
| projects | ins_projects | PERMISSIVE | {authenticated} | INSERT |
| projects | sel_projects | PERMISSIVE | {authenticated} | SELECT |
| projects | upd_projects | PERMISSIVE | {authenticated} | UPDATE |
| pump_operation_cycles | pump_operation_cycles_select | PERMISSIVE | {authenticated} | SELECT |
| pumps | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| pumps | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| pumps | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| pumps | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| regions | del_regions | PERMISSIVE | {authenticated} | DELETE |
| regions | ins_regions | PERMISSIVE | {authenticated} | INSERT |
| regions | sel_regions | PERMISSIVE | {authenticated} | SELECT |
| regions | upd_regions | PERMISSIVE | {authenticated} | UPDATE |
| service_interruptions | mizan_service_interruptions_insert | PERMISSIVE | {authenticated} | INSERT |
| service_interruptions | mizan_service_interruptions_select | PERMISSIVE | {authenticated} | SELECT |
| service_interruptions | mizan_service_interruptions_update | PERMISSIVE | {authenticated} | UPDATE |
| tanks | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| tanks | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| tanks | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| tanks | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| tariff_tiers | del_tiers | PERMISSIVE | {authenticated} | DELETE |
| tariff_tiers | ins_tiers | PERMISSIVE | {authenticated} | INSERT |
| tariff_tiers | sel_tiers | PERMISSIVE | {authenticated} | SELECT |
| tariff_tiers | upd_tiers | PERMISSIVE | {authenticated} | UPDATE |
| tariffs | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| tariffs | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| tariffs | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| tariffs | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |
| tenants | sel_tenants_copilot_scope | PERMISSIVE | {authenticated} | SELECT |
| tenants | tenant_self_read | PERMISSIVE | {authenticated} | SELECT |
| water_production_meters | water_production_meters_select | PERMISSIVE | {authenticated} | SELECT |
| water_production_readings | water_production_readings_select | PERMISSIVE | {authenticated} | SELECT |
| wells | mizan_tenant_delete | PERMISSIVE | {authenticated} | DELETE |
| wells | mizan_tenant_insert | PERMISSIVE | {authenticated} | INSERT |
| wells | mizan_tenant_select | PERMISSIVE | {authenticated} | SELECT |
| wells | mizan_tenant_update | PERMISSIVE | {authenticated} | UPDATE |

### 3.3 SECURITY DEFINER inventory (134 signatures)

89 public, 45 private; 126 empty search_path, 5 explicitly non-empty, 3 unset PostGIS; 3 anon EXECUTE (all st_estimatedextent), zero app-specific anon EXECUTE in this snapshot. Prior local 124-signature audit is not equated to production. §10.2/10.3 remain partial: catalog settings are not proof of all authorization branches or all schema-qualified references. CC-05 L17,27–37 supports 3 indirect PM guards and 2 explicit deny markers, including retired text overload, not every operational RPC. §3.6 remains partial under the original all-RPC gap. §4.5 and §10.7 remain partial: no exhaustive user-management or legacy-client matrix.

**§10.4 remains NON-CONFORMANT:** current contract L112 still expressly requires pg_catalog, public for approved closure and lookup RPCs. The live catalog returned search_path="" for both mizan_close_project_period and mizan_get_project_period_closure. Security hardening is not evidence of literal contractual alignment; do not reverse the hardening. Requires owner-approved reference supersession/update separately. No contract edit authorized.

| Schema | Function | Identity arguments | proconfig | anon EXECUTE |
| --- | --- | --- | --- | --- |
| private | mizan_assert_billing_date_open | p_project_id uuid, p_document_at timestamp with time zone | ["search_path=\"\""] | false |
| private | mizan_assess_meter_reading_quality | () | ["search_path=\"\""] | false |
| private | mizan_audit_row_change | () | ["search_path=\"\""] | false |
| private | mizan_auth_email_changed | () | ["search_path=\"\""] | false |
| private | mizan_bill_reviewed_reading | () | ["search_path=\"\""] | false |
| private | mizan_bind_invoice_source_reading | () | ["search_path=\"\""] | false |
| private | mizan_block_audit_mutation | () | ["search_path=\"\""] | false |
| private | mizan_calculate_consumption_fee | p_tariff_id uuid, p_consumption numeric | ["search_path=\"\""] | false |
| private | mizan_calculate_consumption_fee_for_period | p_tariff_id uuid, p_consumption numeric, p_days integer | ["search_path=\"\""] | false |
| private | mizan_can_access_project | target_project_id uuid | ["search_path=\"\""] | false |
| private | mizan_can_manage_project_user | target_user_id uuid | ["search_path=\"\""] | false |
| private | mizan_can_write_project | target_project_id uuid, table_name text, operation text | ["search_path=\"\""] | false |
| private | mizan_clear_must_change_password | p_user_id uuid | ["search_path=\"\""] | false |
| private | mizan_commit_interruption_evidence_intent | () | ["search_path=\"\""] | false |
| private | mizan_create_slot | p_tenant uuid, p_project uuid, p_role text, p_full_name text, p_email text, p_previous uuid | ["search_path=\"\""] | false |
| private | mizan_expire_slots | p_tenant uuid, p_role text, p_email text | ["search_path=\"\""] | false |
| private | mizan_guard_accepted_production_evidence | () | ["search_path=\"\""] | false |
| private | mizan_guard_closed_billing_period | () | ["search_path=\"\""] | false |
| private | mizan_guard_measured_tank_level | () | ["search_path=\"\""] | false |
| private | mizan_guard_payment_invoice | () | ["search_path=\"\""] | false |
| private | mizan_has_permission | permission_code text | ["search_path=\"\""] | false |
| private | mizan_household_history_sync | () | ["search_path=\"\""] | false |
| private | mizan_household_members_for_date | p_customer_id uuid, p_date date | ["search_path=\"\""] | false |
| private | mizan_interruption_evidence_cleanup_allowed | p_object_name text | ["search_path=\"\""] | false |
| private | mizan_interruption_evidence_object_metadata | p_object_name text | ["search_path=\"\""] | false |
| private | mizan_interruption_evidence_object_version_count | p_object_name text | ["search_path=\"\""] | false |
| private | mizan_interruption_evidence_upload_allowed | p_object_name text | ["search_path=\"\""] | false |
| private | mizan_is_platform_admin | () | ["search_path=\"\""] | false |
| private | mizan_issue_invoice_for_reading | p_reading_id uuid, p_period_start date, p_period_end date | ["search_path=\"\""] | false |
| private | mizan_profile_email_changed | () | ["search_path=\"\""] | false |
| private | mizan_refresh_email | p_email text, p_backfill boolean | ["search_path=\"\""] | false |
| private | mizan_slot_email_changed | () | ["search_path=\"\""] | false |
| private | mizan_slot_project_scope | p_project_id uuid | ["search_path=\"\""] | false |
| private | mizan_sync_meter_after_invoice | () | ["search_path=\"\""] | false |
| private | mizan_sync_meter_reading_quality_review_status | () | ["search_path=\"\""] | false |
| private | mizan_tank_storage_delta | p_project_id uuid, p_start timestamp with time zone, p_end timestamp with time zone | ["search_path=\"\""] | false |
| private | mizan_user_must_change_password | () | ["search_path=\"\""] | false |
| private | mizan_user_project_id | () | ["search_path=\"\""] | false |
| private | mizan_user_role | () | ["search_path=\"\""] | false |
| private | mizan_user_tenant_id | () | ["search_path=\"\""] | false |
| private | mizan_validate_production_cycle_observation_order | () | ["search_path=\"\""] | false |
| private | mizan_validate_production_measurement_scope | () | ["search_path=\"\""] | false |
| private | mizan_validate_production_observation_time | () | ["search_path=\"\""] | false |
| private | mizan_validate_profile_role_change | () | ["search_path=\"\""] | false |
| private | mizan_write_audit | p_project_id uuid, p_action text, p_entity_type text, p_entity_id uuid, p_before_data jsonb, p_after_data jsonb, p_reason text, p_result text | ["search_path=\"\""] | false |
| public | enforce_profile_tenant_alignment | () | ["search_path=\"\""] | false |
| public | enforce_project_tenant_alignment | () | ["search_path=\"\""] | false |
| public | get_user_project_id | () | ["search_path=\"\""] | false |
| public | get_user_tenant_id | () | ["search_path=public"] | false |
| public | handle_new_user | () | ["search_path=\"\""] | false |
| public | is_main_tenant_user | () | ["search_path=public"] | false |
| public | is_super_admin | () | ["search_path=\"\""] | false |
| public | is_tenant_manager | () | ["search_path=public"] | false |
| public | mizan_add_meter_to_customer | p_project_id uuid, p_customer_id uuid, p_meter_serial_number text, p_meter_type text, p_meter_size_mm integer, p_meter_status text | ["search_path=\"\""] | false |
| public | mizan_assign_asset_number | () | ["search_path=\"\""] | false |
| public | mizan_assign_customer_number | () | ["search_path=\"\""] | false |
| public | mizan_assign_fault_number | () | ["search_path=\"\""] | false |
| public | mizan_assign_field_task_number | () | ["search_path=\"\""] | false |
| public | mizan_assign_invoice_number | () | ["search_path=\"\""] | false |
| public | mizan_assign_meter_number | () | ["search_path=\"\""] | false |
| public | mizan_assign_operational_number | () | ["search_path=\"\""] | false |
| public | mizan_assign_pump_number | () | ["search_path=\"\""] | false |
| public | mizan_assign_tank_number | () | ["search_path=\"\""] | false |
| public | mizan_assign_well_number | () | ["search_path=\"\""] | false |
| public | mizan_assign_work_order | p_work_order_id uuid, p_assigned_to text, p_scheduled_date date | ["search_path=\"\""] | false |
| public | mizan_assign_work_order | p_work_order_id uuid, p_assigned_user_id uuid, p_scheduled_date date | ["search_path=\"\""] | false |
| public | mizan_assign_work_order_number | () | ["search_path=\"\""] | false |
| public | mizan_before_auth_user_created | event jsonb | ["search_path=\"\""] | false |
| public | mizan_cancel_interruption_evidence_upload_intent | p_intent_id uuid | ["search_path=\"\""] | false |
| public | mizan_capture_interruption_meter_reading | p_interruption_id uuid, p_reading_value numeric, p_captured_at timestamp with time zone, p_image_url text, p_gps_lat numeric, p_gps_lng numeric, p_gps_accuracy numeric, p_notes text, p_evidence_phase text, p_detected_serial_number text, p_ai_confidence numeric, p_ai_model text | ["search_path=\"\""] | false |
| public | mizan_capture_water_production_reading | p_production_meter_id uuid, p_reading_value numeric, p_captured_at timestamp with time zone, p_capture_phase text, p_image_url text, p_gps_lat numeric, p_gps_lng numeric, p_gps_accuracy numeric, p_notes text, p_detected_serial_number text, p_ai_confidence numeric, p_ai_model text | ["search_path=\"\""] | false |
| public | mizan_central_admin_activity | p_project_id uuid | ["search_path=\"\""] | false |
| public | mizan_central_supervisory_report | p_period_start date, p_period_end date, p_project_id uuid, p_district_id uuid | ["search_path=\"\""] | false |
| public | mizan_check_period_closure_readiness | p_project_id uuid, p_period_start date, p_period_end date | ["search_path=\"\""] | false |
| public | mizan_check_period_closure_readiness | p_project_id uuid, p_period_end date | ["search_path=\"\""] | false |
| public | mizan_claim_interruption_evidence_upload_cleanup | p_intent_id uuid | ["search_path=\"\""] | false |
| public | mizan_claim_subtenant_user_slot | p_onboarding_token text | ["search_path=\"\""] | false |
| public | mizan_close_project_period | p_project_id uuid, p_period_start date, p_period_end date | ["search_path=\"\""] | false |
| public | mizan_close_work_order | p_work_order_id uuid, p_notes text | ["search_path=\"\""] | false |
| public | mizan_complete_interruption_evidence_upload_cleanup | p_intent_id uuid, p_claim_token uuid | ["search_path=\"\""] | false |
| public | mizan_create_customer_with_meter | p_project_id uuid, p_customer_name text, p_phone text, p_address text, p_customer_type text, p_customer_status text, p_household_members integer, p_notes text, p_meter_serial_number text, p_meter_type text, p_meter_size_mm integer, p_meter_status text | ["search_path=\"\""] | false |
| public | mizan_create_interruption_evidence_upload_intent | p_interruption_id uuid, p_evidence_phase text, p_idempotency_key uuid, p_expected_size bigint, p_expected_content_type text, p_reading_value numeric, p_detected_serial_number text, p_ai_confidence numeric, p_ai_model text, p_gps_lat numeric, p_gps_lng numeric, p_gps_accuracy numeric | ["search_path=\"\""] | false |
| public | mizan_create_invoice | p_project_id uuid, p_customer_id uuid, p_meter_id uuid, p_period_start date, p_period_end date | ["search_path=\"\""] | false |
| public | mizan_create_subtenant | p_name_ar text, p_name_en text, p_timezone text | ["search_path=\"\""] | false |
| public | mizan_create_targeted_work_order | p_project_id uuid, p_description text, p_type text, p_priority text, p_assigned_to text, p_scheduled_date date, p_fault_id uuid, p_target_kind text, p_target_id uuid | ["search_path=\"\""] | false |
| public | mizan_create_tariff_with_tiers | p_project_id uuid, p_name_ar text, p_customer_type text, p_fixed_fee numeric, p_base_liters_per_person_per_day numeric, p_base_price_per_m3 numeric, p_reference_period_days integer, p_tiers jsonb | ["search_path=\"\""] | false |
| public | mizan_create_work_order | p_project_id uuid, p_description text, p_type text, p_priority text, p_assigned_to text, p_scheduled_date date, p_fault_id uuid, p_asset_id uuid, p_well_id uuid, p_pump_id uuid | ["search_path=\"\""] | false |
| public | mizan_fail_interruption_evidence_upload_cleanup | p_intent_id uuid, p_claim_token uuid, p_error text | ["search_path=\"\""] | false |
| public | mizan_fault_to_work_order | () | ["search_path=\"\""] | false |
| public | mizan_finalize_interruption_evidence_upload_intent | p_intent_id uuid | ["search_path=\"\""] | false |
| public | mizan_get_interruption_evidence_upload_intent | p_intent_id uuid | ["search_path=\"\""] | false |
| public | mizan_get_pending_interruption_evidence_upload | p_interruption_id uuid, p_evidence_phase text | ["search_path=\"\""] | false |
| public | mizan_get_project_period_closure | p_project_id uuid, p_period_start date | ["search_path=\"\""] | false |
| public | mizan_issue_subtenant_user_slot | p_project_id uuid, p_role text, p_full_name text, p_email text | ["search_path=\"\""] | false |
| public | mizan_list_project_users | p_project_id uuid | ["search_path=\"\""] | false |
| public | mizan_list_subtenant_user_slots | p_project_id uuid | ["search_path=\"\""] | false |
| public | mizan_list_tank_level_readings | p_project_id uuid, p_tank_id uuid, p_limit integer, p_before_observed_at timestamp with time zone | ["search_path=\"\""] | false |
| public | mizan_log_ai_interaction | p_project_id uuid, p_question text, p_answer text, p_model text, p_success boolean, p_error_message text | ["search_path=\"\""] | false |
| public | mizan_manage_project_user_profile | p_target_user_id uuid, p_full_name text, p_phone text, p_force_password_change boolean | ["search_path=\"\""] | false |
| public | mizan_mark_interruption_evidence_upload_started | p_intent_id uuid | ["search_path=\"\""] | false |
| public | mizan_mark_work_order_memo_issued | p_work_order_id uuid | ["search_path=\"\""] | false |
| public | mizan_monthly_maintenance_report | p_project_id uuid, p_month date | ["search_path=\"\""] | false |
| public | mizan_next_project_code | p_project_id uuid, p_sequence_name text, p_prefix text | ["search_path=\"\""] | false |
| public | mizan_provision_subtenant | p_tenant_name_ar text, p_tenant_name_en text, p_project_name_ar text, p_project_name_en text, p_timezone text, p_funding_source text, p_funding_amount numeric, p_funding_currency text, p_users jsonb | ["search_path=\"\""] | false |
| public | mizan_provision_subtenant | p_tenant_name_ar text, p_tenant_name_en text, p_project_name_ar text, p_project_name_en text, p_timezone text, p_funding_source text, p_funding_amount numeric, p_funding_currency text, p_donor text, p_beneficiary_count integer, p_design_capacity numeric, p_operational_capacity numeric, p_address text, p_established_date date, p_district_id uuid, p_users jsonb | ["search_path=\"\""] | false |
| public | mizan_record_payment | p_invoice_id uuid, p_amount numeric, p_payment_method text, p_reference_number text, p_notes text | ["search_path=\"\""] | false |
| public | mizan_record_payment | p_invoice_id uuid, p_amount numeric, p_payment_method text, p_reference_number text, p_notes text, p_client_payment_id uuid | ["search_path=\"\""] | false |
| public | mizan_record_tank_level_reading | p_project_id uuid, p_tank_id uuid, p_observed_at timestamp with time zone, p_client_capture_id uuid, p_volume_m3 numeric, p_level_height_m numeric, p_notes text | ["search_path=\"\""] | false |
| public | mizan_record_work_order_execution | p_work_order_id uuid, p_downtime_hours numeric, p_parts_used text, p_cost numeric, p_notes text | ["search_path=\"\""] | false |
| public | mizan_register_asset | p_project_id uuid, p_name_ar text, p_category text, p_type text, p_manufacturer text, p_model text, p_serial_number text, p_status text, p_purchase_cost numeric, p_expected_lifespan_years numeric, p_purchase_date date, p_installation_date date | ["search_path=\"\""] | false |
| public | mizan_register_subscriber | p_project_id uuid, p_name_ar text, p_phone text, p_address text, p_customer_type text, p_status text, p_connection_date date, p_household_members integer, p_notes text, p_create_meter boolean, p_meter_serial_number text, p_meter_type text, p_meter_size_mm integer, p_meter_status text, p_meter_installation_date date | ["search_path=\"\""] | false |
| public | mizan_register_water_production_meter | p_project_id uuid, p_well_id uuid, p_pump_id uuid, p_meter_number text, p_serial_number text, p_initial_reading numeric, p_installed_at date, p_notes text | ["search_path=\"\""] | false |
| public | mizan_reissue_subtenant_user_slot | p_project_id uuid, p_slot_id uuid | ["search_path=\"\""] | false |
| public | mizan_report_fault | p_project_id uuid, p_fault_type text, p_severity text, p_description text, p_asset_id uuid, p_well_id uuid, p_pump_id uuid | ["search_path=\"\""] | false |
| public | mizan_report_fault_with_impact | p_project_id uuid, p_fault_type text, p_severity text, p_description text, p_asset_id uuid, p_well_id uuid, p_pump_id uuid, p_causes_service_interruption boolean, p_interruption_type text, p_started_at timestamp with time zone, p_start_time_reason text, p_cause_category text, p_cause_description text, p_production_meter_id uuid, p_coverage_benchmark_lpd numeric | ["search_path=\"\""] | false |
| public | mizan_report_service_interruption | p_project_id uuid, p_interruption_type text, p_severity text, p_description text, p_cause_category text, p_cause_description text, p_started_at timestamp with time zone, p_affected_subscribers integer, p_estimated_water_loss_m3 numeric | ["search_path=\"\""] | false |
| public | mizan_restore_service_interruption | p_interruption_id uuid, p_restart_reading_id uuid, p_coverage_benchmark_lpd numeric | ["search_path=\"\""] | false |
| public | mizan_review_payment | p_payment_id uuid, p_decision text, p_reason text | ["search_path=\"\""] | false |
| public | mizan_revoke_subtenant_user_slot | p_project_id uuid, p_slot_id uuid | ["search_path=\"\""] | false |
| public | mizan_start_pump_operation_cycle | p_production_meter_id uuid, p_reading_id uuid, p_started_at timestamp with time zone, p_notes text | ["search_path=\"\""] | false |
| public | mizan_stop_pump_operation_cycle | p_cycle_id uuid, p_reading_id uuid, p_stopped_at timestamp with time zone, p_notes text | ["search_path=\"\""] | false |
| public | mizan_update_fault_status | p_fault_id uuid, p_status text, p_resolution_notes text | ["search_path=\"\""] | false |
| public | mizan_update_service_interruption_status | p_interruption_id uuid, p_status text, p_resolution_notes text | ["search_path=\"\""] | false |
| public | mizan_update_work_order_status | p_work_order_id uuid, p_status text, p_notes text | ["search_path=\"\""] | false |
| public | mrx_capture_meter_reading | p_meter_id uuid, p_reading_value numeric, p_reading_date timestamp with time zone, p_reading_method text, p_image_url text, p_gps_lat numeric, p_gps_lng numeric, p_gps_accuracy numeric, p_ai_extracted_value numeric, p_ai_confidence numeric, p_ai_model text, p_notes text, p_client_capture_id uuid, p_detected_meter_number text | ["search_path=\"\""] | false |
| public | mrx_review_meter_reading | p_reading_id uuid, p_decision text, p_note text | ["search_path=\"\""] | false |
| public | next_project_seq_number | seq_name text, project_uuid uuid | ["search_path=\"\""] | false |
| public | next_seq_number | seq_name text | ["search_path=\"\""] | false |
| public | rls_auto_enable | () | ["search_path=pg_catalog"] | false |
| public | set_meter_reading_business_date | () | ["search_path=\"\""] | false |
| public | st_estimatedextent | text, text, text | null | true |
| public | st_estimatedextent | text, text | null | true |
| public | st_estimatedextent | text, text, text, boolean | null | true |
| public | validate_meter_reading_invariants | () | ["search_path=public"] | false |

### 3.4 Frontend and credentials

- Full pinned tree src/ scan: 95/95 UTF-8 blobs (38 TSX, 56 TS, 1 CSS), fetched individually and matched by Git blob SHA. Case-insensitive lexical search of all lines for service_role and SUPABASE_SERVICE_ROLE_KEY: 0 occurrences, 0 matching files, 0 unread files. Six batch counts 16+16+16+16+16+15; GitHub code search earlier returned incomplete=true and was not relied on. See source manifest below. This proves source-string absence, not production bundle, runtime secrets, Edge paths, or indirect key use; §10.1 remains PARTIAL.
- information_schema.columns on public, names ILIKE '%password%' OR '%secret%': exactly profiles.must_change_password (boolean). No other matching names. Credential storage in general fields/private schema or API response behavior is not proved absent by column names. §3.7 and §3.9 remain PARTIAL. No credential values retrieved.
- Storage buckets: exactly meter-readings, public=false. 9 storage.objects policies, all authenticated. Predicates observed: project scope via private.mizan_evidence_project_id(name) and private.mizan_can_access_project; insert for consumption uses mizan_can_write_project(...,'meter_readings','insert'); production evidence requires water.production.capture/read and interruption upload guard; staged evidence restricted to owner and project scope. No direct upload/download test. §10.6 already CONFORMANT retained, §2.5 and §10.5 remain PARTIAL.

| Storage policy | Command | Type | Observed scope |
| --- | --- | --- | --- |
| mizan_interruption_evidence_staged_delete | DELETE | PERMISSIVE | meter-readings; staged segment; cleanup_allowed |
| mizan_interruption_evidence_staged_delete_guard | DELETE | RESTRICTIVE | meter-readings staged cleanup only |
| mizan_interruption_evidence_staged_insert_guard | INSERT | RESTRICTIVE | staged upload_allowed |
| mizan_interruption_evidence_staged_update_guard | UPDATE | RESTRICTIVE | denies meter-readings update |
| mizan_meter_readings_evidence_insert | INSERT | PERMISSIVE | 2 folders; UUID shape; can_write_project |
| mizan_meter_readings_evidence_select | SELECT | PERMISSIVE | non-production path; can_access_project; excludes central_governance; project.read |
| mizan_staged_evidence_read_owner | SELECT | RESTRICTIVE | owner_id=auth.uid and can_access_project |
| mizan_water_production_evidence_insert | INSERT | PERMISSIVE | production path; project access; capture permission; interruption maintenance/intent guard |
| mizan_water_production_evidence_select | SELECT | PERMISSIVE | production path; project access; water.production.read |

### 3.5 Source coverage manifest (pinned tree)

| Path | Git blob SHA | Lexical matches |
| --- | --- | --- |
| src/App.tsx | 16ae8dad30292181774b57f1c350ed71195dbe64 | 0 |
| src/components/AccountMfa.tsx | 438d1ab58d9014a3e8588efe8623da511971fdca | 0 |
| src/components/DashboardMetricChart.tsx | 46498986ef13d7a997e409ebe751cd55771b0660 | 0 |
| src/components/Layout.tsx | 13402dc93049e15eeda82d71334426527845d15a | 0 |
| src/components/MeterCamera.tsx | 159ea767b48409d66880ce3469ac455d32551a04 | 0 |
| src/components/MizanAiIcon.tsx | 52564d7722a3fbe8a50c10c06f6eb19293bfc997 | 0 |
| src/components/PeriodClosure.tsx | 9038412b7c8f0d104a0921e97a9bb01f4e024d6b | 0 |
| src/components/ui/Badge.tsx | dc765d62e2e442c54f02f50dd365645da6834926 | 0 |
| src/components/ui/ConfirmDialog.tsx | 6d14350efb97f1c2c01a7a936004d775631420bb | 0 |
| src/components/ui/EmptyState.tsx | c8c89fc839baa20e1416d2870829c6dd31fd47c1 | 0 |
| src/components/ui/Modal.tsx | 222d0a82d46b325b533bd6127ac3e544e3b8fa8a | 0 |
| src/components/ui/StatCard.tsx | c23262cc066cbe228df114c9c67363f42d782d6d | 0 |
| src/config/nav.ts | bc7abd4895f6759fb540b6bc7707ae6819716ce4 | 0 |
| src/context/AuthContext.tsx | c772083a269cca6a2b6f1baa6f7775d7b69d0a27 | 0 |
| src/context/ProjectContext.tsx | d6ca6890bd5d79177b513e419b080ba5e7edf2d7 | 0 |
| src/index.css | b1d4264c731b5c70343e2587bc58ccfe73709db6 | 0 |
| src/lib/billing-rows.test.ts | df7163ca766901c294f7bbf49e995d2fc7e57e80 | 0 |
| src/lib/billing-rows.ts | 3983ed218c930a00f509ad9af758f3d7c6d7db67 | 0 |
| src/lib/copilot-authoritative-data.test.ts | e5d9edb04a2aabca1a9edd9d2196103ac71fd0e0 | 0 |
| src/lib/copilot-numeric-verification.test.ts | 3a0c72defea7965276ebcdbb5a7414df0746d9af | 0 |
| src/lib/copilot-source-attribution.test.ts | 7c2f39e02a1da5c343240d60670c8ae7a7373dd9 | 0 |
| src/lib/copilot-source-attribution.ts | e5686c1982c0002ca531131c413041f3ebfdbd72 | 0 |
| src/lib/evidenceValidation.ts | 803263e37b43cc1dfe5bfed61da0b235f0a17299 | 0 |
| src/lib/geolocation.ts | 05a199b087fd9b0e2515743787315cba7cb34a8f | 0 |
| src/lib/hooks.tsx | 8d44654c41fb1a38272fe0e2e5d738d3b4d752c0 | 0 |
| src/lib/interruption-evidence-lifecycle.test.ts | b2837f43cffe89501d0dd242d2acb0e97e2d6b74 | 0 |
| src/lib/interruption-evidence-lifecycle.ts | f571c20235083b6c426df24a00076222cf45b845 | 0 |
| src/lib/interruption-evidence-upload.ts | 0a70c1387a8f9f40fe28a8cdee46fc9d1a72f3c7 | 0 |
| src/lib/invoice-print.test.ts | ef661b99811b4d5bb9c450ed285c1c654b0aeb5e | 0 |
| src/lib/invoice-print.ts | 9a1b046bf4de4deefbe352c1b2e40b8320e4f407 | 0 |
| src/lib/maintenance-print.test.ts | ae421800d91d68dfc89e9e7cd8cf632d110aa32f | 0 |
| src/lib/maintenance-print.ts | d82e5d35c4c0e1612cb941999210c85725cb1fbb | 0 |
| src/lib/meter-image-quality.ts | 1a2a434cafb608f8f86450bb34d9e25c2fcd06f2 | 0 |
| src/lib/meter-ocr-queue.test.ts | e88737e81da3700560dcb54a7241e71a9e071ae2 | 0 |
| src/lib/meter-ocr-queue.ts | 01d971a29af0e66d8021cc8dc8ca4f34c2b72900 | 0 |
| src/lib/meter-ocr.test.ts | ec427c0e0eac017c761bd08d59e1e72adf9c3cf8 | 0 |
| src/lib/meter-ocr.ts | 65d24123c703f78c47320efbe7d839f069d7da81 | 0 |
| src/lib/meter-reading-attempts.ts | 7c5dfea6c7a4f7b5257c81b3464fe3cb2ebe2be6 | 0 |
| src/lib/meter-reading-deadline.test.ts | 80865c6f2ab23a406ad71dfb60da996326a0cc12 | 0 |
| src/lib/meter-reading-deadline.ts | 3eed44be68306cf796bc8c0917bdea4afb3c3fe3 | 0 |
| src/lib/meter-reading-lifecycle.test.ts | ade3589cb71a84bb146a3d99995901e39f1ca8dd | 0 |
| src/lib/meter-reading-lifecycle.ts | 78fa616dc43fd3480516d063f3871e6e599d172f | 0 |
| src/lib/meter-reading-profile.test.ts | c207c93081b70eceafceb300905961a8fb23d242 | 0 |
| src/lib/meter-reading-profile.ts | d82a03a2f4f16b73a4265d43c3df78a62a75e5a4 | 0 |
| src/lib/meterDisplay.ts | 9818ab36b51024b24e73a0d2d8b7b15d3a75d550 | 0 |
| src/lib/mirrorMeterManual.ts | 236ca6d270706571661611a0b8c7716a6babfa92 | 0 |
| src/lib/mirrorMeterVision.ts | 64e5738ff30856d7360a0875edbaf5d431487101 | 0 |
| src/lib/mirrorOfflineDb.ts | 4d261c8056a897f4cb7eb47d18a8bc169fd50090 | 0 |
| src/lib/mirrorSync.ts | 6926211662e670c297209a1b31801ee48bafab7e | 0 |
| src/lib/mrxOfflineQueue.ts | 8f9c66f729c1e9c7a0c73a610eb4975a81bb6c3c | 0 |
| src/lib/page-access.test.ts | a50c72d59c6f34fd7f7b592d25241228cc997277 | 0 |
| src/lib/page-access.ts | 677481ac78764b70025923586c2ad57096edcaeb | 0 |
| src/lib/payment-idempotency.test.ts | 59271cc9a883a0d9d55c8a87ce0a060cd0e25162 | 0 |
| src/lib/payment-idempotency.ts | 4987685216f12617c19a714f8b9af62d2496de01 | 0 |
| src/lib/reading-governance.test.ts | dc96bb45e2f6fc41acd4f75c673282dfd7592426 | 0 |
| src/lib/reading-governance.ts | e9a71e276098a3ddfea3dbf6c0a8973f27f5e00e | 0 |
| src/lib/realtime-subscription.test.ts | 9b7c72d8fd20dd2dae8832a2b827ca2c7c189d5a | 0 |
| src/lib/realtime-subscription.ts | eb2240bdec53126ac614c6127d780e4432f89bb5 | 0 |
| src/lib/registerOffline.ts | 3db9a54dc261546703b697bad649d75711a1e906 | 0 |
| src/lib/report-utils.test.ts | 04ff80f3401394d983b2de6ef35f33b028e68d0f | 0 |
| src/lib/report-utils.ts | 9b918ee31f652550323fb97ad95ad45483468147 | 0 |
| src/lib/supabase.ts | 5d73839a3d67a74356ee37cd49f4b60584ed927e | 0 |
| src/lib/supervisory-reports.ts | 94b6983532fe9f366aa9eb8b9fbf3bd26d71dbb4 | 0 |
| src/lib/taiz-districts.ts | 04d9e3de6083f2e48c4d3c8c768f1ddf8ae6b393 | 0 |
| src/lib/utils-format.test.ts | 6d3f8d2d176dff2fe7b978a4369c3337e3e2faed | 0 |
| src/lib/utils.ts | afcf83e8886a572240e30474e2e6f5f851dae76e | 0 |
| src/lib/water-balance-context.test.ts | 3a1ce4985cd5bb29224ada7a8568222f1c430b42 | 0 |
| src/lib/water-production-reconcile.test.ts | 659fe43c7020e76de235c7ee06321aecf0f5cbd5 | 0 |
| src/lib/water-production-reconcile.ts | 1a41f4b7157c31ea364516e5bdd160c3800f507f | 0 |
| src/main.tsx | 147837e16069e83c68418f1c9f083e1d2e48e757 | 0 |
| src/pages/AncillaryAssets.tsx | e55ae0b3b4b2c2a408e36ac68d902cee5ce50fa5 | 0 |
| src/pages/billing-payment-idempotency.test.ts | 13aaf17ca066f775df39a38aa566e6d0a661d3fb | 0 |
| src/pages/BillingPage.tsx | 1b7b1109f3feff4507ddedac0599340200dbf69e | 0 |
| src/pages/ChangePasswordPage.tsx | 4a6d50fa74a0cb8f3da1fc06c5a9fb5296f806ab | 0 |
| src/pages/CopilotPage.tsx | 1e7bb69996fb4aa2eb84b94e585221652f651b12 | 0 |
| src/pages/CostsPage.tsx | 48e282cb1718a1d8094d3a7779ad6cc52916362c | 0 |
| src/pages/CustomersPage.tsx | d721cf9c41fb6de63688845055895f6acdb7c3fc | 0 |
| src/pages/DashboardPage.tsx | bda817521b8206cbe162072e79130c6947ad53a5 | 0 |
| src/pages/FaultsOutagesPage.tsx | d6d4bc482894c14f79008e5f86f47a91e5bedb5b | 0 |
| src/pages/InfrastructurePage.tsx | 9c9c4b0fb0e1fe9a616122c845beb1566d534ef0 | 0 |
| src/pages/LoginPage.tsx | d4242b4971c31abdd8b0903f78e6102c4a484461 | 0 |
| src/pages/LossAnalysisPage.tsx | 200770d2b6ff90ca429c0104cace63534dfd05eb | 0 |
| src/pages/MaintenancePage.tsx | 0a5dc8d7368c9be04ea4d409559e44407b901c3c | 0 |
| src/pages/OnboardingPage.tsx | 2be24281c8c1eab02c502d73f7e255b8ddb770fc | 0 |
| src/pages/OperationsDashboard.tsx | 6327adcbcd4f52b12ae7c3f436b036a835b4f77c | 0 |
| src/pages/ProjectsPage.tsx | 49890185b474363dee77753dc5e28134d991040f | 0 |
| src/pages/ReadingsPage.tsx | b0955da0ccfc76356c9ece3e88fa5fdcf1a1fae8 | 0 |
| src/pages/ReportsPage.tsx | 8d2d7bee411170500b1e1bed1a2ecca818fcda1f | 0 |
| src/pages/ResetPasswordPage.tsx | c11412be3011389dd8750d99e6f9b55f6a0fe099 | 0 |
| src/pages/SettingsPage.tsx | 3626b4e43bc81467cde2c547809eac740470c024 | 0 |
| src/pages/SupervisoryReportsPage.tsx | f3eb860eb862990b590d7789f4ecf2e8ffbf8655 | 0 |
| src/pages/UsersPage.tsx | e281cdf5eb23d46e51ce30e95d126cc9588234d5 | 0 |
| src/pages/WaterProductionPage.tsx | 5c902c91c73ec100405728db7e4a54d71fa13871 | 0 |
| src/types/index.ts | 2c6d69334c4cfd461b814b6ac4c246c2287d29ff | 0 |
| src/vite-env.d.ts | 11f02fe2a0061d6e6e1f271b21da95423b448b32 | 0 |

## 4. CC-04 — migration reconciliation (§11.1)

Git tree at baseline: 196 migration SQL files; production schema_migrations: 205 records, 205 with stored statements. Baseline original report L209,454 had 195 / 204, 66 files unmatched by direct version/name; CC-05 added one file and one record. Current matching uses content first, then exact version prefix, then exact full filename stem or suffix name (union of both), never treats multiple candidates as a unique mapping. The earlier identifier-only comparison yielded 18 unique version, 103 unique name, 9 ambiguous, 66 unmatched; baseline historical name counts used a different matching rule. Content comparison computes Git blob SHA-1 over stored statements joined by newline, with original or terminal-newline-only variants; matching indicates equivalent stored bytes under the stated variant, not proof of current whole-schema equivalence. No timestamp proximity treated as proof. Automatic version allocation is directly documented for CC-05 (file prefix 20261220, production version 20261214194349; CC-05 L6,21), and Phase 2C records four analogous mappings (RELEASE_NOTES_2026-12-14.md L5–6). It cannot by itself prove historical aliases.

| Evidence class | Files | Interpretation |
| --- | --- | --- |
| CONTENT | 57 | Unique stored-statement Git blob hash match |
| VERSION | 16 | Unique exact version only; content parity not verified |
| NAME | 57 | Unique exact stem/suffix name only; content parity not verified |
| AMBIGUOUS | 5 | Multiple candidate records; no unique proof |
| UNMATCHED | 61 | No match by tested methods; not proof missing migration |

Unique-file associations: 130/196; distinct associated record versions: 130; multi-file collisions: 0; production records without a unique associated file: 75. Of the 66 originally identifier-unmatched files in this round, five have content matches, 61 remain unmatched. §11.1 stays PARTIAL: unresolved provenance/aliases and historical schema effects; cannot assert any migration missing or all present. Do not repair history or apply old SQL on inference.

### 4.1 Per-file reconciliation table

| Repository migration file | Git blob SHA | Evidence class | Candidate production version:name |
| --- | --- | --- | --- |
| supabase/migrations/20260919194212_001_core_schema.sql | d834d21c2331a4b2f0b8bc44ca4ad2282bc558ad | UNMATCHED | No verified association |
| supabase/migrations/20260922131354_002_auth_and_project_isolation.sql | 746796412e545ced7039ea92b519bb8530bd2d49 | UNMATCHED | No verified association |
| supabase/migrations/20260923124051_003_sequences.sql | 238b6203e3d573372e3ab097ab0f90e08908e265 | UNMATCHED | No verified association |
| supabase/migrations/20260923143121_004_project_sequences.sql | 18ba5c360ef303a0d03bb5309205654a87cc7bff | UNMATCHED | No verified association |
| supabase/migrations/20260925210000_reconcile_platform_admin_role_model.sql | 706e3424671ec1230a5eff16199654595d96daaa | UNMATCHED | No verified association |
| supabase/migrations/20260925212500_restore_tenant_hierarchy_prerequisites.sql | 7d03628c242317a6991187ed122421697a755465 | UNMATCHED | No verified association |
| supabase/migrations/20260925212815_enforce_subtenant_operational_roles.sql | 9001a365248c9e3d45e7f2acfdef8279a785edf7 | VERSION | 20260925212815:enforce_subtenant_operational_roles |
| supabase/migrations/20260925212818_lock_down_sequence_counters.sql | 7b9f6b8f362a06ccdd9cd825cb4a229102185b8c | CONTENT | 20260925212818:lock_down_sequence_counters |
| supabase/migrations/20260925213200_restore_permission_catalog.sql | f5994fa28071e3df5c336b76d243941ba537e4da | UNMATCHED | No verified association |
| supabase/migrations/20260925213502_bootstrap_security_kernel.sql | df8a2313c2f087b7af052ab7eeec5c30988f3039 | VERSION | 20260925213502:bootstrap_security_kernel |
| supabase/migrations/20260925214100_enforce_update_write_boundaries.sql | 4694968ca33115cf2046f3617b9919c85b036482 | UNMATCHED | No verified association |
| supabase/migrations/20260925214200_reconstruct_governed_database_objects.sql | 1458a48154210488be40a67ff6f2932c59c74153 | UNMATCHED | No verified association |
| supabase/migrations/20260925214250_restore_role_catalog.sql | 72b2b107c3c33afd448d6a26ceb8c5c9702ed7c6 | UNMATCHED | No verified association |
| supabase/migrations/20260925214275_restore_permission_catalog.sql | b4977cf98acaa417860895d9dc2599184e4e8c09 | UNMATCHED | No verified association |
| supabase/migrations/20260925214300_lock_down_exposed_security_definer_rpc.sql | 2baeae1c38d497cd7b80df47028feca8c64101b8 | NAME | 20260925214158:lock_down_exposed_security_definer_rpc |
| supabase/migrations/20260925222100_revoke_postgis_catalog_dml_surface.sql | 5c260d3b09416403c0f98caab45632e56f50c3fc | NAME | 20260925222144:20260925222100_revoke_postgis_catalog_dml_surface |
| supabase/migrations/20260925233000_govern_profile_roles.sql | 7cddf1296fe9b2e54663bfbf6505a164e3bce4b1 | NAME | 20260925185152:govern_profile_roles |
| supabase/migrations/20260925233200_meter_readings_storage.sql | f4fd4d8c5d9d102796c8b5def34dd3233adfccaa | NAME | 20260925154833:meter_readings_storage |
| supabase/migrations/20260925235900_service_interruptions_governance.sql | 66f0c370d0012f825fe1eda3846d51bf7e3151e7 | NAME | 20260925201000:service_interruptions_governance |
| supabase/migrations/20260926000000_rural_water_authority_main_tenant.sql | 8c6c7940890c9f7878f00b23c7744119918f3ab3 | NAME | 20260925212821:rural_water_authority_main_tenant |
| supabase/migrations/20260926001000_service_interruptions_audit.sql | a3a5a1481d04215eabc6ba13e55e3264ab8bad51 | CONTENT | 20260925201333:service_interruptions_audit_timestamps |
| supabase/migrations/20260926002000_lock_down_security_definer_function_execution.sql | 6b73809899d52b6d44b67d054daad5bf1635e7af | AMBIGUOUS | 20260925204608:lock_down_security_definer_function_execution; 20260925212832:lock_down_security_definer_function_execution |
| supabase/migrations/20260926003000_harden_profile_role_immutability_for_clients.sql | 290627547d79c8a5de9de79315f4874e0cc68c47 | AMBIGUOUS | 20260925204732:harden_profile_role_immutability_for_clients; 20260925212837:harden_profile_role_immutability_for_clients |
| supabase/migrations/20260926004000_lock_down_mizan_permission_helper_execution.sql | 55710083e329c42c594e450a1dac3963f49d9b11 | NAME | 20260925212840:lock_down_mizan_permission_helper_execution |
| supabase/migrations/20260926005000_critical_table_privilege_minimization.sql | 719c7a5cafa66bd15b1d467ef092e4e429ca80bc | NAME | 20260925212843:critical_table_privilege_minimization |
| supabase/migrations/20260926006000_refactor_projects_update_authorization_kernel.sql | a67c01244654babbf8d5f59766dfbb38698f728b | NAME | 20260925212845:refactor_projects_update_authorization_kernel |
| supabase/migrations/20260926007000_lock_down_legacy_auth_helpers.sql | d1567b0cd5aa0dab2d267600f2bde915aa3a8bda | NAME | 20260925212859:lock_down_legacy_auth_helpers |
| supabase/migrations/20260926008000_lock_profile_provisioning_to_control_plane.sql | 4436a62728023eab90edc64d520bf7aef73c4fe2 | NAME | 20260925212902:lock_profile_provisioning_to_control_plane |
| supabase/migrations/20260926009000_lock_legacy_subtenant_rpc_to_control_plane.sql | fa9414ab91cdfc0250f876827fdf22efbb564de6 | NAME | 20260925212905:lock_legacy_subtenant_rpc_to_control_plane |
| supabase/migrations/20260926010000_enforce_operational_rpc_write_boundaries.sql | 7cc68e5d7ad9da1b93adafcc9dbca99af0ebb5d3 | AMBIGUOUS | 20260925211241:enforce_operational_rpc_write_boundaries; 20260925212922:enforce_operational_rpc_write_boundaries |
| supabase/migrations/20260926011000_finalize_update_write_boundaries.sql | 2cdca875e322960bee7fb2cad5bed6ea816ce864 | UNMATCHED | No verified association |
| supabase/migrations/20260926153906_payment_approval_workflow.sql | 5db500fc3c1e0b5488126b29791e2de4af06548b | VERSION | 20260926153906:payment_approval_workflow |
| supabase/migrations/20260926154628_root_harden_invoice_issuance.sql | 31a8c7bf8bf4b653b1239c0c4a479946371ef694 | CONTENT | 20260926154628:root_harden_invoice_issuance |
| supabase/migrations/20260926162000_bind_invoice_to_mrx_reading.sql | 4e863d667582a2c4c0f5592ea14982191d8e3c56 | AMBIGUOUS | 20260926161627:bind_invoice_to_mrx_reading; 20260926161641:bind_invoice_to_mrx_reading |
| supabase/migrations/20260926162649_tariff_engine_integrity.sql | dcae2e109afbef72b14f60f7600f7319b16eabe2 | VERSION | 20260926162649:tariff_engine_integrity |
| supabase/migrations/20260926170000_fix_invoice_reading_baseline.sql | 06dcd9c35bd1a00731b5376649cb1903c013f5a6 | NAME | 20260926161504:fix_invoice_reading_baseline |
| supabase/migrations/20260926170800_lock_postgis_client_surface.sql | e6e90be9fd948691e44c2c88f95f7b48f1efa57c | NAME | 20260926170628:lock_postgis_client_surface |
| supabase/migrations/20260926180000_maintenance_work_order_governance.sql | 3ceed3c805516fb360eb25216720f3ecef3491eb | UNMATCHED | No verified association |
| supabase/migrations/20260926190000_production_operational_numbering_kernel.sql | 1e9f8eb210797689d7d3de45df2076b97c854f5e | NAME | 20260926150954:20260926190000_production_operational_numbering_kernel |
| supabase/migrations/20260926193000_auto_work_order_from_fault.sql | 4f43fb04ad649203e007354910e3c06ff3695e14 | CONTENT | 20260926151209:20260926193000_auto_work_order_from_fault |
| supabase/migrations/20260926193500_fix_operational_numbering_trigger_dispatch.sql | a6d1764ce288749508fd89b1bf3515c1cfad3929 | NAME | 20260926151233:20260926193500_fix_operational_numbering_trigger_dispatch |
| supabase/migrations/20260926200000_remove_legacy_invoice_overload.sql | 63292de37b5db139beb81d720a23ab35dca67e0d | UNMATCHED | No verified association |
| supabase/migrations/20260926210000_finalize_invoice_source_and_tariff_write_boundary.sql | 25a029508fe236c0c4fd03f25be7e6d3b0d7068b | UNMATCHED | No verified association |
| supabase/migrations/20260926213000_invoice_uses_governed_tariff_engine.sql | ed40f37f4c7b84373b90df6f5b887f56c3169cec | NAME | 20260926172628:20260926213000_invoice_uses_governed_tariff_engine |
| supabase/migrations/20260926230000_establish_central_governance_role_model.sql | 2c0673d367278fd48b54c3929da82571fe6139a1 | UNMATCHED | No verified association |
| supabase/migrations/20260926233000_secure_subtenant_provisioning_without_service_role.sql | a8646470bb4a8c894ccd5934cac03f1fcd500f6d | NAME | 20260926180910:20260926233000_secure_subtenant_provisioning_without_service_role |
| supabase/migrations/20260927000500_preserve_project_manager_role_identity.sql | 1553f8cf0aa90734a4db20e3a709bda271fc6eb7 | CONTENT | 20260926181230:20260927000500_preserve_project_manager_role_identity |
| supabase/migrations/20260927200752_fix_password_change_profile_completion.sql | 3d66d53a7ec6b9572c8483078d819d9682618d80 | VERSION | 20260927200752:fix_password_change_profile_completion |
| supabase/migrations/20260927205223_automate_subtenant_user_provisioning.sql | 67331c7c6e04ee8fef39facc42e98374b2beaaf7 | VERSION | 20260927205223:automate_subtenant_user_provisioning |
| supabase/migrations/20260927205349_fix_automatic_subtenant_profile_role_assignment.sql | 2c72e7c01caad053b977a775fea188ecf4058cdb | VERSION | 20260927205349:fix_automatic_subtenant_profile_role_assignment |
| supabase/migrations/20260927215459_central_governance_user_administration.sql | 4344a8cd7f0a44086cbbeeb0e7e27a4402274aa7 | VERSION | 20260927215459:central_governance_user_administration |
| supabase/migrations/20260927223000_grant_authenticated_profile_policy_helpers.sql | c09ddbece31cfe0dfef8f0b0dc9310645db0fbdd | UNMATCHED | No verified association |
| supabase/migrations/20260928013000_lock_down_postgis_api_surface.sql | 305c5717e10641a2827c6b074bb820ebba964530 | NAME | 20260927225124:lock_down_postgis_api_surface |
| supabase/migrations/20260928020000_align_subtenant_operational_role_invariant.sql | 4f2ef74260a5ecaa80644dcc5af1aae4860a0740 | UNMATCHED | No verified association |
| supabase/migrations/20260928033000_enforce_subtenant_project_profile_tenancy.sql | 5100782dbf865654ce9bf8abdea651eb8204e0a2 | UNMATCHED | No verified association |
| supabase/migrations/20260928035000_finalize_private_authorization_boundary.sql | 50053239b407d80824e39993e4bd968af925417b | UNMATCHED | No verified association |
| supabase/migrations/20260928050000_restore_authenticated_rls_helper_privileges.sql | 7bebddadc28645b8c62577cec20a4f03d56fda1b | NAME | 20260928131226:20260928050000_restore_authenticated_rls_helper_privileges |
| supabase/migrations/20260928060000_unify_customer_meter_intake.sql | 44cbaedf9c1efbde5867c1e06b9e20252020f0bc | UNMATCHED | No verified association |
| supabase/migrations/20260928060100_maintenance_memo_lifecycle.sql | 3094e1420f767c4f4c5a4c6afb8081aed5f44c22 | UNMATCHED | No verified association |
| supabase/migrations/20260928060200_automate_interruption_and_asset_numbering.sql | de614aab73cc644ab0b621f09e6de603d1f6eecf | NAME | 20260928135835:20260928060200_automate_interruption_and_asset_numbering |
| supabase/migrations/20260928180000_field_collection_billing_hardening.sql | c6c52528e7d0558d0af27a2612fc2351aa60334a | NAME | 20260928143526:20260928180000_field_collection_billing_hardening |
| supabase/migrations/20260928183000_meter_identity_constraints.sql | 00fded54a5b43c5b38ca154f7de5e3b4e8413ba0 | CONTENT | 20260928143810:20260928183000_meter_identity_constraints |
| supabase/migrations/20260928184500_remove_manual_invoice_rpc_access.sql | e2d71d00c6c016ddd1262b6dbd2adc6b21ddf253 | CONTENT | 20260928143907:20260928184500_remove_manual_invoice_rpc_access |
| supabase/migrations/20260928190000_billing_maintenance_fk_indexes.sql | 960f9ef36ada49a7bf51e2ef8ec9c728d2415591 | CONTENT | 20260928143923:20260928190000_billing_maintenance_fk_indexes |
| supabase/migrations/20260928193000_revoke_postgis_client_surface.sql | 3cfe27633d6f54e5cce0569f4a93014f706cb1de | NAME | 20260928144348:20260928193000_revoke_postgis_client_surface |
| supabase/migrations/20260928194000_revoke_postgis_public_grants.sql | 0eb11e6675b5fe3efeb2012793bf30c44bf8b994 | NAME | 20260928144402:20260928194000_revoke_postgis_public_grants |
| supabase/migrations/20260928195000_enable_field_billing_realtime.sql | a5d7e156b9d18e40f5609c3cd28f69a644e8ab74 | NAME | 20260928151529:20260928195000_enable_field_billing_realtime |
| supabase/migrations/20260928200000_restore_private_schema_boundary.sql | 339419984a4d7ab748d48eab64b897c4b36c2a23 | CONTENT | 20260928145109:20260928200000_restore_private_schema_boundary |
| supabase/migrations/20260928210000_fair_variable_period_billing.sql | e93767456ff6cb9d0b274b5bb224f87444232a6b | CONTENT | 20260928154457:fair_variable_period_billing_20260928_v2 |
| supabase/migrations/20260928211000_allow_recorded_reading_invoice_binding.sql | 823ebaa93eb136baef67a54eff38f57d53d33060 | CONTENT | 20260928154607:allow_recorded_reading_invoice_binding_20260928 |
| supabase/migrations/20260928212000_billing_integrity_followup.sql | e1825a1ccd1320b9d4d5e830cc7b36f598120deb | CONTENT | 20260928154647:billing_integrity_followup_20260928 |
| supabase/migrations/20260928223000_root_security_write_boundaries.sql | 823de603a17ce499d92ed6c2b0283778e82586a9 | UNMATCHED | No verified association |
| supabase/migrations/20260928223500_revoke_postgis_catalog_client_grants.sql | 03384b7435bf38c97496731a02e189b1287e284d | UNMATCHED | No verified association |
| supabase/migrations/20260928224000_revoke_legacy_financial_rpcs.sql | 19e0ea154d90ec86ec97f1f1f6dac30c4961aa9c | CONTENT | 20260928162105:revoke_legacy_financial_rpcs_20260928 |
| supabase/migrations/20260928230000_production_fk_indexes.sql | 6168830936723b518e5e8f56579c13e7bd4f8a56 | UNMATCHED | No verified association |
| supabase/migrations/20260928231500_remove_duplicate_indexes_and_profile_policy.sql | 24e05da42d39a2fa5001562ee1841f9a9f036485 | CONTENT | 20260928162453:remove_duplicate_indexes_and_profile_policy_20260928 |
| supabase/migrations/20260928232000_index_private_foreign_keys.sql | 454c94960ca6ad0b8c84fd2386bd9003cd842bad | UNMATCHED | No verified association |
| supabase/migrations/20260929003000_automatic_customer_meter_link_date.sql | 813e5a6b3e8a2b80777cc0aaacff48c9f26fca72 | UNMATCHED | No verified association |
| supabase/migrations/20260929010000_repair_audit_logs_user_index.sql | c51b6ea34d762e7873e2b7050f3ec33931417eac | UNMATCHED | No verified association |
| supabase/migrations/20260929015000_repair_audit_lineage_columns.sql | 8a70b22551a0e0cf99fd644645356af979ce418e | UNMATCHED | No verified association |
| supabase/migrations/20260929020000_meter_reading_quality_engine.sql | 9b6cd047835fe6831ba01e8dcb7367d049039e70 | UNMATCHED | No verified association |
| supabase/migrations/20260929023000_meter_reading_quality_review_workflow.sql | fcb8a0c852bf1ff5f74e54c2e112a33bfcc02c38 | UNMATCHED | No verified association |
| supabase/migrations/20260929030000_meter_readings_quality_reviewed_by_index.sql | 21ac32121ffcb367b64ee0cb6edb1cbadfff9b97 | UNMATCHED | No verified association |
| supabase/migrations/20260929182000_governed_tariff_creation.sql | bb7705394fe4b1a9d664562953e0f214021fa686 | NAME | 20260929180957:governed_tariff_creation |
| supabase/migrations/20260929205750_remove_service_role_user_provisioning.sql | f709c2f4de0811f4f881637841532d51cb71186f | VERSION | 20260929205750:remove_service_role_user_provisioning |
| supabase/migrations/20260929210000_remove_service_role_language_from_profile_trigger.sql | a09ea2dc9d103019357b479ad54b0bdb5bf8b0c1 | NAME | 20260929210049:remove_service_role_language_from_profile_trigger |
| supabase/migrations/20260929221120_harden_maintenance_workflow_rpcs.sql | 5e85b444dde0b29046c722a5cae8b63ec6fd8166 | VERSION | 20260929221120:harden_maintenance_workflow_rpcs |
| supabase/migrations/20260929221219_add_governed_service_interruption_creation.sql | b908ad8a4a517e7c598db2f3148840265004cb05 | VERSION | 20260929221219:add_governed_service_interruption_creation |
| supabase/migrations/20260929221300_lock_maintenance_rpc_public_execution.sql | 24b1d7db7ed1d0bc3db703fe05b8123e39c52014 | CONTENT | 20260929221323:lock_maintenance_rpc_public_execution |
| supabase/migrations/20260929230000_water_production_measurement_kernel.sql | 9918d329c74fe9cb4b190adf45a9a6ffab65692e | NAME | 20260929203258:water_production_measurement_kernel |
| supabase/migrations/20260929230500_water_production_measurement_rpc.sql | 2f10ae35380f4507dce003ce0e98dc9fe6f7d6d2 | NAME | 20260929203318:water_production_measurement_rpc |
| supabase/migrations/20260929231000_four_operational_roles_provisioning.sql | 68e884a7394310aaeda3ec604eff09f503f28538 | NAME | 20260929203348:four_operational_roles_provisioning |
| supabase/migrations/20260929231500_water_production_evidence_storage.sql | 6c23dc0466e40e3ac7a8e5ba4f793c7aa1459960 | NAME | 20260929203554:water_production_evidence_storage |
| supabase/migrations/20260929232000_water_production_authorization_hardening.sql | e0dc635079acfde5ddad2b7f15e4a5f8096390b2 | NAME | 20260929203800:water_production_authorization_hardening |
| supabase/migrations/20260929232500_central_governance_fourth_operational_role_scope.sql | 8039a0f8fed875a604cffdf330cdc5b32aa855ce | NAME | 20260929204037:central_governance_fourth_operational_role_scope |
| supabase/migrations/20260930123211_production_maintenance_lifecycle_final.sql | cde2ba60ac9d0227bb0f32e3a817360e03e601c9 | VERSION | 20260930123211:production_maintenance_lifecycle_final |
| supabase/migrations/20260930123455_maintenance_monthly_accounting_correction.sql | fe9d4028e78720fea0abede583ea92427ebb54e3 | VERSION | 20260930123455:maintenance_monthly_accounting_correction |
| supabase/migrations/20260930125751_move_btree_gist_to_extensions_schema.sql | a173f1165a34b3bd359fd6a661032f8ba564b40a | VERSION | 20260930125751:move_btree_gist_to_extensions_schema |
| supabase/migrations/20260930150000_governed_operational_reporting.sql | 138f3403c40817b0a6ef93db5b2b4b326b8fd9e9 | NAME | 20260930130330:governed_operational_reporting |
| supabase/migrations/20260930160000_lock_mizan_security_definer_rpc_execution.sql | 2cf3ff2be13819f5257cf40110a6491353914411 | NAME | 20260930135345:lock_mizan_security_definer_rpc_execution |
| supabase/migrations/20260930173000_production_operational_governance_final.sql | e4d57036d6bcac98ed05ba40d36f7f380ee50895 | NAME | 20260930144738:production_operational_governance_final |
| supabase/migrations/20260930174500_production_operational_governance_meter_derivation.sql | 3a1cca9f5fa33756e7e1046230d051d205eb0bf8 | NAME | 20260930144951:production_operational_governance_meter_derivation |
| supabase/migrations/20260930175000_production_operational_governance_asset_write_boundary.sql | 3d79cb19f0daa95323e9d582a3cb09e103d14f26 | NAME | 20260930145036:production_operational_governance_asset_write_boundary |
| supabase/migrations/20260930175500_retire_legacy_interruption_rpc_paths.sql | ab07096e4f76aa37b0cc818dfb657216b00a6eec | UNMATCHED | No verified association |
| supabase/migrations/20260930181000_production_performance_foreign_key_indexes.sql | 6ce7cde803cbb0d20da2f1ce09d65238e9b64217 | NAME | 20260930145620:production_performance_foreign_key_indexes |
| supabase/migrations/20260930182000_retire_legacy_operational_rpc_paths.sql | 42946945f6375b132cea8e8a895feb1614ec7372 | NAME | 20260930145941:retire_legacy_operational_rpc_paths |
| supabase/migrations/20260930190000_fix_interruption_evidence_phase_and_server_timestamp.sql | 5a4ec9aac36f146f83ea48205fc461a53d62d7d4 | NAME | 20260930153848:fix_interruption_evidence_phase_and_server_timestamp |
| supabase/migrations/20260930190500_lock_interruption_evidence_to_maintenance_execution.sql | bccf6ca92541aef4f0ce103bb53fee3b272ef27b | CONTENT | 20260930154051:lock_interruption_evidence_to_maintenance_execution |
| supabase/migrations/20260930195500_harden_interruption_evidence_storage_boundary.sql | c221e9dc30fb3a902d69a87aa208605fbeb843eb | NAME | 20260930155105:harden_interruption_evidence_storage_boundary |
| supabase/migrations/20260930200500_revoke_service_role_operational_reporting.sql | 8b8e52d92c9aa1a7b8b8cb1e16a64bc5b8308608 | NAME | 20260930155933:revoke_service_role_operational_reporting |
| supabase/migrations/20260930210000_harden_production_measurement_capture_authority.sql | d5bf2a6cc0e1a3bfbc70e84c64e623a6f5e3c4d0 | CONTENT | 20260930195012:20260930210000_harden_production_measurement_capture_authority |
| supabase/migrations/20260930210100_harden_interruption_evidence_function.sql | a2a769c6530f621648c696f150fd453b3234d8dc | CONTENT | 20260930195019:20260930210100_harden_interruption_evidence_function |
| supabase/migrations/20260930210200_harden_interruption_evidence_grants.sql | f79cadf39ef4761d0f254892fcc1ca2e6361360c | CONTENT | 20260930195026:20260930210200_harden_interruption_evidence_grants |
| supabase/migrations/20260930210300_fix_water_balance_semantics.sql | 2cc38a96547f80e70f1c013084f7ca4d9bef9b54 | CONTENT | 20260930195029:20260930210300_fix_water_balance_semantics |
| supabase/migrations/20260930210400_harden_postgis_metadata_dml_boundary.sql | 93754b8462bdd611f085b88dd5f3e36421118c3d | AMBIGUOUS | 20260930174318:harden_postgis_metadata_dml_boundary; 20260930195034:20260930210400_harden_postgis_metadata_dml_boundary |
| supabase/migrations/20260930210500_enforce_production_meter_physical_identity.sql | 016f7396671095f3506d5fd23a1f53756a431c0e | CONTENT | 20260930195037:20260930210500_enforce_production_meter_physical_identity |
| supabase/migrations/20260930210600_align_four_operational_role_slots.sql | 8fc5c1d7b900d2d3bc42b923c54dc4ba8eb0e2b4 | CONTENT | 20260930195041:20260930210600_align_four_operational_role_slots |
| supabase/migrations/20260930210700_govern_ai_log_write_path.sql | d1a852a95907d0e5de1a59ab78a6b10af2894eed | CONTENT | 20260930195045:20260930210700_govern_ai_log_write_path |
| supabase/migrations/20260930230000_revoke_postgis_estimatedextent_client_execution.sql | a62ec933e2e8016069353f197dbba6359257cdd7 | NAME | 20260929212100:revoke_postgis_estimatedextent_client_execution |
| supabase/migrations/20260930235000_revoke_public_structural_table_privileges.sql | 30e2d51b1d1c07c1448ec758fac1b9f71dc39bc9 | UNMATCHED | No verified association |
| supabase/migrations/20260930240000_remove_legacy_service_role_provisioning_final.sql | 9da29da81c7d705c356748f521e755eaa956f9ae | NAME | 20260929215435:remove_legacy_service_role_provisioning_final |
| supabase/migrations/20261001013000_enforce_project_scoped_relationships.sql | 483c6dcf9f60bffc75122637218b64a0954a1680 | CONTENT | 20260930232502:20261001013000_enforce_project_scoped_relationships |
| supabase/migrations/20261001014000_protect_password_state_update.sql | d9cc308b3b0ce2cd0a133d4e3f05b4424bc99cf7 | CONTENT | 20260930232506:20261001014000_protect_password_state_update |
| supabase/migrations/20261001015000_align_yemen_business_day_reporting.sql | 1a7df0a085bf95f75b87fa1e82bfffedf5c631e5 | CONTENT | 20260930232511:20261001015000_align_yemen_business_day_reporting |
| supabase/migrations/20261001016000_govern_existing_customer_meter_creation.sql | a66b0638f3fd81f8c46b2b3bed00099a9934fa11 | CONTENT | 20260930232515:20261001016000_govern_existing_customer_meter_creation |
| supabase/migrations/20261001017000_restore_authenticated_private_schema_usage_for_invoker_reports.sql | 037105b3d3183845c7948680398eb33469e3b5ef | NAME | 20260930234622:20261001017000_restore_authenticated_private_schema_usage_for_invoker_reports |
| supabase/migrations/20261001018000_fix_payment_recording_locking.sql | 381ff34871c0d3efeb9643da74fa30a20df6a159 | CONTENT | 20261001144224:20261001018000_fix_payment_recording_locking |
| supabase/migrations/20261001019000_fix_permission_resolution_parameter_collision.sql | 4ed9e7f21950a029ff56108fe1bb45aa3ebb07c7 | CONTENT | 20261001131826:20261001019000_fix_permission_resolution_parameter_collision |
| supabase/migrations/20261001150000_fix_profile_update_policy_recursion.sql | 6d99f88fa348be344641aef87844ca1d9d3a5f91 | CONTENT | 20261001152927:20261001150000_fix_profile_update_policy_recursion |
| supabase/migrations/20261017170000_require_active_project_tenant_for_access.sql | 7a1dd8797f6f3a75b1d8901631c59954411e94f4 | UNMATCHED | No verified association |
| supabase/migrations/20261017180000_preserve_customer_financial_history.sql | 1da9aef1b118e029d0f0d9a69c14aa55a1330035 | UNMATCHED | No verified association |
| supabase/migrations/20261018150000_add_meter_reading_client_capture_id.sql | 4f0841af7e63a4331c6347e970c8c3d44c576397 | UNMATCHED | No verified association |
| supabase/migrations/20261021130304_enable_rls_on_private_operational_tables.sql | 6c90cc8d1f0a2aa974fedd47288d43e20b93426d | VERSION | 20261021130304:enable_rls_on_private_operational_tables |
| supabase/migrations/20261024150000_allow_operations_maintenance_profile_role.sql | 48e8eab69cd53f291897e3716be33ce9e390f81a | NAME | 20261025185628:allow_operations_maintenance_profile_role |
| supabase/migrations/20261024170000_scope_payment_idempotency_replay.sql | 7cb44479458774efd935c7504c265c721865cd0d | UNMATCHED | No verified association |
| supabase/migrations/20261025120000_recover_idempotent_meter_capture_after_deactivation.sql | b2e0c53ee8af7eab26cd78d3216e5eb5fbb33e6a | CONTENT | 20261025185250:recover_idempotent_meter_capture_after_deactivation |
| supabase/migrations/20261025121000_restore_meter_business_date_contract.sql | 6d8dae9f1b029e7f280a8e4e2f9a895a160e08c6 | CONTENT | 20261025185310:restore_meter_business_date_contract |
| supabase/migrations/20261025122000_restore_audit_event_id_contract.sql | 7861386f3a6e290c3a0f217c52989efb0b365f00 | CONTENT | 20261025185317:restore_audit_event_id_contract |
| supabase/migrations/20261025123000_use_tenant_timezone_for_mrx_billing.sql | f446d6d883511708098f9214f28e263da0766b88 | CONTENT | 20261025185429:use_tenant_timezone_for_mrx_billing |
| supabase/migrations/20261025124000_persist_production_reading_ocr_metadata.sql | cb59c5adde9486b175ff69eaafd12dac810be8b4 | NAME | 20261025185514:persist_production_reading_ocr_metadata |
| supabase/migrations/20261025125000_reconcile_subtenant_onboarding_claim_rpc.sql | 65c02c5df812d3e429609861e22dae5dc8d9042f | NAME | 20261025185526:reconcile_subtenant_onboarding_claim_rpc |
| supabase/migrations/20261025130000_protect_invoice_customer_history.sql | f0020bf6b615956f212f014a3c42fd5c3bbd9504 | NAME | 20261025185532:protect_invoice_customer_history |
| supabase/migrations/20261026120000_align_four_operational_role_invariant.sql | 43b8bbf86e2fe5400c44b01cf545b1451d6a80a9 | UNMATCHED | No verified association |
| supabase/migrations/20261026150000_revoke_client_execute_on_private_trigger_routines.sql | 9abd25cc89ac155e44cb616747a4acdbb2adc730 | NAME | 20261026194339:revoke_client_execute_on_private_trigger_routines |
| supabase/migrations/20261027100000_revoke_service_role_customer_household_history.sql | b6f916f217e22b48aa4b02d7d6e0d3bf2ccfd218 | UNMATCHED | No verified association |
| supabase/migrations/20261027120000_revoke_api_role_maintain_privileges.sql | 7572645d55af314e15bbe4367a4474fcd4e3274b | CONTENT | 20261027200209:20261027120000_revoke_api_role_maintain_privileges |
| supabase/migrations/20261027130000_align_reference_admin_rls_helper.sql | eb7624eb418ea67e44dd6156354f6d0e615f9adb | NAME | 20261027200222:20261027130000_align_reference_admin_rls_helper |
| supabase/migrations/20261128160000_durable_interruption_evidence_upload_intents.sql | bb40a3b934897c27ae5ddf4f9fbcaff592792d50 | UNMATCHED | No verified association |
| supabase/migrations/20261128170000_enforce_intent_finalization_in_interruption_rpc.sql | c190190ca9ddc70bc7b6a4c00ac52b8029ce7d42 | UNMATCHED | No verified association |
| supabase/migrations/20261128180000_harden_intent_expiry_and_upload_gate.sql | d6ba95573d8bcf2d65505032c0bd2179904a1629 | UNMATCHED | No verified association |
| supabase/migrations/20261128190000_resolve_current_storage_object_metadata.sql | 08b4f1589ebeabe4b3a0d72e75d86ee1080dfdff | UNMATCHED | No verified association |
| supabase/migrations/20261128200000_add_claimed_staged_evidence_cleanup_rpc.sql | ff44f89e64e4975d338fb334f635114e04a42749 | UNMATCHED | No verified association |
| supabase/migrations/20261128210000_preserve_cleanup_reference_conflict_state.sql | 5952e2517bdcfcc7d65fdab79f5d9afc82b2ce32 | UNMATCHED | No verified association |
| supabase/migrations/20261128220000_make_cleanup_claim_retry_idempotent.sql | 7c3dbae909864aa5550607cdacdf5096f061df9a | UNMATCHED | No verified association |
| supabase/migrations/20261128230000_add_owned_evidence_intent_lookup.sql | deb8fb6c12e302dda816bee43540943b3d8a3753 | UNMATCHED | No verified association |
| supabase/migrations/20261128240000_recheck_references_at_storage_delete.sql | 6fb30b83ab10daa05536a2270f9b9d68c9e8da1c | UNMATCHED | No verified association |
| supabase/migrations/20261128250000_block_multiversion_staged_cleanup.sql | ce133c3f792b89c9fccded58e98de83ed9c437d3 | UNMATCHED | No verified association |
| supabase/migrations/20261128260000_preserve_intent_audit_without_operational_delete_fks.sql | bdd5a3b27106d58fccbd6139e69ed22bfc445879 | UNMATCHED | No verified association |
| supabase/migrations/20261128270000_revalidate_interruption_before_staged_upload.sql | 9376c6c447d24332eebfb62a15bc3b9bc4ac6f44 | UNMATCHED | No verified association |
| supabase/migrations/20261128280000_revoke_service_role_interruption_lifecycle_rpc_execution.sql | 9bb901f32712cafb1352666619cb92849e9d1494 | UNMATCHED | No verified association |
| supabase/migrations/20261129001000_fix_operational_numbering_record_dispatch.sql | b1be92142b1d2884c30eda40e45017759263a3a1 | UNMATCHED | No verified association |
| supabase/migrations/20261130120000_projects_select_authorization_kernel.sql | 3f96c4f9b4730f383e0b2af6ec5b03a888e421a4 | UNMATCHED | No verified association |
| supabase/migrations/20261130130000_profiles_select_authorization_kernel.sql | 04921f9a86e8a13f0b5458472f189041b33dd70c | UNMATCHED | No verified association |
| supabase/migrations/20261201120000_a3_rls_migration_apply_and_verify.sql | 3779b82cc8b07fa64f83d0b99a0f4abfd1e4f0ef | UNMATCHED | No verified association |
| supabase/migrations/20261201130000_grant_legacy_helpers_transitional.sql | 602ab534315e0ce4171f86d590a92518187810f4 | UNMATCHED | No verified association |
| supabase/migrations/20261204100000_wp01_water_balance_availability_and_observation_time.sql | 55ef1df53c521291b7941eca38206356d528cebd | UNMATCHED | No verified association |
| supabase/migrations/20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite.sql | 1cfce4e74607cebac9f19038edec628ba8aa9273 | NAME | 20261205143507:20261204110000_wp05_field_tasks_rls_and_fixed_fee_finite |
| supabase/migrations/20261205120000_wp06_payment_role_permission_alignment.sql | 7fba219b94cb6f57727090f2b10d312d0f377aca | CONTENT | 20261205210154:20261205120000_wp06_payment_role_permission_alignment |
| supabase/migrations/20261205183000_wp07_tenant_metadata_select_rls.sql | d02d7f24ea92d83620376ee4169fecc21b3e6777 | CONTENT | 20261205212104:20261205183000_wp07_tenant_metadata_select_rls |
| supabase/migrations/20261206143244_fix_claim_prevent_rebinding.sql | f8ae804670bdae5798c110c139949b77032e2992 | VERSION | 20261206143244:20261206090000_fix_claim_prevent_rebinding |
| supabase/migrations/20261206182000_login_claim_schema_resolution_01.sql | 86817315ea7881150b931405bffe5a079e42fc86 | CONTENT | 20261206191026:20261206182000_login_claim_schema_resolution_01 |
| supabase/migrations/20261206190000_tenant_email_reservations.sql | 080afd994a87dd4e6b32731e9216cd709cfefa84 | CONTENT | 20261206211718:20261206190000_tenant_email_reservations |
| supabase/migrations/20261206193000_email_acceptance_boundaries.sql | 833f4696e49bd1eff6ca919347bfc60dfc4d6ef4 | UNMATCHED | No verified association |
| supabase/migrations/20261207001000_fix_handle_new_user_metadata_guard.sql | 58197a32fd27ec08b3c68d79dee97f32d5756ec3 | CONTENT | 20261206211727:20261207001000_fix_handle_new_user_metadata_guard |
| supabase/migrations/20261207180000_a3_rls_compatibility_apply_and_verify.sql | b5f2b26dc19732eca4153fe2e042d7fceca3726d | CONTENT | 20261207165728:a3_rls_compatibility_apply_and_verify |
| supabase/migrations/20261207210000_section6_project_period_closure.sql | a022c57131708a6d700aa88dfd6330e84d9113bb | CONTENT | 20261207174402:section6_project_period_closure |
| supabase/migrations/20261207223000_g7_security_hardening.sql | c3e8bbed7c60c34929c9b7b052fd3ad937c8fafa | CONTENT | 20261207185627:g7_security_hardening |
| supabase/migrations/20261208090000_g8_root_cause_remediation.sql | 98a44abcd4b3c36eff3b2d2549786588ad251ab9 | UNMATCHED | No verified association |
| supabase/migrations/20261208100000_g8_production_baseline_sync_and_remediation.sql | e63ba623eda9051843c6f86302f9f6d6548b2802 | CONTENT | 20261208140013:g8_production_baseline_sync_and_remediation |
| supabase/migrations/20261208180000_g8_contract_gap_closure.sql | 3d1e4789f156dc2aa05e6daeeebb37f0e2f21226 | CONTENT | 20261208145916:g8_contract_gap_closure |
| supabase/migrations/20261208200000_g8_reliability_and_accuracy.sql | 27d2cacac44106d2e0a5471e3970f2e0588b86a8 | CONTENT | 20261208194012:g8_reliability_and_accuracy |
| supabase/migrations/20261208213000_g8_tanks_iwa_invoice_pdf.sql | 322b76af749285036d040ab23b297f8fb9965162 | CONTENT | 20261208202932:g8_tanks_iwa_invoice_pdf |
| supabase/migrations/20261209120000_wave2_infrastructure.sql | 4b983c1bf18d78754043bad686c130c5582861cd | CONTENT | 20261209193932:20261209120000_wave2_infrastructure |
| supabase/migrations/20261209140000_wave3_billing_and_period_governance.sql | 66f0a2dd6c94a10379093a01d50c138295b4f323 | CONTENT | 20261209200747:20261209140000_wave3_billing_and_period_governance |
| supabase/migrations/20261209160000_wave4_supervisory_reporting.sql | 1484a15c0a5e1568f86f88df98ca1bcbe8f20f01 | CONTENT | 20261209200802:20261209160000_wave4_supervisory_reporting |
| supabase/migrations/20261211010000_ops_fix_01_manual_work_order_authorization.sql | 97ecca4b1696dee696b096a7891fd7367eecad7c | NAME | 20261211223148:ops_fix_01_manual_work_order_authorization |
| supabase/migrations/20261211011000_ops_fix_02_work_order_assignee_identity.sql | 62a7e3789cfcf4e245895e7d1efea04bdf7b01b2 | NAME | 20261211223456:ops_fix_02_work_order_assignee_identity |
| supabase/migrations/20261211012000_ops_fix_05_operational_report_authorization.sql | fb3efd85a09468dda062bce3e415ffb7dc52b7ad | NAME | 20261211223720:ops_fix_05_operational_report_authorization |
| supabase/migrations/20261211012500_ops_fix_05a_metrics_error_priority.sql | b01c37d67d4dab76efd105f1ab7ca5f4058f2217 | NAME | 20261211224128:ops_fix_05a_metrics_error_priority |
| supabase/migrations/20261215_radical_financial_continuity.sql | f23bd0a97d91fe858d3a64e2592e85aae13a5e0e | CONTENT | 20261212203738:20261215_radical_financial_continuity |
| supabase/migrations/20261216_invoice_cycle_fix.sql | 7d9b5b045bbb0642fb7944dd97b1793d69cb5519 | CONTENT | 20261212204203:20261216_invoice_cycle_fix |
| supabase/migrations/20261217010000_wp_sync_01_work_order_and_manifest.sql | 8192f483fda64dbcdc4da8f2b14c7ee06c24d962 | CONTENT | 20261214143918:20261217010000_wp_sync_01_work_order_and_manifest |
| supabase/migrations/20261217020000_wp_sec_01_security_definer_and_duty_separation.sql | 573c08129e5f77e3300a28f13d8c3600622bd290 | CONTENT | 20261214143939:20261217020000_wp_sec_01_security_definer_and_duty_separation |
| supabase/migrations/20261217030000_wp_closure_and_baseline_governance.sql | b6e885cf3217ebe3a8f5b0bd95a8193e386e0274 | CONTENT | 20261214144000:20261217030000_wp_closure_and_baseline_governance |
| supabase/migrations/20261217040000_wp_metrics_offline_and_final_acceptance.sql | 5bd5a839c0223a4eb1561ae8a57b402a1547d041 | CONTENT | 20261214144022:20261217040000_wp_metrics_offline_and_final_acceptance |
| supabase/migrations/20261220_platform_admin_d012_alignment.sql | 7fc59ad065090e962d759d0f66816d51dc87b259 | CONTENT | 20261214194349:20261220_platform_admin_d012_alignment |

### 4.2 Production records without unique associated file

| Version | Name | Stored statements |
| --- | --- | --- |
| 20260924191021 | api_privilege_hardening | 1 |
| 20260924191025 | rls_and_query_plan_hardening | 1 |
| 20260924192155 | lock_down_internal_auth_helpers | 1 |
| 20260924192232 | tighten_security_definer_search_path | 1 |
| 20260924192316 | lock_down_public_default_privileges | 1 |
| 20260924193943 | auth_provisioning_hardening | 1 |
| 20260924194019 | auth_provisioning_hardening_020 | 1 |
| 20260924194117 | tenant_policy_runtime_fix_021 | 1 |
| 20260924194157 | audit_writer_022 | 1 |
| 20260924194332 | audit_fk_immutability_023 | 1 |
| 20260924200401 | 024_critical_table_privilege_minimization | 1 |
| 20260924213814 | 025_mrx_meter_identity_verification | 1 |
| 20260924214229 | drop_legacy_mrx_capture_signature | 1 |
| 20260925134447 | mrx_idempotency_authorization_order_027 | 1 |
| 20260925134538 | restrict_postgis_estimatedextent_rpc_surface_028 | 1 |
| 20260925134551 | remove_postgis_estimatedextent_public_execute_028_fix | 1 |
| 20260925142316 | explicit_anon_rpc_hardening_029 | 1 |
| 20260925143834 | 030_subscriber_single_page_data_model | 1 |
| 20260925144036 | 031_meter_identity_and_active_link_integrity | 1 |
| 20260925150650 | hierarchical_tenant_governance | 1 |
| 20260925201955 | enforce_subtenant_operational_roles | 1 |
| 20260925202453 | 032_service_interruptions_fk_indexes_and_profiles_rls_initplan | 1 |
| 20260925204608 | lock_down_security_definer_function_execution | 1 |
| 20260925204732 | harden_profile_role_immutability_for_clients | 1 |
| 20260925204926 | lock_down_mizan_has_permission_execution | 1 |
| 20260925205337 | critical_table_privilege_minimization_033 | 1 |
| 20260925211241 | enforce_operational_rpc_write_boundaries | 1 |
| 20260925212008 | 034_lock_operational_billing_rpc_execution | 1 |
| 20260925212307 | 035_enforce_update_write_boundaries | 1 |
| 20260925212824 | service_interruptions_audit | 1 |
| 20260925212832 | lock_down_security_definer_function_execution | 1 |
| 20260925212837 | harden_profile_role_immutability_for_clients | 1 |
| 20260925212922 | enforce_operational_rpc_write_boundaries | 1 |
| 20260925212955 | lock_down_postgis_estimatedextent_execution | 1 |
| 20260926151718 | lock_down_postgis_estimatedextent_execute_final | 1 |
| 20260926152316 | lock_down_private_trigger_helpers_execute | 1 |
| 20260926161627 | bind_invoice_to_mrx_reading | 1 |
| 20260926161641 | bind_invoice_to_mrx_reading | 1 |
| 20260926163619 | harden_postgis_estimatedextent | 1 |
| 20260926164025 | harden_postgis_catalog_and_index_integrity | 1 |
| 20260926171655 | remove_legacy_invoice_overload_20260926200000 | 1 |
| 20260926172130 | finalize_invoice_source_and_tariff_write_boundary_20260926210000 | 1 |
| 20260926181010 | 20260926234500_finalize_subtenant_user_claim_flow | 1 |
| 20260926181141 | 20260926235500_complete_subtenant_project_baseline_provisioning | 1 |
| 20260927190248 | fix_profiles_self_read_for_authenticated_users | 1 |
| 20260927190409 | restore_profiles_authenticated_select_grant | 1 |
| 20260927203014 | fix_subtenant_provision_extension_qualification | 1 |
| 20260928134659 | 20260928062000_unified_subscriber_maintenance_workflows | 1 |
| 20260928134902 | 20260928063000_automatic_interruption_numbering | 1 |
| 20260928135219 | 20260928064000_fix_unified_meter_creation_flag | 1 |
| 20260928135631 | 20260928060000_unify_customer_meter_and_maintenance_records | 1 |
| 20260928154451 | fair_variable_period_billing_20260928 | 1 |
| 20260928161917 | root_security_write_boundaries_20260928 | 1 |
| 20260928161956 | revoke_postgis_catalog_client_grants_20260928 | 1 |
| 20260928162200 | production_fk_indexes_20260928 | 1 |
| 20260928162503 | index_private_foreign_keys_20260928 | 1 |
| 20260929142208 | meter_reading_quality_engine_20260929020000 | 1 |
| 20260929142236 | meter_reading_quality_review_workflow_20260929023000 | 1 |
| 20260929143405 | meter_readings_quality_reviewed_by_index_20260929030000 | 1 |
| 20260929145247 | 20260929160000_lock_postgis_client_surface_parity | 1 |
| 20260929145409 | 20260929160500_explicit_postgis_client_grants_lockdown | 1 |
| 20260929211752 | revoke_anon_postgis_estimatedextent | 1 |
| 20260929215432 | remove_public_structural_privileges_final | 1 |
| 20260929215439 | revoke_postgis_extent_client_execution_final | 1 |
| 20260930145201 | retire_legacy_service_interruption_rpc_paths | 1 |
| 20260930152617 | retire_legacy_operational_rpc_paths_live | 1 |
| 20260930174012 | harden_production_measurement_capture_authority | 1 |
| 20260930174030 | harden_interruption_evidence_function | 1 |
| 20260930174118 | harden_interruption_evidence_grants | 1 |
| 20260930174318 | harden_postgis_metadata_dml_boundary | 1 |
| 20260930174339 | align_operational_reporting_and_water_balance_semantics | 1 |
| 20260930174644 | enforce_production_meter_physical_identity | 1 |
| 20260930195034 | 20260930210400_harden_postgis_metadata_dml_boundary | 1 |
| 20261026183644 | align_four_operational_role_invariant_20261026120000 | 1 |
| 20261026220523 | revoke_service_role_customer_household_history_20261027 | 1 |

### 4.3 Multi-file associations (if any)

None in this comparison.

## 5. Supabase Advisors — §11.7

Both post-change advisor types were fetched and reviewed. All returned findings are listed below, with advisor-supplied level and remediation link. Review completed is the literal requirement; no assertion of zero risk or remediation. All findings remain recorded, including accepted platform exceptions and observations requiring further evidence. No change made. Security findings 72; performance findings 112; total 184 (finding instances, not 184 unique vulnerabilities).

| Type | Lint | Level | Count | Disposition | Remediation |
| --- | --- | --- | --- | --- | --- |
| security | rls_enabled_no_policy | INFO | 11 | Observation / Requires Further Evidence: RLS without a policy is default-deny for ordinary non-bypass roles; three public tables also deny authenticated writes in ACL matrix. Private effective ACL and intended helper access require separate review; no bypass or exploit established. | https://supabase.com/docs/guides/database/database-linter?lint=0008_rls_enabled_no_policy |
| security | rls_disabled_in_public | ERROR | 1 | Verified platform-managed deviation; public.spatial_ref_sys specifically covered by owner-accepted constraint DELIVERY_PACK.md:93. Preserve disposition; do not claim ACL revoked. | https://supabase.com/docs/guides/database/database-linter?lint=0013_rls_disabled_in_public |
| security | extension_in_public | WARN | 1 | Verified configuration observation; relates to PostGIS platform constraint. Extension migration feasibility/impact remains a separate owner decision; not a blanket waiver. | https://supabase.com/docs/guides/database/database-linter?lint=0014_extension_in_public |
| security | anon_security_definer_function_executable | WARN | 3 | Accepted platform-managed PostGIS constraint for the three st_estimatedextent signatures (DELIVERY_PACK.md:93). No app-specific anon definer in current catalog; accepted exception is not remediation. | https://supabase.com/docs/guides/database/database-linter?lint=0028_anon_security_definer_function_executable |
| security | authenticated_security_definer_function_executable | WARN | 55 | Requires Further Evidence per exposed signature; authenticated EXECUTE is intentional for some RPCs and is not proof of unauthorized behavior. CC-05 five signatures have prior structural guard evidence; local WP-SEC-01 is not full production behavior. PostGIS entries inherit the scoped accepted constraint. | https://supabase.com/docs/guides/database/database-linter?lint=0029_authenticated_security_definer_function_executable |
| security | auth_leaked_password_protection | WARN | 1 | Open security configuration finding; validate plan/config and owner-approved remediation separately. No settings changed, no password exposed. | https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection |
| performance | unindexed_foreign_keys | INFO | 33 | Performance observation; review query plans and workload before index design; no measured production regression established. | https://supabase.com/docs/guides/database/database-linter?lint=0001_unindexed_foreign_keys |
| performance | unused_index | INFO | 78 | Performance observation; usage statistic alone is not deletion justification. Review statistics window, constraint/index dependencies and workload before any change. | https://supabase.com/docs/guides/database/database-linter?lint=0005_unused_index |
| performance | multiple_permissive_policies | WARN | 1 | Performance observation: tenants authenticated SELECT policies sel_tenants_copilot_scope and tenant_self_read. Verify semantic union and query plans before any consolidation. | https://supabase.com/docs/guides/database/database-linter?lint=0006_multiple_permissive_policies |

### 5.1 All advisor findings (actual response, grouped by tool severity)

#### security

**rls_enabled_no_policy — INFO — 11** ([remediation](https://supabase.com/docs/guides/database/database-linter?lint=0008_rls_enabled_no_policy))

| # | Finding (tool result) | Observed at (if supplied) |
| --- | --- | --- |
| 1 | Table \`private.a3_compatibility_policy_backup\` has RLS enabled, but no policies exist | 2026-12-14T20:20:09.745Z |
| 2 | Table \`private.admin_password_reset_tokens\` has RLS enabled, but no policies exist | 2026-12-14T20:20:09.745Z |
| 3 | Table \`private.customer_household_history\` has RLS enabled, but no policies exist | 2026-12-14T20:20:09.745Z |
| 4 | Table \`private.mizan_email_reservations\` has RLS enabled, but no policies exist | 2026-12-14T20:20:09.745Z |
| 5 | Table \`private.mizan_email_slot_conflicts\` has RLS enabled, but no policies exist | 2026-12-14T20:20:09.745Z |
| 6 | Table \`private.mizan_project_period_closures\` has RLS enabled, but no policies exist | 2026-12-14T20:20:09.745Z |
| 7 | Table \`private.subtenant_user_slots\` has RLS enabled, but no policies exist | 2026-12-14T20:20:09.745Z |
| 8 | Table \`private.tank_level_readings\` has RLS enabled, but no policies exist | 2026-12-14T20:20:09.745Z |
| 9 | Table \`public.interruption_evidence_upload_intents\` has RLS enabled, but no policies exist | 2026-12-14T20:20:09.745Z |
| 10 | Table \`public.project_seq_counters\` has RLS enabled, but no policies exist | 2026-12-14T20:20:09.745Z |
| 11 | Table \`public.seq_counters\` has RLS enabled, but no policies exist | 2026-12-14T20:20:09.745Z |

**rls_disabled_in_public — ERROR — 1** ([remediation](https://supabase.com/docs/guides/database/database-linter?lint=0013_rls_disabled_in_public))

| # | Finding (tool result) | Observed at (if supplied) |
| --- | --- | --- |
| 1 | Table \`public.spatial_ref_sys\` is public, but RLS has not been enabled. | 2026-12-14T20:20:09.745Z |

**extension_in_public — WARN — 1** ([remediation](https://supabase.com/docs/guides/database/database-linter?lint=0014_extension_in_public))

| # | Finding (tool result) | Observed at (if supplied) |
| --- | --- | --- |
| 1 | Extension \`postgis\` is installed in the public schema. Move it to another schema. | 2026-12-14T20:20:09.745Z |

**anon_security_definer_function_executable — WARN — 3** ([remediation](https://supabase.com/docs/guides/database/database-linter?lint=0028_anon_security_definer_function_executable))

| # | Finding (tool result) | Observed at (if supplied) |
| --- | --- | --- |
| 1 | Function `public.st_estimatedextent(text, text)` can be executed by the `anon` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/st_estimatedextent`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 2 | Function `public.st_estimatedextent(text, text, text)` can be executed by the `anon` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/st_estimatedextent`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 3 | Function `public.st_estimatedextent(text, text, text, boolean)` can be executed by the `anon` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/st_estimatedextent`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |

**authenticated_security_definer_function_executable — WARN — 55** ([remediation](https://supabase.com/docs/guides/database/database-linter?lint=0029_authenticated_security_definer_function_executable))

| # | Finding (tool result) | Observed at (if supplied) |
| --- | --- | --- |
| 1 | Function `public.get_user_project_id()` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/get_user_project_id`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 2 | Function `public.is_super_admin()` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/is_super_admin`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 3 | Function `public.mizan_add_meter_to_customer(p_project_id uuid, p_customer_id uuid, p_meter_serial_number text, p_meter_type text, p_meter_size_mm integer, p_meter_status text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_add_meter_to_customer`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 4 | Function `public.mizan_assign_work_order(p_work_order_id uuid, p_assigned_to text, p_scheduled_date date)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_assign_work_order`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 5 | Function `public.mizan_assign_work_order(p_work_order_id uuid, p_assigned_user_id uuid, p_scheduled_date date)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_assign_work_order`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 6 | Function `public.mizan_cancel_interruption_evidence_upload_intent(p_intent_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_cancel_interruption_evidence_upload_intent`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 7 | Function `public.mizan_capture_interruption_meter_reading(p_interruption_id uuid, p_reading_value numeric, p_captured_at timestamp with time zone, p_image_url text, p_gps_lat numeric, p_gps_lng numeric, p_gps_accuracy numeric, p_notes text, p_evidence_phase text, p_detected_serial_number text, p_ai_confidence numeric, p_ai_model text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_capture_interruption_meter_reading`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 8 | Function `public.mizan_capture_water_production_reading(p_production_meter_id uuid, p_reading_value numeric, p_captured_at timestamp with time zone, p_capture_phase text, p_image_url text, p_gps_lat numeric, p_gps_lng numeric, p_gps_accuracy numeric, p_notes text, p_detected_serial_number text, p_ai_confidence numeric, p_ai_model text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_capture_water_production_reading`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 9 | Function `public.mizan_central_admin_activity(p_project_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_central_admin_activity`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 10 | Function `public.mizan_central_supervisory_report(p_period_start date, p_period_end date, p_project_id uuid, p_district_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_central_supervisory_report`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 11 | Function `public.mizan_check_period_closure_readiness(p_project_id uuid, p_period_end date)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_check_period_closure_readiness`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 12 | Function `public.mizan_check_period_closure_readiness(p_project_id uuid, p_period_start date, p_period_end date)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_check_period_closure_readiness`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 13 | Function `public.mizan_claim_interruption_evidence_upload_cleanup(p_intent_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_claim_interruption_evidence_upload_cleanup`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 14 | Function `public.mizan_claim_subtenant_user_slot(p_onboarding_token text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_claim_subtenant_user_slot`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 15 | Function `public.mizan_close_project_period(p_project_id uuid, p_period_start date, p_period_end date)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_close_project_period`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 16 | Function `public.mizan_close_work_order(p_work_order_id uuid, p_notes text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_close_work_order`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 17 | Function `public.mizan_complete_interruption_evidence_upload_cleanup(p_intent_id uuid, p_claim_token uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_complete_interruption_evidence_upload_cleanup`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 18 | Function `public.mizan_create_customer_with_meter(p_project_id uuid, p_customer_name text, p_phone text, p_address text, p_customer_type text, p_customer_status text, p_household_members integer, p_notes text, p_meter_serial_number text, p_meter_type text, p_meter_size_mm integer, p_meter_status text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_create_customer_with_meter`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 19 | Function `public.mizan_create_interruption_evidence_upload_intent(p_interruption_id uuid, p_evidence_phase text, p_idempotency_key uuid, p_expected_size bigint, p_expected_content_type text, p_reading_value numeric, p_detected_serial_number text, p_ai_confidence numeric, p_ai_model text, p_gps_lat numeric, p_gps_lng numeric, p_gps_accuracy numeric)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_create_interruption_evidence_upload_intent`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 20 | Function `public.mizan_create_targeted_work_order(p_project_id uuid, p_description text, p_type text, p_priority text, p_assigned_to text, p_scheduled_date date, p_fault_id uuid, p_target_kind text, p_target_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_create_targeted_work_order`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 21 | Function `public.mizan_create_tariff_with_tiers(p_project_id uuid, p_name_ar text, p_customer_type text, p_fixed_fee numeric, p_base_liters_per_person_per_day numeric, p_base_price_per_m3 numeric, p_reference_period_days integer, p_tiers jsonb)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_create_tariff_with_tiers`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 22 | Function `public.mizan_create_work_order(p_project_id uuid, p_description text, p_type text, p_priority text, p_assigned_to text, p_scheduled_date date, p_fault_id uuid, p_asset_id uuid, p_well_id uuid, p_pump_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_create_work_order`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 23 | Function `public.mizan_fail_interruption_evidence_upload_cleanup(p_intent_id uuid, p_claim_token uuid, p_error text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_fail_interruption_evidence_upload_cleanup`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 24 | Function `public.mizan_finalize_interruption_evidence_upload_intent(p_intent_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_finalize_interruption_evidence_upload_intent`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 25 | Function `public.mizan_get_interruption_evidence_upload_intent(p_intent_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_get_interruption_evidence_upload_intent`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 26 | Function `public.mizan_get_pending_interruption_evidence_upload(p_interruption_id uuid, p_evidence_phase text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_get_pending_interruption_evidence_upload`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 27 | Function `public.mizan_get_project_period_closure(p_project_id uuid, p_period_start date)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_get_project_period_closure`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 28 | Function `public.mizan_issue_subtenant_user_slot(p_project_id uuid, p_role text, p_full_name text, p_email text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_issue_subtenant_user_slot`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 29 | Function `public.mizan_list_project_users(p_project_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_list_project_users`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 30 | Function `public.mizan_list_subtenant_user_slots(p_project_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_list_subtenant_user_slots`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 31 | Function `public.mizan_list_tank_level_readings(p_project_id uuid, p_tank_id uuid, p_limit integer, p_before_observed_at timestamp with time zone)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_list_tank_level_readings`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 32 | Function `public.mizan_log_ai_interaction(p_project_id uuid, p_question text, p_answer text, p_model text, p_success boolean, p_error_message text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_log_ai_interaction`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 33 | Function `public.mizan_manage_project_user_profile(p_target_user_id uuid, p_full_name text, p_phone text, p_force_password_change boolean)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_manage_project_user_profile`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 34 | Function `public.mizan_mark_interruption_evidence_upload_started(p_intent_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_mark_interruption_evidence_upload_started`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 35 | Function `public.mizan_mark_work_order_memo_issued(p_work_order_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_mark_work_order_memo_issued`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 36 | Function `public.mizan_provision_subtenant(p_tenant_name_ar text, p_tenant_name_en text, p_project_name_ar text, p_project_name_en text, p_timezone text, p_funding_source text, p_funding_amount numeric, p_funding_currency text, p_donor text, p_beneficiary_count integer, p_design_capacity numeric, p_operational_capacity numeric, p_address text, p_established_date date, p_district_id uuid, p_users jsonb)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_provision_subtenant`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 37 | Function `public.mizan_provision_subtenant(p_tenant_name_ar text, p_tenant_name_en text, p_project_name_ar text, p_project_name_en text, p_timezone text, p_funding_source text, p_funding_amount numeric, p_funding_currency text, p_users jsonb)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_provision_subtenant`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 38 | Function `public.mizan_record_payment(p_invoice_id uuid, p_amount numeric, p_payment_method text, p_reference_number text, p_notes text, p_client_payment_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_record_payment`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 39 | Function `public.mizan_record_tank_level_reading(p_project_id uuid, p_tank_id uuid, p_observed_at timestamp with time zone, p_client_capture_id uuid, p_volume_m3 numeric, p_level_height_m numeric, p_notes text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_record_tank_level_reading`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 40 | Function `public.mizan_record_work_order_execution(p_work_order_id uuid, p_downtime_hours numeric, p_parts_used text, p_cost numeric, p_notes text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_record_work_order_execution`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 41 | Function `public.mizan_register_asset(p_project_id uuid, p_name_ar text, p_category text, p_type text, p_manufacturer text, p_model text, p_serial_number text, p_status text, p_purchase_cost numeric, p_expected_lifespan_years numeric, p_purchase_date date, p_installation_date date)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_register_asset`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 42 | Function `public.mizan_register_subscriber(p_project_id uuid, p_name_ar text, p_phone text, p_address text, p_customer_type text, p_status text, p_connection_date date, p_household_members integer, p_notes text, p_create_meter boolean, p_meter_serial_number text, p_meter_type text, p_meter_size_mm integer, p_meter_status text, p_meter_installation_date date)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_register_subscriber`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 43 | Function `public.mizan_register_water_production_meter(p_project_id uuid, p_well_id uuid, p_pump_id uuid, p_meter_number text, p_serial_number text, p_initial_reading numeric, p_installed_at date, p_notes text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_register_water_production_meter`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 44 | Function `public.mizan_reissue_subtenant_user_slot(p_project_id uuid, p_slot_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_reissue_subtenant_user_slot`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 45 | Function `public.mizan_report_fault_with_impact(p_project_id uuid, p_fault_type text, p_severity text, p_description text, p_asset_id uuid, p_well_id uuid, p_pump_id uuid, p_causes_service_interruption boolean, p_interruption_type text, p_started_at timestamp with time zone, p_start_time_reason text, p_cause_category text, p_cause_description text, p_production_meter_id uuid, p_coverage_benchmark_lpd numeric)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_report_fault_with_impact`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 46 | Function `public.mizan_restore_service_interruption(p_interruption_id uuid, p_restart_reading_id uuid, p_coverage_benchmark_lpd numeric)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_restore_service_interruption`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 47 | Function `public.mizan_review_payment(p_payment_id uuid, p_decision text, p_reason text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_review_payment`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 48 | Function `public.mizan_revoke_subtenant_user_slot(p_project_id uuid, p_slot_id uuid)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_revoke_subtenant_user_slot`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 49 | Function `public.mizan_start_pump_operation_cycle(p_production_meter_id uuid, p_reading_id uuid, p_started_at timestamp with time zone, p_notes text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_start_pump_operation_cycle`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 50 | Function `public.mizan_stop_pump_operation_cycle(p_cycle_id uuid, p_reading_id uuid, p_stopped_at timestamp with time zone, p_notes text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mizan_stop_pump_operation_cycle`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 51 | Function `public.mrx_capture_meter_reading(p_meter_id uuid, p_reading_value numeric, p_reading_date timestamp with time zone, p_reading_method text, p_image_url text, p_gps_lat numeric, p_gps_lng numeric, p_gps_accuracy numeric, p_ai_extracted_value numeric, p_ai_confidence numeric, p_ai_model text, p_notes text, p_client_capture_id uuid, p_detected_meter_number text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mrx_capture_meter_reading`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 52 | Function `public.mrx_review_meter_reading(p_reading_id uuid, p_decision text, p_note text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/mrx_review_meter_reading`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 53 | Function `public.st_estimatedextent(text, text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/st_estimatedextent`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 54 | Function `public.st_estimatedextent(text, text, text)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/st_estimatedextent`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |
| 55 | Function `public.st_estimatedextent(text, text, text, boolean)` can be executed by the `authenticated` role as a `SECURITY DEFINER` function via `/rest/v1/rpc/st_estimatedextent`. Revoke `EXECUTE` or switch it to `SECURITY INVOKER` if that is not intentional. | 2026-12-14T20:20:09.745Z |

**auth_leaked_password_protection — WARN — 1** ([remediation](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection))

| # | Finding (tool result) | Observed at (if supplied) |
| --- | --- | --- |
| 1 | Supabase Auth prevents the use of compromised passwords by checking against HaveIBeenPwned.org. Enable this feature to enhance security. | Not supplied |

#### performance

**unindexed_foreign_keys — INFO — 33** ([remediation](https://supabase.com/docs/guides/database/database-linter?lint=0001_unindexed_foreign_keys))

| # | Finding (tool result) | Observed at (if supplied) |
| --- | --- | --- |
| 1 | Table \`private.subtenant_user_slots\` has a foreign key \`subtenant_user_slots_reissued_from_fkey\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 2 | Table \`private.tank_level_readings\` has a foreign key \`tank_level_readings_project_id_fkey\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 3 | Table \`private.tank_level_readings\` has a foreign key \`tank_level_readings_project_id_tank_id_fkey\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 4 | Table \`public.faults\` has a foreign key \`fk_faults_project_asset\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 5 | Table \`public.faults\` has a foreign key \`fk_faults_project_interruption\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 6 | Table \`public.faults\` has a foreign key \`fk_faults_project_pump\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 7 | Table \`public.faults\` has a foreign key \`fk_faults_project_well\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 8 | Table \`public.invoices\` has a foreign key \`fk_invoices_project_customer\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 9 | Table \`public.invoices\` has a foreign key \`fk_invoices_project_meter\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 10 | Table \`public.invoices\` has a foreign key \`fk_invoices_project_source_reading\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 11 | Table \`public.invoices\` has a foreign key \`fk_invoices_project_tariff\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 12 | Table \`public.maintenance_work_orders\` has a foreign key \`fk_work_orders_project_asset\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 13 | Table \`public.maintenance_work_orders\` has a foreign key \`fk_work_orders_project_fault\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 14 | Table \`public.maintenance_work_orders\` has a foreign key \`fk_work_orders_project_pump\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 15 | Table \`public.maintenance_work_orders\` has a foreign key \`fk_work_orders_project_well\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 16 | Table \`public.maintenance_work_orders\` has a foreign key \`maintenance_work_orders_project_id_production_meter_id_fkey\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 17 | Table \`public.maintenance_work_orders\` has a foreign key \`maintenance_work_orders_project_id_tank_id_fkey\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 18 | Table \`public.meter_readings\` has a foreign key \`fk_meter_readings_project_customer\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 19 | Table \`public.payments\` has a foreign key \`fk_payments_project_customer\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 20 | Table \`public.payments\` has a foreign key \`fk_payments_project_invoice\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 21 | Table \`public.pump_operation_cycles\` has a foreign key \`fk_cycles_project_production_meter\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 22 | Table \`public.pump_operation_cycles\` has a foreign key \`fk_cycles_project_start_reading\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 23 | Table \`public.pump_operation_cycles\` has a foreign key \`fk_cycles_project_stop_reading\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 24 | Table \`public.pump_operation_cycles\` has a foreign key \`fk_cycles_project_well\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 25 | Table \`public.pumps\` has a foreign key \`fk_pumps_project_well\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 26 | Table \`public.service_interruptions\` has a foreign key \`fk_interruptions_project_fault\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 27 | Table \`public.service_interruptions\` has a foreign key \`fk_interruptions_project_production_meter\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 28 | Table \`public.service_interruptions\` has a foreign key \`fk_interruptions_project_restart_reading\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 29 | Table \`public.service_interruptions\` has a foreign key \`fk_interruptions_project_stop_reading\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 30 | Table \`public.water_production_meters\` has a foreign key \`fk_wpm_project_well\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 31 | Table \`public.water_production_readings\` has a foreign key \`fk_wpr_project_production_meter\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 32 | Table \`public.water_production_readings\` has a foreign key \`fk_wpr_project_pump\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |
| 33 | Table \`public.water_production_readings\` has a foreign key \`fk_wpr_project_well\` without a covering index. This can lead to suboptimal query performance. | 2026-12-14T20:20:11.704Z |

**unused_index — INFO — 78** ([remediation](https://supabase.com/docs/guides/database/database-linter?lint=0005_unused_index))

| # | Finding (tool result) | Observed at (if supplied) |
| --- | --- | --- |
| 1 | Index \`idx_tariffs_project_customer_active\` on table \`public.tariffs\` has not been used | 2026-12-14T20:20:11.704Z |
| 2 | Index \`idx_customers_project_name\` on table \`public.customers\` has not been used | 2026-12-14T20:20:11.704Z |
| 3 | Index \`idx_meters_project_customer\` on table \`public.meters\` has not been used | 2026-12-14T20:20:11.704Z |
| 4 | Index \`idx_service_interruptions_project_status\` on table \`public.service_interruptions\` has not been used | 2026-12-14T20:20:11.704Z |
| 5 | Index \`idx_service_interruptions_project_severity\` on table \`public.service_interruptions\` has not been used | 2026-12-14T20:20:11.704Z |
| 6 | Index \`idx_mwo_memo_issued_by\` on table \`public.maintenance_work_orders\` has not been used | 2026-12-14T20:20:11.704Z |
| 7 | Index \`idx_meter_readings_anomaly\` on table \`public.meter_readings\` has not been used | 2026-12-14T20:20:11.704Z |
| 8 | Index \`idx_customer_household_history_lookup\` on table \`private.customer_household_history\` has not been used | 2026-12-14T20:20:11.704Z |
| 9 | Index \`idx_service_interruptions_project_id\` on table \`public.service_interruptions\` has not been used | 2026-12-14T20:20:11.704Z |
| 10 | Index \`idx_projects_org\` on table \`public.projects\` has not been used | 2026-12-14T20:20:11.704Z |
| 11 | Index \`idx_projects_status\` on table \`public.projects\` has not been used | 2026-12-14T20:20:11.704Z |
| 12 | Index \`idx_wells_project\` on table \`public.wells\` has not been used | 2026-12-14T20:20:11.704Z |
| 13 | Index \`idx_profiles_project_id\` on table \`public.profiles\` has not been used | 2026-12-14T20:20:11.704Z |
| 14 | Index \`idx_tenants_parent_tenant_id\` on table \`public.tenants\` has not been used | 2026-12-14T20:20:11.704Z |
| 15 | Index \`idx_admin_password_reset_tokens_user_id\` on table \`private.admin_password_reset_tokens\` has not been used | 2026-12-14T20:20:11.704Z |
| 16 | Index \`idx_pumps_project\` on table \`public.pumps\` has not been used | 2026-12-14T20:20:11.704Z |
| 17 | Index \`idx_pumps_well\` on table \`public.pumps\` has not been used | 2026-12-14T20:20:11.704Z |
| 18 | Index \`idx_customer_household_history_changed_by\` on table \`private.customer_household_history\` has not been used | 2026-12-14T20:20:11.704Z |
| 19 | Index \`idx_customer_household_history_project_id\` on table \`private.customer_household_history\` has not been used | 2026-12-14T20:20:11.704Z |
| 20 | Index \`idx_subtenant_user_slots_claimed_user_id\` on table \`private.subtenant_user_slots\` has not been used | 2026-12-14T20:20:11.704Z |
| 21 | Index \`idx_meter_readings_quality_reviewed_by\` on table \`public.meter_readings\` has not been used | 2026-12-14T20:20:11.704Z |
| 22 | Index \`idx_tanks_project\` on table \`public.tanks\` has not been used | 2026-12-14T20:20:11.704Z |
| 23 | Index \`idx_customers_number\` on table \`public.customers\` has not been used | 2026-12-14T20:20:11.704Z |
| 24 | Index \`water_production_meters_project_idx\` on table \`public.water_production_meters\` has not been used | 2026-12-14T20:20:11.704Z |
| 25 | Index \`water_production_meters_pump_idx\` on table \`public.water_production_meters\` has not been used | 2026-12-14T20:20:11.704Z |
| 26 | Index \`idx_readings_status\` on table \`public.meter_readings\` has not been used | 2026-12-14T20:20:11.704Z |
| 27 | Index \`idx_tariffs_project\` on table \`public.tariffs\` has not been used | 2026-12-14T20:20:11.704Z |
| 28 | Index \`idx_payments_invoice\` on table \`public.payments\` has not been used | 2026-12-14T20:20:11.704Z |
| 29 | Index \`idx_assets_project\` on table \`public.assets\` has not been used | 2026-12-14T20:20:11.704Z |
| 30 | Index \`idx_faults_status\` on table \`public.faults\` has not been used | 2026-12-14T20:20:11.704Z |
| 31 | Index \`idx_mwo_status\` on table \`public.maintenance_work_orders\` has not been used | 2026-12-14T20:20:11.704Z |
| 32 | Index \`idx_ftasks_project\` on table \`public.field_tasks\` has not been used | 2026-12-14T20:20:11.704Z |
| 33 | Index \`idx_payments_rejected_by\` on table \`public.payments\` has not been used | 2026-12-14T20:20:11.704Z |
| 34 | Index \`idx_service_interruptions_restart_reading_fk\` on table \`public.service_interruptions\` has not been used | 2026-12-14T20:20:11.704Z |
| 35 | Index \`idx_service_interruptions_stop_reading_fk\` on table \`public.service_interruptions\` has not been used | 2026-12-14T20:20:11.704Z |
| 36 | Index \`mizan_profile_email_lookup\` on table \`public.profiles\` has not been used | 2026-12-14T20:20:11.704Z |
| 37 | Index \`mizan_slot_email_lookup\` on table \`private.subtenant_user_slots\` has not been used | 2026-12-14T20:20:11.704Z |
| 38 | Index \`idx_water_production_meters_well\` on table \`public.water_production_meters\` has not been used | 2026-12-14T20:20:11.704Z |
| 39 | Index \`idx_mwo_closed_by\` on table \`public.maintenance_work_orders\` has not been used | 2026-12-14T20:20:11.704Z |
| 40 | Index \`idx_pump_cycles_production_meter\` on table \`public.pump_operation_cycles\` has not been used | 2026-12-14T20:20:11.704Z |
| 41 | Index \`idx_pump_cycles_well\` on table \`public.pump_operation_cycles\` has not been used | 2026-12-14T20:20:11.704Z |
| 42 | Index \`idx_service_interruptions_production_meter_fk\` on table \`public.service_interruptions\` has not been used | 2026-12-14T20:20:11.704Z |
| 43 | Index \`idx_water_production_readings_well\` on table \`public.water_production_readings\` has not been used | 2026-12-14T20:20:11.704Z |
| 44 | Index \`idx_profiles_project_tenant\` on table \`public.profiles\` has not been used | 2026-12-14T20:20:11.704Z |
| 45 | Index \`idx_projects_tenant_status\` on table \`public.projects\` has not been used | 2026-12-14T20:20:11.704Z |
| 46 | Index \`idx_projects_tenant\` on table \`public.projects\` has not been used | 2026-12-14T20:20:11.704Z |
| 47 | Index \`subtenant_user_slots_project_idx\` on table \`private.subtenant_user_slots\` has not been used | 2026-12-14T20:20:11.704Z |
| 48 | Index \`idx_faults_well_id\` on table \`public.faults\` has not been used | 2026-12-14T20:20:11.704Z |
| 49 | Index \`idx_mwo_asset_id\` on table \`public.maintenance_work_orders\` has not been used | 2026-12-14T20:20:11.704Z |
| 50 | Index \`idx_profiles_tenant_id\` on table \`public.profiles\` has not been used | 2026-12-14T20:20:11.704Z |
| 51 | Index \`idx_tenants_parent_status\` on table \`public.tenants\` has not been used | 2026-12-14T20:20:11.704Z |
| 52 | Index \`idx_customers_project_id\` on table \`public.customers\` has not been used | 2026-12-14T20:20:11.704Z |
| 53 | Index \`idx_meters_project_id\` on table \`public.meters\` has not been used | 2026-12-14T20:20:11.704Z |
| 54 | Index \`idx_meter_readings_project_id\` on table \`public.meter_readings\` has not been used | 2026-12-14T20:20:11.704Z |
| 55 | Index \`idx_invoices_project_id\` on table \`public.invoices\` has not been used | 2026-12-14T20:20:11.704Z |
| 56 | Index \`idx_payments_project_id\` on table \`public.payments\` has not been used | 2026-12-14T20:20:11.704Z |
| 57 | Index \`idx_faults_project_id\` on table \`public.faults\` has not been used | 2026-12-14T20:20:11.704Z |
| 58 | Index \`idx_work_orders_project_id\` on table \`public.maintenance_work_orders\` has not been used | 2026-12-14T20:20:11.704Z |
| 59 | Index \`idx_audit_logs_actor\` on table \`public.audit_logs\` has not been used | 2026-12-14T20:20:11.704Z |
| 60 | Index \`idx_faults_asset_id\` on table \`public.faults\` has not been used | 2026-12-14T20:20:11.704Z |
| 61 | Index \`idx_faults_pump_id\` on table \`public.faults\` has not been used | 2026-12-14T20:20:11.704Z |
| 62 | Index \`idx_mwo_pump_id\` on table \`public.maintenance_work_orders\` has not been used | 2026-12-14T20:20:11.704Z |
| 63 | Index \`idx_mwo_well_id\` on table \`public.maintenance_work_orders\` has not been used | 2026-12-14T20:20:11.704Z |
| 64 | Index \`idx_mizan_role_permissions_permission_code\` on table \`public.mizan_role_permissions\` has not been used | 2026-12-14T20:20:11.704Z |
| 65 | Index \`idx_project_seq_counters_project_id\` on table \`public.project_seq_counters\` has not been used | 2026-12-14T20:20:11.704Z |
| 66 | Index \`idx_projects_district_id\` on table \`public.projects\` has not been used | 2026-12-14T20:20:11.704Z |
| 67 | Index \`idx_tariff_tiers_tariff_id\` on table \`public.tariff_tiers\` has not been used | 2026-12-14T20:20:11.704Z |
| 68 | Index \`water_production_readings_project_time_idx\` on table \`public.water_production_readings\` has not been used | 2026-12-14T20:20:11.704Z |
| 69 | Index \`water_production_readings_meter_time_idx\` on table \`public.water_production_readings\` has not been used | 2026-12-14T20:20:11.704Z |
| 70 | Index \`water_production_readings_pump_time_idx\` on table \`public.water_production_readings\` has not been used | 2026-12-14T20:20:11.704Z |
| 71 | Index \`pump_operation_cycles_pump_time_idx\` on table \`public.pump_operation_cycles\` has not been used | 2026-12-14T20:20:11.704Z |
| 72 | Index \`idx_service_interruptions_project_restored\` on table \`public.service_interruptions\` has not been used | 2026-12-14T20:20:11.704Z |
| 73 | Index \`idx_service_interruptions_pump\` on table \`public.service_interruptions\` has not been used | 2026-12-14T20:20:11.704Z |
| 74 | Index \`idx_faults_interruption\` on table \`public.faults\` has not been used | 2026-12-14T20:20:11.704Z |
| 75 | Index \`idx_mwo_assigned_user\` on table \`public.maintenance_work_orders\` has not been used | 2026-12-14T20:20:11.704Z |
| 76 | Index \`interruption_evidence_upload_intents_lookup_idx\` on table \`public.interruption_evidence_upload_intents\` has not been used | 2026-12-14T20:20:11.704Z |
| 77 | Index \`interruption_evidence_upload_intents_cleanup_idx\` on table \`public.interruption_evidence_upload_intents\` has not been used | 2026-12-14T20:20:11.704Z |
| 78 | Index \`interruption_evidence_upload_intents_reading_idx\` on table \`public.interruption_evidence_upload_intents\` has not been used | 2026-12-14T20:20:11.704Z |

**multiple_permissive_policies — WARN — 1** ([remediation](https://supabase.com/docs/guides/database/database-linter?lint=0006_multiple_permissive_policies))

| # | Finding (tool result) | Observed at (if supplied) |
| --- | --- | --- |
| 1 | Table \`public.tenants\` has multiple permissive policies for role \`authenticated\` for action \`SELECT\`. Policies include \`{sel_tenants_copilot_scope,tenant_self_read}\` | 2026-12-14T20:20:11.704Z |

## 6. Full 76-clause matrix (delta overlay)

Original detailed evidence and untouched decisions are retained by reference to original matrix line numbers. No unproved promotion. The 29 open clauses are shown with the remaining evidence gaps, grouped in section 7.

| ID | Original report line | Requirement | Before | After | Evidence / remaining gap |
| --- | --- | --- | --- | --- | --- |
| §1.1 | 144 | منصة حوكمة مياه ريفية | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §1.2 | 145 | مشروع الإنتاج المحدد | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §2.1 | 146 | طبقة مالك/مدير المنصة | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §2.2 | 147 | المستأجر المركزي المحدد | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §2.3 | 148 | مشروع واحد لكل مستأجر فرعي | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §2.4 | 149 | نطاق المشروع لكل البيانات التشغيلية | PARTIAL | PARTIAL | لم يتحقق سلوك كل علاقة وكل مسار قراءة وكتابة عبر مستأجرين |
| §2.5 | 150 | عزل RLS/RPC/Storage والتقارير والبحث والتدقيق | PARTIAL | PARTIAL | الكتالوج والاختبار المحلي لا يثبتان جميع مسارات الإنتاج بما فيها البحث والتدقيق |
| §3.1 | 151 | أربع هويات تشغيلية لكل مشروع نشط فعلياً | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §3.2 | 152 | مدير المشروع | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §3.3 | 153 | قارئ العدادات | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §3.4 | 154 | المحصل | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §3.5 | 155 | مسؤول التشغيل والصيانة | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §3.6 | 156 | مدير المنصة تقني لا مشغل | PARTIAL | PARTIAL | لم يثبت الرفض لكل RPC تشغيلي |
| §3.7 | 157 | عدم تخزين بيانات اعتماد في جداول التطبيق | PARTIAL | PARTIAL | أسماء الأعمدة لا تثبت عدم وجود أسرار في قيم أو مسارات أخرى |
| §3.8 | 158 | Supabase Auth ورمز تهيئة محدود المدة | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §3.9 | 159 | عدم كشف كلمات المرور الأولية عبر API | PARTIAL | PARTIAL | لا تدقيق شامل لاستجابات كل API الفعلية |
| §4.1 | 160 | القارئ يلتقط ولا يعتمد مالياً | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §4.2 | 161 | المحصل يسجل والاعتماد منفصل | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §4.3 | 162 | التشغيل والصيانة والأدلة | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §4.4 | 163 | المدير يضبط ويعتمد | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §4.5 | 164 | إدارة مستخدمين مركزية بنطاق RPC | PARTIAL | PARTIAL | لم يثبت كل مسار إدارة مستخدم عبر مشروع غير مصرح في الإصدار المنشور |
| §4.6 | 165 | منع الكتابة المباشرة للجداول المحكومة | PARTIAL | PARTIAL | العينة ليست جميع الجداول التي لها RPC حاكم |
| §5.1 | 166 | رقم تشغيلي ورقم تسلسلي منفصلان | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §5.2 | 167 | الرقم الفعلي هوية دليل OCR | PARTIAL | PARTIAL | لم تثبت كل حالات الالتقاط الميدانية والربط في الإنتاج |
| §5.3 | 168 | القراءة مرتبطة بالعداد الصحيح | PARTIAL | PARTIAL | وجود الحارس لا يثبت كل حالات الاستبدال والربط وعزل المشروع |
| §5.4 | 169 | هوية مزدوجة لعداد الإنتاج | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §5.5 | 170 | مسار دليل الإنتاج مقيد | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §5.6 | 171 | الصورة لازمة | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §5.7 | 172 | القراءة مشتقة من OCR | PARTIAL | PARTIAL | لم يثبت سلسلة OCR الحقيقية دون تجاوز على الإنتاج |
| §5.8 | 173 | ثقة OCR | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §5.9 | 174 | الهوية التسلسلية الفيزيائية | PARTIAL | PARTIAL | الواجهة تستعمل serial_number المسجل إذا لم يستخرج OCR رقماً؛ إثبات الهوية من الصورة غير حاسم |
| §5.10 | 175 | توقيت التقاط من الخادم | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §5.11 | 176 | GPS اختياري | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §6.1 | 177 | قياس الإنتاج مستقل عن استهلاك المشترك | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §6.2 | 178 | سلطة الإنتاج من دورة البدء والإيقاف | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §6.3 | 179 | عدم التعويض بالقيمة الثابتة للبئر | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §7.1 | 180 | العطل والانقطاع سجلان منفصلان | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §7.2 | 181 | حفظ توقيت البلاغ | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §7.3 | 182 | حفظ بدء الانقطاع الفعلي | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §7.4 | 183 | سبب اختلاف التوقيت الجوهري | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §7.5 | 184 | ربط الانقطاع بالعطل | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §7.6 | 185 | التقاط دليل توقف وعودة عبر RPC | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §7.7 | 186 | مسار دليل الانقطاع محدد النطاق | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §7.8 | 187 | تقدير الإنتاج المتأثر بمعدل ومدة | PARTIAL | PARTIAL | لم يختبر اختيار معدل المرجع وحالات غيابه ميدانياً في الإصدار الحالي |
| §7.9 | 188 | لا تسمية التقدير فاقداً فعلياً | PARTIAL | PARTIAL | لم يراجع كل عنوان ومخرج وتصدير وإجابة Copilot |
| §8.1 | 189 | فترة تقرير واحدة | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §8.2 | 190 | نهاية حصرية في DB | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §8.3 | 191 | تحويل نهاية UI إلى اليوم التالي | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §8.4 | 192 | معنى فترة موحد لكل المؤشرات | PARTIAL | PARTIAL | لم يثبت تعريف موحد لكل مؤشر وتفصيل؛ اختلاف overlap/starts قد يكون مقصوداً لا خطأ مثبتاً |
| §8.5 | 193 | التقرير التشغيلي سلطة KPI | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §8.6 | 194 | view invoker ودورات وحالات استهلاك معتمدة | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §9.1 | 195 | تمييز الإنتاج المقاس | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §9.2 | 196 | تمييز الاستهلاك المسجل | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §9.3 | 197 | تمييز فجوة الميزان | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §9.4 | 198 | تمييز الإنتاج المحتمل التأثر | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §9.5 | 199 | تمييز مكافئ التغطية النظري | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §9.6 | 200 | عدم تسمية الفجوة NRW النهائي تلقائياً | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §9.7 | 201 | Copilot ولوحات القيادة بنفس الدلالة دون حساب قديم | PARTIAL | PARTIAL | مصدر Edge المنشور فعلياً والاستجابات لم تطابق مباشرة مع SHA |
| §10.1 | 202 | لا مسار تطبيق يستخدم service_role | PARTIAL | PARTIAL | لم يتتبع كل runtime/Edge credential؛ الاستثناء الإداري ليس استعمالاً مثبتاً |
| §10.2 | 203 | مصادقة وتفويض SECURITY DEFINER | PARTIAL | PARTIAL | لم يختبر كل توقيع وكل دور فعلياً في الإنتاج |
| §10.3 | 204 | الدوال الجديدة search_path فارغ وأسماء مؤهلة | PARTIAL | PARTIAL | لا مطابقة كاملة لتاريخ إنشاء كل توقيع وتأهيل كل مرجع |
| §10.4 | 205 | الاحتفاظ بتثبيت pg_catalog, public لدالتي إغلاق الفترة | NON-CONFORMANT | NON-CONFORMANT | النص الحرفي قديم مقارنة بتقوية أمنية أحدث؛ لا ثغرة مثبتة |
| §10.5 | 206 | عزل مشروع/مستأجر داخل DB | PARTIAL | PARTIAL | لم يثبت مصفوفة جميع المسارات live |
| §10.6 | 207 | مسارات Storage خاصة بالمشروع والدليل | CONFORMANT | CONFORMANT | لا فجوة ضمن نطاق الادعاء المثبت |
| §10.7 | 208 | إيقاف RPC القديمة بعد الاستبدال | PARTIAL | PARTIAL | لم يحصر كل توقيع legacy وسلوك كل عميل قديم |
| §11.1 | 209 | تسوية سلسلة الهجرات مع الإنتاج | PARTIAL | PARTIAL | المطابقة الاسمية ليست تكافؤاً بنيوياً؛ لا تفسير كامل لكل alias/قرار |
| §11.2 | 210 | تحميل مشاريع الحوكمة بالمسار الحالي | PARTIAL | PARTIAL | لم يختبر تحميل الحوكمة من الواجهة المنشورة |
| §11.3 | 211 | كل مشروع status=active له أدواره | NON-CONFORMANT | CONFORMANT | Baseline D5: CONTRACT_CONFORMANCE_2026-12-14.md:211,633 records four operational roles for each of the two actually active projects; OBS-02 was the third active project under archived tenant. CC_05_COMPLETION_2026-12-14.md:18–20,67–76 verifies archival and zero active projects under archived tenants. Contract current L123–124 explicitly records CC-05 acceptance. |
| §11.4 | 212 | اختبار سلسلة إنتاج كاملة | PARTIAL | PARTIAL | لا اختبار كاميرا ميداني مؤكد على الإصدار المنشور |
| §11.5 | 213 | اختبار أول وآخر يوم | PARTIAL | PARTIAL | لا evidence لكل مؤشر على الحدود في الإنتاج |
| §11.6 | 214 | استعادة كلمة المرور على origin الفعلي وإعدادات redirect | UNVERIFIED | UNVERIFIED | لا دليل recovery حقيقي من origin الإنتاج |
| §11.7 | 215 | مراجعة Security/Performance Advisors بعد التغيير | UNVERIFIED | CONFORMANT | Current production get_advisors security and performance snapshots reviewed and all findings/dispositions recorded below. Contract L128 requires review, not zero findings. Outstanding notices remain open. |
| §11.8 | 216 | E2E authenticated شامل كل الوظائف المحددة | PARTIAL | PARTIAL | لا إثبات مستقل شامل لكل السيناريوهات وGPS/استعادة كلمة المرور على الإصدار |
| §11.9 | 217 | التحقق المستقل من blockers قبل الدمج والنشر | PARTIAL | PARTIAL | استثناء Billing موثق لكن لا إثبات مستقل شامل لكل blockers/قبول HTTP وUAT |
| §12.1 | 218 | فرع التطوير الحالي كما يسميه العقد | NON-CONFORMANT | NON-CONFORMANT | اسم فرع تاريخي 2026-09-30؛ المرجع الفعلي main SHA |
| §12.2 | 219 | عدم اعتبار الإنتاج محدثاً قبل إثبات الدمج والنشر | PARTIAL | CONFORMANT | CC_05_COMPLETION_2026-12-14.md:5–6,39–56,67–79 records merged PR #141 at 679be375, Vercel target success and authoritative owner independent HTTP 200/app/login attestation. Accepted by owner; no independent agent HTTP trace or full authenticated runtime test. |

## 7. Remaining owner-only / open items

| Work package | Clause IDs | Required evidence / owner decision |
|---|---|---|
| CC-01 security/auth/tenant isolation | §2.4, §2.5, §3.6, §3.7, §3.9, §4.5, §4.6, §10.1, §10.2, §10.3, §10.5, §10.7 | Complete cross-tenant positive/negative behavior matrix, table-to-governed-RPC mapping, runtime/Edge credential trace without revealing secrets, authorization/legacy signature proof. Read-only evidence is not behavior; isolated test authorization required. |
| Reference governance | §10.4, §12.1 | Owner-approved contract supersession for closure search_path and historical branch reference; no code rollback or undocumented contract edits. |
| CC-04 | §11.1 | Historical provenance for unmatched/ambiguous files and unmatched production records; verify current schema effects and documented supersessions. |
| Field UAT / measurement | §5.2, §5.3, §5.7, §5.9, §7.8, §11.4 | Owner/authorized field testers: physical meter identity, camera/OCR, evidence, serial mismatch, linkage, cycle/production, rate fallback. |
| Reporting/AI/period semantics | §7.9, §8.4, §9.7, §11.5 | Golden dataset, all outputs and indicators, date boundary cases, deployed Copilot source/response parity. |
| Central governance and release acceptance | §11.2, §11.6, §11.8, §11.9 | Authenticated production origin recovery and redirect configuration, actual governance loading, complete cross-role E2E/GPS/Storage/billing/reporting, independently verified release blockers and owner UAT. HTTP shell attestation alone does not prove these. |

Advisor follow-up: leaked-password protection warning, signed-in definer surface, RLS no-policy intended boundaries, PostGIS platform constraint monitoring, FK indexes/unused indexes and multiple permissive policies. Separate owner approval and workload evidence before remediation. Backup/restore drill, CI Billing exception/future rerun, institutional UAT/sign-off remain separate from 76-clause calculation where not explicitly mapped. No report implies overall delivery readiness.

## 8. Reproducible read-only query definitions

The following queries were executed for the full catalog export. Earlier read-only supplementary checks: information_schema.columns on public for password/secret names; storage.buckets id/name/public; pg_policies storage.objects including qual and with_check; pg_proc digest signature; schema_migrations version/name/cardinality(statements) identifier comparison. No data contents or credential values collected. get_advisors executed for security and performance. Source tree fetched via GitHub GET, source blobs via fetch_file at exact baseline.

### acl

```sql
SELECT c.relname AS table_name,c.relrowsecurity AS rls_enabled,c.relforcerowsecurity AS force_rls,has_table_privilege('anon',c.oid,'SELECT') AS anon_select,has_table_privilege('anon',c.oid,'INSERT') AS anon_insert,has_table_privilege('authenticated',c.oid,'INSERT') AS auth_insert,has_table_privilege('authenticated',c.oid,'UPDATE') AS auth_update,has_table_privilege('authenticated',c.oid,'DELETE') AS auth_delete FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname='public' AND c.relkind='r' ORDER BY c.relname;
```

### pol

```sql
SELECT tablename,policyname,permissive,roles,cmd FROM pg_policies WHERE schemaname='public' ORDER BY tablename,policyname;
```

### def

```sql
SELECT n.nspname,p.proname,pg_get_function_identity_arguments(p.oid) AS args,p.proconfig,has_function_privilege('anon',p.oid,'EXECUTE') AS anon_can FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname IN ('public','private') AND p.prosecdef=true ORDER BY n.nspname,p.proname;
```

### mig

```sql
SELECT version,name,cardinality(statements) AS statement_count, ARRAY(SELECT encode(extensions.digest(convert_to('blob '||octet_length(s)::text,'UTF8')||decode('00','hex')||convert_to(s,'UTF8'),'sha1'),'hex') FROM unnest(ARRAY[array_to_string(statements,E'\n'),array_to_string(statements,E'\n')||E'\n',rtrim(array_to_string(statements,E'\n'),E'\r\n'),rtrim(array_to_string(statements,E'\n'),E'\r\n')||E'\n']) AS u(s)) AS git_hashes FROM supabase_migrations.schema_migrations ORDER BY version;
```

## 9. Final status

- Evidence closure round: completed with documented residual gaps (not all evidence closed).
- Previous conformance: 57.89% (44/76).
- Updated conformance: 61.84% (47/76).
- Clauses upgraded: 3; open clauses: 29.
- CC-01: PARTIAL; CC-04: PARTIAL; §11.7 advisor review: CONFORMANT; §11.3 and §12.2: CONFORMANT on approved CC-05 evidence; §10.4: NON-CONFORMANT.
- Production DB writes: 0. New migrations: 0. Code edits: 0. Authorized repository write: this new report only.
- Blockers to full contract conformance/overall G8: residual evidence and reference decisions in section 7, including password recovery and owner field UAT. No claim of full platform acceptance.
