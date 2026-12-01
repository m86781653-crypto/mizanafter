-- =============================================================
-- A3-TRANSITIONAL-GRANT-01
-- Type: Documented Transitional Control (NOT a root fix)
-- Root fix: 20261201120000_a3_rls_migration_apply_and_verify.sql
-- Reason: CI blocked by AWS Public ECR (CI-REGISTRY-EVIDENCE-06)
-- Authority: Owner decision, MIZAN_REFERENCE_AUTHORITY_INDEX_v1.0.md §1
-- Standards: ISO/IEC 25010, OWASP ASVS V4.1 (Least Privilege)
-- Removal: REVOKE in A3 follow-up after CI healthy and A3 applied.
-- =============================================================
GRANT EXECUTE ON FUNCTION public.is_super_admin()      TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_user_project_id() TO authenticated;
