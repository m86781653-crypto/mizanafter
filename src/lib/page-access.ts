import type { UserRole } from '@/types';

const allPages = ['dashboard','projects','infrastructure','customers','readings','billing','maintenance','reports','loss-analysis','costs','users','copilot','settings'] as const;
export type PageId = typeof allPages[number];

export const roleAccess: Record<UserRole, PageId[]> = {
  platform_admin: ['projects','settings'],
  central_governance: ['dashboard','projects','reports','loss-analysis','costs','users','copilot','settings'],
  project_manager: ['dashboard','infrastructure','customers','readings','billing','maintenance','reports','loss-analysis','costs','copilot','users', 'settings'],
  tenant_manager: ['dashboard','infrastructure','customers','readings','billing','maintenance','reports','loss-analysis','costs','settings'],
  operations_officer: ['dashboard','infrastructure','maintenance','settings'],
  operations_maintenance: ['dashboard','infrastructure','maintenance','settings'],
  meter_reader: ['readings','settings'],
  collection_officer: ['billing','settings'],
  maintenance_officer: ['dashboard','maintenance','infrastructure','settings'],
  technician: ['dashboard','maintenance','infrastructure','settings'],
  data_exception_officer: ['dashboard','readings','reports','loss-analysis','settings'],
  viewer: ['dashboard','reports','loss-analysis','settings'],
};

export function isOperationsDashboard(role: UserRole | undefined): boolean {
  return role === 'operations_maintenance' || role === 'operations_officer';
}
