import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app.js';
import { createReportsRouter } from '../src/reports/router.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';

const candidateId = '10000000-0000-4000-8000-000000000001';
const jobId = '20000000-0000-4000-8000-000000000001';
const reportId = '30000000-0000-4000-8000-000000000001';

function createHarness(moderationStatus = 'NORMAL', role: 'CANDIDATE' | 'ADMIN' = 'CANDIDATE') {
  const job = { id: jobId, title: 'Software Intern', moderationStatus };
  const report = {
    id: reportId,
    candidateUserId: candidateId,
    jobId,
    reason: 'FAKE_JOB',
    description: 'The contact details do not match the company.',
    status: 'SUBMITTED',
    resolutionReason: null,
    createdAt: new Date('2026-10-07T00:00:00.000Z'),
    job,
    evidence: [],
    actions: [],
  };
  const transaction = {
    $queryRaw: vi.fn().mockResolvedValue([]),
    job: { findUnique: vi.fn().mockResolvedValue(job) },
    jobReport: {
      findFirst: vi.fn().mockResolvedValue(null),
      create: vi.fn().mockResolvedValue(report),
    },
    jobReportHistory: { create: vi.fn().mockResolvedValue({}) },
    idempotencyRecord: {
      create: vi.fn().mockResolvedValue({}),
      findUnique: vi.fn().mockResolvedValue(null),
    },
    storedFile: { create: vi.fn().mockResolvedValue({}) },
    reportEvidence: { create: vi.fn().mockResolvedValue({}) },
  };
  const prisma = {
    user: {
      findUnique: vi.fn().mockResolvedValue({
        id: candidateId,
        firebaseUid: 'candidate-firebase',
        email: 'candidate@example.test',
        displayName: 'Candidate',
        role,
        status: 'ACTIVE',
      }),
    },
    job: { findUnique: vi.fn().mockResolvedValue(job) },
    jobReport: {
      findFirst: vi.fn().mockResolvedValue(null),
      findUnique: vi.fn().mockResolvedValue(report),
    },
    conversation: {
      findUnique: vi.fn().mockResolvedValue({ id: '40000000-0000-4000-8000-000000000001' }),
    },
    idempotencyRecord: {
      findUnique: vi.fn().mockResolvedValue(null),
      delete: vi.fn().mockResolvedValue({}),
    },
    $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback(transaction)),
  };
  const app = createApp({
    apiRouter: createReportsRouter({
      prisma: prisma as unknown as PrismaClient,
      identityVerifier: { verify: async () => ({ uid: 'candidate-firebase', email: 'candidate@example.test' }) },
      objectStore: { save: vi.fn(), copy: vi.fn(), openReadStream: vi.fn(), delete: vi.fn() },
      evidenceLimits: { maxFiles: 3, maxBytesPerFile: 5 * 1024 * 1024 },
      idempotencyTtlSeconds: 86_400,
    }),
  });
  return { app, prisma, transaction, job, report };
}

describe('Report API', () => {
  it('creates a report and initial history without changing Job moderation', async () => {
    const { app, transaction, job } = createHarness();

    const response = await request(app)
      .post('/api/v1/reports')
      .set('Authorization', 'Bearer valid-token')
      .set('Idempotency-Key', 'report-submission-0001')
      .field('jobId', jobId)
      .field('reasonCode', 'FAKE_JOB')
      .field('description', 'The contact details do not match the company.');

    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({ id: reportId, status: 'SUBMITTED', reasonCode: 'FAKE_JOB' });
    expect(response.body.data).not.toHaveProperty('reporterUserId');
    expect(transaction.jobReport.create).toHaveBeenCalledTimes(1);
    expect(transaction.jobReportHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ fromStatus: null, toStatus: 'SUBMITTED', actorType: 'USER' }),
    }));
    expect(job.moderationStatus).toBe('NORMAL');
  });

  it('denies a new report for a hidden Job without exposing report data', async () => {
    const { app, transaction } = createHarness('HIDDEN');

    const response = await request(app)
      .post('/api/v1/reports')
      .set('Authorization', 'Bearer valid-token')
      .set('Idempotency-Key', 'report-submission-0002')
      .field('jobId', jobId)
      .field('reasonCode', 'FAKE_JOB')
      .field('description', 'The contact details do not match the company.');

    expect(response.status).toBe(409);
    expect(transaction.jobReport.create).not.toHaveBeenCalled();
  });

  it('exposes only the related case Conversation id to Admin report detail', async () => {
    const { app } = createHarness('NORMAL', 'ADMIN');

    const response = await request(app)
      .get(`/api/v1/admin/reports/${reportId}`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data.caseConversationId).toBe(
      '40000000-0000-4000-8000-000000000001',
    );
    expect(response.body.data).not.toHaveProperty('messages');
  });
});
