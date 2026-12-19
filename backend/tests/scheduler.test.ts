import { describe, expect, it, vi } from 'vitest';
import type { PrismaClient } from '../src/generated/prisma/client.js';
import { InterviewStatus, JobStatus } from '../src/generated/prisma/enums.js';
import { runScheduledPass } from '../src/worker/scheduler.js';

function schedulerClient(locked = true) {
  const transaction = {
    $queryRaw: vi.fn().mockResolvedValue([{ locked }]),
    job: {
      findMany: vi.fn().mockResolvedValue([
        { id: 'job-active', status: JobStatus.ACTIVE },
        { id: 'job-paused', status: JobStatus.PAUSED },
      ]),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    },
    jobStatusHistory: { create: vi.fn().mockResolvedValue({}) },
    interview: {
      findMany: vi.fn().mockResolvedValue([
        {
          id: 'interview-pending',
          applicationId: 'application-1',
          round: 1,
          status: InterviewStatus.PENDING_CONFIRMATION,
          scheduledStart: new Date('2026-10-07T11:00:00.000Z'),
          scheduledEnd: new Date('2026-10-07T11:30:00.000Z'),
          proposedStart: null,
          proposedEnd: null,
          application: {
            status: 'INTERVIEW',
            candidateUserId: 'candidate-1',
            job: { company: { recruiters: [{ recruiterUserId: 'recruiter-1' }] } },
          },
        },
        {
          id: 'interview-reschedule',
          applicationId: 'application-2',
          round: 2,
          status: InterviewStatus.RESCHEDULE_REQUESTED,
          scheduledStart: new Date('2026-10-07T11:30:00.000Z'),
          scheduledEnd: new Date('2026-10-07T12:00:00.000Z'),
          proposedStart: new Date('2026-10-08T11:30:00.000Z'),
          proposedEnd: new Date('2026-10-08T12:00:00.000Z'),
          application: {
            status: 'INTERVIEW',
            candidateUserId: 'candidate-2',
            job: { company: { recruiters: [{ recruiterUserId: 'recruiter-2' }] } },
          },
        },
      ]),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
      count: vi.fn().mockResolvedValue(0),
    },
    application: {
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    },
    applicationStatusHistory: { create: vi.fn().mockResolvedValue({}) },
    interviewHistory: { create: vi.fn().mockResolvedValue({}) },
    notification: { create: vi.fn().mockResolvedValue({}) },
    outboxEvent: { create: vi.fn().mockResolvedValue({}) },
  };
  const prisma = {
    $transaction: vi.fn((callback: (tx: typeof transaction) => unknown) => callback(transaction)),
  };
  return { client: prisma as unknown as PrismaClient, transaction };
}

describe('scheduled baseline transitions', () => {
  it('does nothing when another scheduler owns the advisory lock', async () => {
    const { client, transaction } = schedulerClient(false);

    const result = await runScheduledPass(client, new Date('2026-10-07T12:00:00.000Z'));

    expect(result).toEqual({ acquired: false, jobsExpired: 0, interviewsCancelled: 0 });
    expect(transaction.job.findMany).not.toHaveBeenCalled();
    expect(transaction.interview.findMany).not.toHaveBeenCalled();
  });

  it('expires due active/paused jobs and cancels unresolved interviews with system history', async () => {
    const { client, transaction } = schedulerClient();
    const occurredAt = new Date('2026-10-07T12:00:00.000Z');

    const result = await runScheduledPass(client, occurredAt, 25);

    expect(result).toEqual({ acquired: true, jobsExpired: 2, interviewsCancelled: 2 });
    expect(transaction.job.findMany).toHaveBeenCalledWith(expect.objectContaining({ take: 25 }));
    expect(transaction.interview.findMany).toHaveBeenCalledWith(expect.objectContaining({ take: 25 }));
    expect(transaction.jobStatusHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ toStatus: JobStatus.EXPIRED, actorType: 'SYSTEM', occurredAt }),
    }));
    expect(transaction.interviewHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ toStatus: InterviewStatus.CANCELLED, actorType: 'SYSTEM', occurredAt }),
    }));
    expect(transaction.notification.create).toHaveBeenCalledTimes(4);
    expect(transaction.notification.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        userId: 'candidate-1',
        category: 'INTERVIEW',
        resourceType: 'INTERVIEW',
        resourceId: 'interview-pending',
      }),
    }));
    expect(transaction.outboxEvent.create).toHaveBeenCalledTimes(2);
    expect(transaction.application.updateMany).toHaveBeenCalledTimes(2);
    expect(transaction.applicationStatusHistory.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        applicationId: 'application-1',
        fromStatus: 'INTERVIEW',
        toStatus: 'REVIEWING',
        actorType: 'SYSTEM',
        occurredAt,
      }),
    }));
  });

  it('keeps application in INTERVIEW when another active interview remains', async () => {
    const { client, transaction } = schedulerClient();
    transaction.interview.count.mockResolvedValue(1);
    const occurredAt = new Date('2026-10-07T12:00:00.000Z');

    const result = await runScheduledPass(client, occurredAt, 25);

    expect(result).toEqual({ acquired: true, jobsExpired: 2, interviewsCancelled: 2 });
    expect(transaction.application.updateMany).not.toHaveBeenCalled();
    expect(transaction.applicationStatusHistory.create).not.toHaveBeenCalled();
  });

  it('does not append history when an optimistic state update lost a race', async () => {
    const { client, transaction } = schedulerClient();
    transaction.job.updateMany.mockResolvedValue({ count: 0 });
    transaction.interview.updateMany.mockResolvedValue({ count: 0 });

    const result = await runScheduledPass(client, new Date('2026-10-07T12:00:00.000Z'));

    expect(result).toEqual({ acquired: true, jobsExpired: 0, interviewsCancelled: 0 });
    expect(transaction.jobStatusHistory.create).not.toHaveBeenCalled();
    expect(transaction.interviewHistory.create).not.toHaveBeenCalled();
    expect(transaction.notification.create).not.toHaveBeenCalled();
    expect(transaction.outboxEvent.create).not.toHaveBeenCalled();
  });
});
