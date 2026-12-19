import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app.js';
import { createJobsRouter } from '../src/jobs/router.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';

const catalogs = {
  jobTypes: [{ key: 'INTERNSHIP', label: 'Internship' }],
  workModes: [{ key: 'ONSITE', label: 'On-site' }],
  industries: [{ key: 'TECH', label: 'Technology' }],
  educationLevels: [{ key: 'BACHELOR', label: 'Bachelor' }],
  salaryPeriods: [],
  interviewModes: [],
};

const jobId = '40000000-0000-4000-8000-000000000001';
const companyId = '30000000-0000-4000-8000-000000000001';

const company = {
  id: companyId,
  name: 'InternGo Labs',
  industryKey: 'TECH',
  description: 'Technology company.',
  address: 'Ho Chi Minh City',
  contactEmail: 'private@interngo.example',
  contactPhone: '0900000000',
  website: null,
  taxCode: 'PRIVATE-TAX-CODE',
  logoFileId: null,
  coverFileId: null,
};

const validJob = {
  id: jobId,
  companyId,
  company,
  title: 'Flutter Intern',
  description: 'Build mobile features.',
  requirements: 'Know Flutter.',
  benefits: null,
  educationRequirementKey: null,
  jobTypeKey: 'INTERNSHIP',
  workModeKey: 'ONSITE',
  location: 'Ho Chi Minh City',
  salaryMinimum: null,
  salaryMaximum: null,
  salaryPeriodKey: null,
  applicationDeadline: new Date('2026-11-01T00:00:00.000Z'),
  status: 'DRAFT',
  moderationStatus: 'NORMAL',
  createdAt: new Date('2026-10-01T00:00:00.000Z'),
  skills: [{ skillId: '50000000-0000-4000-8000-000000000001', skill: { id: '50000000-0000-4000-8000-000000000001', name: 'Flutter' } }],
};

function makeJobPrisma(role = 'RECRUITER', overrides: Record<string, unknown> = {}) {
  const prisma = {
    user: {
      findUnique: vi.fn().mockResolvedValue({
        id: 'user-1', firebaseUid: 'firebase-1', email: 'user@example.test',
        displayName: 'User', role, status: 'ACTIVE',
      }),
    },
    company: {
      findFirst: vi.fn().mockResolvedValue(company),
    },
    skill: { count: vi.fn().mockResolvedValue(1) },
    job: {
      findMany: vi.fn().mockResolvedValue([validJob]),
      findFirst: vi.fn().mockResolvedValue(validJob),
      findUnique: vi.fn().mockResolvedValue(validJob),
      count: vi.fn().mockResolvedValue(1),
      create: vi.fn().mockResolvedValue(validJob),
      update: vi.fn().mockResolvedValue(validJob),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    },
    jobStatusHistory: { create: vi.fn().mockResolvedValue({}) },
    savedJob: {
      createMany: vi.fn().mockResolvedValue({ count: 1 }),
      deleteMany: vi.fn().mockResolvedValue({ count: 1 }),
      findMany: vi.fn().mockResolvedValue([{ job: validJob }]),
      count: vi.fn().mockResolvedValue(1),
    },
    application: { count: vi.fn().mockResolvedValue(0) },
    $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback({
      job: {
        findFirst: vi.fn().mockResolvedValue(validJob),
        updateMany: vi.fn().mockResolvedValue({ count: 1 }),
        findUnique: vi.fn().mockResolvedValue({ ...validJob, status: 'PAUSED' }),
      },
      jobStatusHistory: { create: vi.fn().mockResolvedValue({}) },
    })),
    ...overrides,
  };
  return prisma as unknown as PrismaClient;
}

function jobApp(prisma: PrismaClient, role = 'RECRUITER', editableStatuses = ['DRAFT']) {
  return createApp({
    apiRouter: createJobsRouter({
      prisma,
      identityVerifier: { verify: async () => ({ uid: 'firebase-1', email: 'user@example.test' }) },
      catalogs,
      editableStatuses: editableStatuses as ('DRAFT' | 'ACTIVE' | 'PAUSED')[],
      now: () => new Date('2026-10-07T00:00:00.000Z'),
    }),
  });
}

describe('Job API', () => {
  it('creates a DRAFT Job with its initial history and selected Skills', async () => {
    const prisma = makeJobPrisma();
    const response = await request(jobApp(prisma))
      .post('/api/v1/jobs')
      .set('Authorization', 'Bearer valid-token')
      .send({ companyId, applicationDeadline: '2026-11-01T00:00:00.000Z', skillIds: [validJob.skills[0].skillId] });

    expect(response.status).toBe(201);
    expect(response.body.data.status).toBe('DRAFT');
    expect(prisma.job.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        statusHistory: { create: expect.objectContaining({ fromStatus: null, toStatus: 'DRAFT', actorType: 'USER' }) },
        skills: { create: [{ skill: { connect: { id: validJob.skills[0].skillId } } }] },
      }),
    }));
  });

  it('does not publish an incomplete draft', async () => {
    const incompleteJob = { ...validJob, title: '', skills: [], status: 'DRAFT' };
    const jobModel = {
      findMany: vi.fn(),
      findFirst: vi.fn().mockResolvedValue(incompleteJob),
      findUnique: vi.fn(),
      count: vi.fn(),
      create: vi.fn(),
      update: vi.fn(),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    };
    const updateMany = vi.fn().mockResolvedValue({ count: 1 });
    const prisma = makeJobPrisma('RECRUITER', {
      job: jobModel,
      $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback({
        job: { findFirst: vi.fn().mockResolvedValue(incompleteJob), updateMany, findUnique: vi.fn() },
        jobStatusHistory: { create: vi.fn() },
      })),
    });
    const response = await request(jobApp(prisma))
      .post(`/api/v1/jobs/${jobId}/publish`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('JOB_STATE_INVALID');
    expect(updateMany).not.toHaveBeenCalled();
  });

  it('publishes a complete Draft and writes the lifecycle history in the same transaction', async () => {
    const updateMany = vi.fn().mockResolvedValue({ count: 1 });
    const historyCreate = vi.fn().mockResolvedValue({});
    const prisma = makeJobPrisma('RECRUITER', {
      $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback({
        job: {
          findFirst: vi.fn().mockResolvedValue(validJob),
          updateMany,
          findUnique: vi.fn().mockResolvedValue({ ...validJob, status: 'ACTIVE' }),
        },
        jobStatusHistory: { create: historyCreate },
      })),
    });
    const response = await request(jobApp(prisma))
      .post(`/api/v1/jobs/${jobId}/publish`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data.status).toBe('ACTIVE');
    expect(historyCreate).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ fromStatus: 'DRAFT', toStatus: 'ACTIVE', actorUserId: 'user-1' }),
    }));
  });

  it('pauses an ACTIVE Job and records the transition atomically', async () => {
    const activeJob = { ...validJob, status: 'ACTIVE' };
    const updateMany = vi.fn().mockResolvedValue({ count: 1 });
    const historyCreate = vi.fn().mockResolvedValue({});
    const prisma = makeJobPrisma('RECRUITER', {
      $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback({
        job: {
          findFirst: vi.fn().mockResolvedValue(activeJob),
          updateMany,
          findUnique: vi.fn().mockResolvedValue({ ...activeJob, status: 'PAUSED' }),
        },
        jobStatusHistory: { create: historyCreate },
      })),
    });
    const response = await request(jobApp(prisma))
      .patch(`/api/v1/jobs/${jobId}/lifecycle`)
      .set('Authorization', 'Bearer valid-token')
      .send({ action: 'PAUSE' });

    expect(response.status).toBe(200);
    expect(response.body.data.status).toBe('PAUSED');
    expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ status: 'ACTIVE', moderationStatus: 'NORMAL' }),
      data: { status: 'PAUSED' },
    }));
    expect(historyCreate).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ fromStatus: 'ACTIVE', toStatus: 'PAUSED', actorUserId: 'user-1' }),
    }));
  });

  it('returns only public fields for a Candidate reading an eligible Job', async () => {
    const publicJob = { ...validJob, status: 'ACTIVE' };
    const jobModel = {
      findMany: vi.fn().mockResolvedValue([publicJob]),
      findFirst: vi.fn().mockResolvedValue(publicJob),
      findUnique: vi.fn().mockResolvedValue(publicJob),
      count: vi.fn().mockResolvedValue(1),
      create: vi.fn(),
      update: vi.fn(),
      updateMany: vi.fn(),
    };
    const prisma = makeJobPrisma('CANDIDATE', { job: jobModel });
    const response = await request(jobApp(prisma, 'CANDIDATE'))
      .get(`/api/v1/jobs/${jobId}`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data).toMatchObject({ id: jobId, status: 'ACTIVE' });
    expect(response.body.data.company).not.toHaveProperty('contactEmail');
    expect(response.body.data.company).not.toHaveProperty('taxCode');
  });

  it('lists eligible Jobs for a guest without exposing private Company fields', async () => {
    const publicJob = { ...validJob, status: 'ACTIVE' };
    const jobModel = {
      findMany: vi.fn().mockResolvedValue([publicJob]),
      findFirst: vi.fn(),
      findUnique: vi.fn(),
      count: vi.fn().mockResolvedValue(1),
      create: vi.fn(),
      update: vi.fn(),
      updateMany: vi.fn(),
    };
    const response = await request(jobApp(makeJobPrisma('CANDIDATE', { job: jobModel })))
      .get('/api/v1/jobs?q=Flutter');

    expect(response.status).toBe(200);
    expect(response.body.data).toHaveLength(1);
    expect(response.body.data[0]).toMatchObject({ id: jobId, status: 'ACTIVE' });
    expect(response.body.data[0].company).not.toHaveProperty('contactEmail');
    expect(response.body.data[0].company).not.toHaveProperty('taxCode');
    const query = jobModel.findMany.mock.calls[0][0];
    expect(query.where.AND[0]).toMatchObject({
      status: 'ACTIVE',
      moderationStatus: 'NORMAL',
    });
  });

  it('filters public Jobs by the configured Company industry', async () => {
    const jobModel = {
      findMany: vi.fn().mockResolvedValue([{ ...validJob, status: 'ACTIVE' }]),
      findFirst: vi.fn(),
      findUnique: vi.fn(),
      count: vi.fn().mockResolvedValue(1),
      create: vi.fn(),
      update: vi.fn(),
      updateMany: vi.fn(),
    };
    const response = await request(jobApp(makeJobPrisma('CANDIDATE', { job: jobModel })))
      .get('/api/v1/jobs?industry=TECH');

    expect(response.status).toBe(200);
    expect(jobModel.findMany.mock.calls[0][0].where.AND).toContainEqual({
      company: { is: { industryKey: 'TECH' } },
    });
  });

  it('serves an eligible public Job detail without authentication', async () => {
    const publicJob = { ...validJob, status: 'ACTIVE' };
    const jobModel = {
      findMany: vi.fn(),
      findFirst: vi.fn().mockResolvedValue(publicJob),
      findUnique: vi.fn(),
      count: vi.fn(),
      create: vi.fn(),
      update: vi.fn(),
      updateMany: vi.fn(),
    };
    const response = await request(jobApp(makeJobPrisma('CANDIDATE', { job: jobModel })))
      .get(`/api/v1/public/jobs/${jobId}`);

    expect(response.status).toBe(200);
    expect(response.body.data).toMatchObject({ id: jobId, status: 'ACTIVE' });
    expect(response.body.data.company).not.toHaveProperty('contactEmail');
    expect(response.body.data.company).not.toHaveProperty('taxCode');
    expect(jobModel.findFirst).toHaveBeenCalledWith(expect.objectContaining({
      where: {
        AND: [
          { id: jobId },
          expect.objectContaining({ status: 'ACTIVE', moderationStatus: 'NORMAL' }),
        ],
      },
    }));
  });

  it('blocks edits in a state outside the configured development default', async () => {
    const prisma = makeJobPrisma();
    const response = await request(jobApp(prisma, 'RECRUITER', []))
      .patch(`/api/v1/jobs/${jobId}`)
      .set('Authorization', 'Bearer valid-token')
      .send({ title: 'Updated' });

    expect(response.status).toBe(503);
    expect(response.body.error.code).toBe('SERVICE_NOT_CONFIGURED');
  });
});
