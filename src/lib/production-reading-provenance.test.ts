import { describe, expect, test } from "bun:test";
import { getProductionReadingProvenance } from "./production-reading-provenance";

describe("production reading OCR provenance", () => {
  test("keeps an unchanged OCR value classified as OCR", () => {
    expect(getProductionReadingProvenance(1234.5, 1234.5)).toEqual({ readingSource: "ocr", manualOverride: false });
  });
  test("classifies a changed value as manual", () => {
    expect(getProductionReadingProvenance(1234.5, 1235)).toEqual({ readingSource: "manual", manualOverride: true });
  });
  test("rejects missing original OCR provenance", () => {
    expect(() => getProductionReadingProvenance(null, 1235)).toThrow("ORIGINAL_OCR_READING_REQUIRED");
  });
  test("rejects invalid final readings", () => {
    expect(() => getProductionReadingProvenance(1234, -1)).toThrow("FINAL_READING_INVALID");
  });
});
