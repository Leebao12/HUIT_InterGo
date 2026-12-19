import { describe, expect, it, vi } from 'vitest';
import { startBackgroundRunner } from '../src/worker/background-runner.js';

describe('background lifecycle', () => {
  it('stops immediately while sleeping and never starts another pass', async () => {
    const pass = vi.fn(async () => {});
    const worker = startBackgroundRunner({ intervalMs: 60_000, pass, onError: vi.fn() });
    await vi.waitFor(() => expect(worker.isHealthy()).toBe(true));
    await worker.stop();
    expect(pass).toHaveBeenCalledTimes(1);
    expect(worker.state.running).toBe(false);
    expect(worker.isHealthy()).toBe(false);
  });

  it('waits for an active pass without starting an overlapping one', async () => {
    let finish!: () => void;
    const pass = vi.fn(() => new Promise<void>((resolve) => { finish = resolve; }));
    const worker = startBackgroundRunner({ intervalMs: 1, pass, onError: vi.fn() });
    const stopped = worker.stop();
    expect(worker.state.running).toBe(true);
    finish();
    await stopped;
    expect(pass).toHaveBeenCalledTimes(1);
    expect(worker.state.running).toBe(false);
  });

  it('records failure then retries successfully without overlapping passes', async () => {
    const error = new Error('temporary dependency failure');
    const onError = vi.fn();
    const pass = vi.fn().mockRejectedValueOnce(error).mockResolvedValue(undefined);
    const worker = startBackgroundRunner({ intervalMs: 5, pass, onError });
    await vi.waitFor(() => expect(worker.isHealthy()).toBe(true));
    await worker.stop();
    expect(onError).toHaveBeenCalledWith(error);
    expect(worker.state.consecutiveFailures).toBe(0);
  });
});
