import { withMeterReadingDeadline, type createMeterReadingDeadline } from "./meter-reading-deadline";

type Deadline = ReturnType<typeof createMeterReadingDeadline>;

/**
 * Serializes work against one OCR worker. If a waiter times out before its
 * predecessor settles, retain its slot until that predecessor settles so
 * later work cannot overtake the active operation.
 */
export function createSerialDeadlineQueue() {
  let tail = Promise.resolve();

  return async function run<T>(deadline: Deadline, task: () => Promise<T>): Promise<T> {
    const previous = tail;
    let release!: () => void;
    tail = new Promise<void>((resolve) => { release = resolve; });
    let acquired = false;

    try {
      await withMeterReadingDeadline(previous, deadline);
      acquired = true;
      return await task();
    } catch (error) {
      if (!acquired) void previous.then(release, release);
      throw error;
    } finally {
      if (acquired) release();
    }
  };
}
