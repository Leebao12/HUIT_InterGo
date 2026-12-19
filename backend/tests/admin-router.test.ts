import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app.js';
import { createAdminRouter } from '../src/admin/router.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';

const adminId = '10000000-0000-4000-8000-000000000001';
const recruiterId = '20000000-0000-4000-8000-000000000001';
const jobId = '30000000-0000-4000-8000-000000000001';
const reportId = '40000000-0000-4000-8000-000000000001';
const companyId = '60000000-0000-4000-8000-000000000001';

function createHarness(role: 'ADMIN' | 'CANDIDATE' = 'ADMIN') {
  const transaction = {
    $queryRaw: vi.fn().mockResolvedValue([]),
    job: {
      findUnique: vi.fn().mockResolvedValue({ id: jobId, moderationStatus: 'NORMAL' }),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    },
    jobModerationHistory: { create: vi.fn().mockResolvedValue({}) },
    auditLog: { create: vi.fn().mockResolvedValue({ id: '90000000-0000-4000-8000-000000000001' }) },
    jobReport: {
      findUnique: vi.fn().mockResolvedValue({ id: reportId, status: 'SUBMITTED' }),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    },
    jobReportHistory: { create: vi.fn().mockResolvedValue({}) },
    moderationAction: { create: vi.fn().mockResolvedValue({}) },
    notification: { create: vi.fn().mockResolvedValue({}) },
    outboxEvent: { create: vi.fn().mockResolvedValue({}) },
    user: {
      findUnique: vi.fn().mockResolvedValue({ id: recruiterId, firebaseUid: 'recruiter-firebase', role: 'RECRUITER', status: 'ACTIVE' }),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    },
    accountStatusHistory: { create: vi.fn().mockResolvedValue({}) },
    auditLog: { create: vi.fn().mockResolvedValue({}) },
  };
  const caseReport = {
    id: reportId,
    jobId,
    candidateUserId: '50000000-0000-4000-8000-000000000001',
    status: 'REVIEWING',
  };
  const caseConversation = {
    id: '70000000-0000-4000-8000-000000000001',
    jobId,
    candidateUserId: caseReport.candidateUserId,
    messages: [{
      id: '80000000-0000-4000-8000-000000000001',
      senderUserId: caseReport.candidateUserId,
      body: 'Message under review.',
      createdAt: new Date('2026-10-07T00:00:00.000Z'),
    }],
  };
  const prisma = {
    user: {
      findMany: vi.fn().mockResolvedValue([]),
      count: vi.fn().mockResolvedValue(0),
      findUnique: vi.fn().mockImplementation(async ({ where }: { where: Record<string, string> }) =>
        where.firebaseUid
          ? {
              id: role === 'ADMIN' ? adminId : recruiterId,
              firebaseUid: 'actor-firebase',
              email: 'admin@example.test',
              displayName: 'Admin',
              role,
              status: 'ACTIVE',
            }
          : { id: recruiterId, firebaseUid: 'recruiter-firebase', role: 'RECRUITER', status: 'ACTIVE' }),
    },
    adminPermission: {
      findFirst: vi.fn().mockResolvedValue(null),
      findMany: vi.fn().mockResolvedValue([]),
    },
    company: {
      findMany: vi.fn().mockResolvedValue([]),
      count: vi.fn().mockResolvedValue(0),
    },
    jobReport: { findUnique: vi.fn().mockResolvedValue(caseReport) },
    conversation: { findUnique: vi.fn().mockResolvedValue(caseConversation) },
    auditLog: { create: vi.fn().mockResolvedValue({}) },
    $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback(transaction)),
  };
  const revokeRefreshTokens = vi.fn().mockResolvedValue(undefined);
  const disconnectUserSockets = vi.fn();
  const app = createApp({
    apiRouter: createAdminRouter({
      prisma: prisma as unknown as PrismaClient,
      identityVerifier: { verify: async () => ({ uid: 'actor-firebase', email: 'admin@example.test' }) },
      revokeRefreshTokens,
      disconnectUserSockets,
    }),
  });
  return { app, prisma, transaction, revokeRefreshTokens, disconnectUserSockets };
}

describe('Admin API', () => {
  it('changes Job moderation independently and audits the reason', async () => {
    const { app, transaction } = createHarness();

    const response = await request(app)
      .patch(`/api/v1/admin/jobs/${jobId}/moderation`)
      .set('Authorization', 'Bearer valid-token')
      .send({ status: 'HIDDEN', reasonCode: 'FRAUD', reason: 'Evidence supports a fraudulent listing.' });

    expect(response.status).toBe(200);
    expect(transaction.jobModerationHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ fromStatus: 'NORMAL', toStatus: 'HIDDEN', reason: 'FRAUD' }),
    }));
    expect(transaction.auditLog.create).toHaveBeenCalledTimes(1);
  });

  it('locks a Recruiter, revokes Firebase refresh tokens, and disconnects active sockets', async () => {
    const { app, transaction, revokeRefreshTokens, disconnectUserSockets } = createHarness();

    const response = await request(app)
      .patch(`/api/v1/admin/recruiters/${recruiterId}/account-status`)
      .set('Authorization', 'Bearer valid-token')
      .send({ status: 'LOCKED', reason: 'Account needs investigation.' });

    expect(response.status).toBe(200);
    expect(transaction.accountStatusHistory.create).toHaveBeenCalledTimes(1);
    expect(revokeRefreshTokens).toHaveBeenCalledWith('recruiter-firebase');
    expect(disconnectUserSockets).toHaveBeenCalledWith(recruiterId);
  });

  it('denies Candidate access to moderation routes', async () => {
    const { app, transaction } = createHarness('CANDIDATE');

    const response = await request(app)
      .patch(`/api/v1/admin/jobs/${jobId}/moderation`)
      .set('Authorization', 'Bearer valid-token')
      .send({ status: 'HIDDEN', reasonCode: 'FRAUD', reason: 'Evidence supports a fraudulent listing.' });

    expect(response.status).toBe(403);
    expect(transaction.jobModerationHistory.create).not.toHaveBeenCalled();
  });

  it('moves a submitted Report into review with an append-only history record', async () => {
    const { app, transaction } = createHarness();

    const response = await request(app)
      .post(`/api/v1/admin/reports/${reportId}/review`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(transaction.jobReport.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: reportId, status: 'SUBMITTED' },
      data: { status: 'REVIEWING' },
    }));
    expect(transaction.jobReportHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ fromStatus: 'SUBMITTED', toStatus: 'REVIEWING' }),
    }));
  });

  it('resolves a Report and applies HIDE_JOB in the same transaction', async () => {
    const { app, transaction } = createHarness();
    transaction.jobReport.findUnique.mockResolvedValue({
      id: reportId,
      candidateUserId: '50000000-0000-4000-8000-000000000001',
      jobId,
      status: 'REVIEWING',
      job: { id: jobId, title: 'Software Intern', companyId: '60000000-0000-4000-8000-000000000001', moderationStatus: 'NORMAL', company: { recruiters: [] } },
      evidence: [],
      actions: [],
    });

    const response = await request(app)
      .post(`/api/v1/admin/reports/${reportId}/resolve`)
      .set('Authorization', 'Bearer valid-token')
      .send({
        moderationReason: 'FRAUD',
        actions: ['HIDE_JOB'],
        publishedReason: 'The listing contains a verified fraudulent claim.',
      });

    expect(response.status).toBe(200);
    expect(transaction.moderationAction.create).toHaveBeenCalledTimes(1);
    expect(transaction.job.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: jobId, moderationStatus: 'NORMAL' },
      data: { moderationStatus: 'HIDDEN' },
    }));
    expect(transaction.jobReport.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: reportId, status: 'REVIEWING' },
      data: expect.objectContaining({ status: 'RESOLVED' }),
    }));
  });

  it('requires CAN_READ_CASE_CHAT and a support reason for read-only case access', async () => {
    const { app, prisma } = createHarness();
    prisma.adminPermission.findFirst.mockResolvedValue({ id: 'grant-1' });

    const response = await request(app)
      .get('/api/v1/admin/cases/40000000-0000-4000-8000-000000000001/conversations/70000000-0000-4000-8000-000000000001')
      .query({ reason: 'Review report evidence' })
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data).toMatchObject({ readOnly: true, reportStatus: 'REVIEWING' });
    expect(response.body.data.messages[0].text).toBe('Message under review.');
    expect(prisma.auditLog.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        action: 'ADMIN_READ_CASE_CONVERSATION',
        reason: 'Review report evidence',
        caseId: '40000000-0000-4000-8000-000000000001',
      }),
    }));
  });

  it('denies case Conversation reads when the Admin lacks the capability', async () => {
    const { app, prisma } = createHarness();

    const response = await request(app)
      .get('/api/v1/admin/cases/40000000-0000-4000-8000-000000000001/conversations/70000000-0000-4000-8000-000000000001')
      .query({ reason: 'Review report evidence' })
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(403);
    expect(prisma.auditLog.create).not.toHaveBeenCalled();
  });

  it('searches Companies and includes current owner and visible state', async () => {
    const { app, prisma } = createHarness();
    prisma.company.findMany.mockResolvedValue([{
      id: companyId,
      name: 'NovaTech Solutions',
      industryKey: 'TECHNOLOGY',
      address: 'Ho Chi Minh City',
      updatedAt: new Date('2026-10-09T09:00:00.000Z'),
      recruiters: [{
        id: '61000000-0000-4000-8000-000000000001',
        recruiterUserId: recruiterId,
        recruiter: {
          id: recruiterId,
          displayName: 'Synthetic Recruiter',
          email: 'recruiter@example.test',
          status: 'ACTIVE',
        },
      }],
      _count: { jobs: 3 },
    }]);
    prisma.company.count.mockResolvedValue(1);

    const response = await request(app)
      .get('/api/v1/admin/companies')
      .query({ q: 'NovaTech', page: 1, pageSize: 10 })
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data[0]).toMatchObject({
      id: companyId,
      name: 'NovaTech Solutions',
      industryKey: 'TECHNOLOGY',
      address: 'Ho Chi Minh City',
      jobCount: 3,
      currentRecruiter: {
        id: recruiterId,
        displayName: 'Synthetic Recruiter',
        email: 'recruiter@example.test',
        status: 'ACTIVE',
      },
    });
    expect(prisma.company.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { name: { contains: 'NovaTech', mode: 'insensitive' } },
    }));
  });

  it('searches active and inactive Recruiter accounts by name or email', async () => {
    const { app, prisma } = createHarness();
    prisma.user.findMany.mockResolvedValue([{
      id: recruiterId,
      displayName: 'Synthetic Recruiter',
      email: 'recruiter@example.test',
      role: 'RECRUITER',
      status: 'LOCKED',
    }]);
    prisma.user.count.mockResolvedValue(1);

    const response = await request(app)
      .get('/api/v1/admin/recruiters')
      .query({ q: 'Synthetic', page: 1, pageSize: 10 })
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data[0]).toMatchObject({
      id: recruiterId,
      displayName: 'Synthetic Recruiter',
      email: 'recruiter@example.test',
      status: 'LOCKED',
    });
    expect(prisma.user.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({
        role: 'RECRUITER',
        OR: expect.arrayContaining([
          { displayName: { contains: 'Synthetic', mode: 'insensitive' } },
          { email: { contains: 'Synthetic', mode: 'insensitive' } },
        ]),
      }),
    }));
  });

  it('lists Admin status and CAN_CREATE_ADMIN only for authorized Admins', async () => {
    const { app, prisma } = createHarness();
    prisma.adminPermission.findFirst.mockResolvedValue({ id: 'grant-1' });
    prisma.user.findMany.mockResolvedValue([
      {
        id: adminId,
        displayName: 'Authorized Admin',
        email: 'admin@example.test',
        status: 'ACTIVE',
        adminPermissions: [{ code: 'CAN_CREATE_ADMIN' }],
      },
      {
        id: '11000000-0000-4000-8000-000000000001',
        displayName: 'Read-only Admin',
        email: 'read-only@example.test',
        status: 'LOCKED',
        adminPermissions: [{ code: 'CAN_READ_CASE_CHAT' }],
      },
    ]);
    prisma.user.count.mockResolvedValue(2);

    const response = await request(app)
      .get('/api/v1/admin/users')
      .query({ q: 'Admin', page: 1, pageSize: 10 })
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data).toEqual([
      expect.objectContaining({
        id: adminId,
        displayName: 'Authorized Admin',
        email: 'admin@example.test',
        status: 'ACTIVE',
        canCreateAdmin: true,
        canReadCaseChat: false,
      }),
      expect.objectContaining({
        displayName: 'Read-only Admin',
        status: 'LOCKED',
        canCreateAdmin: false,
        canReadCaseChat: true,
      }),
    ]);
    expect(prisma.user.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ role: 'ADMIN' }),
      select: expect.objectContaining({ adminPermissions: expect.any(Object) }),
    }));
  });

  it('denies the Admin directory to Admins without CAN_CREATE_ADMIN', async () => {
    const { app, prisma } = createHarness();

    const response = await request(app)
      .get('/api/v1/admin/users')
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(403);
    expect(prisma.user.findMany).not.toHaveBeenCalled();
  });
});
