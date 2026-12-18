export const ARABIC_FONT_STACK = [
  'Cairo Variable',
  'Noto Sans Arabic',
  'DejaVu Sans',
  'Segoe UI',
  'system-ui',
  'sans-serif',
] as const;

export const ARABIC_FONT_STACK_CSS = ARABIC_FONT_STACK.map(f =>
  f.includes(' ') ? `'${f}'` : f
).join(', ');
