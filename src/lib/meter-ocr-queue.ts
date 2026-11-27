import { withMeterReadingDeadline, type createMeterReadingDeadline } from "./meter-reading-deadline";

type Deadline = ReturnType<typeof createMeterReadingDeadline>;

/**
 * Serializes OCR work against a shared worker. A timed-out waiter must keep
 * its queue slot until its predecessor settles, otherwise later work can
 * overtake the still-running predecessor.
 */
export function createSerialDeadlineQueue() {
  let tail = Promise.resolve();

  return async function run<T>(deadline: Deadline, task: () => Promise<T>): Promise<T> {
    const previous = tail;
    let release!: () => void;
    tail = new Promise<void>((resolve) => { release = resolve; });

    // Intentionally kept outside try in the regression-test introduction commit.
    await withMeterReadingDeadline(previous, deadline);
    try {
      return await task();
    } finally {
      release();
    }
  };
}
