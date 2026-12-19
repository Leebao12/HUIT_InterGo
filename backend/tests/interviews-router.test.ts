import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app.js';
import { createInterviewsRouter } from '../src/interviews/router.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';

const applicationId = '10000000-0000-4000-8000-000000000001';
const interviewId = '20000000-0000-4000-8000-000000000001';
const candidateId = '30000000-0000-4000-8000-000000000001';
const recruiterId = '40000000-0000-4000-8000-000000000001';
const companyId = '50000000-0000-4000-8000-000000000001';

const startsAt = new Date('2026-10-10T09:00:00.000Z');
const endsAt = new Date('2026-10-10T09:30:00.000Z');

function application(overrides: Record<string, unknown> = {}) {
  return {
    id: applicationId,
    candidateUserId: candidateId,
    jobId: '60000000-0000-4000-8000-000000000001',
    status: 'REVIEWING',
    job: {
      moderationStatus: 'NORMAL',
      company: { id: companyId, recruiters: [{ recruiterUserId: recruiterId }] },
    },
    ...overrides,
  };
}

function interview(overrides: Record<string, unknown> = {}) {
  return {
    id: interviewId,
    applicationId,
    round: 1,
    status: 'PENDING_CONFIRMATION',
    scheduledStart: startsAt,
    scheduledEnd: endsAt,
    proposedStart: null,
    proposedEnd: null,
    modeKey: null,
    location: null,
    meetingLink: null,
    createdAt: startsAt,
    updatedAt: startsAt,
    history: [],
    evaluation: null,
    application: application(),
    ...overrides,
  };
}

function makePrisma(
  role: 'CANDIDATE' | 'RECRUITER' | 'ADMIN',
  applicationRow = application(),
  interviewRow = interview({ application: applicationRow }),
) {
  const currentInterview = { ...interviewRow };
  const transaction = {
    $queryRaw: vi.fn().mockResolvedValue([]),
    application: {
      findFirst: vi.fn().mockResolvedValue(applicationRow),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    },
    interview: {
      findFirst: vi.fn().mockResolvedValue(null),
      findMany: vi.fn().mockResolvedValue([]),
      count: vi.fn().mockResolvedValue(0),
      findUnique: vi.fn().mockImplementation(async () => structuredClone(currentInterview)),
      create: vi.fn().mockImplementation(async ({ data }: { data: Record<string, unknown> }) => interview({
        ...interviewRow,
        ...data,
        application: applicationRow,
      })),
      updateMany: vi.fn().mockImplementation(async ({ data }: { data: Record<string, unknown> }) => {
        Object.assign(currentInterview, data);
        return { count: 1 };
      }),
      update: vi.fn().mockImplementation(async ({ data }: { data: Record<string, unknown> }) => {
        Object.assign(currentInterview, data);
        return currentInterview;
      }),
    },
    interviewHistory: {
      create: vi.fn().mockResolvedValue({}),
      count: vi.fn().mockResolvedValue(0),
    },
    applicationStatusHistory: { create: vi.fn().mockResolvedValue({}) },
    notification: { create: vi.fn().mockResolvedValue({}) },
    outboxEvent: { create: vi.fn().mockResolvedValue({}) },
    auditLog: { create: vi.fn().mockResolvedValue({}) },
    interviewEvaluation: {
      findUnique: vi.fn().mockResolvedValue(null),
      create: vi.fn().mockResolvedValue(null),
    },
    interviewInternalNote: {
      findMany: vi.fn().mockResolvedValue([]),
      findFirst: vi.fn().mockResolvedValue(null),
      create: vi.fn().mockImplementation(async ({ data }: { data: Record<string, unknown> }) => ({
        ...data,
        createdAt: startsAt,
      })),
    },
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
    ...transaction,
    $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback(transaction)),
  };
  return { prisma: prisma as unknown as PrismaClient, transaction, interviewRow };
}

function appFor(prisma: PrismaClient, now = new Date('2026-10-07T12:00:00.000Z')) {
  return createApp({
    apiRouter: createInterviewsRouter({
      prisma,
      identityVerifier: { verify: async () => ({ uid: 'firebase-user', email: 'user@example.test' }) },
      now: () => now,
    }),
  });
}

describe('Interview API', () => {
  it('schedules the first Interview and moves REVIEWING Application to INTERVIEW atomically', async () => {
    const { prisma, transaction } = makePrisma('RECRUITER');

    const response = await request(appFor(prisma))
      .post(`/api/v1/applications/${applicationId}/interviews`)
      .set('Authorization', 'Bearer valid-token')
      .send({
        scheduledStart: startsAt.toISOString(),
        scheduledEnd: endsAt.toISOString(),
        modeKey: 'REMOTE',
        locationOrLink: 'https://meet.example.test/room',
      });

    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({
      id: interviewId,
      applicationId,
      roundNumber: 1,
      status: 'PENDING_CONFIRMATION',
      scheduledStart: startsAt.toISOString(),
      scheduledEnd: endsAt.toISOString(),
      modeKey: 'REMOTE',
      locationOrLink: 'https://meet.example.test/room',
    });
    expect(transaction.interview.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        applicationId,
        round: 1,
        status: 'PENDING_CONFIRMATION',
        modeKey: 'REMOTE',
        location: null,
        meetingLink: 'https://meet.example.test/room',
      }),
    }));
    expect(transaction.application.findFirst).toHaveBeenCalledTimes(2);
    expect(transaction.application.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: applicationId, status: 'REVIEWING' },
      data: { status: 'INTERVIEW' },
    }));
    expect(transaction.applicationStatusHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ fromStatus: 'REVIEWING', toStatus: 'INTERVIEW' }),
    }));
    expect(transaction.interviewHistory.create).toHaveBeenCalledOnce();
    expect(transaction.notification.create).toHaveBeenCalledOnce();
    expect(transaction.outboxEvent.create).toHaveBeenCalledOnce();
  });

  it('rejects scheduling an Interview that has already started', async () => {
    const { prisma, transaction } = makePrisma('RECRUITER');

    const response = await request(appFor(prisma, endsAt))
      .post(`/api/v1/applications/${applicationId}/interviews`)
      .set('Authorization', 'Bearer valid-token')
      .send({
        scheduledStart: startsAt.toISOString(),
        scheduledEnd: endsAt.toISOString(),
      });

    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('INTERVIEW_STATE_INVALID');
    expect(transaction.interview.create).not.toHaveBeenCalled();
    expect(transaction.application.updateMany).not.toHaveBeenCalled();
  });

  it('lets only the Candidate confirm a pending Interview before the scheduled start', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const pending = interview({ status: 'PENDING_CONFIRMATION', application: applicationRow });
    const { prisma, transaction } = makePrisma('CANDIDATE', applicationRow, pending);
    const transferredOwnerId = '40000000-0000-4000-8000-000000000002';
    const afterTransfer = interview({
      status: 'PENDING_CONFIRMATION',
      application: application({
        status: 'INTERVIEW',
        job: { moderationStatus: 'NORMAL', company: { id: companyId, recruiters: [{ recruiterUserId: transferredOwnerId }] } },
      }),
    });
    const afterConfirmation = interview({ status: 'CONFIRMED', application: afterTransfer.application });
    transaction.interview.findUnique
      .mockResolvedValueOnce(pending)
      .mockResolvedValueOnce(afterTransfer)
      .mockResolvedValueOnce(afterConfirmation);

    const response = await request(appFor(prisma))
      .post(`/api/v1/interviews/${interviewId}/confirm`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data.status).toBe('CONFIRMED');
    expect(prisma.$transaction).toHaveBeenCalledWith(expect.any(Function), { timeout: 15_000 });
    expect(transaction.interview.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ id: interviewId, status: 'PENDING_CONFIRMATION' }),
      data: expect.objectContaining({ status: 'CONFIRMED' }),
    }));
    expect(transaction.interviewHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ fromStatus: 'PENDING_CONFIRMATION', toStatus: 'CONFIRMED' }),
    }));
    expect(transaction.notification.create).toHaveBeenCalledOnce();
    expect(transaction.outboxEvent.create).toHaveBeenCalledOnce();
    expect(transaction.notification.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ userId: transferredOwnerId }),
    }));
  });

  it('rejects confirmation at the scheduled start because confirmation must happen beforehand', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const pending = interview({ status: 'PENDING_CONFIRMATION', application: applicationRow });
    const { prisma, transaction } = makePrisma('CANDIDATE', applicationRow, pending);

    const response = await request(appFor(prisma, startsAt))
      .post(`/api/v1/interviews/${interviewId}/confirm`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('INTERVIEW_STATE_INVALID');
    expect(transaction.interview.updateMany).not.toHaveBeenCalled();
  });

  it('blocks new Interview actions while the related Job is hidden', async () => {
    const hidden = application({
      job: { moderationStatus: 'HIDDEN', company: { id: companyId, recruiters: [{ recruiterUserId: recruiterId }] } },
    });
    const { prisma, transaction } = makePrisma('RECRUITER', hidden);

    const response = await request(appFor(prisma))
      .post(`/api/v1/applications/${applicationId}/interviews`)
      .set('Authorization', 'Bearer valid-token')
      .send({ scheduledStart: startsAt.toISOString(), scheduledEnd: endsAt.toISOString() });

    expect(response.status).toBe(403);
    expect(response.body.error.code).toBe('FORBIDDEN');
    expect(transaction.interview.create).not.toHaveBeenCalled();
    expect(transaction.application.updateMany).not.toHaveBeenCalled();
  });

  it('returns the Application to REVIEWING when the Recruiter records a completed Interview', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const confirmed = interview({ status: 'CONFIRMED', application: applicationRow });
    const { prisma, transaction } = makePrisma('RECRUITER', applicationRow, confirmed);

    const response = await request(appFor(prisma, startsAt))
      .post(`/api/v1/interviews/${interviewId}/attendance`)
      .set('Authorization', 'Bearer valid-token')
      .send({ outcome: 'COMPLETED' });

    expect(response.status).toBe(200);
    expect(response.body.data.status).toBe('COMPLETED');
    expect(transaction.application.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: applicationId, status: 'INTERVIEW' },
      data: expect.objectContaining({ status: 'REVIEWING' }),
    }));
    expect(transaction.interviewHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ fromStatus: 'CONFIRMED', toStatus: 'COMPLETED' }),
    }));
  });

  it('returns the Application to REVIEWING when the Recruiter records a NOT_HELD Interview', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const confirmed = interview({ status: 'CONFIRMED', application: applicationRow });
    const { prisma, transaction } = makePrisma('RECRUITER', applicationRow, confirmed);

    const response = await request(appFor(prisma, startsAt))
      .post(`/api/v1/interviews/${interviewId}/attendance`)
      .set('Authorization', 'Bearer valid-token')
      .send({ outcome: 'NOT_HELD', reasonCode: 'CANDIDATE_UNAVAILABLE' });

    expect(response.status).toBe(200);
    expect(response.body.data.status).toBe('NOT_HELD');
    expect(transaction.application.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: applicationId, status: 'INTERVIEW' },
      data: { status: 'REVIEWING' },
    }));
    expect(transaction.applicationStatusHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        applicationId,
        fromStatus: 'INTERVIEW',
        toStatus: 'REVIEWING',
        actorType: 'USER',
        actorUserId: recruiterId,
      }),
    }));
  });

  it('requires an Interview to be COMPLETED before Evaluation submission', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const confirmed = interview({ status: 'CONFIRMED', application: applicationRow });
    const { prisma, transaction } = makePrisma('RECRUITER', applicationRow, confirmed);

    const response = await request(appFor(prisma))
      .put(`/api/v1/interviews/${interviewId}/evaluation`)
      .set('Authorization', 'Bearer valid-token')
      .send({
        professionalKnowledgeSkillsScore: 5,
        communicationSkillsScore: 4,
        problemSolvingScore: 3,
        attitudeProfessionalismScore: 2,
        positionFitScore: 4,
      });

    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('INTERVIEW_STATE_INVALID');
    expect(transaction.interviewEvaluation.create).not.toHaveBeenCalled();
  });

  it('submits one immutable Evaluation with the arithmetic mean of five integer scores', async () => {
    const applicationRow = application({ status: 'REVIEWING' });
    const completed = interview({ status: 'COMPLETED', application: applicationRow });
    const { prisma, transaction } = makePrisma('RECRUITER', applicationRow, completed);
    transaction.interviewEvaluation.create.mockImplementation(async ({ data }: { data: Record<string, unknown> }) => ({
      ...data,
      meanScore: data.meanScore,
      submittedAt: startsAt,
    }));

    const response = await request(appFor(prisma))
      .put(`/api/v1/interviews/${interviewId}/evaluation`)
      .set('Authorization', 'Bearer valid-token')
      .send({
        professionalKnowledgeSkillsScore: 5,
        communicationSkillsScore: 4,
        problemSolvingScore: 3,
        attitudeProfessionalismScore: 2,
        positionFitScore: 4,
      });

    expect(response.status).toBe(201);
    expect(response.body.data.overallMean).toBe(3.6);
    expect(transaction.interviewEvaluation.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        interviewId,
        professionalKnowledgeSkills: 5,
        communicationSkills: 4,
        problemSolving: 3,
        attitudeProfessionalism: 2,
        positionFit: 4,
        meanScore: 3.6,
        submittedByUserId: recruiterId,
      }),
    }));
  });

  it('keeps the current schedule reserved while a Candidate reschedule request is unresolved', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const confirmed = interview({ status: 'CONFIRMED', application: applicationRow });
    const { prisma, transaction } = makePrisma('CANDIDATE', applicationRow, confirmed);
    const proposedStart = new Date('2026-10-12T09:00:00.000Z');
    const proposedEnd = new Date('2026-10-12T09:30:00.000Z');

    const response = await request(appFor(prisma))
      .post(`/api/v1/interviews/${interviewId}/reschedule-requests`)
      .set('Authorization', 'Bearer valid-token')
      .send({
        proposedStart: proposedStart.toISOString(),
        proposedEnd: proposedEnd.toISOString(),
        reasonCode: 'PERSONAL_REASON',
      });

    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({
      status: 'RESCHEDULE_REQUESTED',
      scheduledStart: startsAt.toISOString(),
      scheduledEnd: endsAt.toISOString(),
      proposedStart: proposedStart.toISOString(),
      proposedEnd: proposedEnd.toISOString(),
    });
    expect(transaction.interview.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ id: interviewId, status: 'CONFIRMED' }),
      data: expect.objectContaining({ status: 'RESCHEDULE_REQUESTED', proposedStart, proposedEnd }),
    }));
    expect(transaction.interviewHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        fromStatus: 'CONFIRMED',
        toStatus: 'RESCHEDULE_REQUESTED',
        reasonCode: 'PERSONAL_REASON',
        oldStart: startsAt,
        proposedStart,
        proposedEnd,
      }),
    }));
  });

  it('rejects a Candidate reschedule proposal that has already started', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const confirmed = interview({ status: 'CONFIRMED', application: applicationRow });
    const { prisma, transaction } = makePrisma('CANDIDATE', applicationRow, confirmed);

    const response = await request(appFor(prisma))
      .post(`/api/v1/interviews/${interviewId}/reschedule-requests`)
      .set('Authorization', 'Bearer valid-token')
      .send({
        proposedStart: '2026-10-07T11:00:00.000Z',
        proposedEnd: '2026-10-07T11:30:00.000Z',
        reasonCode: 'PERSONAL_REASON',
      });

    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('INTERVIEW_STATE_INVALID');
    expect(transaction.interview.updateMany).not.toHaveBeenCalled();
  });

  it('blocks a third reschedule request in the same Application round', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const confirmed = interview({ status: 'CONFIRMED', application: applicationRow });
    const { prisma, transaction } = makePrisma('CANDIDATE', applicationRow, confirmed);
    transaction.interviewHistory.count.mockResolvedValue(2);

    const response = await request(appFor(prisma))
      .post(`/api/v1/interviews/${interviewId}/reschedule-requests`)
      .set('Authorization', 'Bearer valid-token')
      .send({
        proposedStart: '2026-10-12T09:00:00.000Z',
        proposedEnd: '2026-10-12T09:30:00.000Z',
        reasonCode: 'PERSONAL_REASON',
      });

    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('INTERVIEW_RESCHEDULE_LIMIT');
    expect(transaction.interview.updateMany).not.toHaveBeenCalled();
  });

  it('allows a reasoned cancellation by an authorized participant and records history', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const confirmed = interview({ status: 'CONFIRMED', application: applicationRow });
    const { prisma, transaction } = makePrisma('CANDIDATE', applicationRow, confirmed);

    const response = await request(appFor(prisma))
      .post(`/api/v1/interviews/${interviewId}/cancel`)
      .set('Authorization', 'Bearer valid-token')
      .send({ reasonCode: 'PERSONAL_REASON' });

    expect(response.status).toBe(200);
    expect(response.body.data.status).toBe('CANCELLED');
    expect(transaction.interviewHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ fromStatus: 'CONFIRMED', toStatus: 'CANCELLED', reasonCode: 'PERSONAL_REASON' }),
    }));
    expect(transaction.application.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: applicationId, status: 'INTERVIEW' },
      data: { status: 'REVIEWING' },
    }));
    expect(transaction.applicationStatusHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        applicationId,
        fromStatus: 'INTERVIEW',
        toStatus: 'REVIEWING',
        actorType: 'USER',
        actorUserId: candidateId,
      }),
    }));
  });

  it('keeps the Application in INTERVIEW on cancel when another active Interview exists', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const confirmed = interview({ status: 'CONFIRMED', application: applicationRow });
    const { prisma, transaction } = makePrisma('CANDIDATE', applicationRow, confirmed);
    transaction.interview.count.mockResolvedValueOnce(1);

    const response = await request(appFor(prisma))
      .post(`/api/v1/interviews/${interviewId}/cancel`)
      .set('Authorization', 'Bearer valid-token')
      .send({ reasonCode: 'PERSONAL_REASON' });

    expect(response.status).toBe(200);
    expect(response.body.data.status).toBe('CANCELLED');
    expect(transaction.application.updateMany).not.toHaveBeenCalled();
    expect(transaction.applicationStatusHistory.create).not.toHaveBeenCalled();
  });

  it('accepts a Candidate proposal, replaces the reserved schedule, and requires fresh confirmation', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const proposedStart = new Date('2026-10-12T09:00:00.000Z');
    const proposedEnd = new Date('2026-10-12T09:30:00.000Z');
    const pendingRequest = interview({
      status: 'RESCHEDULE_REQUESTED',
      proposedStart,
      proposedEnd,
      application: applicationRow,
    });
    const { prisma, transaction } = makePrisma('RECRUITER', applicationRow, pendingRequest);

    const response = await request(appFor(prisma))
      .post(`/api/v1/interviews/${interviewId}/reschedule-requests/accept`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data).toMatchObject({
      status: 'PENDING_CONFIRMATION',
      scheduledStart: proposedStart.toISOString(),
      scheduledEnd: proposedEnd.toISOString(),
      proposedStart: null,
      proposedEnd: null,
    });
    expect(transaction.interview.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ id: interviewId, status: 'RESCHEDULE_REQUESTED' }),
      data: expect.objectContaining({
        status: 'PENDING_CONFIRMATION',
        scheduledStart: proposedStart,
        scheduledEnd: proposedEnd,
        proposedStart: null,
        proposedEnd: null,
      }),
    }));
  });

  it('rejects accepting a reschedule proposal after the proposed start', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const pendingRequest = interview({
      status: 'RESCHEDULE_REQUESTED',
      proposedStart: startsAt,
      proposedEnd: endsAt,
      application: applicationRow,
    });
    const { prisma, transaction } = makePrisma('RECRUITER', applicationRow, pendingRequest);

    const response = await request(appFor(prisma, startsAt))
      .post(`/api/v1/interviews/${interviewId}/reschedule-requests/accept`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('INTERVIEW_STATE_INVALID');
    expect(transaction.interview.updateMany).not.toHaveBeenCalled();
  });

  it('lets the Recruiter proactively change a confirmed Interview before its old start without wiping modeKey or meetingLink', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const confirmed = interview({
      status: 'CONFIRMED',
      modeKey: 'ONLINE',
      meetingLink: 'https://meet.example.test/room-1',
      application: applicationRow,
    });
    const { prisma, transaction } = makePrisma('RECRUITER', applicationRow, confirmed);
    const newStart = new Date('2026-10-11T09:00:00.000Z');
    const newEnd = new Date('2026-10-11T09:30:00.000Z');

    const response = await request(appFor(prisma))
      .post(`/api/v1/interviews/${interviewId}/change-schedule`)
      .set('Authorization', 'Bearer valid-token')
      .send({
        scheduledStart: newStart.toISOString(),
        scheduledEnd: newEnd.toISOString(),
        reasonCode: 'TEAM_AVAILABILITY',
      });

    expect(response.status).toBe(200);
    expect(response.body.data.status).toBe('PENDING_CONFIRMATION');
    expect(response.body.data.scheduledStart).toBe(newStart.toISOString());
    expect(response.body.data.modeKey).toBe('ONLINE');
    expect(response.body.data.locationOrLink).toBe('https://meet.example.test/room-1');
    expect(transaction.interviewHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        fromStatus: 'CONFIRMED',
        toStatus: 'PENDING_CONFIRMATION',
        reasonCode: 'TEAM_AVAILABILITY',
        oldStart: startsAt,
        proposedStart: newStart,
        proposedEnd: newEnd,
      }),
    }));
  });

  it('lists only the Candidate’s own Interviews with deterministic paging metadata', async () => {
    const applicationRow = application({ status: 'INTERVIEW' });
    const scheduled = interview({ status: 'CONFIRMED', application: applicationRow });
    const { prisma, transaction } = makePrisma('CANDIDATE', applicationRow, scheduled);
    transaction.interview.findMany.mockResolvedValue([scheduled]);
    transaction.interview.count.mockResolvedValue(1);

    const response = await request(appFor(prisma))
      .get('/api/v1/interviews?page=1&pageSize=10')
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data).toHaveLength(1);
    expect(response.body.meta).toEqual({ page: 1, pageSize: 10, total: 1 });
    expect(transaction.interview.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { application: { is: { candidateUserId: candidateId } } },
      orderBy: [{ scheduledStart: 'asc' }, { id: 'asc' }],
    }));
  });

  it('requires and audits a reason when Admin reads Interview history', async () => {
    const { prisma, transaction, interviewRow } = makePrisma('ADMIN');

    const missingReason = await request(appFor(prisma))
      .get(`/api/v1/interviews/${interviewId}`)
      .set('Authorization', 'Bearer valid-token');
    expect(missingReason.status).toBe(400);
    expect(transaction.auditLog.create).not.toHaveBeenCalled();

    transaction.interview.findFirst.mockResolvedValueOnce(interviewRow);
    const response = await request(appFor(prisma))
      .get(`/api/v1/interviews/${interviewId}?reason=Support%20review`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data.id).toBe(interviewRow.id);
    expect(transaction.auditLog.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        action: 'ADMIN_READ_INTERVIEW',
        resourceType: 'INTERVIEW',
        resourceId: interviewId,
        reason: 'Support review',
      }),
    }));
  });

  it('allows an authorized reasoned Admin evaluation read and audits it', async () => {
    const { prisma, transaction, interviewRow } = makePrisma('ADMIN');
    transaction.interview.findFirst.mockResolvedValue(interviewRow);
    transaction.interviewEvaluation.findUnique.mockResolvedValue({
      interviewId,
      professionalKnowledgeSkills: 5,
      communicationSkills: 4,
      problemSolving: 3,
      attitudeProfessionalism: 2,
      positionFit: 4,
      meanScore: 3.6,
      submittedByUserId: recruiterId,
      submittedAt: startsAt,
    });

    const response = await request(appFor(prisma))
      .get(`/api/v1/interviews/${interviewId}/evaluation?reason=Support%20review`)
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data).toMatchObject({
      professionalKnowledgeSkillsScore: 5,
      communicationSkillsScore: 4,
      problemSolvingScore: 3,
      attitudeProfessionalismScore: 2,
      positionFitScore: 4,
      overallMean: 3.6,
    });
    expect(transaction.auditLog.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        action: 'ADMIN_READ_INTERVIEW_EVALUATION',
        resourceType: 'INTERVIEW_EVALUATION',
        resourceId: interviewId,
        reason: 'Support review',
      }),
    }));
  });

  it('creates versioned internal Interview notes and audits the write', async () => {
    const { prisma, transaction } = makePrisma('RECRUITER');

    const response = await request(appFor(prisma))
      .post(`/api/v1/interviews/${interviewId}/internal-notes`)
      .set('Authorization', 'Bearer valid-token')
      .send({ text: 'Strong portfolio discussion.' });

    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({ version: 1, text: 'Strong portfolio discussion.' });
    expect(transaction.interviewInternalNote.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        interviewId,
        version: 1,
        recruiterUserId: recruiterId,
        body: 'Strong portfolio discussion.',
      }),
    }));
    expect(transaction.auditLog.create).toHaveBeenCalledOnce();
  });

  it('appends a new note version only when the expected version is current', async () => {
    const { prisma, transaction } = makePrisma('RECRUITER');
    const noteId = '70000000-0000-4000-8000-000000000001';
    transaction.interviewInternalNote.findFirst.mockResolvedValue({
      interviewId,
      noteId,
      version: 1,
      recruiterUserId: recruiterId,
      body: 'Old note',
      createdAt: startsAt,
    });

    const response = await request(appFor(prisma))
      .put(`/api/v1/interviews/${interviewId}/internal-notes/${noteId}`)
      .set('Authorization', 'Bearer valid-token')
      .send({ expectedVersion: 1, text: 'Updated note.' });

    expect(response.status).toBe(200);
    expect(response.body.data).toMatchObject({ id: noteId, version: 2, text: 'Updated note.' });
    expect(transaction.interviewInternalNote.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ interviewId, noteId, version: 2, body: 'Updated note.' }),
    }));
  });

  it('rejects stale internal note edits without overwriting the current version', async () => {
    const { prisma, transaction } = makePrisma('RECRUITER');
    transaction.interviewInternalNote.findFirst.mockResolvedValue({
      interviewId,
      noteId: '70000000-0000-4000-8000-000000000001',
      version: 2,
      recruiterUserId: recruiterId,
      body: 'Current note',
      createdAt: startsAt,
    });

    const response = await request(appFor(prisma))
      .put(`/api/v1/interviews/${interviewId}/internal-notes/70000000-0000-4000-8000-000000000001`)
      .set('Authorization', 'Bearer valid-token')
      .send({ expectedVersion: 1, text: 'Stale update.' });

    expect(response.status).toBe(409);
    expect(response.body.error.code).toBe('RESOURCE_CONFLICT');
    expect(transaction.interviewInternalNote.create).not.toHaveBeenCalled();
  });
});
