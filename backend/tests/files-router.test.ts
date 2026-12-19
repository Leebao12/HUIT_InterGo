import { Readable } from 'node:stream';
import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app.js';
import { createFilesRouter } from '../src/files/router.js';
import type { PrivateObjectStore } from '../src/files/private-object-store.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';

const candidateId = '20000000-0000-4000-8000-000000000001';
const fileId = '70000000-0000-4000-8000-000000000001';
const catalogs = { jobTypes: [], workModes: [], industries: [], educationLevels: [], salaryPeriods: [], interviewModes: [] };
const storedFile = {
  id: fileId,
  ownerUserId: candidateId,
  purpose: 'CANDIDATE_CV',
  objectPath: 'private/users/candidate/candidate-cv/file.pdf',
  mediaType: 'application/pdf',
  byteSize: 13n,
  sha256: 'a'.repeat(64),
  createdAt: new Date('2026-10-07T00:00:00.000Z'),
};

function makeApi(role: 'CANDIDATE' | 'RECRUITER' = 'CANDIDATE') {
  const candidateProfileUpdate = vi.fn().mockResolvedValue({});
  const prisma = {
    user: {
      findUnique: vi.fn().mockResolvedValue({
        id: role === 'CANDIDATE' ? candidateId : '30000000-0000-4000-8000-000000000001',
        firebaseUid: 'firebase-user', email: 'user@example.test', displayName: 'User', role, status: 'ACTIVE',
      }),
    },
    candidateProfile: {
      update: candidateProfileUpdate,
      findFirst: vi.fn().mockResolvedValue({ userId: candidateId }),
      findUnique: vi.fn().mockResolvedValue({ primaryCvFileId: fileId, primaryCvFile: storedFile }),
    },
    storedFile: {
      create: vi.fn().mockResolvedValue(storedFile),
      findUnique: vi.fn().mockResolvedValue(storedFile),
    },
    company: { findFirst: vi.fn().mockResolvedValue({ id: 'company-1' }) },
    applicationSnapshot: { findUnique: vi.fn() },
    application: { findFirst: vi.fn() },
    auditLog: { create: vi.fn().mockResolvedValue({}) },
    $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback({
      storedFile: { create: vi.fn().mockResolvedValue(storedFile), delete: vi.fn().mockResolvedValue(storedFile) },
      candidateProfile: {
        update: candidateProfileUpdate,
        updateMany: vi.fn().mockResolvedValue({ count: 1 }),
      },
    })),
  };
  const objectStore: PrivateObjectStore = {
    save: vi.fn().mockResolvedValue(undefined),
    copy: vi.fn().mockResolvedValue(undefined),
    openReadStream: vi.fn(() => Readable.from([Buffer.from('%PDF-1.7 test')])) as unknown as PrivateObjectStore['openReadStream'],
    delete: vi.fn().mockResolvedValue(undefined),
  };
  const app = createApp({
    apiRouter: createFilesRouter({
      prisma: prisma as unknown as PrismaClient,
      identityVerifier: { verify: async () => ({ uid: 'firebase-user', email: 'user@example.test' }) },
      objectStore,
      catalogs,
      cvMaxBytes: 5 * 1024 * 1024,
      companyImageMaxBytes: 5 * 1024 * 1024,
    }),
  });
  return { app, prisma, objectStore };
}

describe('private file API', () => {
  it('validates PDF content, stores it privately, and links the file as the Candidate primary CV', async () => {
    const { app, prisma, objectStore } = makeApi();
    const response = await request(app)
      .put('/api/v1/candidate/cv')
      .set('Authorization', 'Bearer valid-token')
      .attach('file', Buffer.from('%PDF-1.7 test'), { filename: 'resume.pdf', contentType: 'application/pdf' });

    expect(response.status).toBe(200);
    expect(response.body.data.purpose).toBe('CANDIDATE_CV');
    expect(response.body.data.objectPath).toBeUndefined();
    expect(objectStore.save).toHaveBeenCalledWith(expect.stringContaining('candidate-cv/'), expect.any(Buffer), 'application/pdf');
    expect(prisma.candidateProfile.update).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ primaryCvFileId: expect.any(String) }),
    }));
  });

  it('rejects non-PDF bytes even when the client labels them as PDF', async () => {
    const { app, prisma, objectStore } = makeApi();
    const response = await request(app)
      .put('/api/v1/candidate/cv')
      .set('Authorization', 'Bearer valid-token')
      .attach('file', Buffer.from('not a pdf'), { filename: 'resume.pdf', contentType: 'application/pdf' });

    expect(response.status).toBe(415);
    expect(response.body.error.code).toBe('UNSUPPORTED_MEDIA_TYPE');
    expect(prisma.candidateProfile.update).not.toHaveBeenCalled();
    expect(objectStore.save).not.toHaveBeenCalled();
  });

  it('streams a current owner CV with private no-store headers and no object path', async () => {
    const { app } = makeApi();
    const response = await request(app)
      .get(`/api/v1/files/${fileId}`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.headers['cache-control']).toBe('private, no-store');
    expect(response.headers['content-type']).toContain('application/pdf');
    expect(response.body.toString()).toBe('%PDF-1.7 test');
  });

  it('conceals another role’s private Candidate CV as not found', async () => {
    const { app, objectStore } = makeApi('RECRUITER');
    const response = await request(app)
      .get(`/api/v1/files/${fileId}`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(404);
    expect(response.body.error.code).toBe('RESOURCE_NOT_FOUND');
    expect(objectStore.openReadStream).not.toHaveBeenCalled();
  });

  it('deletes the current primary CV object and metadata when the Candidate requests deletion', async () => {
    const { app, prisma, objectStore } = makeApi();
    const response = await request(app)
      .delete('/api/v1/candidate/cv')
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(204);
    expect(objectStore.openReadStream).toHaveBeenCalledWith(storedFile.objectPath);
    expect(objectStore.delete).toHaveBeenCalledWith(storedFile.objectPath);
    expect(prisma.$transaction).toHaveBeenCalledOnce();
  });
});
