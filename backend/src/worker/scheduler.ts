import type { PrismaClient } from '../generated/prisma/client.js';
import { InterviewStatus, JobStatus, RecordActorType } from '../generated/prisma/enums.js';

const schedulerLockClass = 1_328_076_561;
const schedulerLockId = 1;

export interface SchedulerPassResult {
  acquired: boolean;
  jobsExpired: number;
  interviewsCancelled: number;
}

export async function runScheduledPass(
  prisma: PrismaClient,
  occurredAt = new Date(),
  batchSize = 100,
): Promise<SchedulerPassResult> {
  return prisma.$transaction(async (transaction) => {
    const lockRows = await transaction.$queryRaw<Array<{ locked: boolean }>>`
      SELECT pg_try_advisory_xact_lock(${schedulerLockClass}, ${schedulerLockId}) AS locked
    `;
    if (!lockRows[0]?.locked) {
      return { acquired: false, jobsExpired: 0, interviewsCancelled: 0 };
    }

    const dueJobs = await transaction.job.findMany({
      where: {
        status: { in: [JobStatus.ACTIVE, JobStatus.PAUSED] },
        applicationDeadline: { lte: occurredAt },
      },
      select: { id: true, status: true },
      orderBy: [{ applicationDeadline: 'asc' }, { id: 'asc' }],
      take: batchSize,
    });

    let jobsExpired = 0;
    for (const job of dueJobs) {
      const changed = await transaction.job.updateMany({
        where: {
          id: job.id,
          status: job.status,
          applicationDeadline: { lte: occurredAt },
        },
        data: { status: JobStatus.EXPIRED, updatedAt: occurredAt },
      });
      if (changed.count !== 1) continue;

      await transaction.jobStatusHistory.create({
        data: {
          jobId: job.id,
          fromStatus: job.status,
          toStatus: JobStatus.EXPIRED,
          actorType: RecordActorType.SYSTEM,
          occurredAt,
        },
      });
      jobsExpired += 1;
    }

    const dueInterviews = await transaction.interview.findMany({
      where: {
        status: {
          in: [InterviewStatus.PENDING_CONFIRMATION, InterviewStatus.RESCHEDULE_REQUESTED],
        },
        scheduledStart: { lte: occurredAt },
      },
      select: {
        id: true,
        applicationId: true,
        round: true,
        status: true,
        scheduledStart: true,
        scheduledEnd: true,
        proposedStart: true,
        proposedEnd: true,
        application: {
          select: {
            status: true,
            candidateUserId: true,
            job: {
              select: {
                company: {
                  select: {
                    recruiters: {
                      where: { endedAt: null },
                      select: { recruiterUserId: true },
                    },
                  },
                },
              },
            },
          },
        },
      },
      orderBy: [{ scheduledStart: 'asc' }, { id: 'asc' }],
      take: batchSize,
    });

    let interviewsCancelled = 0;
    for (const interview of dueInterviews) {
      const changed = await transaction.interview.updateMany({
        where: {
          id: interview.id,
          status: interview.status,
          scheduledStart: { lte: occurredAt },
        },
        data: { status: InterviewStatus.CANCELLED, updatedAt: occurredAt },
      });
      if (changed.count !== 1) continue;

      if (interview.application.status === 'INTERVIEW') {
        const remainingActive = await transaction.interview.count({
          where: {
            applicationId: interview.applicationId,
            id: { not: interview.id },
            status: {
              in: [
                InterviewStatus.PENDING_CONFIRMATION,
                InterviewStatus.CONFIRMED,
                InterviewStatus.RESCHEDULE_REQUESTED,
              ],
            },
          },
        });
        if (remainingActive === 0) {
          const applicationChanged = await transaction.application.updateMany({
            where: { id: interview.applicationId, status: 'INTERVIEW' },
            data: { status: 'REVIEWING' },
          });
          if (applicationChanged.count === 1) {
            await transaction.applicationStatusHistory.create({
              data: {
                applicationId: interview.applicationId,
                fromStatus: 'INTERVIEW',
                toStatus: 'REVIEWING',
                actorType: RecordActorType.SYSTEM,
                occurredAt,
              },
            });
          }
        }
      }

      await transaction.interviewHistory.create({
        data: {
          interviewId: interview.id,
          applicationId: interview.applicationId,
          round: interview.round,
          fromStatus: interview.status,
          toStatus: InterviewStatus.CANCELLED,
          actorType: RecordActorType.SYSTEM,
          oldStart: interview.scheduledStart,
          oldEnd: interview.scheduledEnd,
          proposedStart: interview.proposedStart,
          proposedEnd: interview.proposedEnd,
          occurredAt,
        },
      });
      const recipientUserIds = [...new Set([
        interview.application.candidateUserId,
        ...interview.application.job.company.recruiters.map((item) => item.recruiterUserId),
      ])];
      for (const userId of recipientUserIds) {
        await transaction.notification.create({
          data: {
            userId,
            category: 'INTERVIEW',
            eventKey: 'INTERVIEW_SYSTEM_CANCELLED',
            title: 'Lịch phỏng vấn đã được hệ thống hủy',
            body: 'Lịch chưa được xác nhận trước thời điểm bắt đầu.',
            resourceType: 'INTERVIEW',
            resourceId: interview.id,
          },
        });
      }
      await transaction.outboxEvent.create({
        data: {
          eventType: 'INTERVIEW_SYSTEM_CANCELLED',
          aggregateType: 'INTERVIEW',
          aggregateId: interview.id,
          payload: {
            interviewId: interview.id,
            fromStatus: interview.status,
            toStatus: InterviewStatus.CANCELLED,
            recipientUserIds,
            category: 'INTERVIEW',
            eventKey: 'INTERVIEW_SYSTEM_CANCELLED',
          },
        },
      });
      interviewsCancelled += 1;
    }

    return { acquired: true, jobsExpired, interviewsCancelled };
  }, { timeout: 30_000 });
}
