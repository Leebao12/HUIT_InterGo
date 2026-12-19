import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app.js';
import { createCatalogsRouter } from '../src/catalogs/router.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';

function catalogApp(role = 'CANDIDATE') {
  const prisma = {
    user: {
      findUnique: vi.fn().mockResolvedValue({
        id: 'user-1', firebaseUid: 'firebase-1', email: 'user@example.test',
        displayName: 'User', role, status: 'ACTIVE',
      }),
    },
  } as unknown as PrismaClient;
  const catalogs = {
    jobTypes: [{ key: 'EXAMPLE_ONLY', label: 'Development example (not approved policy)' }],
    workModes: [],
    industries: [{ key: 'TECH', label: 'Technology' }],
    educationLevels: [],
    salaryPeriods: [],
    interviewModes: [],
  };
  return createApp({
    apiRouter: createCatalogsRouter({
      prisma,
      identityVerifier: { verify: async () => ({ uid: 'firebase-1', email: 'user@example.test' }) },
      catalogs,
    }),
  });
}

describe('configured business catalogs', () => {
  it('returns public browse filters without authentication', async () => {
    const response = await request(catalogApp())
      .get('/api/v1/public/catalogs');

    expect(response.status).toBe(200);
    expect(response.body.data).toEqual({
      industries: [{ key: 'TECH', label: 'Technology' }],
      jobTypes: [{ key: 'EXAMPLE_ONLY', label: 'Development example (not approved policy)' }],
      workModes: [],
    });
  });

  it('returns the environment catalog to an authenticated Candidate', async () => {
    const response = await request(catalogApp())
      .get('/api/v1/catalogs')
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data.jobTypes).toEqual([
      { key: 'EXAMPLE_ONLY', label: 'Development example (not approved policy)' },
    ]);
    expect(response.body.data.salaryPeriods).toEqual([]);
  });

  it('denies the catalog to Admin because the contract allows Candidate and Recruiter', async () => {
    const response = await request(catalogApp('ADMIN'))
      .get('/api/v1/catalogs')
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(403);
    expect(response.body.error.code).toBe('FORBIDDEN');
  });
});
