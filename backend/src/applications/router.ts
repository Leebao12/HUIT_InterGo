import { Router, type Request, type Response } from 'express';
import { createHash, randomUUID } from 'node:crypto';
import { z } from 'zod';
import type { Prisma, PrismaClient } from '../generated/prisma/client.js';
import { FilePurpose } from '../generated/prisma/enums.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from '../auth/identity-middleware.js';
import type { FirebaseTokenVerifier } from '../auth/types.js';
import { HttpError } from '../shared/http-error.js';
import type { ConfiguredCatalogs } from '../config/env.js';
import { publicJobWhere } from '../jobs/public-job-policy.js';
import type { PrivateObjectStore } from '../files/private-object-store.js';
import { createCandidateProfileSnapshot, generateProfilePdf } from './profile-snapshot.js';

const ApplicationInclude = {
  statusHistory: { orderBy: [{ occurredAt: 'asc' }, { id: 'asc' }] },
  interviews: { include: { evaluation: true }, orderBy: [{ round: 'asc' }, { id: 'asc' }] },
  job: {
    include: {
      company: {
        include: {
          recruiters: { where: { endedAt: null }, select: { recruiterUserId: true } },
        },
      },
    },
  },
  snapshot: { include: { file: true } },
} satisfies Prisma.ApplicationInclude;

type ApplicationWithDetails = Prisma.ApplicationGetPayload<{ include: typeof ApplicationInclude }>;
type ApplicationRepository = Pick<PrismaClient, 'application'>;

const ApplicationStatusSchema = z.enum(['SUBMITTED', 'REVIEWING', 'INTERVIEW', 'HIRED', 'REJECTED', 'WITHDRAWN']);
const WithdrawInput = z.object({
  reasonCode: z.enum(['OTHER_OFFER', 'CHANGE_OF_PLAN', 'PERSONAL_REASON', 'OTHER']),
  reasonDetail: z.string().trim().max(2000).optional(),
}).strict().superRefine((value, context) => {
  if (value.reasonCode === 'OTHER' && !value.reasonDetail) {
    context.addIssue({ code: 'custom', path: ['reasonDetail'], message: 'reasonDetail is required when reasonCode is OTHER.' });
  }
});

const ProcessInput = z.object({
  status: z.enum(['HIRED', 'REJECTED']),
  reasonCode: z.enum(['REQUIREMENTS_MISMATCH', 'POSITION_FILLED', 'OTHER']).optional(),
  reasonDetail: z.string().trim().max(2000).optional(),
}).strict().superRefine((value, context) => {
  if (value.status === 'REJECTED' && !value.reasonCode) {
    context.addIssue({ code: 'custom', path: ['reasonCode'], message: 'reasonCode is required when rejecting an Application.' });
  }
  if (value.reasonCode === 'OTHER' && !value.reasonDetail) {
    context.addIssue({ code: 'custom', path: ['reasonDetail'], message: 'reasonDetail is required when reasonCode is OTHER.' });
  }
  if (value.status === 'HIRED' && (value.reasonCode !== undefined || value.reasonDetail !== undefined)) {
    context.addIssue({ code: 'custom', path: ['reasonCode'], message: 'A hire transition does not accept a rejection reason.' });
  }
});

const ScreeningAnswerInput = z.object({
  questionId: z.string().trim().min(1).max(64),
  question: z.string().trim().min(1).max(500).optional(),
  answer: z.string().trim().max(2000),
}).strict();

const ApplyInput = z.object({
  documentSource: z.enum(['PRIMARY_CV', 'ELECTRONIC_PROFILE']),
  shareConsentAccepted: z.boolean().optional(),
  screeningAnswers: z.array(ScreeningAnswerInput).max(5).optional(),
}).strict();

const IdempotencyKey = z.string().trim().min(16).max(128);

const PageQuery = z.object({
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(100).default(20),
  status: ApplicationStatusSchema.optional(),
  jobId: z.uuid().optional(),
});

function requestId(response: Response): string {
  return String(response.getHeader('X-Request-Id') ?? 'unknown');
}

function requireUserId(request: Request): string {
  const user = request.authenticatedUser;
  if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
  return user.id;
}

function recruiterOwnedWhere(applicationId: string, recruiterUserId: string): Prisma.ApplicationWhereInput {
  return {
    id: applicationId,
    job: { is: { company: { is: { recruiters: { some: { recruiterUserId, endedAt: null } } } } } },
  };
}

function mapApplication(application: ApplicationWithDetails) {
  return {
    id: application.id,
    candidateUserId: application.candidateUserId,
    jobId: application.jobId,
    jobTitle: application.job.title,
    companyName: application.job.company.name,
    status: application.status,
    submittedAt: application.submittedAt,
    reasonCode: application.terminalReasonCode,
    reasonDetail: application.terminalReasonDetail,
    screeningAnswers: Array.isArray((application as { screeningAnswers?: unknown }).screeningAnswers)
      ? (application as { screeningAnswers: unknown[] }).screeningAnswers
      : [],
    statusHistory: application.statusHistory.map((item) => ({
      fromStatus: item.fromStatus,
      toStatus: item.toStatus,
      actorType: item.actorType,
      actorUserId: item.actorUserId,
      reasonCode: item.reasonCode,
      occurredAt: item.occurredAt,
    })),
  };
}

function mapSnapshot(application: ApplicationWithDetails) {
  const snapshot = application.snapshot;
  if (!snapshot) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Application snapshot was not found.');
  return {
    id: snapshot.id,
    applicationId: snapshot.applicationId,
    source: snapshot.source,
    profile: snapshot.profileSnapshot,
    contentHash: snapshot.contentSha256,
    capturedAt: snapshot.createdAt,
    document: {
      id: snapshot.file.id,
      purpose: snapshot.file.purpose,
      mediaType: snapshot.file.mediaType,
      sizeBytes: Number(snapshot.file.byteSize),
      createdAt: snapshot.file.createdAt,
    },
  };
}

function addPagination(page: number, pageSize: number, total: number) {
  return { page, pageSize, total };
}

function adminReason(request: Request): string {
  const reason = z.string().trim().min(1).max(500).safeParse(request.query.reason);
  if (!reason.success) throw new HttpError(400, 'VALIDATION_ERROR', 'A support reason is required for this Admin read.', { field: 'reason' });
  return reason.data;
}

async function writeAdminReadAudit(
  prisma: PrismaClient,
  request: Request,
  response: Response,
  applicationId: string,
  reason: string,
): Promise<void> {
  await prisma.auditLog.create({
    data: {
      actorUserId: requireUserId(request),
      action: 'ADMIN_READ_APPLICATION',
      resourceType: 'APPLICATION',
      resourceId: applicationId,
      reason,
      requestId: requestId(response),
    },
  });
}

async function createStatusEffects(
  transaction: Prisma.TransactionClient,
  application: ApplicationWithDetails,
  input: { fromStatus: ApplicationWithDetails['status']; toStatus: ApplicationWithDetails['status']; actorUserId: string; reasonCode?: string; reasonDetail?: string; recipientUserId: string },
): Promise<void> {
  await transaction.applicationStatusHistory.create({
    data: {
      applicationId: application.id,
      fromStatus: input.fromStatus,
      toStatus: input.toStatus,
      actorType: 'USER',
      actorUserId: input.actorUserId,
      reasonCode: input.reasonCode ?? null,
      reasonDetail: input.reasonDetail ?? null,
    },
  });
  const eventKey = `APPLICATION_${input.toStatus}`;
  const title = input.toStatus === 'REVIEWING'
    ? 'Hồ sơ đang được xem xét'
    : input.toStatus === 'WITHDRAWN'
      ? 'Ứng viên đã rút hồ sơ'
      : input.toStatus === 'HIRED'
        ? 'Ứng viên đã được tuyển'
        : 'Hồ sơ đã được cập nhật';
  await transaction.notification.create({
    data: {
      userId: input.recipientUserId,
      category: 'APPLICATION',
      eventKey,
      title,
      body: `Trạng thái hồ sơ ứng tuyển đã chuyển sang ${input.toStatus}.`,
      resourceType: 'APPLICATION',
      resourceId: application.id,
    },
  });
  await transaction.outboxEvent.create({
    data: {
      eventType: 'APPLICATION_STATUS_CHANGED',
      aggregateType: 'APPLICATION',
      aggregateId: application.id,
      payload: {
        applicationId: application.id,
        recipientUserId: input.recipientUserId,
        category: 'APPLICATION',
        eventKey,
      },
    },
  });
}

export function createApplicationsRouter(options: {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  objectStore: PrivateObjectStore | undefined;
  catalogs: ConfiguredCatalogs;
  cvMaxBytes: number;
  applicationConsent: {
    mode: 'REQUIRED' | 'NOT_REQUIRED';
    textVersion: string | undefined;
    source: 'environment' | 'development-default' | 'unconfigured';
  };
  idempotencyTtlSeconds: number;
  allowHiddenRecruiterMutations?: boolean;
  now?: () => Date;
}): Router {
  const router = Router();
  const identity = createIdentityMiddleware(options.identityVerifier);
  const account = createAccountMiddleware(options.prisma);
  const candidateOrRecruiter = allowRoles('CANDIDATE', 'RECRUITER');
  const candidate = allowRoles('CANDIDATE');
  const recruiter = allowRoles('RECRUITER');
  const readApplication = allowRoles('CANDIDATE', 'RECRUITER', 'ADMIN');

  router.post('/v1/jobs/:jobId/applications', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Application database is not configured.');
    if (!options.objectStore) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Private file storage is not configured.');
    const jobId = z.uuid().parse(request.params.jobId);
    const input = ApplyInput.parse(request.body);
    const key = IdempotencyKey.parse(request.header('Idempotency-Key'));
    const candidateUserId = requireUserId(request);
    const now = (options.now ?? (() => new Date()))();
    const operation = 'POST:/v1/jobs/{jobId}/applications';
    const requestHash = createHash('sha256').update(JSON.stringify({ jobId, ...input })).digest('hex');

    const priorKey = await options.prisma.idempotencyRecord.findUnique({
      where: { actorUserId_operation_key: { actorUserId: candidateUserId, operation, key } },
    });
    if (priorKey && priorKey.expiresAt > now) {
      if (priorKey.requestHash !== requestHash) {
        throw new HttpError(400, 'IDEMPOTENCY_KEY_REUSED', 'The Idempotency-Key was already used with a different request.');
      }
      if (priorKey.responseStatus !== 201 || priorKey.responseBody === null) {
        throw new HttpError(409, 'RESOURCE_CONFLICT', 'The prior idempotent request has no replayable response yet.');
      }
      response.status(priorKey.responseStatus).json({
        success: true,
        data: priorKey.responseBody,
        requestId: requestId(response),
      });
      return;
    }
    if (priorKey) await options.prisma.idempotencyRecord.delete({ where: { id: priorKey.id } });

    if (options.applicationConsent.mode === 'REQUIRED' && input.shareConsentAccepted !== true) {
      throw new HttpError(422, 'APPLICATION_CONSENT_REQUIRED', 'Consent to share the selected profile and document is required for this configured environment.');
    }
    if (options.applicationConsent.mode === 'REQUIRED' && !options.applicationConsent.textVersion) {
      throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The configured Application consent text version is missing.');
    }

    const existingApplication = await options.prisma.application.findUnique({
      where: { candidateUserId_jobId: { candidateUserId, jobId } },
      select: { id: true },
    });
    if (existingApplication) {
      throw new HttpError(409, 'APPLICATION_ALREADY_EXISTS', 'A Candidate can submit only one Application for this Job.');
    }

    const job = await options.prisma.job.findFirst({
      where: { AND: [{ id: jobId }, publicJobWhere(now, options.catalogs)] },
      select: {
        id: true,
        companyId: true,
        screeningQuestions: true,
        company: {
          select: {
            recruiters: {
              where: { endedAt: null, recruiter: { status: 'ACTIVE' } },
              select: { recruiterUserId: true },
            },
          },
        },
      },
    });
    const recruiterUserId = job?.company.recruiters[0]?.recruiterUserId;
    if (!job || !recruiterUserId) {
      throw new HttpError(409, 'JOB_NOT_ACCEPTING_APPLICATIONS', 'The Job is not currently accepting Applications.');
    }

    const jobQuestions = Array.isArray(job.screeningQuestions)
      ? (job.screeningQuestions as Array<{ id?: string; question?: string; required?: boolean }>)
      : [];
    const providedAnswers = input.screeningAnswers ?? [];
    for (const q of jobQuestions) {
      if (q.required) {
        const match = providedAnswers.find((a) => a.questionId === q.id && a.answer.trim().length > 0);
        if (!match) {
          throw new HttpError(400, 'VALIDATION_ERROR', `Required screening question "${q.question ?? q.id}" must be answered.`, {
            field: 'screeningAnswers',
            questionId: q.id,
          });
        }
      }
    }
    const normalizedAnswers = providedAnswers.map((a) => {
      const q = jobQuestions.find((item) => item.id === a.questionId);
      return {
        questionId: a.questionId,
        question: a.question ?? q?.question ?? a.questionId,
        answer: a.answer.trim(),
      };
    });

    const profile = await options.prisma.candidateProfile.findUnique({
      where: { userId: candidateUserId },
      include: {
        educations: { orderBy: [{ startDate: 'desc' }, { id: 'asc' }] },
        experiences: { orderBy: [{ startDate: 'desc' }, { id: 'asc' }] },
        skills: { include: { skill: true }, orderBy: { skill: { normalizedName: 'asc' } } },
        personalLinks: { orderBy: [{ label: 'asc' }, { id: 'asc' }] },
        primaryCvFile: true,
      },
    });
    if (!profile) throw new HttpError(409, 'BUSINESS_RULE_VIOLATION', 'A Candidate profile is required to apply.');

    const profileSnapshot = createCandidateProfileSnapshot(profile, request.authenticatedUser!.email, now);
    const applicationId = randomUUID();
    const objectPath = `private/users/${candidateUserId}/application-snapshots/${applicationId}.pdf`;
    let pdf: Buffer;
    let contentSha256: string;
    if (input.documentSource === 'PRIMARY_CV') {
      const source = profile.primaryCvFile;
      if (!source || source.purpose !== FilePurpose.CANDIDATE_CV || source.mediaType !== 'application/pdf') {
        throw new HttpError(409, 'FILE_STATE_INVALID', 'A private primary CV PDF is required for this document source.');
      }
      if (Number(source.byteSize) > options.cvMaxBytes) {
        throw new HttpError(409, 'FILE_STATE_INVALID', 'The primary CV exceeds the configured file limit.');
      }
      contentSha256 = source.sha256;
      await options.objectStore.copy(source.objectPath, objectPath);
    } else {
      pdf = await generateProfilePdf(profileSnapshot);
      contentSha256 = createHash('sha256').update(pdf).digest('hex');
      await options.objectStore.save(objectPath, pdf, 'application/pdf');
    }

    try {
      const created = await options.prisma.$transaction(async (transaction) => {
        await transaction.$queryRaw`SELECT id FROM users WHERE id = ${candidateUserId}::uuid FOR SHARE`;
        const currentCandidate = await transaction.user.findUnique({
          where: { id: candidateUserId },
          select: { role: true, status: true },
        });
        if (!currentCandidate || currentCandidate.role !== 'CANDIDATE' || currentCandidate.status !== 'ACTIVE') {
          throw new HttpError(403, currentCandidate?.status === 'LOCKED' ? 'ACCOUNT_LOCKED' : 'ACCOUNT_DISABLED', 'The Candidate account is not active.');
        }
        await transaction.$queryRaw`SELECT id FROM jobs WHERE id = ${jobId}::uuid FOR SHARE`;
        await transaction.$queryRaw`SELECT id FROM recruiter_companies WHERE company_id = ${job.companyId}::uuid AND ended_at IS NULL FOR SHARE`;
        const currentJob = await transaction.job.findFirst({
          where: { AND: [{ id: jobId }, publicJobWhere((options.now ?? (() => new Date()))(), options.catalogs)] },
          select: {
            companyId: true,
            company: {
              select: {
                recruiters: {
                  where: { endedAt: null, recruiter: { status: 'ACTIVE' } },
                  select: { recruiterUserId: true },
                },
              },
            },
          },
        });
        const currentRecruiterUserId = currentJob?.company.recruiters[0]?.recruiterUserId;
        if (!currentJob || !currentRecruiterUserId) {
          throw new HttpError(409, 'JOB_NOT_ACCEPTING_APPLICATIONS', 'The Job is not currently accepting Applications.');
        }
        await transaction.$queryRaw`SELECT id FROM users WHERE id = ${currentRecruiterUserId}::uuid FOR SHARE`;
        const currentRecruiter = await transaction.user.findUnique({
          where: { id: currentRecruiterUserId },
          select: { role: true, status: true },
        });
        if (!currentRecruiter || currentRecruiter.role !== 'RECRUITER' || currentRecruiter.status !== 'ACTIVE') {
          throw new HttpError(409, 'JOB_NOT_ACCEPTING_APPLICATIONS', 'The Job is not currently accepting Applications.');
        }
        await transaction.$queryRaw`
          SELECT pg_advisory_xact_lock(hashtextextended(${`candidate-job:${candidateUserId}:${jobId}`}, 0))::text AS lock_acquired
        `;
        const application = await transaction.application.create({
          data: {
            id: applicationId,
            candidateUserId,
            jobId,
            status: 'SUBMITTED',
            idempotencyKey: key,
            ...(normalizedAnswers.length > 0 ? { screeningAnswers: normalizedAnswers } : {}),
            statusHistory: {
              create: {
                fromStatus: null,
                toStatus: 'SUBMITTED',
                actorType: 'USER',
                actorUserId: candidateUserId,
              },
            },
            snapshot: {
              create: {
                source: input.documentSource,
                profileSnapshot: profileSnapshot as unknown as Prisma.InputJsonValue,
                contentSha256,
                file: {
                  create: {
                    ownerUserId: candidateUserId,
                    purpose: FilePurpose.APPLICATION_SNAPSHOT,
                    objectPath,
                    mediaType: 'application/pdf',
                    byteSize: BigInt(input.documentSource === 'PRIMARY_CV' ? Number(profile.primaryCvFile!.byteSize) : pdf!.byteLength),
                    sha256: contentSha256,
                  },
                },
              },
            },
            ...(options.applicationConsent.mode === 'REQUIRED'
              ? {
                consent: {
                  create: {
                    textVersion: options.applicationConsent.textVersion!,
                    actorUserId: candidateUserId,
                    companyId: currentJob.companyId,
                  },
                },
              }
              : {}),
          },
          include: ApplicationInclude,
        });
        await transaction.conversation.updateMany({
          where: { candidateUserId, jobId, applicationId: null },
          data: { applicationId: application.id },
        });
        await transaction.notification.create({
          data: {
            userId: currentRecruiterUserId,
            category: 'APPLICATION',
            eventKey: 'APPLICATION_SUBMITTED',
            title: 'Ứng viên mới ứng tuyển',
            body: 'Công việc của bạn vừa nhận được một hồ sơ ứng tuyển.',
            resourceType: 'APPLICATION',
            resourceId: applicationId,
          },
        });
        await transaction.outboxEvent.create({
          data: {
            eventType: 'APPLICATION_SUBMITTED',
            aggregateType: 'APPLICATION',
            aggregateId: applicationId,
            payload: { applicationId, recipientUserId: currentRecruiterUserId, category: 'APPLICATION', eventKey: 'APPLICATION_SUBMITTED' },
          },
        });
        const data = JSON.parse(JSON.stringify(mapApplication(application))) as Prisma.InputJsonValue;
        await transaction.idempotencyRecord.create({
          data: {
            actorUserId: candidateUserId,
            operation,
            key,
            requestHash,
            responseStatus: 201,
            responseBody: data,
            expiresAt: new Date(now.getTime() + options.idempotencyTtlSeconds * 1000),
          },
        });
        return application;
      });
      response.status(201).json({ success: true, data: mapApplication(created), requestId: requestId(response) });
    } catch (error) {
      await options.objectStore.delete(objectPath).catch(() => undefined);
      if (typeof error === 'object' && error !== null && 'code' in error && error.code === 'P2002') {
        throw new HttpError(409, 'APPLICATION_ALREADY_EXISTS', 'A Candidate can submit only one Application for this Job.');
      }
      throw error;
    }
  });

  router.get('/v1/applications', identity, account, candidateOrRecruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Application database is not configured.');
    const query = PageQuery.parse(request.query);
    const user = request.authenticatedUser!;
    if (user.role === 'CANDIDATE' && query.jobId) {
      throw new HttpError(400, 'VALIDATION_ERROR', 'jobId is a Recruiter-only Application filter.', { field: 'jobId' });
    }
    const where: Prisma.ApplicationWhereInput = user.role === 'CANDIDATE'
      ? { candidateUserId: user.id, ...(query.status ? { status: query.status } : {}) }
      : {
        job: {
          is: {
            company: { is: { recruiters: { some: { recruiterUserId: user.id, endedAt: null } } } },
            ...(query.jobId ? { id: query.jobId } : {}),
          },
        },
        ...(query.status ? { status: query.status } : {}),
      };
    const [applications, total] = await Promise.all([
      options.prisma.application.findMany({
        where,
        include: ApplicationInclude,
        orderBy: [{ submittedAt: 'desc' }, { id: 'desc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      options.prisma.application.count({ where }),
    ]);
    response.json({
      success: true,
      data: applications.map(mapApplication),
      meta: addPagination(query.page, query.pageSize, total),
      requestId: requestId(response),
    });
  });

  router.get('/v1/applications/:applicationId', identity, account, readApplication, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Application database is not configured.');
    const applicationId = z.uuid().parse(request.params.applicationId);
    const user = request.authenticatedUser!;
    const where = user.role === 'CANDIDATE'
      ? { id: applicationId, candidateUserId: user.id }
      : user.role === 'RECRUITER'
        ? recruiterOwnedWhere(applicationId, user.id)
        : { id: applicationId };
    const application = await options.prisma.application.findFirst({ where, include: ApplicationInclude });
    if (!application) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Application was not found.');
    if (user.role === 'ADMIN') {
      await writeAdminReadAudit(options.prisma, request, response, applicationId, adminReason(request));
    }
    response.json({ success: true, data: mapApplication(application), requestId: requestId(response) });
  });

  router.post('/v1/applications/:applicationId/open', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Application database is not configured.');
    const applicationId = z.uuid().parse(request.params.applicationId);
    const userId = requireUserId(request);
    const updated = await options.prisma.$transaction(async (transaction) => {
      const application = await transaction.application.findFirst({
        where: recruiterOwnedWhere(applicationId, userId),
        include: ApplicationInclude,
      });
      if (!application) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Application was not found.');
      if (application.status !== 'SUBMITTED') return application;
      if (application.job.moderationStatus === 'HIDDEN' && !options.allowHiddenRecruiterMutations) {
        throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'Recruiter processing is disabled for an Application on a hidden Job.', { openItem: 'BIZ-11' });
      }
      const result = await transaction.application.updateMany({
        where: {
          ...recruiterOwnedWhere(applicationId, userId),
          status: 'SUBMITTED',
          ...(!options.allowHiddenRecruiterMutations
            ? { job: { is: { moderationStatus: { not: 'HIDDEN' }, company: { is: { recruiters: { some: { recruiterUserId: userId, endedAt: null } } } } } } }
            : {}),
        },
        data: { status: 'REVIEWING' },
      });
      if (result.count !== 1) {
        const latest = await transaction.application.findUnique({ where: { id: applicationId }, include: ApplicationInclude });
        if (!latest) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Application was not found.');
        return latest;
      }
      const recruiterUserId = application.job.company.recruiters[0]?.recruiterUserId;
      if (!recruiterUserId) throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'The Company has no current Recruiter.');
      await createStatusEffects(transaction, application, {
        fromStatus: 'SUBMITTED', toStatus: 'REVIEWING', actorUserId: userId, recipientUserId: application.candidateUserId,
      });
      const latest = await transaction.application.findUnique({ where: { id: applicationId }, include: ApplicationInclude });
      if (!latest) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Application was not found.');
      return latest;
    });
    response.json({ success: true, data: mapApplication(updated), requestId: requestId(response) });
  });

  router.post('/v1/applications/:applicationId/withdraw', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Application database is not configured.');
    const applicationId = z.uuid().parse(request.params.applicationId);
    const input = WithdrawInput.parse(request.body);
    const userId = requireUserId(request);
    const updated = await options.prisma.$transaction(async (transaction) => {
      const application = await transaction.application.findFirst({
        where: { id: applicationId, candidateUserId: userId },
        include: ApplicationInclude,
      });
      if (!application) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Application was not found.');
      if (application.status !== 'SUBMITTED' && application.status !== 'REVIEWING') {
        throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'Only a SUBMITTED or REVIEWING Application can be withdrawn.', { status: application.status });
      }
      const result = await transaction.application.updateMany({
        where: { id: applicationId, candidateUserId: userId, status: application.status },
        data: {
          status: 'WITHDRAWN',
          terminalReasonCode: input.reasonCode,
          terminalReasonDetail: input.reasonDetail ?? null,
        },
      });
      if (result.count !== 1) throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'The Application changed before it could be withdrawn.');
      const recruiterUserId = application.job.company.recruiters[0]?.recruiterUserId;
      if (!recruiterUserId) throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'The Company has no current Recruiter.');
      await createStatusEffects(transaction, application, {
        fromStatus: application.status,
        toStatus: 'WITHDRAWN',
        actorUserId: userId,
        reasonCode: input.reasonCode,
        ...(input.reasonDetail ? { reasonDetail: input.reasonDetail } : {}),
        recipientUserId: recruiterUserId,
      });
      const latest = await transaction.application.findUnique({ where: { id: applicationId }, include: ApplicationInclude });
      if (!latest) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Application was not found.');
      return latest;
    });
    response.json({ success: true, data: mapApplication(updated), requestId: requestId(response) });
  });

  router.patch('/v1/applications/:applicationId', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Application database is not configured.');
    const applicationId = z.uuid().parse(request.params.applicationId);
    const input = ProcessInput.parse(request.body);
    const userId = requireUserId(request);
    const updated = await options.prisma.$transaction(async (transaction) => {
      const application = await transaction.application.findFirst({
        where: recruiterOwnedWhere(applicationId, userId),
        include: ApplicationInclude,
      });
      if (!application) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Application was not found.');
      if (application.status !== 'REVIEWING') {
        throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'Only a REVIEWING Application can be finalized.', { status: application.status });
      }
      if (application.job.moderationStatus === 'HIDDEN' && !options.allowHiddenRecruiterMutations) {
        throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'Recruiter processing is disabled for an Application on a hidden Job.', { openItem: 'BIZ-11' });
      }
      const missingEvaluation = application.interviews.some(
        (interview) => interview.status === 'COMPLETED' && interview.evaluation === null,
      );
      if (missingEvaluation) {
        throw new HttpError(409, 'EVALUATION_REQUIRED', 'Every completed Interview must have a submitted Evaluation before final processing.');
      }
      const result = await transaction.application.updateMany({
        where: {
          ...recruiterOwnedWhere(applicationId, userId),
          status: 'REVIEWING',
          ...(!options.allowHiddenRecruiterMutations
            ? { job: { is: { moderationStatus: { not: 'HIDDEN' }, company: { is: { recruiters: { some: { recruiterUserId: userId, endedAt: null } } } } } } }
            : {}),
        },
        data: {
          status: input.status,
          terminalReasonCode: input.reasonCode ?? null,
          terminalReasonDetail: input.reasonDetail ?? null,
        },
      });
      if (result.count !== 1) throw new HttpError(409, 'APPLICATION_STATE_INVALID', 'The Application changed before it could be finalized.');
      await createStatusEffects(transaction, application, {
        fromStatus: 'REVIEWING',
        toStatus: input.status,
        actorUserId: userId,
        ...(input.reasonCode ? { reasonCode: input.reasonCode } : {}),
        ...(input.reasonDetail ? { reasonDetail: input.reasonDetail } : {}),
        recipientUserId: application.candidateUserId,
      });
      const latest = await transaction.application.findUnique({ where: { id: applicationId }, include: ApplicationInclude });
      if (!latest) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Application was not found.');
      return latest;
    });
    response.json({ success: true, data: mapApplication(updated), requestId: requestId(response) });
  });

  router.get('/v1/applications/:applicationId/snapshot', identity, account, readApplication, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Application database is not configured.');
    const applicationId = z.uuid().parse(request.params.applicationId);
    const user = request.authenticatedUser!;
    const where = user.role === 'CANDIDATE'
      ? { id: applicationId, candidateUserId: user.id }
      : user.role === 'RECRUITER'
        ? recruiterOwnedWhere(applicationId, user.id)
        : { id: applicationId };
    const application = await options.prisma.application.findFirst({ where, include: ApplicationInclude });
    if (!application) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Application was not found.');
    if (user.role === 'ADMIN') {
      await writeAdminReadAudit(options.prisma, request, response, applicationId, adminReason(request));
    }
    response.json({ success: true, data: mapSnapshot(application), requestId: requestId(response) });
  });

  return router;
}
