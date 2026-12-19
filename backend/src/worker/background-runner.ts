import { setTimeout as delay } from 'node:timers/promises';

export interface BackgroundState {
  running: boolean;
  lastAttemptAt: number | undefined;
  lastSuccessAt: number | undefined;
  consecutiveFailures: number;
}

export function startBackgroundRunner(input: {
  intervalMs: number;
  pass: () => Promise<void>;
  onError: (error: unknown) => void;
  now?: () => number;
}) {
  const controller = new AbortController();
  const now = input.now ?? Date.now;
  const state: BackgroundState = {
    running: true, lastAttemptAt: undefined, lastSuccessAt: undefined, consecutiveFailures: 0,
  };
  const done = (async () => {
    try {
      while (!controller.signal.aborted) {
        state.lastAttemptAt = now();
        try {
          await input.pass();
          state.lastSuccessAt = now();
          state.consecutiveFailures = 0;
        } catch (error) {
          state.consecutiveFailures++;
          input.onError(error);
        }
        if (controller.signal.aborted) break;
        try { await delay(input.intervalMs, undefined, { signal: controller.signal }); }
        catch (error) { if (!controller.signal.aborted) throw error; }
      }
    } finally { state.running = false; }
  })();
  return {
    state,
    done,
    isHealthy: () => state.running && state.lastSuccessAt !== undefined &&
      now() - state.lastSuccessAt <= Math.max(60_000, input.intervalMs * 3),
    stop: () => { controller.abort(); return done; },
  };
}
