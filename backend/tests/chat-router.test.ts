import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app.js';
import { createChatRouter } from '../src/chat/router.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';

const candidateId = '10000000-0000-4000-8000-000000000001';
const recruiterId = '20000000-0000-4000-8000-000000000001';
const jobId = '30000000-0000-4000-8000-000000000001';
const conversationId = '40000000-0000-4000-8000-000000000001';
const messageId = '50000000-0000-4000-8000-000000000001';
const catalogs = {
  jobTypes: [{ key: 'INTERNSHIP', label: 'Internship' }],
  workModes: [{ key: 'ONSITE', label: 'On-site' }],
  industries: [{ key: 'TECH', label: 'Technology' }],
  educationLevels: [],
  salaryPeriods: [],
  interviewModes: [],
};

function createChatHarness(role: 'CANDIDATE' | 'RECRUITER', overrides: Record<string, unknown> = {}) {
  const job = {
    id: jobId,
    title: 'Software Intern',
    status: 'ACTIVE',
    moderationStatus: 'NORMAL',
    applicationDeadline: new Date(Date.now() + 86_400_000),
    company: {
      name: 'InternGo Labs',
      recruiters: [{ recruiterUserId: recruiterId, recruiter: { status: 'ACTIVE' } }],
    },
  };
  const conversation = {
    id: conversationId,
    candidateUserId: candidateId,
    jobId,
    applicationId: null,
    createdAt: new Date('2026-10-07T00:00:00.000Z'),
    updatedAt: new Date('2026-10-07T00:00:00.000Z'),
    candidate: { displayName: 'Candidate Nguyễn' },
    job,
    application: null,
  };
  const message = {
    id: messageId,
    conversationId,
    senderUserId: candidateId,
    body: 'Em quan tâm vị trí này.',
    createdAt: new Date('2026-10-07T00:00:00.000Z'),
  };
  const transaction = {
    job: { findFirst: vi.fn().mockResolvedValue(job) },
    conversation: {
      findUnique: vi.fn().mockResolvedValueOnce(null).mockResolvedValue(conversation),
      findMany: vi.fn().mockResolvedValue([]),
      findFirst: vi.fn().mockResolvedValue(conversation),
      create: vi.fn().mockResolvedValue(conversation),
      upsert: vi.fn().mockResolvedValue(conversation),
      update: vi.fn().mockResolvedValue(conversation),
    },
    chatMessage: {
      findUnique: vi.fn().mockResolvedValue(null),
      findMany: vi.fn().mockResolvedValue([message]),
      count: vi.fn().mockResolvedValue(0),
      create: vi.fn().mockResolvedValue(message),
    },
    conversationReadState: {
      upsert: vi.fn().mockResolvedValue({}),
      findUnique: vi.fn().mockResolvedValue(null),
    },
    notification: { create: vi.fn().mockResolvedValue({}) },
    outboxEvent: { create: vi.fn().mockResolvedValue({}) },
    user: { findUnique: vi.fn().mockResolvedValue({ role: 'CANDIDATE', status: 'ACTIVE' }) },
    application: { findUnique: vi.fn().mockResolvedValue(null) },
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
    job: { findFirst: vi.fn().mockResolvedValue(job) },
    conversation: {
      findUnique: vi.fn().mockResolvedValue(conversation),
      findMany: vi.fn().mockResolvedValue([conversation]),
      count: vi.fn().mockResolvedValue(1),
    },
    chatMessage: {
      findMany: vi.fn().mockResolvedValue([message]),
      count: vi.fn().mockResolvedValue(0),
    },
    conversationReadState: { findUnique: vi.fn().mockResolvedValue(null) },
    auditLog: { create: vi.fn().mockResolvedValue({}) },
    $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback(transaction)),
    ...overrides,
  };
  const app = createApp({
    apiRouter: createChatRouter({
      prisma: prisma as unknown as PrismaClient,
      identityVerifier: { verify: async () => ({ uid: 'firebase-user', email: 'user@example.test' }) },
      catalogs,
    }),
  });
  return { app, prisma, transaction, conversation, message, job };
}

describe('Chat API', () => {
  it('returns conversation metadata only to a current participant', async () => {
    const { app } = createChatHarness('RECRUITER');

    const response = await request(app)
      .get(`/api/v1/conversations/${conversationId}`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data).toMatchObject({
      id: conversationId,
      isReadOnly: false,
      unreadCount: 0,
    });
  });

  it('creates a Candidate-Job conversation with its first idempotent message in one transaction', async () => {
    const { app, transaction } = createChatHarness('CANDIDATE');

    const response = await request(app)
      .post(`/api/v1/jobs/${jobId}/messages`)
      .set('Authorization', 'Bearer valid-token')
      .set('Idempotency-Key', 'candidate-chat-message-001')
      .send({ text: 'Em quan tâm vị trí này.' });

    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({
      id: messageId,
      conversationId,
      senderUserId: candidateId,
      text: 'Em quan tâm vị trí này.',
    });
    expect(transaction.conversation.upsert).toHaveBeenCalledTimes(1);
    expect(transaction.chatMessage.create).toHaveBeenCalledTimes(1);
    expect(transaction.notification.create).toHaveBeenCalledTimes(1);
    expect(transaction.outboxEvent.create).toHaveBeenCalledTimes(1);
  });

  it('returns retained history as read-only after the Job is paused', async () => {
    const { app, conversation } = createChatHarness('CANDIDATE');
    conversation.job.status = 'PAUSED';

    const response = await request(app)
      .get(`/api/v1/conversations/${conversationId}/messages`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.meta.nextCursor).toBeNull();
    expect(response.body.data).toHaveLength(1);
  });

  it('prevents a Recruiter who is no longer the current Company owner from reading a conversation', async () => {
    const { app, conversation } = createChatHarness('RECRUITER');
    conversation.job.company.recruiters = [];

    const response = await request(app)
      .get(`/api/v1/conversations/${conversationId}/messages`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(404);
    expect(response.body.error.code).toBe('RESOURCE_NOT_FOUND');
  });
});
