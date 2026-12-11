export type UserRole =
  | 'platform_admin' | 'central_governance' | 'project_manager' | 'tenant_manager' | 'operations_officer' | 'operations_maintenance'
  | 'meter_reader' | 'collection_officer' | 'maintenance_officer' | 'technician' | 'data_exception_officer' | 'viewer';

export interface Profile { id:string; email:string; full_name:string; role:UserRole; project_id:string|null; tenant_id:string|null; phone:string|null; must_change_password:boolean; created_at:string; updated_at:string; }
export interface Region { id:string; name_ar:string; name_en:string|null; code:string|null; }
export interface District { id:string; region_id:string|null; name_ar:string; name_en:string|null; code:string|null; }
export interface Organization { id:string; name_ar:string; name_en:string|null; type:string; phone:string|null; email:string|null; address:string|null; }
export interface Project { id:string; name_ar:string; name_en:string|null; organization_id:string|null; tenant_id:string|null; district_id:string|null; status:string; funding_source:string|null; donor:string|null; beneficiary_count:number; design_capacity:number; operational_capacity:number; address:string|null; established_date:string|null; location:string|null; created_at:string; }
export interface Well { created_at?:string; id:string; project_id:string; code:string; name_ar:string|null; depth_m:number|null; status:string; water_source:string|null; capacity_m3_h:number|null; daily_output_m3:number; operating_hours:number; pump_installed:boolean; water_level_m:number|null; location:string|null; installation_date:string|null; notes:string|null; }
export interface Pump { created_at?:string; id:string; project_id:string; well_id:string|null; code:string; manufacturer:string|null; model:string|null; serial_number:string|null; power_kw:number|null; flow_rate_m3_h:number|null; head_m:number|null; status:string; operating_hours:number; efficiency:number|null; installation_date:string|null; notes:string|null; }
export interface Tank { created_at?:string; id:string; project_id:string; code:string; name_ar:string|null; capacity_m3:number|null; current_level_m3:number|null; full_water_height_m:number|null; material:string|null; elevation_m:number|null; status:string; installation_date:string|null; }
export interface Customer { id:string; project_id:string; customer_number:string; name_ar:string; phone:string|null; address:string|null; customer_type:string; status:string; connection_date:string|null; notes:string|null; location:string|null; household_members:number; created_at:string; }
export interface Meter { id:string; project_id:string; customer_id:string|null; meter_number:string; serial_number:string|null; meter_type:string; size_mm:number|null; status:string; installation_date:string|null; last_reading:number; last_reading_date:string|null; location:string|null; }
export interface MeterReading {
  id:string; meter_id:string; project_id:string; customer_id:string|null; reading_value:number; previous_reading:number; consumption:number;
  reading_date:string; business_date:string|null; reading_method:string; image_url:string|null; ai_extracted_value:number|null;
  ai_confidence:number|null; ai_model:string|null; ai_detected_meter_number:string|null; client_capture_id:string|null;
  status:string; anomaly_flag:boolean; anomaly_reason:string|null; quality_review_status:string; quality_reviewed_by:string|null; quality_reviewed_at:string|null; quality_review_note:string|null; gps_lat:number|null; gps_lng:number|null; gps_accuracy:number|null;
  sync_status:string; reader_name:string|null; notes:string|null; reading_quality:Record<string,unknown>; created_at:string;
}
export interface Tariff {
  id:string; project_id:string|null; name_ar:string; customer_type:string; fixed_fee:number;
  base_liters_per_person_per_day:number; base_price_per_m3:number; reference_period_days:number;
  effective_from:string; effective_to:string|null; is_active:boolean; version:number;
}
export interface TariffTier { id:string; tariff_id:string; from_m3:number; to_m3:number|null; price_per_m3:number; }
export interface InvoicePrintSnapshot {
  issuer_snapshot: { authority: string | null; project: string; district?: string | null; organization: string | null; phone: string | null; email: string | null; address: string | null };
  customer_snapshot: { name: string; number: string; address?: string | null; classification: string | null; household_members: number | null };
  meter_snapshot: { operational_number: string; physical_serial: string | null };
  tariff_snapshot: Array<{
    tariff_name: string; tariff_version: number; start_date: string; end_date: string;
    allowance_m3?: number; days?: number; reference_period_days?: number;
    included_m3: number; base_price_per_m3: number | null; base_fee: number; tiered_fee: number; fixed_fee: number;
    tier_lines: Array<{ from_m3: number; to_m3: number | null; quantity_m3: number; price_per_m3: number; amount: number }>;
  }>;
  due_date: string | null;
}

export interface Invoice {
  id:string; project_id:string; customer_id:string; meter_id:string|null; invoice_number:string; billing_period_start:string; billing_period_end:string;
  previous_reading:number; current_reading:number; consumption_m3:number; included_consumption_m3:number; tiered_consumption_m3:number;
  fixed_fee:number; fixed_fee_prorated:number; consumption_fee:number; total_amount:number; previous_balance:number; grand_total:number; amount_paid:number; balance:number;
  billing_days:number; allowance_m3:number; household_members:number|null; calculation_snapshot:Record<string,unknown>; print_identity_snapshot?:InvoicePrintSnapshot|null; status:string; issue_date:string; due_date:string|null; notes:string|null; tariff_id:string|null; tariff_version:number|null; source_reading_id?:string|null;
  customers?:Customer;
}
export interface Payment {
  id:string; project_id:string; invoice_id:string|null; customer_id:string|null; receipt_number:string; amount:number; payment_method:string;
  collector_name:string|null; payment_date:string; reference_number:string|null; notes:string|null; approval_status:string|null;
  recorded_by:string|null; approved_by:string|null; approved_at:string|null; rejected_by:string|null; rejected_at:string|null;
  approval_reason:string|null; client_payment_id:string|null; invoices?:Invoice; customers?:Customer;
}
export interface Asset { id:string; project_id:string; asset_code:string; name_ar:string; category:string|null; type:string|null; manufacturer:string|null; model:string|null; serial_number:string|null; status:string; purchase_date:string|null; purchase_cost:number|null; expected_lifespan_years:number|null; installation_date:string|null; notes:string|null; }
export interface Fault { id:string; project_id:string; fault_number:string; asset_id:string|null; well_id:string|null; pump_id:string|null; reported_by:string|null; reporter_type:string; fault_type:string|null; severity:string; status:string; description:string|null; reported_at:string; verified_at:string|null; resolved_at:string|null; assigned_team:string|null; resolution_notes:string|null; }
export interface WorkOrder { id:string; project_id:string; work_order_number:string; tank_id?:string|null; production_meter_id?:string|null; asset_id:string|null; well_id:string|null; pump_id:string|null; fault_id:string|null; type:string; priority:string; status:string; description:string|null; assigned_to:string|null; assigned_user_id: string | null; scheduled_date:string|null; completed_date:string|null; downtime_hours:number|null; parts_used:string|null; cost:number; notes:string|null; memo_version:number; memo_issued_at:string|null; memo_issued_by:string|null; faults?:Fault; }
export interface FieldTask { id:string; project_id:string; task_number:string; task_type:string; assigned_to:string|null; description:string|null; status:string; priority:string; due_date:string|null; completed_at:string|null; items_total:number; items_completed:number; notes:string|null; }
export interface Notification { id:string; project_id:string|null; type:string; title_ar:string; body_ar:string|null; severity:string; is_read:boolean; created_at:string; }
export interface AuditLog { id:string; table_name:string; record_id:string|null; action:string; old_values:Record<string,unknown>|null; new_values:Record<string,unknown>|null; user_id:string|null; user_name:string|null; ip_address:string|null; user_agent:string|null; reason:string|null; created_at:string; }
export interface AiLog { id:string; operation:string; model:string|null; prompt_version:string|null; input_summary:string|null; output_summary:string|null; confidence:number|null; duration_ms:number|null; success:boolean; error_message:string|null; created_at:string; }
export interface KpiSnapshot { id:string; project_id:string|null; period:string; period_start:string|null; period_end:string|null; water_production_m3:number|null; water_consumption_m3:number|null; nrw_percentage:number|null; revenue_total:number|null; revenue_collected:number|null; outstanding_balance:number|null; collection_rate:number|null; active_customers:number|null; total_readings:number|null; pending_readings:number|null; open_faults:number|null; open_work_orders:number|null; data_completeness:number|null; }