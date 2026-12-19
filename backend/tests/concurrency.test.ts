import { describe, expect, it } from 'vitest';
import { createConcurrencyLimiter } from '../src/shared/concurrency.js';

describe('createConcurrencyLimiter', () => {
  it('caps concurrent executions and releases slots on failure', async () => {
    const limit = createConcurrencyLimiter(2);
    let active = 0;
    let maxObserved = 0;

    const results = await Promise.allSettled([
      limit(async () => {
        active += 1;
        maxObserved = Math.max(maxObserved, active);
        await new Promise((r) => setTimeout(r, 20));
        active -= 1;
        return 1;
      }),
      limit(async () => {
        active += 1;
        maxObserved = Math.max(maxObserved, active);
        await new Promise((r) => setTimeout(r, 20));
        active -= 1;
        throw new Error('boom');
      }),
      limit(async () => {
        active += 1;
        maxObserved = Math.max(maxObserved, active);
        await new Promise((r) => setTimeout(r, 10));
        active -= 1;
        return 3;
      }),
    ]);

    expect(maxObserved).toBe(2);
    expect(results[0]).toEqual({ status: 'fulfilled', value: 1 });
    expect(results[1].status).toBe('rejected');
    expect(results[2]).toEqual({ status: 'fulfilled', value: 3 });
  });
});
