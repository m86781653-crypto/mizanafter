# CC-03 font audit (TICKET-12)

Run from the repository root with Node.js (verified on v24.22.3).

```sh
node --test tests/audit/font-stack-audit.test.mjs
```

At source revision `ead063aa1de72d44d089ec25471fb0fdc441a04f`, the audit scanned 101 files under `src/`. All five tests passed with exit code 0. No tests were skipped.

## TICKET-11 synchronization rule

Edit the ordered list in `src/lib/fonts.ts:1–8` and the manual `html` declaration in `src/index.css:11` together. The audit reads UTF-8 text, extracts the array with `/ARABIC_FONT_STACK\s*=\s*\[(.*?)\]/s` and its quoted names with `/(['"])(.*?)\1/g`. Missing or unparsed entries fail the check. The expected CSS value quotes names containing spaces and joins names with a comma and a space.

```css
font-family: 'Cairo Variable', 'Noto Sans Arabic', 'DejaVu Sans', 'Segoe UI', system-ui, sans-serif;
```

## Inventory

Counts are matching lines per pattern. Paths below are relative to `src/`. Lines starting with `//`, `*` or `/*` after whitespace are excluded from assertions and logged separately when matched. This run logged zero such matches.

| Pattern | Lines | Locations |
|---|---:|---|
| `font-family:` | 2 | `index.css:11`, `lib/report-print.ts:24` |
| `font:` | 2 | `lib/invoice-print.ts:5`, `lib/maintenance-print.ts:6` |
| `fontFamily:` | 0 | — |
| `<style>` | 2 | `lib/legal-print.ts:18`, `pages/SupervisoryReportsPage.tsx:118` |
| `createElement('style')` | 2 | `lib/legal-print.ts:22`, `lib/report-print.ts:43` |
| `style={{` | 15 | `components/DashboardMetricChart.tsx:16`, `pages/ChangePasswordPage.tsx:113`, `pages/InfrastructurePage.tsx:322,365`, `pages/LoginPage.tsx:67,72`, `pages/ProjectsPage.tsx:401,405`, `pages/ReportsPage.tsx:361,372,385`, `pages/SettingsPage.tsx:149,171,177,181` |
| `.style.font` | 0 | — |
| `.style.fontFamily` | 0 | — |
| `.cssText` | 0 | — |
| `window.open(` | 3 | `pages/BillingPage.tsx:467`, `pages/MaintenancePage.tsx:536`, `pages/ReportsPage.tsx:119` |
| `<iframe` | 0 | — |

## Print documents

- Reports opens a window at `pages/ReportsPage.tsx:119` and calls `renderReportPrint` at line 123. The renderer inserts its stylesheet at `lib/report-print.ts:43` and uses longhand `font-family`.
- Billing and Maintenance open windows and render into their documents at `pages/BillingPage.tsx:467,470` and `pages/MaintenancePage.tsx:536,551`. Both use `lib/legal-print.ts:20–22` to insert the template stylesheet. The string serializer also emits a style element at line 18.
- Supervisory Reports uses print media rules in the current document at `pages/SupervisoryReportsPage.tsx:118` and calls `window.print()` at line 123.

All three popup templates must interpolate `ARABIC_FONT_STACK` or `ARABIC_FONT_STACK_CSS` in the body font declaration. Only invoice and maintenance require the literal `font:12px` shorthand on the same line. The other scanned contexts are an inventory for review. When adding an isolated document, review its stylesheet and extend the assertions. This static audit does not measure browser rendering or PDF text extraction.
