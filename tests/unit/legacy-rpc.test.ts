/// <reference types="vitest/globals" />
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import ts from 'typescript';

const retired = new Set([
  'mizan_report_fault', 'mizan_update_fault_status', 'mizan_update_work_order_status',
  'mizan_report_service_interruption', 'mizan_update_service_interruption_status',
  'mizan_monthly_maintenance_report', 'mizan_create_invoice', 'mizan_create_subtenant',
  'mizan_provision_subtenant_auto',
]);

function* sources(dir: string): Generator<string> {
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) yield* sources(path);
    else if (/\.tsx?$/.test(path) && !/\.test\.tsx?$/.test(path)) yield path;
  }
}

test('§10.7 browser and Edge RPC calls use governed names and overloads', () => {
  const seen = new Set<string>();
  function visit(node: ts.Node) {
    if (ts.isCallExpression(node) && ts.isPropertyAccessExpression(node.expression)
      && node.expression.name.text === 'rpc') {
      const [target, args] = node.arguments;
      const check = (name: ts.Expression) => {
        if (ts.isConditionalExpression(name)) {
          check(name.whenTrue);
          check(name.whenFalse);
          return;
        }
        if (ts.isTemplateExpression(name)) {
          // UsersPage selects the slot action from a fixed namespace.
          expect(name.getText()).toBe('`mizan_${action}_subtenant_user_slot`');
          return;
        }
        if (!ts.isStringLiteralLike(name)) throw new Error('Unreviewed RPC target: ' + name.getText());
        seen.add(name.text);
        expect(retired.has(name.text), name.text).toBe(false);
        if (['mizan_assign_work_order','mizan_record_payment','mizan_create_customer_with_meter',
          'mizan_capture_water_production_reading'].includes(name.text)) {
          if (!args || !ts.isObjectLiteralExpression(args)) throw new Error('Unreviewed overload: ' + name.text);
          const keys = args.properties.map(p => p.name?.getText().replace(/['"]/g, ''));
          expect(keys).not.toContain(undefined);
          if (name.text === 'mizan_assign_work_order') {
            expect(keys).toContain('p_assigned_user_id');
            expect(keys).not.toContain('p_assigned_to');
          }
          if (name.text === 'mizan_record_payment') expect(keys).toContain('p_client_payment_id');
          if (name.text === 'mizan_create_customer_with_meter') expect(keys).not.toContain('p_connection_date');
          if (name.text === 'mizan_capture_water_production_reading') expect(keys).toContain('p_detected_serial_number');
        }
      };
      check(target);
    }
    ts.forEachChild(node, visit);
  }
  for (const root of ['src', 'supabase/functions']) {
    for (const path of sources(root)) visit(ts.createSourceFile(path, readFileSync(path,'utf8'), ts.ScriptTarget.Latest, true));
  }
  for (const successor of ['mizan_report_fault_with_impact', 'mizan_restore_service_interruption',
    'mizan_close_work_order', 'mizan_assign_work_order', 'mizan_record_payment',
    'mizan_provision_taiz_subtenant', 'mizan_create_customer_with_meter', 'mizan_capture_water_production_reading']) {
    expect(seen.has(successor), successor).toBe(true);
  }
});
