import { expect, test } from 'bun:test';
import type { WorkOrder } from '../types';
import { renderMaintenanceMemo } from './maintenance-print';

test('prints scoped maintenance details, safety checks, and signatures with Western digits', () => {
  const order = {
    work_order_number: 'WO-٠٠٠٠٢١', memo_version: 2, memo_issued_at: '2026-12-08T21:00:00Z',
    status: 'completed', type: 'corrective', priority: 'medium', description: '<unsafe>',
    notes: 'تم تبديل الصمام', downtime_hours: 0, parts_used: 'صمام', cost: 55,
  } as WorkOrder;
  const html = renderMaintenanceMemo(order, { project: 'المسراخ', district: 'المسراخ', target: 'T-001', diagnosis: 'تسرب' });
  expect(html).toContain('WO-000021');
  expect(html).toContain('2026-12-09 00:00');
  expect(html).toContain('&lt;unsafe&gt;');
  expect(html).not.toContain('<unsafe>');
  expect(html).toContain('HSE');
  expect(html).toContain('T-001');
  expect(html).toContain('[ ] تم اختبار التشغيل');
  expect(html).toContain('اعتماد مدير المشروع');
});

test('DEEP-T20 memo context and notes remain text',()=>{
 const payload='<svg onload="alert(1)">';const html=renderMaintenanceMemo({work_order_number:payload,notes:payload} as WorkOrder,{project:payload,district:null,target:null,diagnosis:payload});
 expect(html).toContain('الإصدار —');
 expect(html).not.toContain('<svg');expect(html).toContain('&lt;svg');expect(html).toContain('table-header-group');
});
