import { spawn } from 'node:child_process';
import { createServer } from 'node:net';
import { setTimeout as delay } from 'node:timers/promises';
import { describe, expect, it } from 'vitest';

async function findAvailablePort(): Promise<number> {
  const probe = createServer();
  await new Promise<void>((resolve, reject) => {
    probe.once('error', reject);
    probe.listen(0, '127.0.0.1', resolve);
  });
  const address = probe.address();
  if (!address || typeof address === 'string') {
    throw new Error('Unable to determine the available API test port.');
  }
  await new Promise<void>((resolve, reject) => {
    probe.close((error) => error ? reject(error) : resolve());
  });
  return address.port;
}

describe('compiled API runtime', () => {
  it('starts on native Node and serves liveness without a database', async () => {
    const port = await findAvailablePort();
    const api = spawn(process.execPath, ['dist/server.js'], {
      cwd: process.cwd(),
      env: {
        // Keep only OS/toolchain variables. This smoke test must not inherit
        // deployment credentials, integrations, or the developer's root .env.
        ...Object.fromEntries(Object.entries(process.env).filter(([key]) =>
          ['path', 'systemroot', 'windir', 'temp', 'tmp', 'home', 'userprofile'].includes(key.toLowerCase()),
        )),
        NODE_ENV: 'test',
        APP_STAGE: 'local',
        RUN_SCHEDULER: 'false',
        STORAGE_PROVIDER: 'firebase',
        PORT: String(port),
        LOG_LEVEL: 'silent',
        DATABASE_URL: '',
      },
      stdio: ['ignore', 'pipe', 'pipe'],
    });
    let stderr = '';
    api.stderr.setEncoding('utf8');
    api.stderr.on('data', (chunk: string) => { stderr += chunk; });

    try {
      // Native module imports can be slower on a cold Windows filesystem.
      const deadline = Date.now() + 30_000;
      let lastError: unknown;
      while (Date.now() < deadline) {
        if (api.exitCode !== null) {
          throw new Error(`API exited before serving liveness: ${stderr}`);
        }
        try {
          const response = await fetch(`http://127.0.0.1:${port}/api/health`, {
            signal: AbortSignal.timeout(1_000),
          });
          expect(response.status).toBe(200);
          await expect(response.json()).resolves.toEqual({ status: 'ok' });
          return;
        } catch (error) {
          lastError = error;
          await delay(25);
        }
      }
      throw new Error(`API did not serve liveness: ${String(lastError)} ${stderr}`);
    } finally {
      if (api.exitCode === null) {
        api.kill('SIGTERM');
        await Promise.race([
          new Promise<void>((resolve) => api.once('exit', () => resolve())),
          delay(1_000),
        ]);
      }
    }
  }, 35_000);
});
