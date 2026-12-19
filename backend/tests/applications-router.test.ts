import request from 'supertest';
import { createHash } from 'node:crypto';
import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app.js';
import { createApplicationsRouter } from '../src/applications/router.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';
import type { PrivateObjectStore } from '../src/files/private-object-store.js';

const applicationId = '10000000-0000-4000-8000-000000000001';
const candidateId = '20000000-0000-4000-8000-000000000001';
const recruiterId = '30000000-0000-4000-8000-000000000001';
const jobId = '40000000-0000-4000-8000-000000000001';
const catalogs = {
  jobTypes: [{ key: 'INTERNSHIP', label: 'Internship' }],
  workModes: [{ key: 'ONSITE', label: 'On-site' }],
  industries: [{ key: 'TECH', label: 'Technology' }],
  educationLevels: [],
  salaryPeriods: [],
  interviewModes: [],
};

function application(overrides: Record<string, unknown> = {}) {
  return {
    id: applicationId,
    candidateUserId: candidateId,
    jobId,
    status: 'SUBMITTED',
    submittedAt: new Date('2026-10-07T00:00:00.000Z'),
    terminalReasonCode: null,
    terminalReasonDetail: null,
    statusHistory: [],
    interviews: [],
    job: {
      title: 'Internship Software Engineer',
      moderationStatus: 'NORMAL',
      company: {
        name: 'InternGo Labs',
        recruiters: [{ recruiterUserId: recruiterId }],
      },
    },
    snapshot: {
      id: '50000000-0000-4000-8000-000000000001',
      applicationId,
      source: 'PRIMARY_CV',
      profileSnapshot: { displayName: 'Candidate' },
      contentSha256: 'a'.repeat(64),
      createdAt: new Date('2026-10-07T00:00:00.000Z'),
      file: {
        id: '60000000-0000-4000-8000-000000000001',
        purpose: 'APPLICATION_SNAPSHOT',
        mediaType: 'application/pdf',
        byteSize: 1024n,
        createdAt: new Date('2026-10-07T00:00:00.000Z'),
        objectPath: 'private/candidate/cv.pdf',
      },
    },
    ...overrides,
  };
}

function makePrisma(role: 'CANDIDATE' | 'RECRUITER' | 'ADMIN', overrides: Record<string, unknown> = {}) {
  const row = application();
  const profile = {
    fullName: 'Candidate Nguyễn',
    phone: '0900000000',
    contactEmail: 'candidate@example.test',
    introduction: 'A profile intro.',
    desiredIndustryKey: null,
    desiredEducationKey: null,
    desiredLocation: null,
    desiredJobTypeKey: null,
    educations: [],
    experiences: [],
    skills: [{ skill: { name: 'Flutter' } }],
    personalLinks: [],
    primaryCvFile: {
      id: '70000000-0000-4000-8000-000000000001',
      purpose: 'CANDIDATE_CV',
      objectPath: 'private/source/cv.pdf',
      mediaType: 'application/pdf',
      byteSize: 1024n,
      sha256: 'b'.repeat(64),
    },
  };
  const applicationModel = {
    findMany: vi.fn().mockResolvedValue([row]),
    count: vi.fn().mockResolvedValue(1),
    findFirst: vi.fn().mockResolvedValue(row),
    findUnique: vi.fn().mockImplementation(async () => row),
    updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    create: vi.fn().mockResolvedValue(application({ status: 'SUBMITTED' })),
  };
  const statusHistory = { create: vi.fn().mockResolvedValue({}) };
  const notification = { create: vi.fn().mockResolvedValue({}) };
  const outboxEvent = { create: vi.fn().mockResolvedValue({}) };
  const transaction = {
    application: applicationModel,
    job: { findFirst: vi.fn().mockResolvedValue({ companyId: '80000000-0000-4000-8000-000000000001', company: { recruiters: [{ recruiterUserId: recruiterId }] } }) },
    user: { findUnique: vi.fn().mockResolvedValue({ role: 'CANDIDATE', status: 'ACTIVE' }) },
    applicationStatusHistory: statusHistory,
    conversation: { updateMany: vi.fn().mockResolvedValue({ count: 0 }) },
    notification,
    outboxEvent,
    idempotencyRecord: { create: vi.fn().mockResolvedValue({}) },
    $queryRaw: vi.fn().mockResolvedValue([]),
  };
  const prisma = {
    user: {
      findUnique: vi.fn().mockResolvedValue({
        id: role === 'CANDIDATE' ? candidateId : recruiterId,
        firebaseUid: 'firebase-user',
        email: 'user@example.test',
        displayName: 'User',
        role,
        status: 'ACTIVE',
      }),
    },
    auditLog: { create: vi.fn().mockResolvedValue({}) },
    application: applicationModel,
    job: {
      findFirst: vi.fn().mockResolvedValue({
        id: jobId,
        companyId: '80000000-0000-4000-8000-000000000001',
        company: { recruiters: [{ recruiterUserId: recruiterId }] },
      }),
    },
    candidateProfile: { findUnique: vi.fn().mockResolvedValue(profile) },
    idempotencyRecord: {
      findUnique: vi.fn().mockResolvedValue(null),
      delete: vi.fn().mockResolvedValue({}),
    },
    $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback(transaction)),
    ...overrides,
  };
  return {
    prisma: prisma as unknown as PrismaClient,
    applicationModel,
    statusHistory,
    notification,
    outboxEvent,
    transaction,
    idempotencyRecord: prisma.idempotencyRecord as { findUnique: ReturnType<typeof vi.fn> },
  };
}

function appFor(prisma: PrismaClient, objectStore?: PrivateObjectStore) {
  return createApp({
    apiRouter: createApplicationsRouter({
      prisma,
      identityVerifier: { verify: async () => ({ uid: 'firebase-user', email: 'user@example.test' }) },
      objectStore: objectStore ?? {
        save: vi.fn().mockResolvedValue(undefined),
        copy: vi.fn().mockResolvedValue(undefined),
        openReadStream: vi.fn(),
        delete: vi.fn().mockResolvedValue(undefined),
      } as unknown as PrivateObjectStore,
      catalogs,
      cvMaxBytes: 5 * 1024 * 1024,
      applicationConsent: { mode: 'REQUIRED', textVersion: 'DEVELOPMENT_UNAPPROVED', source: 'development-default' },
      idempotencyTtlSeconds: 86_400,
    }),
  });
}

describe('Application API', () => {
  it('returns snapshot metadata using the OpenAPI shape without exposing the private path', async () => {
    const { prisma } = makePrisma('CANDIDATE');
    const response = await request(appFor(prisma))
      .get(`/api/v1/applications/${applicationId}/snapshot`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data).toMatchObject({
      id: '50000000-0000-4000-8000-000000000001',
      applicationId,
      source: 'PRIMARY_CV',
      profile: { displayName: 'Candidate' },
      contentHash: 'a'.repeat(64),
      document: { id: '60000000-0000-4000-8000-000000000001', purpose: 'APPLICATION_SNAPSHOT', sizeBytes: 1024 },
    });
    expect(response.body.data.objectPath).toBeUndefined();
    expect(response.body.data.contentSha256).toBeUndefined();
  });

  it('replays a matching unexpired Idempotency-Key without copying another snapshot', async () => {
    const { prisma, idempotencyRecord } = makePrisma('CANDIDATE');
    const key = 'candidate-apply-key-replay';
    const requestHash = createHash('sha256')
      .update(JSON.stringify({ jobId, documentSource: 'PRIMARY_CV', shareConsentAccepted: true }))
      .digest('hex');
    idempotencyRecord.findUnique.mockResolvedValue({
      id: '80000000-0000-4000-8000-000000000001',
      actorUserId: candidateId,
      operation: 'POST:/v1/jobs/{jobId}/applications',
      key,
      requestHash,
      responseStatus: 201,
      responseBody: { id: applicationId, status: 'SUBMITTED' },
      expiresAt: new Date(Date.now() + 60_000),
      createdAt: new Date(),
    });
    const objectStore: PrivateObjectStore = {
      save: vi.fn(), copy: vi.fn(), openReadStream: vi.fn(), delete: vi.fn(),
    };
    const response = await request(appFor(prisma, objectStore))
      .post(`/api/v1/jobs/${jobId}/applications`)
      .set('Authorization', 'Bearer valid-token')
      .set('Idempotency-Key', key)
      .send({ documentSource: 'PRIMARY_CV', shareConsentAccepted: true });

    expect(response.status).toBe(201);
    expect(response.body.data.id).toBe(applicationId);
    expect(objectStore.copy).not.toHaveBeenCalled();
  });

  it('requires an authenticated Candidate before creating an Application', async () => {
    const { prisma, applicationModel } = makePrisma('CANDIDATE');
    const response = await request(appFor(prisma))
      .post(`/api/v1/jobs/${jobId}/applications`)
      .send({ documentSource: 'PRIMARY_CV', shareConsentAccepted: true });

    expect(response.status).toBe(401);
    expect(response.body.error.code).toBe('AUTHENTICATION_REQUIRED');
    expect(applicationModel.create).not.toHaveBeenCalled();
  });

  it('creates a SUBMITTED Application with a copied immutable CV snapshot, consent, history and outbox effects', async () => {
    const { prisma, applicationModel, notification, outboxEvent, transaction } = makePrisma('CANDIDATE');
    transaction.user.findUnique
      .mockResolvedValueOnce({ role: 'CANDIDATE', status: 'ACTIVE' })
      .mockResolvedValueOnce({ role: 'RECRUITER', status: 'ACTIVE' });
    const objectStore: PrivateObjectStore = {
      save: vi.fn().mockResolvedValue(undefined),
      copy: vi.fn().mockResolvedValue(undefined),
      openReadStream: vi.fn(),
      delete: vi.fn().mockResolvedValue(undefined),
    };
    applicationModel.findUnique.mockResolvedValueOnce(null);
    const response = await request(appFor(prisma, objectStore))
      .post(`/api/v1/jobs/${jobId}/applications`)
      .set('Authorization', 'Bearer valid-token')
      .set('Idempotency-Key', 'candidate-apply-key-0001')
      .send({ documentSource: 'PRIMARY_CV', shareConsentAccepted: true });

    expect(response.status).toBe(201);
    expect(response.body.data.status).toBe('SUBMITTED');
    expect(objectStore.copy).toHaveBeenCalledWith('private/source/cv.pdf', expect.stringContaining('application-snapshots/'));
    expect(applicationModel.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        status: 'SUBMITTED',
        statusHistory: { create: expect.objectContaining({ fromStatus: null, toStatus: 'SUBMITTED' }) },
        snapshot: { create: expect.objectContaining({
          source: 'PRIMARY_CV',
          contentSha256: 'b'.repeat(64),
          file: { create: expect.objectContaining({ purpose: 'APPLICATION_SNAPSHOT' }) },
        }) },
        consent: { create: expect.objectContaining({ textVersion: 'DEVELOPMENT_UNAPPROVED' }) },
      }),
    }));
    expect(notification.create).toHaveBeenCalledOnce();
    expect(outboxEvent.create).toHaveBeenCalledOnce();
    expect(transaction.conversation.updateMany).toHaveBeenCalledWith({
      where: { candidateUserId: candidateId, jobId, applicationId: null },
      data: { applicationId },
    });
  });

  it('blocks Apply when the configured consent is not accepted', async () => {
    const { prisma, applicationModel } = makePrisma('CANDIDATE');
    const response = await request(appFor(prisma))
      .post(`/api/v1/jobs/${jobId}/applications`)
      .set('Authorization', 'Bearer valid-token')
      .set('Idempotency-Key', 'candidate-apply-key-0002')
      .send({ documentSource: 'PRIMARY_CV', shareConsentAccepted: false });

    expect(response.status).toBe(422);
    expect(response.body.error.code).toBe('APPLICATION_CONSENT_REQUIRED');
    expect(applicationModel.create).not.toHaveBeenCalled();
  });

  it('lists only the authenticated Candidate’s Applications and exposes no private object path', async () => {
    const { prisma } = makePrisma('CANDIDATE');
    const response = await request(appFor(prisma))
      .get('/api/v1/applications?page=1&pageSize=10')
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data[0].id).toBe(applicationId);
    expect(response.body.data[0].jobTitle).toBe('Internship Software Engineer');
    expect(response.body.data[0].companyName).toBe('InternGo Labs');
    expect(response.body.data[0].snapshot).toBeUndefined();
    expect(JSON.stringify(response.body)).not.toContain('private/candidate');
  });

  it('moves SUBMITTED to REVIEWING only on explicit Recruiter open and writes effects transactionally', async () => {
    const { prisma, applicationModel, statusHistory, notification, outboxEvent } = makePrisma('RECRUITER');
    applicationModel.findUnique.mockResolvedValue(application({ status: 'REVIEWING' }));
    const response = await request(appFor(prisma))
      .post(`/api/v1/applications/${applicationId}/open`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data.status).toBe('REVIEWING');
    expect(applicationModel.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ id: applicationId, status: 'SUBMITTED' }),
      data: { status: 'REVIEWING' },
    }));
    expect(statusHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ fromStatus: 'SUBMITTED', toStatus: 'REVIEWING', actorUserId: recruiterId }),
    }));
    expect(notification.create).toHaveBeenCalledOnce();
    expect(outboxEvent.create).toHaveBeenCalledOnce();
  });

  it('keeps Recruiter processing of HIDDEN Jobs blocked under the BIZ-11 development default', async () => {
    const row = application({ job: { moderationStatus: 'HIDDEN', company: { recruiters: [{ recruiterUserId: recruiterId }] } } });
    const { prisma, applicationModel } = makePrisma('RECRUITER');
    applicationModel.findFirst.mockResolvedValue(row);
    const response = await request(appFor(prisma))
      .post(`/api/v1/applications/${applicationId}/open`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(409);
    expect(response.body.error.details.openItem).toBe('BIZ-11');
    expect(applicationModel.updateMany).not.toHaveBeenCalled();
  });

  it('requires a detail for an OTHER withdrawal reason', async () => {
    const { prisma } = makePrisma('CANDIDATE');
    const response = await request(appFor(prisma))
      .post(`/api/v1/applications/${applicationId}/withdraw`)
      .set('Authorization', 'Bearer valid-token')
      .send({ reasonCode: 'OTHER' });

    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('VALIDATION_ERROR');
  });

  it('requires Evaluation for every completed Interview before a final Recruiter decision', async () => {
    const row = application({
      status: 'REVIEWING',
      interviews: [{ status: 'COMPLETED', evaluation: null }],
    });
    const { prisma, applicationModel } = makePrisma('RECRUITER');
    applicationModel.findFirst.mockResolvedValue(row);
    const response = await request(appFor(prisma))
      .patch(`/api/v1/applications/${applicationId}`)
      .set('Authorization', 'Bearer valid-token')
      .send({ status: 'HIRED' });

    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('EVALUATION_REQUIRED');
    expect(applicationModel.updateMany).not.toHaveBeenCalled();
  });

  it('requires and audits an Admin support reason before returning an Application', async () => {
    const { prisma } = makePrisma('ADMIN');
    const response = await request(appFor(prisma))
      .get(`/api/v1/applications/${applicationId}?reason=Support%20case%20review`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(prisma.auditLog.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        action: 'ADMIN_READ_APPLICATION',
        resourceId: applicationId,
        reason: 'Support case review',
      }),
    }));
  });
});
