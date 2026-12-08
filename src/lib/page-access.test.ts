import { expect, test } from 'bun:test';
import { roleAccess } from './page-access';

test('platform administration is limited to project oversight and settings', () => {
  expect(roleAccess.platform_admin).toEqual(['projects', 'settings']);
  expect(roleAccess.central_governance).toContain('users');
  expect(roleAccess.collection_officer).toContain('billing');
  expect(roleAccess.project_manager).toContain('billing');
  expect(roleAccess.operations_maintenance).toContain('water-production');
});
