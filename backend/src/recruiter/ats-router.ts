import { randomUUID } from 'node:crypto';
import { Router, type Request, type Response } from 'express';
import { z } from 'zod';
import type { Prisma, PrismaClient } from '../generated/prisma/client.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from '../auth/identity-middleware.js';
import type { FirebaseTokenVerifier } from '../auth/types.js';
import { HttpError } from '../shared/http-error.js';

function requestId(response: Response): string {
  return String(response.getHeader('X-Request-Id') ?? 'unknown');
}

function requireUserId(request: Request): string {
  const user = request.authenticatedUser;
  if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
  return user.id;
}

export function createRecruiterAtsRouter(options: {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  now?: () => Date;
}): Router {
  const router = Router();
  const identity = createIdentityMiddleware(options.identityVerifier);
  const account = createAccountMiddleware(options.prisma);
  const recruiter = allowRoles('RECRUITER');
  const now = options.now ?? (() => new Date());

  router.get('/v1/recruiter/analytics', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The database is not configured.');
    const userId = requireUserId(request);
    const companyWhere: Prisma.CompanyWhereInput = {
      recruiters: { some: { recruiterUserId: userId, endedAt: null } },
    };
    const jobWhere: Prisma.JobWhereInput = { company: { is: companyWhere } };

    const [
      jobs,
      applicationGroups,
      upcomingInterviews,
    ] = await Promise.all([
      options.prisma.job.findMany({
        where: jobWhere,
        select: { id: true, status: true, moderationStatus: true, viewCount: true },
      }),
      options.prisma.application.groupBy({
        by: ['status'],
        where: { job: { is: jobWhere } },
        _count: { _all: true },
      }),
      options.prisma.interview.count({
        where: {
          application: { is: { job: { is: jobWhere } } },
          status: { in: ['PENDING_CONFIRMATION', 'CONFIRMED', 'RESCHEDULE_REQUESTED'] },
          scheduledEnd: { gte: now() },
        },
      }),
    ]);

    const byStatus: Record<string, number> = {
      SUBMITTED: 0,
      REVIEWING: 0,
      INTERVIEW: 0,
      HIRED: 0,
      REJECTED: 0,
      WITHDRAWN: 0,
    };
    let totalApplications = 0;
    for (const group of applicationGroups) {
      byStatus[group.status] = group._count._all;
      totalApplications += group._count._all;
    }

    const totalJobs = jobs.length;
    const activeJobs = jobs.filter((j) => j.status === 'ACTIVE' && j.moderationStatus === 'NORMAL').length;
    const totalViews = jobs.reduce((sum, j) => sum + (j.viewCount ?? 0), 0);

    response.json({
      success: true,
      data: {
        totalJobs,
        activeJobs,
        totalViews,
        totalApplications,
        upcomingInterviews,
        byStatus,
      },
      requestId: requestId(response),
    });
  });

  router.get('/v1/recruiter/candidates', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The database is not configured.');
    const query = z.object({
      q: z.string().trim().max(160).optional(),
      industry: z.string().trim().max(100).optional(),
      location: z.string().trim().max(160).optional(),
      page: z.coerce.number().int().min(1).default(1),
      pageSize: z.coerce.number().int().min(1).max(50).default(20),
    }).parse(request.query);

    const where: Prisma.CandidateProfileWhereInput = {
      isOpenToWork: true,
      user: { is: { status: 'ACTIVE', role: 'CANDIDATE' } },
      ...(query.industry ? { desiredIndustryKey: query.industry } : {}),
      ...(query.location ? { desiredLocation: { contains: query.location, mode: 'insensitive' } } : {}),
      ...(query.q ? {
        OR: [
          { fullName: { contains: query.q, mode: 'insensitive' } },
          { introduction: { contains: query.q, mode: 'insensitive' } },
          { skills: { some: { skill: { is: { name: { contains: query.q, mode: 'insensitive' } } } } } },
        ],
      } : {}),
    };

    const [profiles, total] = await Promise.all([
      options.prisma.candidateProfile.findMany({
        where,
        include: {
          skills: { include: { skill: true }, orderBy: { skill: { normalizedName: 'asc' } } },
        },
        orderBy: [{ updatedAt: 'desc' }, { userId: 'asc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      options.prisma.candidateProfile.count({ where }),
    ]);

    response.json({
      success: true,
      data: profiles.map((p) => ({
        userId: p.userId,
        fullName: p.fullName,
        introduction: p.introduction,
        desiredIndustryKey: p.desiredIndustryKey,
        desiredEducationKey: p.desiredEducationKey,
        desiredLocation: p.desiredLocation,
        desiredJobTypeKey: p.desiredJobTypeKey,
        avatarFileId: p.avatarFileId,
        skills: p.skills.map(({ skill }) => ({ id: skill.id, name: skill.name })),
      })),
      meta: { page: query.page, pageSize: query.pageSize, total },
      requestId: requestId(response),
    });
  });

  router.post('/v1/recruiter/candidates/:candidateUserId/invite', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The database is not configured.');
    const candidateUserId = z.uuid().parse(request.params.candidateUserId);
    const input = z.object({
      jobId: z.uuid(),
      message: z.string().trim().min(1).max(2000),
    }).strict().parse(request.body);
    const recruiterUserId = requireUserId(request);
    const occurredAt = now();

    const result = await options.prisma.$transaction(async (transaction) => {
      const job = await transaction.job.findFirst({
        where: {
          id: input.jobId,
          status: 'ACTIVE',
          moderationStatus: 'NORMAL',
          company: { is: { recruiters: { some: { recruiterUserId, endedAt: null } } } },
        },
        include: { company: { select: { name: true } } },
      });
      if (!job) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The active Job was not found.');

      const candidateUser = await transaction.user.findFirst({
        where: { id: candidateUserId, role: 'CANDIDATE', status: 'ACTIVE' },
        include: { candidateProfile: { select: { isOpenToWork: true } } },
      });
      if (!candidateUser || candidateUser.candidateProfile?.isOpenToWork === false) {
        throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Candidate is not available for invitations.');
      }

      const conversation = await transaction.conversation.upsert({
        where: {
          candidateUserId_jobId: { candidateUserId, jobId: input.jobId },
        },
        create: {
          jobId: input.jobId,
          candidateUserId,
        },
        update: {},
      });

      const chatMessage = await transaction.chatMessage.create({
        data: {
          conversationId: conversation.id,
          senderUserId: recruiterUserId,
          body: input.message,
          clientIdempotencyKey: `invite-${randomUUID()}`,
          createdAt: occurredAt,
        },
      });

      const title = 'Lời mời ứng tuyển mới';
      const body = `${job.company.name} mời bạn trao đổi về vị trí ${job.title}`;
      const notification = await transaction.notification.create({
        data: {
          userId: candidateUserId,
          category: 'CHAT',
          eventKey: 'CANDIDATE_INVITED',
          title,
          body,
          resourceType: 'CONVERSATION',
          resourceId: conversation.id,
          createdAt: occurredAt,
        },
      });
      await transaction.outboxEvent.create({
        data: {
          eventType: 'CANDIDATE_INVITED',
          aggregateType: 'CONVERSATION',
          aggregateId: conversation.id,
          payload: {
            recipientUserId: candidateUserId,
            notificationId: notification.id,
            title,
            body,
            category: 'CHAT',
            targetType: 'CONVERSATION',
            targetId: conversation.id,
          },
          createdAt: occurredAt,
        },
      });

      return { conversationId: conversation.id, messageId: chatMessage.id };
    });

    response.status(201).json({ success: true, data: result, requestId: requestId(response) });
  });

  return router;
}
