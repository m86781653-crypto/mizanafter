import { describe, expect, test } from "bun:test";
import { createMeterReadingDeadline, MeterReadingTimeoutError } from "./meter-reading-deadline";
import { createSerialDeadlineQueue } from "./meter-ocr-queue";

describe("serialized OCR deadline queue", () => {
  test("a timed-out waiter releases its slot after its predecessor settles", async () => {
    const run = createSerialDeadlineQueue();
    let releaseFirst!: () => void;
    let markFirstStarted!: () => void;
    const firstStarted = new Promise<void>((resolve) => { markFirstStarted = resolve; });
    const firstGate = new Promise<void>((resolve) => { releaseFirst = resolve; });

    const first = run(createMeterReadingDeadline(performance.now(), 1_000), async () => {
      markFirstStarted();
      await firstGate;
      return "first";
    });
    await firstStarted;

    await expect(
      run(createMeterReadingDeadline(performance.now(), 10), async () => "second"),
    ).rejects.toBeInstanceOf(MeterReadingTimeoutError);

    releaseFirst();
    await expect(first).resolves.toBe("first");

    await expect(
      run(createMeterReadingDeadline(performance.now(), 250), async () => "third"),
    ).resolves.toBe("third");
  });
});
