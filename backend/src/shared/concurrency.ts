/**
 * Lightweight FIFO concurrency limiter to prevent memory spikes on small pods
 * (e.g., concurrent PDF rendering or heavy buffer processing).
 */
export function createConcurrencyLimiter(maxConcurrent: number) {
  if (!Number.isInteger(maxConcurrent) || maxConcurrent < 1) {
    throw new RangeError('maxConcurrent must be a positive integer.');
  }

  let activeCount = 0;
  const waiting: Array<() => void> = [];

  const release = () => {
    activeCount -= 1;
    const next = waiting.shift();
    if (next) next();
  };

  return async function runLimited<T>(task: () => Promise<T>): Promise<T> {
    if (activeCount >= maxConcurrent) {
      await new Promise<void>((resolve) => waiting.push(resolve));
    }
    activeCount += 1;
    try {
      return await task();
    } finally {
      release();
    }
  };
}
