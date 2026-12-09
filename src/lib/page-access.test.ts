import { expect, test } from 'bun:test';
import { roleAccess } from './page-access';

test('platform administration is limited to project oversight and settings', () => {
  expect(roleAccess.platform_admin).toEqual(['projects', 'settings']);
  expect(roleAccess.central_governance).toContain('users');
  expect(roleAccess.collection_officer).toContain('billing');
  expect(roleAccess.project_manager).toContain('billing');
  expect(roleAccess.operations_maintenance).toContain('infrastructure');
});

test('Copilot and supervisory project navigation are scoped to the required roles', () => {
  expect(Object.entries(roleAccess).filter(([, pages]) => pages.includes('copilot')).map(([role]) => role))
    .toEqual(['central_governance','project_manager']);
  expect(roleAccess.project_manager).not.toContain('projects');
  expect(roleAccess.operations_maintenance).toEqual(['dashboard','infrastructure','maintenance','settings']);
});
