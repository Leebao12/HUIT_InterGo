import { Router, type Request } from 'express';
import { randomUUID } from 'node:crypto';
import { z } from 'zod';
import type { Prisma, PrismaClient } from '../generated/prisma/client.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from '../auth/identity-middleware.js';
import type { FirebaseTokenVerifier } from '../auth/types.js';
import { HttpError } from '../shared/http-error.js';

const ActiveInterviewStatuses = ['PENDING_CONFIRMATION', 'CONFIRMED', 'RESCHEDULE_REQUESTED'] as const;

const InterviewInclude = {
  history: { orderBy: [{ occurredAt: 'asc' }, { id: 'asc' }] },
  evaluation: true,
  application: {
    include: {
      candidate: { select: { id: true } },
      job: {
        include: {
          company: {
            include: {
              recruiters: { where: { endedAt: null }, select: { recruiterUserId: true } },
            },
          },
        },
      },
    },
  },
} satisfies Prisma.InterviewInclude;

type InterviewWithDetails = Prisma.InterviewGetPayload<{ include: typeof InterviewInclude }>;
type InterviewStatusValue = InterviewWithDetails['status'];

const ScheduleInput = z.object({
  scheduledStart: z.string().datetime({ offset: true }).transform((value) => new Date(value)),
  scheduledEnd: z.string().datetime({ offset: true }).transform((value) => new Date(value)),
  modeKey: z.string().trim().min(1).max(100).nullable().optional(),
  locationOrLink: z.string().trim().min(1).max(2048).nullable().optional(),
}).strict().superRefine((value, context) => {
  if (value.scheduledEnd <= value.scheduledStart) {
    context.addIssue({ code: 'custom', path: ['scheduledEnd'], message: 'scheduledEnd must be after scheduledStart.' });
  }
  if (value.locationOrLink && !/^https?:\/\//i.test(value.locationOrLink) && value.locationOrLink.length > 500) {
    context.addIssue({ code: 'custom', path: ['locationOrLink'], message: 'A location description cannot exceed 500 characters.' });
  }
});

const AttendanceInput = z.object({
  outcome: z.enum(['COMPLETED', 'NOT_HELD']),
  reasonCode: z.enum(['CANDIDATE_UNAVAILABLE', 'RECRUITER_UNAVAILABLE', 'OTHER']).optional(),
  reasonDetail: z.string().trim().max(2000).optional(),
}).strict().superRefine((value, context) => {
  if (value.outcome === 'NOT_HELD' && !value.reasonCode) {
    context.addIssue({ code: 'custom', path: ['reasonCode'], message: 'reasonCode is required when the Interview was not held.' });
  }
  if (value.outcome === 'COMPLETED' && (value.reasonCode !== undefined || value.reasonDetail !== undefined)) {
    context.addIssue({ code: 'custom', path: ['reasonCode'], message: 'A completed Interview does not accept a not-held reason.' });
  }
  if (value.reasonCode === 'OTHER' && !value.reasonDetail) {
    context.addIssue({ code: 'custom', path: ['reasonDetail'], message: 'reasonDetail is required when reasonCode is OTHER.' });
  }
});

const EvaluationInput = z.object({
  professionalKnowledgeSkillsScore: z.number().int().min(1).max(5),
  communicationSkillsScore: z.number().int().min(1).max(5),
  problemSolvingScore: z.number().int().min(1).max(5),
  attitudeProfessionalismScore: z.number().int().min(1).max(5),
  positionFitScore: z.number().int().min(1).max(5),
}).strict();

const ProposedScheduleInput = z.object({
  proposedStart: z.string().datetime({ offset: true }).transform((value) => new Date(value)),
  proposedEnd: z.string().datetime({ offset: true }).transform((value) => new Date(value)),
  reasonCode: z.enum(['SCHEDULE_CONFLICT', 'PERSONAL_REASON', 'TECHNICAL_ISSUE', 'OTHER']),
  reasonDetail: z.string().trim().max(2000).optional(),
}).strict().superRefine((value, context) => {
  if (value.proposedEnd <= value.proposedStart) {
    context.addIssue({ code: 'custom', path: ['proposedEnd'], message: 'proposedEnd must be after proposedStart.' });
  }
  if (value.reasonCode === 'OTHER' && !value.reasonDetail) {
    context.addIssue({ code: 'custom', path: ['reasonDetail'], message: 'reasonDetail is required when reasonCode is OTHER.' });
  }
});

const ScheduleChangeInput = z.object({
  scheduledStart: z.string().datetime({ offset: true }).transform((value) => new Date(value)),
  scheduledEnd: z.string().datetime({ offset: true }).transform((value) => new Date(value)),
  modeKey: z.string().trim().min(1).max(100).nullable().optional(),
  locationOrLink: z.string().trim().min(1).max(2048).nullable().optional(),
  reasonCode: z.string().trim().min(1).max(100).nullable().optional(),
  reasonDetail: z.string().trim().max(2000).nullable().optional(),
}).strict().superRefine((value, context) => {
  if (value.scheduledEnd <= value.scheduledStart) {
    context.addIssue({ code: 'custom', path: ['scheduledEnd'], message: 'scheduledEnd must be after scheduledStart.' });
  }
  if (value.locationOrLink && !/^https?:\/\//i.test(value.locationOrLink) && value.locationOrLink.length > 500) {
    context.addIssue({ code: 'custom', path: ['locationOrLink'], message: 'A location description cannot exceed 500 characters.' });
  }
});

const CancelInput = z.object({
  reasonCode: z.enum(['SCHEDULE_CONFLICT', 'PERSONAL_REASON', 'TECHNICAL_ISSUE', 'OTHER']),
  reasonDetail: z.string().trim().max(2000).optional(),
}).strict().superRefine((value, context) => {
  if (value.reasonCode === 'OTHER' && !value.reasonDetail) {
    context.addIssue({ code: 'custom', path: ['reasonDetail'], message: 'reasonDetail is required when reasonCode is OTHER.' });
  }
});

const InterviewStatusSchema = z.enum([
  'PENDING_CONFIRMATION', 'CONFIRMED', 'RESCHEDULE_REQUESTED', 'COMPLETED', 'NOT_HELD', 'CANCELLED',
]);
const InterviewListQuery = z.object({
  applicationId: z.uuid().optional(),
  status: InterviewStatusSchema.optional(),
  from: z.string().datetime({ offset: true }).transform((value) => new Date(value)).optional(),
  to: z.string().datetime({ offset: true }).transform((value) => new Date(value)).optional(),
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(100).default(20),
}).strict().superRefine((value, context) => {
  if (value.from && value.to && value.from > value.to) {
    context.addIssue({ code: 'custom', path: ['to'], message: 'to must be at or after from.' });
  }
});

const InternalNoteInput = z.object({
  text: z.string().trim().min(1),
}).strict();
const InternalNoteUpdateInput = z.object({
  expectedVersion: z.number().int().min(1),
  text: z.string().trim().min(1),
}).strict();

function requireUserId(request: Request): string {
  const user = request.authenticatedUser;
  if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
  return user.id;
}

function mapInterview(interview: InterviewWithDetails, now: Date) {
  return {
    id: interview.id,
    applicationId: interview.applicationId,
    roundNumber: interview.round,
    status: interview.status,
    scheduledStart: interview.scheduledStart,
    scheduledEnd: interview.scheduledEnd,
    proposedStart: interview.proposedStart,
    proposedEnd: interview.proposedEnd,
    modeKey: interview.modeKey,
    locationOrLink: interview.meetingLink ?? interview.location,
    overdue: interview.status === 'CONFIRMED' && now > interview.scheduledEnd,
    history: interview.history.map((item) => ({
      fromStatus: item.fromStatus,
      toStatus: item.toStatus,
      actorType: item.actorType,
      actorUserId: item.actorUserId,
      reasonCode: item.reasonCode,
      reasonDetail: item.reasonDetail,
      occurredAt: item.occurredAt,
    })),
  };
}

function recruiterApplicationWhere(applicationId: string, recruiterUserId: string): Prisma.ApplicationWhereInput {
  return {
    id: applicationId,
    job: { is: { company: { is: { recruiters: { some: { recruiterUserId, endedAt: null } } } } } },
  };
}

function recruiterInterviewWhere(interviewId: string, recruiterUserId: string): Prisma.InterviewWhereInput {
  return {
    id: interviewId,
    application: {
      is: {
        job: {
          is: {
            company: {
              is: { recruiters: { some: { recruiterUserId, endedAt: null } } },
            },
          },
        },
      },
    },
  };
}

async function lockKeys(transaction: Prisma.TransactionClient, keys: string[]): Promise<void> {
  for (const key of [...new Set(keys)].sort()) {
    await transaction.$queryRaw`SELECT pg_advisory_xact_lock(hashtextextended(${`interview:${key}`}, 0))::text AS lock_acquired`;
  }
}

function interviewRecruiterIds(interview: InterviewWithDetails): string[] {
  return interview.application.job.company.recruiters.map((recruiter) => recruiter.recruiterUserId);
}

async function recordInterviewTransition(
  transaction: Prisma.TransactionClient,
  interview: InterviewWithDetails,
  input: {
    fromStatus: InterviewStatusValue | null;
    toStatus: InterviewStatusValue;
    actorType: 'USER' | 'SYSTEM';
    actorUserId: string | null;
    occurredAt: Date;
    reasonCode?: string;
    reasonDetail?: string;
    recipientUserIds: string[];
    oldStart?: Date | null;
    oldEnd?: Date | null;
    proposedStart?: Date | null;
    proposedEnd?: Date | null;
  },
): Promise<void> {
  await transaction.interviewHistory.create({
    data: {
      interviewId: interview.id,
      applicationId: interview.applicationId,
      round: interview.round,
      fromStatus: input.fromStatus,
      toStatus: input.toStatus,
      actorType: input.actorType,
      actorUserId: input.actorUserId,
      reasonCode: input.reasonCode ?? null,
      reasonDetail: input.reasonDetail ?? null,
      oldStart: input.oldStart === undefined ? (input.fromStatus === null ? null : interview.scheduledStart) : input.oldStart,
      oldEnd: input.oldEnd === undefined ? (input.fromStatus === null ? null : interview.scheduledEnd) : input.oldEnd,
      proposedStart: input.proposedStart === undefined ? interview.proposedStart : input.proposedStart,
      proposedEnd: input.proposedEnd === undefined ? interview.proposedEnd : input.proposedEnd,
      occurredAt: input.occurredAt,
    },
  });

  const eventKey = `INTERVIEW_${input.toStatus}`;
  for (const userId of [...new Set(input.recipientUserIds)]) {
    await transaction.notification.create({
      data: {
        userId,
        category: 'INTERVIEW',
        eventKey,
        title: 'Cập nhật lịch phỏng vấn',
        body: `Trạng thái lịch phỏng vấn đã chuyển sang ${input.toStatus}.`,
        resourceType: 'INTERVIEW',
        resourceId: interview.id,
      },
    });
  }
  await transaction.outboxEvent.create({
    data: {
      eventType: 'INTERVIEW_STATUS_CHANGED',
      aggregateType: 'INTERVIEW',
      aggregateId: interview.id,
      payload: {
        interviewId: interview.id,
        fromStatus: input.fromStatus,
        toStatus: input.toStatus,
        recipientUserIds: [...new Set(input.recipientUserIds)],
        category: 'INTERVIEW',
        eventKey,
      },
    },
  });
}

function interviewIdFromRequest(request: Request): string {
  return z.uuid().parse(request.params.interviewId);
}

function requiredAdminReadReason(request: Request): string {
  const reason = z.string().trim().min(1).max(500).safeParse(request.query.reason);
  if (!reason.success) throw new HttpError(400, 'VALIDATION_ERROR', 'A support reason is required for this Admin read.', { field: 'reason' });
  return reason.data;
}

function mapInternalNote(note: { noteId: string; version: number; body: string; createdAt: Date }) {
  return { id: note.noteId, version: note.version, text: note.body, updatedAt: note.createdAt };
}

function locationFields(locationOrLink: string | null | undefined): { location: string | null; meetingLink: string | null } {
  if (!locationOrLink) return { location: null, meetingLink: null };
  if (/^https?:\/\//i.test(locationOrLink)) return { location: null, meetingLink: locationOrLink };
  return { location: locationOrLink, meetingLink: null };
}

async function revertApplicationIfNoActiveInterview(
  transaction: Prisma.TransactionClient,
  input: {
    applicationId: string;
    excludeInterviewId: string;
    applicationStatus: string;
    actorUserId: string;
    occurredAt: Date;
  },
): Promise<void> {
  if (input.applicationStatus !== 'INTERVIEW') return;
  const remainingActive = await transaction.interview.count({
    where: {
      applicationId: input.applicationId,
      id: { not: input.excludeInterviewId },
      status: { in: [...ActiveInterviewStatuses] },
    },
  });
  if (remainingActive > 0) return;
  const applicationChanged = await transaction.application.updateMany({
    where: { id: input.applicationId, status: 'INTERVIEW' },
    data: { status: 'REVIEWING' },
  });
  if (applicationChanged.count !== 1) {
    throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'The Application state changed. Retry the request.');
  }
  await transaction.applicationStatusHistory.create({
    data: {
      applicationId: input.applicationId,
      fromStatus: 'INTERVIEW',
      toStatus: 'REVIEWING',
      actorType: 'USER',
      actorUserId: input.actorUserId,
      occurredAt: input.occurredAt,
    },
  });
}

async function loadInterview(transaction: Prisma.TransactionClient, interviewId: string): Promise<InterviewWithDetails> {
  const interview = await transaction.interview.findUnique({ where: { id: interviewId }, include: InterviewInclude });
  if (!interview) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview was not found.');
  return interview;
}

function requireRecruiterInterview(interview: InterviewWithDetails, recruiterUserId: string): void {
  if (!interviewRecruiterIds(interview).includes(recruiterUserId)) {
    throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview was not found.');
  }
}

function assertInterviewActionAllowed(interview: InterviewWithDetails): void {
  if (interview.application.job.moderationStatus === 'HIDDEN') {
    throw new HttpError(403, 'FORBIDDEN', 'Interview actions are unavailable while the Job is hidden.');
  }
}

async function lockInterviewParticipants(
  transaction: Prisma.TransactionClient,
  interview: InterviewWithDetails,
): Promise<void> {
  await lockKeys(transaction, [
    `application:${interview.applicationId}`,
    `interview:${interview.id}`,
    `company:${interview.application.job.company.id}`,
    `user:${interview.application.candidateUserId}`,
    ...interviewRecruiterIds(interview).map((id) => `user:${id}`),
  ]);
}

async function assertNoScheduleOverlap(
  transaction: Prisma.TransactionClient,
  input: {
    candidateUserId: string;
    recruiterUserIds: string[];
    scheduledStart: Date;
    scheduledEnd: Date;
    excludeInterviewId?: string;
  },
): Promise<void> {
  const participantConditions: Prisma.InterviewWhereInput[] = [
    { application: { is: { candidateUserId: input.candidateUserId } } },
    ...input.recruiterUserIds.map((recruiterUserId) => ({
      application: {
        is: {
          job: {
            is: {
              company: {
                is: { recruiters: { some: { recruiterUserId, endedAt: null } } },
              },
            },
          },
        },
      },
    })),
  ];
  const overlap = await transaction.interview.findFirst({
    where: {
      status: { in: [...ActiveInterviewStatuses] },
      scheduledStart: { lt: input.scheduledEnd },
      scheduledEnd: { gt: input.scheduledStart },
      OR: participantConditions,
      ...(input.excludeInterviewId ? { id: { not: input.excludeInterviewId } } : {}),
    },
    select: { id: true },
  });
  if (overlap) throw new HttpError(409, 'INTERVIEW_TIME_CONFLICT', 'An active Interview overlaps this schedule.');
}

function mapEvaluation(evaluation: NonNullable<InterviewWithDetails['evaluation']>) {
  return {
    professionalKnowledgeSkillsScore: evaluation.professionalKnowledgeSkills,
    communicationSkillsScore: evaluation.communicationSkills,
    problemSolvingScore: evaluation.problemSolving,
    attitudeProfessionalismScore: evaluation.attitudeProfessionalism,
    positionFitScore: evaluation.positionFit,
    overallMean: Number(evaluation.meanScore),
    submittedAt: evaluation.submittedAt,
  };
}

export function createInterviewsRouter(options: {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  now?: () => Date;
}): Router {
  const router = Router();
  const identity = createIdentityMiddleware(options.identityVerifier);
  const account = createAccountMiddleware(options.prisma);
  const recruiter = allowRoles('RECRUITER');
  const candidate = allowRoles('CANDIDATE');
  const candidateOrRecruiter = allowRoles('CANDIDATE', 'RECRUITER');
  const interviewReader = allowRoles('CANDIDATE', 'RECRUITER', 'ADMIN');
  const evaluationReader = allowRoles('RECRUITER', 'ADMIN');

  router.get('/v1/interviews', identity, account, candidateOrRecruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const query = InterviewListQuery.parse(request.query);
    const actor = request.authenticatedUser;
    if (!actor) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
    const applicationWhere: Prisma.ApplicationWhereInput = {
      ...(query.applicationId ? { id: query.applicationId } : {}),
      ...(actor.role === 'CANDIDATE' ? { candidateUserId: actor.id } : {}),
      ...(actor.role === 'RECRUITER' ? {
        job: { is: { company: { is: { recruiters: { some: { recruiterUserId: actor.id, endedAt: null } } } } } },
      } : {}),
    };
    const scheduledStart: Prisma.DateTimeFilter = {
      ...(query.from ? { gte: query.from } : {}),
      ...(query.to ? { lte: query.to } : {}),
    };
    const where: Prisma.InterviewWhereInput = {
      application: { is: applicationWhere },
      ...(query.status ? { status: query.status } : {}),
      ...(query.from || query.to ? { scheduledStart } : {}),
    };
    const [interviews, total] = await Promise.all([
      options.prisma.interview.findMany({
        where,
        include: InterviewInclude,
        orderBy: [{ scheduledStart: 'asc' }, { id: 'asc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      options.prisma.interview.count({ where }),
    ]);
    const now = (options.now ?? (() => new Date()))();
    response.json({
      success: true,
      data: interviews.map((interview) => mapInterview(interview, now)),
      meta: { page: query.page, pageSize: query.pageSize, total },
      requestId: response.getHeader('X-Request-Id'),
    });
  });

  router.get('/v1/interviews/:interviewId', identity, account, interviewReader, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const interviewId = interviewIdFromRequest(request);
    const actor = request.authenticatedUser;
    if (!actor) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
    if (actor.role === 'ADMIN') requiredAdminReadReason(request);
    const where: Prisma.InterviewWhereInput = actor.role === 'CANDIDATE'
      ? { id: interviewId, application: { is: { candidateUserId: actor.id } } }
      : actor.role === 'RECRUITER'
        ? recruiterInterviewWhere(interviewId, actor.id)
        : { id: interviewId };
    const interview = await options.prisma.interview.findFirst({ where, include: InterviewInclude });
    if (!interview) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview was not found.');
    if (actor.role === 'ADMIN') {
      const reason = requiredAdminReadReason(request);
      await options.prisma.auditLog.create({
        data: {
          actorUserId: actor.id,
          action: 'ADMIN_READ_INTERVIEW',
          resourceType: 'INTERVIEW',
          resourceId: interviewId,
          reason,
          requestId: String(response.getHeader('X-Request-Id') ?? 'unknown'),
        },
      });
    }
    const now = (options.now ?? (() => new Date()))();
    response.json({ success: true, data: mapInterview(interview, now), requestId: response.getHeader('X-Request-Id') });
  });

  router.post('/v1/interviews/:interviewId/confirm', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const interviewId = interviewIdFromRequest(request);
    const candidateUserId = requireUserId(request);
    const now = (options.now ?? (() => new Date()))();

    const updated = await options.prisma.$transaction(async (transaction) => {
      let interview = await transaction.interview.findUnique({ where: { id: interviewId }, include: InterviewInclude });
      if (!interview || interview.application.candidateUserId !== candidateUserId) {
        throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview was not found.');
      }
      if (interview.application.job.moderationStatus === 'HIDDEN') {
        throw new HttpError(403, 'FORBIDDEN', 'Interview actions are unavailable while the Job is hidden.');
      }

      let recruiterUserIds = interviewRecruiterIds(interview);
      await lockInterviewParticipants(transaction, interview);
      interview = await transaction.interview.findUnique({ where: { id: interviewId }, include: InterviewInclude });
      if (!interview || interview.application.candidateUserId !== candidateUserId) {
        throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview was not found.');
      }
      if (interview.application.job.moderationStatus === 'HIDDEN') {
        throw new HttpError(403, 'FORBIDDEN', 'Interview actions are unavailable while the Job is hidden.');
      }
      recruiterUserIds = interviewRecruiterIds(interview);
      if (interview.status !== 'PENDING_CONFIRMATION' || interview.scheduledStart <= now) {
        throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'Only a pending Interview before its scheduled start can be confirmed.');
      }

      const changed = await transaction.interview.updateMany({
        where: { id: interview.id, status: 'PENDING_CONFIRMATION', scheduledStart: { gt: now } },
        data: { status: 'CONFIRMED', updatedAt: now },
      });
      if (changed.count !== 1) throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'The Interview state changed. Retry the request.');
      await recordInterviewTransition(transaction, interview, {
        fromStatus: 'PENDING_CONFIRMATION',
        toStatus: 'CONFIRMED',
        actorType: 'USER',
        actorUserId: candidateUserId,
        occurredAt: now,
        recipientUserIds: recruiterUserIds,
      });
      const result = await transaction.interview.findUnique({ where: { id: interviewId }, include: InterviewInclude });
      if (!result) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview was not found.');
      return result;
    }, { timeout: 15_000 });

    response.json({ success: true, data: mapInterview(updated, now), requestId: response.getHeader('X-Request-Id') });
  });

  router.post('/v1/applications/:applicationId/interviews', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const applicationId = z.uuid().parse(request.params.applicationId);
    const input = ScheduleInput.parse(request.body);
    const recruiterUserId = requireUserId(request);
    const now = (options.now ?? (() => new Date()))();
    if (input.scheduledStart <= now) {
      throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'The Interview start must be in the future.');
    }

    const created = await options.prisma.$transaction(async (transaction) => {
      const loadCurrentApplication = () => transaction.application.findFirst({
        where: recruiterApplicationWhere(applicationId, recruiterUserId),
        include: {
          job: {
            include: {
              company: {
                include: {
                  recruiters: { where: { endedAt: null }, select: { recruiterUserId: true } },
                },
              },
            },
          },
        },
      });
      let applicationRow = await loadCurrentApplication();
      if (!applicationRow) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Application was not found.');
      if (applicationRow.job.moderationStatus === 'HIDDEN') {
        throw new HttpError(403, 'FORBIDDEN', 'Interview actions are unavailable while the Job is hidden.');
      }
      if (applicationRow.status !== 'REVIEWING' && applicationRow.status !== 'INTERVIEW') {
        throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'The Application cannot accept an Interview in its current state.');
      }

      await lockKeys(transaction, [
        `application:${applicationId}`,
        `company:${applicationRow.job.company.id}`,
        `user:${applicationRow.candidateUserId}`,
        `user:${recruiterUserId}`,
      ]);

      applicationRow = await loadCurrentApplication();
      if (!applicationRow) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Application was not found.');
      if (applicationRow.job.moderationStatus === 'HIDDEN') {
        throw new HttpError(403, 'FORBIDDEN', 'Interview actions are unavailable while the Job is hidden.');
      }
      if (applicationRow.status !== 'REVIEWING' && applicationRow.status !== 'INTERVIEW') {
        throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'The Application cannot accept an Interview in its current state.');
      }

      const active = await transaction.interview.findFirst({
        where: { applicationId, status: { in: [...ActiveInterviewStatuses] } },
        select: { id: true },
      });
      if (active) throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'This Application already has an active Interview.');

      await assertNoScheduleOverlap(transaction, {
        candidateUserId: applicationRow.candidateUserId,
        recruiterUserIds: [recruiterUserId],
        scheduledStart: input.scheduledStart,
        scheduledEnd: input.scheduledEnd,
      });

      const prior = await transaction.interview.findMany({
        where: { applicationId },
        select: { round: true, status: true },
        orderBy: [{ round: 'desc' }, { createdAt: 'desc' }, { id: 'desc' }],
      });
      const latest = prior[0];
      const round = latest?.status === 'NOT_HELD' ? latest.round : (latest?.round ?? 0) + 1;

      if (applicationRow.status === 'REVIEWING') {
        const changed = await transaction.application.updateMany({
          where: { id: applicationId, status: 'REVIEWING' },
          data: { status: 'INTERVIEW' },
        });
        if (changed.count !== 1) throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'The Application state changed. Retry the request.');
        await transaction.applicationStatusHistory.create({
          data: {
            applicationId,
            fromStatus: 'REVIEWING',
            toStatus: 'INTERVIEW',
            actorType: 'USER',
            actorUserId: recruiterUserId,
            occurredAt: now,
          },
        });
      }

      const interviewRow = await transaction.interview.create({
        data: {
          applicationId,
          round,
          status: 'PENDING_CONFIRMATION',
          scheduledStart: input.scheduledStart,
          scheduledEnd: input.scheduledEnd,
          modeKey: input.modeKey ?? null,
          ...locationFields(input.locationOrLink),
        },
        include: InterviewInclude,
      });
      await transaction.interviewHistory.create({
        data: {
          interviewId: interviewRow.id,
          applicationId,
          round,
          fromStatus: null,
          toStatus: 'PENDING_CONFIRMATION',
          actorType: 'USER',
          actorUserId: recruiterUserId,
          occurredAt: now,
        },
      });
      await transaction.notification.create({
        data: {
          userId: applicationRow.candidateUserId,
          category: 'INTERVIEW',
          eventKey: 'INTERVIEW_SCHEDULED',
          title: 'Lịch phỏng vấn mới',
          body: 'Nhà tuyển dụng đã đề xuất lịch phỏng vấn mới.',
          resourceType: 'INTERVIEW',
          resourceId: interviewRow.id,
        },
      });
      await transaction.outboxEvent.create({
        data: {
          eventType: 'INTERVIEW_SCHEDULED',
          aggregateType: 'INTERVIEW',
          aggregateId: interviewRow.id,
          payload: {
            interviewId: interviewRow.id,
            recipientUserId: applicationRow.candidateUserId,
            category: 'INTERVIEW',
            eventKey: 'INTERVIEW_SCHEDULED',
          },
        },
      });
      return interviewRow;
    });

    response.status(201).json({
      success: true,
      data: mapInterview(created, now),
      requestId: response.getHeader('X-Request-Id'),
    });
  });

  router.post('/v1/interviews/:interviewId/attendance', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const interviewId = interviewIdFromRequest(request);
    const input = AttendanceInput.parse(request.body);
    const recruiterUserId = requireUserId(request);
    const now = (options.now ?? (() => new Date()))();

    const updated = await options.prisma.$transaction(async (transaction) => {
      let interview = await loadInterview(transaction, interviewId);
      requireRecruiterInterview(interview, recruiterUserId);
      assertInterviewActionAllowed(interview);
      await lockInterviewParticipants(transaction, interview);
      interview = await loadInterview(transaction, interviewId);
      requireRecruiterInterview(interview, recruiterUserId);
      assertInterviewActionAllowed(interview);
      if (interview.status !== 'CONFIRMED' || now < interview.scheduledStart) {
        throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'Attendance can be recorded only from a confirmed Interview at or after its scheduled start.');
      }
      if (interview.application.status !== 'INTERVIEW') {
        throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'The Application is not in the Interview state.');
      }

      const changed = await transaction.interview.updateMany({
        where: { id: interview.id, status: 'CONFIRMED' },
        data: { status: input.outcome, updatedAt: now },
      });
      if (changed.count !== 1) throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'The Interview state changed. Retry the request.');

      if (input.outcome === 'COMPLETED' || input.outcome === 'NOT_HELD') {
        await revertApplicationIfNoActiveInterview(transaction, {
          applicationId: interview.applicationId,
          excludeInterviewId: interview.id,
          applicationStatus: interview.application.status,
          actorUserId: recruiterUserId,
          occurredAt: now,
        });
      }

      await recordInterviewTransition(transaction, interview, {
        fromStatus: 'CONFIRMED',
        toStatus: input.outcome,
        actorType: 'USER',
        actorUserId: recruiterUserId,
        occurredAt: now,
        ...(input.reasonCode ? { reasonCode: input.reasonCode } : {}),
        ...(input.reasonDetail ? { reasonDetail: input.reasonDetail } : {}),
        recipientUserIds: [interview.application.candidateUserId],
      });
      return loadInterview(transaction, interviewId);
    });

    response.json({ success: true, data: mapInterview(updated, now), requestId: response.getHeader('X-Request-Id') });
  });

  router.get('/v1/interviews/:interviewId/evaluation', identity, account, evaluationReader, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const interviewId = interviewIdFromRequest(request);
    const actor = request.authenticatedUser;
    if (!actor) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
    if (actor.role === 'ADMIN') requiredAdminReadReason(request);
    const where = actor.role === 'RECRUITER'
      ? recruiterInterviewWhere(interviewId, actor.id)
      : { id: interviewId };
    const interview = await options.prisma.interview.findFirst({ where, include: InterviewInclude });
    if (!interview) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview was not found.');
    if (actor.role === 'ADMIN') {
      const reason = requiredAdminReadReason(request);
      await options.prisma.auditLog.create({
        data: {
          actorUserId: actor.id,
          action: 'ADMIN_READ_INTERVIEW_EVALUATION',
          resourceType: 'INTERVIEW_EVALUATION',
          resourceId: interviewId,
          reason,
          requestId: String(response.getHeader('X-Request-Id') ?? 'unknown'),
        },
      });
    }
    const evaluation = await options.prisma.interviewEvaluation.findUnique({ where: { interviewId } });
    if (!evaluation) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Evaluation was not found.');
    response.json({ success: true, data: mapEvaluation(evaluation), requestId: response.getHeader('X-Request-Id') });
  });

  router.put('/v1/interviews/:interviewId/evaluation', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const interviewId = interviewIdFromRequest(request);
    const input = EvaluationInput.parse(request.body);
    const recruiterUserId = requireUserId(request);
    const now = (options.now ?? (() => new Date()))();

    const evaluation = await options.prisma.$transaction(async (transaction) => {
      let interview = await loadInterview(transaction, interviewId);
      requireRecruiterInterview(interview, recruiterUserId);
      assertInterviewActionAllowed(interview);
      await lockInterviewParticipants(transaction, interview);
      interview = await loadInterview(transaction, interviewId);
      requireRecruiterInterview(interview, recruiterUserId);
      assertInterviewActionAllowed(interview);
      if (interview.status !== 'COMPLETED') {
        throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'Evaluation is available only after a completed Interview.');
      }
      const existing = await transaction.interviewEvaluation.findUnique({ where: { interviewId } });
      if (existing) throw new HttpError(409, 'EVALUATION_IMMUTABLE', 'The Evaluation has already been submitted.');

      const scores = [
        input.professionalKnowledgeSkillsScore,
        input.communicationSkillsScore,
        input.problemSolvingScore,
        input.attitudeProfessionalismScore,
        input.positionFitScore,
      ];
      const meanScore = Math.round((scores.reduce((sum, score) => sum + score, 0) / scores.length) * 100) / 100;
      return transaction.interviewEvaluation.create({
        data: {
          interviewId,
          professionalKnowledgeSkills: input.professionalKnowledgeSkillsScore,
          communicationSkills: input.communicationSkillsScore,
          problemSolving: input.problemSolvingScore,
          attitudeProfessionalism: input.attitudeProfessionalismScore,
          positionFit: input.positionFitScore,
          meanScore,
          submittedByUserId: recruiterUserId,
          submittedAt: now,
        },
      });
    });

    response.status(201).json({ success: true, data: mapEvaluation(evaluation), requestId: response.getHeader('X-Request-Id') });
  });

  router.post('/v1/interviews/:interviewId/reschedule-requests', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const interviewId = interviewIdFromRequest(request);
    const input = ProposedScheduleInput.parse(request.body);
    const candidateUserId = requireUserId(request);
    const now = (options.now ?? (() => new Date()))();

    const updated = await options.prisma.$transaction(async (transaction) => {
      let interview = await loadInterview(transaction, interviewId);
      if (interview.application.candidateUserId !== candidateUserId) {
        throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview was not found.');
      }
      assertInterviewActionAllowed(interview);
      await lockInterviewParticipants(transaction, interview);
      interview = await loadInterview(transaction, interviewId);
      if (interview.application.candidateUserId !== candidateUserId) {
        throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview was not found.');
      }
      assertInterviewActionAllowed(interview);
      if (interview.status !== 'CONFIRMED') {
        throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'Only a confirmed Interview can receive a reschedule request.');
      }
      if (input.proposedStart <= now) {
        throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'The proposed Interview start must be in the future.');
      }

      const requestsUsed = await transaction.interviewHistory.count({
        where: {
          applicationId: interview.applicationId,
          round: interview.round,
          toStatus: 'RESCHEDULE_REQUESTED',
        },
      });
      if (requestsUsed >= 2) throw new HttpError(409, 'INTERVIEW_RESCHEDULE_LIMIT', 'The reschedule request limit for this round has been reached.');

      const recruiterUserIds = interviewRecruiterIds(interview);
      await assertNoScheduleOverlap(transaction, {
        candidateUserId,
        recruiterUserIds,
        scheduledStart: input.proposedStart,
        scheduledEnd: input.proposedEnd,
        excludeInterviewId: interview.id,
      });

      const changed = await transaction.interview.updateMany({
        where: { id: interview.id, status: 'CONFIRMED' },
        data: {
          status: 'RESCHEDULE_REQUESTED',
          proposedStart: input.proposedStart,
          proposedEnd: input.proposedEnd,
          updatedAt: now,
        },
      });
      if (changed.count !== 1) throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'The Interview state changed. Retry the request.');
      await recordInterviewTransition(transaction, interview, {
        fromStatus: 'CONFIRMED',
        toStatus: 'RESCHEDULE_REQUESTED',
        actorType: 'USER',
        actorUserId: candidateUserId,
        occurredAt: now,
        reasonCode: input.reasonCode,
        ...(input.reasonDetail ? { reasonDetail: input.reasonDetail } : {}),
        recipientUserIds: recruiterUserIds,
        oldStart: interview.scheduledStart,
        oldEnd: interview.scheduledEnd,
        proposedStart: input.proposedStart,
        proposedEnd: input.proposedEnd,
      });
      return loadInterview(transaction, interviewId);
    });

    response.status(201).json({ success: true, data: mapInterview(updated, now), requestId: response.getHeader('X-Request-Id') });
  });

  router.post('/v1/interviews/:interviewId/cancel', identity, account, candidateOrRecruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const interviewId = interviewIdFromRequest(request);
    const input = CancelInput.parse(request.body);
    const actor = request.authenticatedUser;
    if (!actor) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
    const now = (options.now ?? (() => new Date()))();

    const updated = await options.prisma.$transaction(async (transaction) => {
      let interview = await loadInterview(transaction, interviewId);
      if (actor.role === 'CANDIDATE') {
        if (interview.application.candidateUserId !== actor.id) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview was not found.');
      } else {
        requireRecruiterInterview(interview, actor.id);
      }
      assertInterviewActionAllowed(interview);
      await lockInterviewParticipants(transaction, interview);
      interview = await loadInterview(transaction, interviewId);
      if (actor.role === 'CANDIDATE') {
        if (interview.application.candidateUserId !== actor.id) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview was not found.');
      } else {
        requireRecruiterInterview(interview, actor.id);
      }
      assertInterviewActionAllowed(interview);
      if (!ActiveInterviewStatuses.includes(interview.status as typeof ActiveInterviewStatuses[number])) {
        throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'Only an active Interview can be cancelled.');
      }
      const changed = await transaction.interview.updateMany({
        where: { id: interview.id, status: interview.status },
        data: { status: 'CANCELLED', proposedStart: null, proposedEnd: null, updatedAt: now },
      });
      if (changed.count !== 1) throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'The Interview state changed. Retry the request.');

      await revertApplicationIfNoActiveInterview(transaction, {
        applicationId: interview.applicationId,
        excludeInterviewId: interview.id,
        applicationStatus: interview.application.status,
        actorUserId: actor.id,
        occurredAt: now,
      });

      const recruiterUserIds = interviewRecruiterIds(interview);
      await recordInterviewTransition(transaction, interview, {
        fromStatus: interview.status,
        toStatus: 'CANCELLED',
        actorType: 'USER',
        actorUserId: actor.id,
        occurredAt: now,
        reasonCode: input.reasonCode,
        ...(input.reasonDetail ? { reasonDetail: input.reasonDetail } : {}),
        recipientUserIds: actor.role === 'CANDIDATE' ? recruiterUserIds : [interview.application.candidateUserId],
      });
      return loadInterview(transaction, interviewId);
    });

    response.json({ success: true, data: mapInterview(updated, now), requestId: response.getHeader('X-Request-Id') });
  });

  router.post('/v1/interviews/:interviewId/reschedule-requests/accept', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const interviewId = interviewIdFromRequest(request);
    const recruiterUserId = requireUserId(request);
    const now = (options.now ?? (() => new Date()))();

    const updated = await options.prisma.$transaction(async (transaction) => {
      let interview = await loadInterview(transaction, interviewId);
      requireRecruiterInterview(interview, recruiterUserId);
      assertInterviewActionAllowed(interview);
      await lockInterviewParticipants(transaction, interview);
      interview = await loadInterview(transaction, interviewId);
      requireRecruiterInterview(interview, recruiterUserId);
      assertInterviewActionAllowed(interview);
      if (interview.status !== 'RESCHEDULE_REQUESTED' || !interview.proposedStart || !interview.proposedEnd) {
        throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'There is no pending reschedule request to accept.');
      }
      if (interview.proposedStart <= now) {
        throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'The proposed Interview start has already passed.');
      }

      const proposedStart = interview.proposedStart;
      const proposedEnd = interview.proposedEnd;
      const recruiterUserIds = interviewRecruiterIds(interview);
      await assertNoScheduleOverlap(transaction, {
        candidateUserId: interview.application.candidateUserId,
        recruiterUserIds,
        scheduledStart: proposedStart,
        scheduledEnd: proposedEnd,
        excludeInterviewId: interview.id,
      });
      const changed = await transaction.interview.updateMany({
        where: { id: interview.id, status: 'RESCHEDULE_REQUESTED' },
        data: {
          status: 'PENDING_CONFIRMATION',
          scheduledStart: proposedStart,
          scheduledEnd: proposedEnd,
          proposedStart: null,
          proposedEnd: null,
          updatedAt: now,
        },
      });
      if (changed.count !== 1) throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'The Interview state changed. Retry the request.');
      await recordInterviewTransition(transaction, interview, {
        fromStatus: 'RESCHEDULE_REQUESTED',
        toStatus: 'PENDING_CONFIRMATION',
        actorType: 'USER',
        actorUserId: recruiterUserId,
        occurredAt: now,
        recipientUserIds: [interview.application.candidateUserId],
        oldStart: interview.scheduledStart,
        oldEnd: interview.scheduledEnd,
        proposedStart,
        proposedEnd,
      });
      return loadInterview(transaction, interviewId);
    });

    response.json({ success: true, data: mapInterview(updated, now), requestId: response.getHeader('X-Request-Id') });
  });

  router.post('/v1/interviews/:interviewId/change-schedule', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const interviewId = interviewIdFromRequest(request);
    const input = ScheduleChangeInput.parse(request.body);
    const recruiterUserId = requireUserId(request);
    const now = (options.now ?? (() => new Date()))();

    const updated = await options.prisma.$transaction(async (transaction) => {
      let interview = await loadInterview(transaction, interviewId);
      requireRecruiterInterview(interview, recruiterUserId);
      assertInterviewActionAllowed(interview);
      await lockInterviewParticipants(transaction, interview);
      interview = await loadInterview(transaction, interviewId);
      requireRecruiterInterview(interview, recruiterUserId);
      assertInterviewActionAllowed(interview);
      if (interview.status !== 'CONFIRMED' || now >= interview.scheduledStart || input.scheduledStart <= now) {
        throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'A confirmed Interview can be changed only before its scheduled start, to a future slot.');
      }

      const recruiterUserIds = interviewRecruiterIds(interview);
      await assertNoScheduleOverlap(transaction, {
        candidateUserId: interview.application.candidateUserId,
        recruiterUserIds,
        scheduledStart: input.scheduledStart,
        scheduledEnd: input.scheduledEnd,
        excludeInterviewId: interview.id,
      });
      const changed = await transaction.interview.updateMany({
        where: { id: interview.id, status: 'CONFIRMED', scheduledStart: { gt: now } },
        data: {
          status: 'PENDING_CONFIRMATION',
          scheduledStart: input.scheduledStart,
          scheduledEnd: input.scheduledEnd,
          proposedStart: null,
          proposedEnd: null,
          ...(input.modeKey !== undefined ? { modeKey: input.modeKey } : {}),
          ...(input.locationOrLink !== undefined ? locationFields(input.locationOrLink) : {}),
          updatedAt: now,
        },
      });
      if (changed.count !== 1) throw new HttpError(409, 'INTERVIEW_STATE_INVALID', 'The Interview state changed. Retry the request.');
      await recordInterviewTransition(transaction, interview, {
        fromStatus: 'CONFIRMED',
        toStatus: 'PENDING_CONFIRMATION',
        actorType: 'USER',
        actorUserId: recruiterUserId,
        occurredAt: now,
        ...(input.reasonCode ? { reasonCode: input.reasonCode } : {}),
        ...(input.reasonDetail ? { reasonDetail: input.reasonDetail } : {}),
        recipientUserIds: [interview.application.candidateUserId],
        oldStart: interview.scheduledStart,
        oldEnd: interview.scheduledEnd,
        proposedStart: input.scheduledStart,
        proposedEnd: input.scheduledEnd,
      });
      return loadInterview(transaction, interviewId);
    });

    response.json({ success: true, data: mapInterview(updated, now), requestId: response.getHeader('X-Request-Id') });
  });

  router.get('/v1/interviews/:interviewId/internal-notes', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const interviewId = interviewIdFromRequest(request);
    const recruiterUserId = requireUserId(request);
    const interview = await options.prisma.interview.findFirst({
      where: recruiterInterviewWhere(interviewId, recruiterUserId),
      select: { id: true },
    });
    if (!interview) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview was not found.');
    const noteVersions = await options.prisma.interviewInternalNote.findMany({
      where: { interviewId },
      orderBy: [{ createdAt: 'desc' }, { noteId: 'asc' }, { version: 'desc' }],
    });
    const latest = new Map<string, (typeof noteVersions)[number]>();
    for (const note of noteVersions) {
      if (!latest.has(note.noteId)) latest.set(note.noteId, note);
    }
    response.json({
      success: true,
      data: [...latest.values()].map(mapInternalNote),
      requestId: response.getHeader('X-Request-Id'),
    });
  });

  router.post('/v1/interviews/:interviewId/internal-notes', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const interviewId = interviewIdFromRequest(request);
    const input = InternalNoteInput.parse(request.body);
    const recruiterUserId = requireUserId(request);
    const now = (options.now ?? (() => new Date()))();

    const note = await options.prisma.$transaction(async (transaction) => {
      let interview = await loadInterview(transaction, interviewId);
      requireRecruiterInterview(interview, recruiterUserId);
      assertInterviewActionAllowed(interview);
      await lockInterviewParticipants(transaction, interview);
      interview = await loadInterview(transaction, interviewId);
      requireRecruiterInterview(interview, recruiterUserId);
      assertInterviewActionAllowed(interview);
      const noteId = randomUUID();
      const created = await transaction.interviewInternalNote.create({
        data: {
          interviewId,
          noteId,
          version: 1,
          recruiterUserId,
          body: input.text,
          createdAt: now,
        },
      });
      await transaction.auditLog.create({
        data: {
          actorUserId: recruiterUserId,
          action: 'CREATE_INTERVIEW_INTERNAL_NOTE',
          resourceType: 'INTERVIEW_INTERNAL_NOTE',
          resourceId: noteId,
          metadata: { interviewId, version: 1 },
          requestId: String(response.getHeader('X-Request-Id') ?? 'unknown'),
        },
      });
      return created;
    });

    response.status(201).json({ success: true, data: mapInternalNote(note), requestId: response.getHeader('X-Request-Id') });
  });

  router.put('/v1/interviews/:interviewId/internal-notes/:noteId', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Interview database is not configured.');
    const interviewId = interviewIdFromRequest(request);
    const noteId = z.uuid().parse(request.params.noteId);
    const input = InternalNoteUpdateInput.parse(request.body);
    const recruiterUserId = requireUserId(request);
    const now = (options.now ?? (() => new Date()))();

    const note = await options.prisma.$transaction(async (transaction) => {
      let interview = await loadInterview(transaction, interviewId);
      requireRecruiterInterview(interview, recruiterUserId);
      assertInterviewActionAllowed(interview);
      await lockInterviewParticipants(transaction, interview);
      interview = await loadInterview(transaction, interviewId);
      requireRecruiterInterview(interview, recruiterUserId);
      assertInterviewActionAllowed(interview);
      const latest = await transaction.interviewInternalNote.findFirst({
        where: { interviewId, noteId },
        orderBy: { version: 'desc' },
      });
      if (!latest) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Interview note was not found.');
      if (latest.version !== input.expectedVersion) {
        throw new HttpError(409, 'RESOURCE_CONFLICT', 'The Interview note changed since it was read. Refresh before editing.');
      }
      const updated = await transaction.interviewInternalNote.create({
        data: {
          interviewId,
          noteId,
          version: latest.version + 1,
          recruiterUserId,
          body: input.text,
          createdAt: now,
        },
      });
      await transaction.auditLog.create({
        data: {
          actorUserId: recruiterUserId,
          action: 'UPDATE_INTERVIEW_INTERNAL_NOTE',
          resourceType: 'INTERVIEW_INTERNAL_NOTE',
          resourceId: noteId,
          metadata: { interviewId, version: latest.version + 1 },
          requestId: String(response.getHeader('X-Request-Id') ?? 'unknown'),
        },
      });
      return updated;
    });

    response.json({ success: true, data: mapInternalNote(note), requestId: response.getHeader('X-Request-Id') });
  });

  return router;
}
