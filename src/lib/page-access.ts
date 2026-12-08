import type { UserRole } from '@/types';

const allPages = ['dashboard','projects','infrastructure','customers','readings','billing','maintenance','water-production','reports','loss-analysis','costs','users','copilot','settings'] as const;
export type PageId = typeof allPages[number];

export const roleAccess: Record<UserRole, PageId[]> = {
  platform_admin: ['projects','settings'],
  central_governance: ['dashboard','projects','reports','loss-analysis','costs','users','settings'],
  project_manager: ['dashboard','projects','infrastructure','customers','readings','billing','maintenance','water-production','reports','loss-analysis','costs','copilot','users', 'settings'],
  tenant_manager: ['dashboard','projects','infrastructure','customers','readings','billing','maintenance','water-production','reports','loss-analysis','costs','copilot','settings'],
  operations_officer: ['dashboard','infrastructure','maintenance','water-production','reports','loss-analysis','copilot','settings'],
  operations_maintenance: ['dashboard','infrastructure','maintenance','water-production','reports','loss-analysis','copilot','settings'],
  meter_reader: ['readings','settings'],
  collection_officer: ['billing','settings'],
  maintenance_officer: ['dashboard','maintenance','infrastructure','water-production','copilot','settings'],
  technician: ['dashboard','maintenance','infrastructure','copilot','settings'],
  data_exception_officer: ['dashboard','readings','reports','loss-analysis','copilot','settings'],
  viewer: ['dashboard','reports','loss-analysis','copilot','settings'],
};
