export type ProductionReadingProvenance = {
  readingSource: 'ocr' | 'manual';
  manualOverride: boolean;
};

export function getProductionReadingProvenance(
  ocrReadingValue: number | null,
  finalReadingValue: number,
): ProductionReadingProvenance {
  if (ocrReadingValue === null || !Number.isFinite(ocrReadingValue)) {
    throw new Error('ORIGINAL_OCR_READING_REQUIRED');
  }
  if (!Number.isFinite(finalReadingValue) || finalReadingValue < 0) {
    throw new Error('FINAL_READING_INVALID');
  }
  const manualOverride = finalReadingValue !== ocrReadingValue;
  return { readingSource: manualOverride ? 'manual' : 'ocr', manualOverride };
}
