# MIZAN AI — Production Baseline
**Document date:** 2026-11-05  
**Status:** Validated baseline — production catalog snapshot and explicit unattributed-object register  
**Production project:** `dofteozulbjwnzofcfmo`  
**Repository:** `m86781653-crypto/mizanafter`  
**Git reference inspected:** `main`  
**Git commit inspected:** `3eb8234f0002221ce1950c9828e872d07605ba0b`

## 1. Production state — authoritative catalog snapshot

The PostgreSQL production catalog is the sole authority for the schema state recorded in this section. The inventory below was obtained using read-only catalog queries on 2026-11-05. It describes objects observed in the database; it does not infer their historical creator or migration source.

### 1.1 Relations in application schemas

| Schema | Relation type | Count | Observed objects |
|---|---:|---:|---|
| `private` | Tables | 3 | `admin_password_reset_tokens`, `customer_household_history`, `subtenant_user_slots` |
| `public` | Tables | 34 | `ai_logs`, `assets`, `audit_logs`, `customers`, `districts`, `faults`, `field_tasks`, `invoices`, `kpi_snapshots`, `maintenance_work_orders`, `meter_readings`, `meters`, `mizan_permissions`, `mizan_role_catalog`, `mizan_role_permissions`, `notifications`, `organizations`, `payments`, `profiles`, `project_seq_counters`, `projects`, `pump_operation_cycles`, `pumps`, `regions`, `seq_counters`, `service_interruptions`, `spatial_ref_sys`, `tanks`, `tariff_tiers`, `tariffs`, `tenants`, `water_production_meters`, `water_production_readings`, `wells` |
| `public` | Views | 3 | `geography_columns`, `geometry_columns`, `mizan_water_balance` |

Catalog totals for the queried schemas:
- `private`: 3 tables, 0 views, 0 materialized views, 0 sequences, 0 foreign tables.
- `public`: 34 tables, 3 views, 0 materialized views, 0 sequences, 0 foreign tables.

### 1.2 Catalog security and object metadata observed

- `public` contained 96 row-level security policies at the time of the read-only policy inventory query.
- The relation inventory query collected relation kind, RLS-enabled flag, forced-RLS flag, owner, and column count/signature for relations in `public` and `private`. Those per-object values are not reproduced in this document; this baseline does not claim a complete policy-to-object or column-definition reconciliation.
- The routine inventory query returned 809 routines in `public` and 25 in `private`. These are catalog counts, not counts of application-owned routines; extension-provided routines may be included.
- Installed extensions observed:
  - `btree_gist` 1.7 in `extensions`
  - `pg_stat_statements` 1.11 in `extensions`
  - `pgcrypto` 1.3 in `extensions`
  - `plpgsql` 1.0 in `pg_catalog`
  - `postgis` 3.3.7 in `public`
  - `supabase_vault` 0.3.1 in `vault`
  - `uuid-ossp` 1.1 in `extensions`

`spatial_ref_sys`, `geography_columns`, and `geometry_columns` are recorded as observed catalog objects. Their presence alongside PostGIS is not, by itself, evidence of an application migration omission or a defect. They are not classified as application Schema Drift in the register below.

## 2. Schema Drift / Unattributed Schema Object register

**Classification rule:** An object is listed here only because its historical source has not been established by a verified mapping from the production migration ledger to a repository migration and then to the observed catalog definition. “Unattributed” means provenance is not yet demonstrated; it does not mean the object is incorrect, unexpected, or safe to change.

### 2.1 Application tables whose historical source is not yet evidenced

The following catalog-observed application tables have not yet been individually tied, in the completed evidence set, to a specific production migration record and repository migration whose resulting definition was reconciled against the live catalog.

| Schema | Objects | Count | Status |
|---|---|---:|---|
| `private` | `admin_password_reset_tokens`, `customer_household_history`, `subtenant_user_slots` | 3 | Unattributed — provenance mapping not yet demonstrated |
| `public` | `ai_logs`, `assets`, `audit_logs`, `customers`, `districts`, `faults`, `field_tasks`, `invoices`, `kpi_snapshots`, `maintenance_work_orders`, `meter_readings`, `meters`, `mizan_permissions`, `mizan_role_catalog`, `mizan_role_permissions`, `notifications`, `organizations`, `payments`, `profiles`, `project_seq_counters`, `projects`, `pump_operation_cycles`, `pumps`, `regions`, `seq_counters`, `service_interruptions`, `tanks`, `tariff_tiers`, `tariffs`, `tenants`, `water_production_meters`, `water_production_readings`, `wells` | 33 | Unattributed — provenance mapping not yet demonstrated |

These 36 application tables are not asserted to be missing from Git or absent from migration history. Their per-object provenance and live-definition reconciliation remain unproven in the evidence captured for this baseline.

### 2.2 Migration-ledger/repository reconciliation limitation

The previously inspected counts are:
- Production migration ledger: 177 records, versions from `20260924191021` through `20261027200222`; all 177 records had non-empty SQL statements.
- Repository `main`: 147 migration files.
- Preliminary filename-normalized matching: 112 matches, 65 production records without a preliminary filename match, and 35 repository files without a preliminary production-record match.

These are preliminary name-based reconciliation figures, not proof of missing or extra migrations. Complete SQL-level mapping and object-by-object catalog reconciliation were not completed. Therefore no causal claim is made from these count differences.

### 2.3 Explicit exclusions from application drift classification

- `public.spatial_ref_sys` is present in the production catalog with PostGIS 3.3.7 installed in `public`. It is recorded as an extension-associated catalog object and is not classified here as an application-owned unattributed table.
- `public.geography_columns` and `public.geometry_columns` are recorded as PostGIS-associated catalog views and are not classified here as application-owned unattributed views.
- `public.mizan_water_balance` is an application-named view observed in the catalog. Its migration provenance and definition reconciliation have not been established in the captured evidence; it remains an unattributed application view and is therefore recorded separately here.

| Schema | Object | Type | Status |
|---|---|---|---|
| `public` | `mizan_water_balance` | View | Unattributed — provenance mapping and definition reconciliation not yet demonstrated |

## 3. Baseline boundary

This document records the observed production catalog and the explicit provenance exceptions above. It does not assert that all production objects have been mapped to migrations, that all 177 production migration statements have been semantically reconciled with repository files, or that production and repository schemas are fully identical.

No production database change, migration execution, deployment, merge, or repair-branch creation was performed to prepare this document.
