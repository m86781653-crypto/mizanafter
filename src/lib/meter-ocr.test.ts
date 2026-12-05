import { describe, expect, test } from "bun:test";
import {
  findSerialLineInOcrText,
  normalizeDigits,
  normalizeSerial,
  resolveDetectedMeterSerialNumber,
  serialFoundInOcrText,
} from "./meter-ocr";

describe("meter OCR identity normalization", () => {
  test("canonicalizes Arabic and Persian digits", () => {
    expect(normalizeDigits("١٢٣٤٥٦٧٨٩٠")).toBe("1234567890");
    expect(normalizeDigits("۱۲۳۴۵۶۷۸۹۰")).toBe("1234567890");
  });

  test("treats separators as formatting, not physical serial identity", () => {
    expect(normalizeSerial("AB1234")).toBe("AB1234");
    expect(normalizeSerial("AB-12-34")).toBe("AB1234");
    expect(normalizeSerial("AB 12 34")).toBe("AB1234");
    expect(normalizeSerial("AB_12—34")).toBe("AB1234");
    expect(normalizeSerial("AB-12-35")).toBe("AB1235");
    expect(normalizeSerial("AB-12-34")).not.toBe(normalizeSerial("AB-12-35"));
    expect(normalizeSerial("ab 12-٣٤")).toBe("AB1234");
  });

  test("does not turn partial serials into a match", () => {
    expect(normalizeSerial("12345")).not.toBe(normalizeSerial("123456"));
    expect(normalizeSerial("ABC123")).not.toBe(normalizeSerial("ABC1234"));
  });

  test("recognizes an exact serial when OCR split it across a line", () => {
    expect(serialFoundInOcrText("Water Meter\nAB 12-٣٤\nReading 001234", "AB-12-34")).toBe(true);
    expect(serialFoundInOcrText("Water Meter\nAB 12-٣٥\nReading 001234", "AB-12-34")).toBe(false);
  });

  test("returns the complete raw OCR line when tokenization splits the serial", () => {
    expect(findSerialLineInOcrText("Water Meter\n  AB 12-٣٤  \nReading 001234", "AB-12-34")).toBe("AB 12-٣٤");
    expect(resolveDetectedMeterSerialNumber("Water Meter\nAB 12-٣٤", [{ text: "AB" }, { text: "12-٣٤" }], "AB-12-34")).toBe("AB 12-٣٤");
  });

  test("does not return a partial or mismatched OCR line as identity evidence", () => {
    expect(findSerialLineInOcrText("Water Meter\nAB 12-٣٥", "AB-12-34")).toBeNull();
    expect(resolveDetectedMeterSerialNumber("Water Meter\nAB 12-٣٥", [{ text: "AB" }, { text: "12-٣٥" }], "AB-12-34")).toBeNull();
    expect(resolveDetectedMeterSerialNumber("Water Meter\nAB 12", [{ text: "AB" }, { text: "12" }], "AB-12-34")).toBeNull();
  });

  test("preserves priority of a complete matching OCR token", () => {
    expect(resolveDetectedMeterSerialNumber(
      "Water Meter\nAB 12-٣٤",
      [{ text: "AB-12-34" }, { text: "AB" }, { text: "12-٣٤" }],
      "AB-12-34",
    )).toBe("AB-12-34");
  });
});
