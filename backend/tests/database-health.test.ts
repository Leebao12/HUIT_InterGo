import { describe, expect, it, vi } from 'vitest';
import { createDatabaseReadinessProbe } from '../src/db/health.js';

describe('database readiness probe', () => {
  it('reports unavailable when no database client is configured', async () => {
    await expect(createDatabaseReadinessProbe()()).resolves.toBe(false);
  });

  it('runs the supplied database query before reporting ready', async () => {
    const query = vi.fn().mockResolvedValue(undefined);

    await expect(createDatabaseReadinessProbe(query)()).resolves.toBe(true);
    expect(query).toHaveBeenCalledOnce();
  });

  it('reports unavailable when the database query fails', async () => {
    const query = vi.fn().mockRejectedValue(new Error('connection refused'));

    await expect(createDatabaseReadinessProbe(query)()).resolves.toBe(false);
  });
});
