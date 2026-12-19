import { Router, type Request, type Response } from 'express';
import { z } from 'zod';
import type { Prisma, PrismaClient } from '../generated/prisma/client.js';
import { AdminPermissionCode, UserRole } from '../generated/prisma/enums.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from '../auth/identity-middleware.js';
import type { AuthenticatedUser, FirebaseTokenVerifier } from '../auth/types.js';
import { HttpError } from '../shared/http-error.js';

const AdminReportInclude = {
  job: {
    select: {
      id: true,
      title: true,
      companyId: true,
      moderationStatus: true,
      company: {
        include: {
          recruiters: {
            where: { endedAt: null },
            include: { recruiter: { select: { id: true, firebaseUid: true, status: true } } },
          },
        },
      },
    },
  },
  evidence: { include: { file: true }, orderBy: { createdAt: 'asc' } },
  actions: { orderBy: { createdAt: 'asc' } },
} satisfies Prisma.JobReportInclude;

type AdminReport = Prisma.JobReportGetPayload<{ include: typeof AdminReportInclude }>;

const PageQuery = z.object({
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(100).default(20),
}).strict();
const DirectoryQuery = PageQuery.extend({
  q: z.string().trim().max(200).optional(),
}).strict();
const ReportIdParam = z.object({ reportId: z.uuid() }).strict();
const ModerationInput = z.object({
  status: z.enum(['NORMAL', 'HIDDEN']),
  reasonCode: z.enum(['MISLEADING', 'FRAUD', 'POLICY_VIOLATION', 'OTHER']),
  reason: z.string().trim().min(1).max(2_000),
}).strict();
const ResolveReportInput = z.object({
  moderationReason: z.enum(['MISLEADING', 'FRAUD', 'POLICY_VIOLATION', 'OTHER']),
  moderationReasonDetail: z.string().trim().max(2_000).optional(),
  actions: z.array(z.enum(['WARNING', 'HIDE_JOB', 'LOCK_RECRUITER'])).min(1).refine((items) => new Set(items).size === items.length),
  publishedReason: z.string().trim().min(1).max(2_000),
}).strict();
const DismissReportInput = z.object({ reason: z.string().trim().min(1).max(2_000) }).strict();

function requestId(response: Response): string {
  return String(response.getHeader('X-Request-Id') ?? 'unknown');
}

function adminActor(request: Request): AuthenticatedUser {
  const actor = request.authenticatedUser;
  if (!actor) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
  return actor;
}

function mapMyReport(report: AdminReport) {
  return {
    id: report.id,
    jobId: report.jobId,
    reasonCode: report.reason,
    description: report.description,
    status: report.status,
    publishedReason: report.resolutionReason,
    submittedAt: report.createdAt,
  };
}

function mapAdminReport(report: AdminReport) {
  return {
    ...mapMyReport(report),
    reporterUserId: report.candidateUserId,
    evidence: report.evidence.map(({ file }) => ({
      id: file.id,
      purpose: file.purpose,
      mediaType: file.mediaType,
      sizeBytes: Number(file.byteSize),
      createdAt: file.createdAt,
    })),
    resolutionActions: report.actions.map(({ action }) => action),
  };
}

async function requireCapability(prisma: PrismaClient, actor: AuthenticatedUser, capability: AdminPermissionCode): Promise<void> {
  const grant = await prisma.adminPermission.findFirst({
    where: { adminUserId: actor.id, code: capability, revokedAt: null },
    select: { id: true },
  });
  if (!grant) throw new HttpError(403, 'FORBIDDEN', `The ${capability} capability is required.`);
}

export interface AdminRouterOptions {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  revokeRefreshTokens?: (firebaseUid: string) => Promise<void>;
  disconnectUserSockets?: (userId: string) => void;
  now?: () => Date;
}

export function createAdminRouter(options: AdminRouterOptions): Router {
  const router = Router();
  const identity = createIdentityMiddleware(options.identityVerifier);
  const account = createAccountMiddleware(options.prisma);
  const admin = allowRoles('ADMIN');
  const now = options.now ?? (() => new Date());

  router.get('/v1/admin/companies', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Admin database is not configured.');
    const query = DirectoryQuery.extend({
      verificationStatus: z.enum(['UNVERIFIED', 'PENDING', 'VERIFIED', 'REJECTED']).optional(),
    }).parse(request.query);
    const where: Prisma.CompanyWhereInput = {
      ...(query.q ? { name: { contains: query.q, mode: 'insensitive' } } : {}),
      ...(query.verificationStatus ? { verificationStatus: query.verificationStatus } : {}),
    };
    const [companies, total] = await Promise.all([
      options.prisma.company.findMany({
        where,
        orderBy: [{ name: 'asc' }, { id: 'asc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
        include: {
          recruiters: {
            where: { endedAt: null },
            include: {
              recruiter: { select: { id: true, displayName: true, email: true, status: true } },
            },
          },
          _count: { select: { jobs: true } },
        },
      }),
      options.prisma.company.count({ where }),
    ]);
    const items = companies.map((company) => {
      const currentLink = company.recruiters.length === 1 ? company.recruiters[0] : undefined;
      return {
        id: company.id,
        name: company.name,
        industryKey: company.industryKey,
        address: company.address,
        taxCode: company.taxCode,
        verificationStatus: company.verificationStatus,
        verificationNote: company.verificationNote,
        verifiedAt: company.verifiedAt,
        updatedAt: company.updatedAt,
        jobCount: company._count.jobs,
        currentRecruiter: currentLink?.recruiter ?? null,
      };
    });
    response.json({ success: true, data: items, meta: { page: query.page, pageSize: query.pageSize, total }, requestId: requestId(response) });
  });

  router.get('/v1/admin/recruiters', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Admin database is not configured.');
    const query = DirectoryQuery.parse(request.query);
    const where: Prisma.UserWhereInput = {
      role: UserRole.RECRUITER,
      ...(query.q ? {
        OR: [
          { displayName: { contains: query.q, mode: 'insensitive' } },
          { email: { contains: query.q, mode: 'insensitive' } },
        ],
      } : {}),
    };
    const [users, total] = await Promise.all([
      options.prisma.user.findMany({
        where,
        orderBy: [{ displayName: 'asc' }, { id: 'asc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
        select: { id: true, displayName: true, email: true, status: true },
      }),
      options.prisma.user.count({ where }),
    ]);
    response.json({ success: true, data: users, meta: { page: query.page, pageSize: query.pageSize, total }, requestId: requestId(response) });
  });

  router.get('/v1/admin/users', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Admin database is not configured.');
    const actor = adminActor(request);
    await requireCapability(options.prisma, actor, AdminPermissionCode.CAN_CREATE_ADMIN);
    const query = DirectoryQuery.parse(request.query);
    const where: Prisma.UserWhereInput = {
      role: UserRole.ADMIN,
      ...(query.q ? {
        OR: [
          { displayName: { contains: query.q, mode: 'insensitive' } },
          { email: { contains: query.q, mode: 'insensitive' } },
        ],
      } : {}),
    };
    const [users, total] = await Promise.all([
      options.prisma.user.findMany({
        where,
        orderBy: [{ displayName: 'asc' }, { id: 'asc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
        select: {
          id: true,
          displayName: true,
          email: true,
          status: true,
          adminPermissions: {
            where: {
              code: { in: [AdminPermissionCode.CAN_CREATE_ADMIN, AdminPermissionCode.CAN_READ_CASE_CHAT] },
              revokedAt: null,
            },
            select: { code: true },
          },
        },
      }),
      options.prisma.user.count({ where }),
    ]);
    const items = users.map(({ adminPermissions, ...user }) => ({
      ...user,
      canCreateAdmin: adminPermissions.some((permission) => permission.code === AdminPermissionCode.CAN_CREATE_ADMIN),
      canReadCaseChat: adminPermissions.some((permission) => permission.code === AdminPermissionCode.CAN_READ_CASE_CHAT),
    }));
    response.json({ success: true, data: items, meta: { page: query.page, pageSize: query.pageSize, total }, requestId: requestId(response) });
  });

  router.patch('/v1/admin/jobs/:jobId/moderation', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Admin database is not configured.');
    const jobId = z.uuid().parse(request.params.jobId);
    const input = ModerationInput.parse(request.body);
    const actor = adminActor(request);
    const result = await options.prisma.$transaction(async (transaction) => {
      const job = await transaction.job.findUnique({ where: { id: jobId }, select: { id: true, moderationStatus: true } });
      if (!job) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job was not found.');
      if (job.moderationStatus === input.status) return { changed: false, status: job.moderationStatus };
      const audit = await transaction.auditLog.create({
        data: {
          actorUserId: actor.id,
          action: 'JOB_MODERATION_CHANGED',
          resourceType: 'JOB',
          resourceId: jobId,
          reason: input.reason,
          requestId: requestId(response),
          metadata: { fromStatus: job.moderationStatus, toStatus: input.status, reasonCode: input.reasonCode },
        },
      });
      const updated = await transaction.job.updateMany({ where: { id: jobId, moderationStatus: job.moderationStatus }, data: { moderationStatus: input.status } });
      if (updated.count !== 1) throw new HttpError(409, 'JOB_STATE_INVALID', 'The Job moderation state changed before this action completed.');
      await transaction.jobModerationHistory.create({
        data: {
          jobId,
          fromStatus: job.moderationStatus,
          toStatus: input.status,
          reason: input.reasonCode,
          detail: input.reason,
          actorAdminId: actor.id,
          auditLogId: audit.id,
          occurredAt: now(),
        },
      });
      return { changed: true, status: input.status };
    });
    response.json({ success: true, data: { jobId, moderationStatus: result.status, changed: result.changed }, requestId: requestId(response) });
  });

  router.post('/v1/admin/companies/:companyId/transfer', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Admin database is not configured.');
    const companyId = z.uuid().parse(request.params.companyId);
    const input = z.object({ newRecruiterUserId: z.uuid(), reason: z.string().trim().min(1).max(2_000) }).strict().parse(request.body);
    const actor = adminActor(request);
    const result = await options.prisma.$transaction(async (transaction) => {
      const company = await transaction.company.findUnique({
        where: { id: companyId },
        include: { recruiters: { where: { endedAt: null }, select: { id: true, recruiterUserId: true } } },
      });
      if (!company || company.recruiters.length !== 1) {
        throw new HttpError(409, 'COMPANY_TRANSFER_CONFLICT', 'The Company must have exactly one current Recruiter owner before transfer.');
      }
      const target = await transaction.user.findUnique({ where: { id: input.newRecruiterUserId }, select: { id: true, role: true, status: true } });
      if (!target || target.role !== UserRole.RECRUITER || target.status !== 'ACTIVE' || target.id === company.recruiters[0]!.recruiterUserId) {
        throw new HttpError(409, 'COMPANY_TRANSFER_CONFLICT', 'The new Company owner must be a different active Recruiter.');
      }
      const audit = await transaction.auditLog.create({
        data: {
          actorUserId: actor.id,
          action: 'COMPANY_OWNERSHIP_TRANSFERRED',
          resourceType: 'COMPANY',
          resourceId: companyId,
          reason: input.reason,
          requestId: requestId(response),
          metadata: { fromRecruiterUserId: company.recruiters[0]!.recruiterUserId, toRecruiterUserId: target.id },
        },
      });
      const ended = await transaction.recruiterCompany.updateMany({
        where: { id: company.recruiters[0]!.id, endedAt: null },
        data: { endedAt: now(), transferAuditLogId: audit.id },
      });
      if (ended.count !== 1) throw new HttpError(409, 'COMPANY_TRANSFER_CONFLICT', 'The current Company owner changed before transfer completed.');
      await transaction.recruiterCompany.create({ data: { companyId, recruiterUserId: target.id } });
      return { previousOwnerUserId: company.recruiters[0]!.recruiterUserId, newOwnerUserId: target.id };
    });
    response.json({ success: true, data: { companyId, ...result }, requestId: requestId(response) });
  });

  router.post('/v1/admin/reports/:reportId/review', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Report database is not configured.');
    const { reportId } = ReportIdParam.parse(request.params);
    const actor = adminActor(request);
    await options.prisma.$transaction(async (transaction) => {
      await transaction.$queryRaw`SELECT id FROM job_reports WHERE id = ${reportId}::uuid FOR UPDATE`;
      const report = await transaction.jobReport.findUnique({ where: { id: reportId }, select: { id: true, status: true } });
      if (!report) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Report was not found.');
      if (report.status !== 'SUBMITTED') throw new HttpError(409, 'RESOURCE_CONFLICT', 'Only a newly submitted Report can enter review.');
      const changed = await transaction.jobReport.updateMany({ where: { id: reportId, status: 'SUBMITTED' }, data: { status: 'REVIEWING' } });
      if (changed.count !== 1) throw new HttpError(409, 'RESOURCE_CONFLICT', 'The Report changed before review started.');
      await transaction.jobReportHistory.create({ data: { reportId, fromStatus: 'SUBMITTED', toStatus: 'REVIEWING', actorType: 'USER', actorUserId: actor.id } });
      await transaction.auditLog.create({
        data: { actorUserId: actor.id, action: 'JOB_REPORT_REVIEW_STARTED', resourceType: 'JOB_REPORT', resourceId: reportId, requestId: requestId(response) },
      });
    });
    response.json({ success: true, data: { reportId, status: 'REVIEWING' }, requestId: requestId(response) });
  });

  router.post('/v1/admin/reports/:reportId/resolve', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Report database is not configured.');
    const { reportId } = ReportIdParam.parse(request.params);
    const input = ResolveReportInput.parse(request.body);
    const actor = adminActor(request);
    if (input.actions.includes('LOCK_RECRUITER') && (!options.revokeRefreshTokens || !options.disconnectUserSockets)) {
      throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Session revocation is not configured for Recruiter moderation.');
    }
    const lockedRecruiter = await options.prisma.$transaction(async (transaction) => {
      await transaction.$queryRaw`SELECT id FROM job_reports WHERE id = ${reportId}::uuid FOR UPDATE`;
      const report = await transaction.jobReport.findUnique({ where: { id: reportId }, include: AdminReportInclude });
      if (!report) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Report was not found.');
      if (report.status !== 'REVIEWING') throw new HttpError(409, 'RESOURCE_CONFLICT', 'Only a Report in review can be resolved.');
      const owners = report.job.company.recruiters;
      if (input.actions.includes('LOCK_RECRUITER') && owners.length !== 1) {
        throw new HttpError(409, 'COMPANY_TRANSFER_CONFLICT', 'Recruiter moderation requires exactly one current Company owner.');
      }
      const currentTime = now();
      let recruiterToRevoke: { id: string; firebaseUid: string } | undefined;

      for (const action of input.actions) {
        const target = action === 'LOCK_RECRUITER' ? owners[0]!.recruiter : report.job;
        const targetType = action === 'LOCK_RECRUITER' ? 'RECRUITER' : 'JOB';
        const targetId = target.id;
        await transaction.moderationAction.create({
          data: {
            reportId,
            targetType,
            targetId,
            action,
            reason: input.moderationReason,
            detail: input.moderationReasonDetail ?? null,
            actorAdminId: actor.id,
            publishedAt: currentTime,
          },
        });
        await transaction.auditLog.create({
          data: {
            actorUserId: actor.id,
            action: `REPORT_ACTION_${action}`,
            resourceType: targetType,
            resourceId: targetId,
            reason: input.publishedReason,
            caseId: reportId,
            requestId: requestId(response),
            metadata: { moderationReason: input.moderationReason },
          },
        });

        if (action === 'HIDE_JOB' && report.job.moderationStatus !== 'HIDDEN') {
          const changed = await transaction.job.updateMany({
            where: { id: report.jobId, moderationStatus: report.job.moderationStatus },
            data: { moderationStatus: 'HIDDEN' },
          });
          if (changed.count !== 1) throw new HttpError(409, 'JOB_STATE_INVALID', 'The Job moderation state changed during Report resolution.');
          const moderationAudit = await transaction.auditLog.create({
            data: {
              actorUserId: actor.id,
              action: 'JOB_MODERATION_CHANGED',
              resourceType: 'JOB',
              resourceId: report.jobId,
              reason: input.publishedReason,
              caseId: reportId,
              requestId: requestId(response),
              metadata: { fromStatus: report.job.moderationStatus, toStatus: 'HIDDEN', reasonCode: input.moderationReason },
            },
          });
          await transaction.jobModerationHistory.create({
            data: {
              jobId: report.jobId,
              fromStatus: report.job.moderationStatus,
              toStatus: 'HIDDEN',
              reason: input.moderationReason,
              detail: input.publishedReason,
              actorAdminId: actor.id,
              auditLogId: moderationAudit.id,
              occurredAt: currentTime,
            },
          });
        }

        if (action === 'LOCK_RECRUITER') {
          const recruiter = owners[0]!.recruiter;
          if (recruiter.status === 'ACTIVE') {
            const changed = await transaction.user.updateMany({ where: { id: recruiter.id, status: 'ACTIVE' }, data: { status: 'LOCKED' } });
            if (changed.count !== 1) throw new HttpError(409, 'RESOURCE_CONFLICT', 'The Recruiter account changed during Report resolution.');
            await transaction.accountStatusHistory.create({
              data: { userId: recruiter.id, fromStatus: 'ACTIVE', toStatus: 'LOCKED', actorType: 'USER', actorUserId: actor.id, reason: input.publishedReason, occurredAt: currentTime },
            });
          }
          recruiterToRevoke = { id: recruiter.id, firebaseUid: recruiter.firebaseUid };
        }
      }

      const changed = await transaction.jobReport.updateMany({
        where: { id: reportId, status: 'REVIEWING' },
        data: { status: 'RESOLVED', resolutionReason: input.publishedReason, resolvedByAdminId: actor.id, resolvedAt: currentTime },
      });
      if (changed.count !== 1) throw new HttpError(409, 'RESOURCE_CONFLICT', 'The Report changed before resolution completed.');
      await transaction.jobReportHistory.create({
        data: { reportId, fromStatus: 'REVIEWING', toStatus: 'RESOLVED', actorType: 'USER', actorUserId: actor.id, reason: input.publishedReason, occurredAt: currentTime },
      });
      await transaction.auditLog.create({
        data: {
          actorUserId: actor.id,
          action: 'JOB_REPORT_RESOLVED',
          resourceType: 'JOB_REPORT',
          resourceId: reportId,
          reason: input.publishedReason,
          requestId: requestId(response),
          metadata: { actions: input.actions, moderationReason: input.moderationReason },
        },
      });
      for (const owner of owners) {
        if (owner.recruiter.status !== 'ACTIVE' || input.actions.includes('LOCK_RECRUITER')) continue;
        await transaction.notification.create({
          data: {
            userId: owner.recruiter.id,
            category: 'REPORT',
            eventKey: 'REPORT_RESOLVED',
            title: 'Thông báo kiểm duyệt tin tuyển dụng',
            body: input.publishedReason,
            resourceType: 'JOB',
            resourceId: report.jobId,
          },
        });
        await transaction.outboxEvent.create({
          data: {
            eventType: 'REPORT_RESOLVED',
            aggregateType: 'JOB_REPORT',
            aggregateId: reportId,
            payload: { reportId, recipientUserId: owner.recruiter.id, category: 'REPORT', eventKey: 'REPORT_RESOLVED' },
          },
        });
      }
      if (report.candidateUserId && typeof transaction.notification?.create === 'function' && typeof transaction.outboxEvent?.create === 'function') {
        await transaction.notification.create({
          data: {
            userId: report.candidateUserId,
            category: 'REPORT',
            eventKey: 'REPORT_RESOLVED',
            title: 'Báo cáo tin tuyển dụng đã được xử lý',
            body: input.publishedReason,
            resourceType: 'JOB_REPORT',
            resourceId: reportId,
          },
        });
        await transaction.outboxEvent.create({
          data: {
            eventType: 'REPORT_RESOLVED',
            aggregateType: 'JOB_REPORT',
            aggregateId: reportId,
            payload: { reportId, recipientUserId: report.candidateUserId, category: 'REPORT', eventKey: 'REPORT_RESOLVED' },
          },
        });
      }
      return recruiterToRevoke;
    });
    if (lockedRecruiter) {
      try {
        await options.revokeRefreshTokens!(lockedRecruiter.firebaseUid);
        options.disconnectUserSockets!(lockedRecruiter.id);
      } catch {
        throw new HttpError(503, 'DEPENDENCY_UNAVAILABLE', 'The Report was resolved, but session revocation needs to be retried.');
      }
    }
    response.json({ success: true, data: { reportId, status: 'RESOLVED' }, requestId: requestId(response) });
  });

  router.post('/v1/admin/reports/:reportId/dismiss', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Report database is not configured.');
    const { reportId } = ReportIdParam.parse(request.params);
    const input = DismissReportInput.parse(request.body);
    const actor = adminActor(request);
    await options.prisma.$transaction(async (transaction) => {
      await transaction.$queryRaw`SELECT id FROM job_reports WHERE id = ${reportId}::uuid FOR UPDATE`;
      const report = await transaction.jobReport.findUnique({ where: { id: reportId }, select: { id: true, status: true, candidateUserId: true } });
      if (!report) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Report was not found.');
      if (report.status !== 'REVIEWING') throw new HttpError(409, 'RESOURCE_CONFLICT', 'Only a Report in review can be dismissed.');
      const currentTime = now();
      const changed = await transaction.jobReport.updateMany({
        where: { id: reportId, status: 'REVIEWING' },
        data: { status: 'DISMISSED', resolutionReason: input.reason, resolvedByAdminId: actor.id, resolvedAt: currentTime },
      });
      if (changed.count !== 1) throw new HttpError(409, 'RESOURCE_CONFLICT', 'The Report changed before dismissal completed.');
      await transaction.jobReportHistory.create({
        data: { reportId, fromStatus: 'REVIEWING', toStatus: 'DISMISSED', actorType: 'USER', actorUserId: actor.id, reason: input.reason, occurredAt: currentTime },
      });
      await transaction.auditLog.create({
        data: { actorUserId: actor.id, action: 'JOB_REPORT_DISMISSED', resourceType: 'JOB_REPORT', resourceId: reportId, reason: input.reason, requestId: requestId(response) },
      });
      if (report.candidateUserId && typeof transaction.notification?.create === 'function' && typeof transaction.outboxEvent?.create === 'function') {
        await transaction.notification.create({
          data: {
            userId: report.candidateUserId,
            category: 'REPORT',
            eventKey: 'REPORT_DISMISSED',
            title: 'Báo cáo tin tuyển dụng đã được xem xét',
            body: input.reason,
            resourceType: 'JOB_REPORT',
            resourceId: reportId,
          },
        });
        await transaction.outboxEvent.create({
          data: {
            eventType: 'REPORT_DISMISSED',
            aggregateType: 'JOB_REPORT',
            aggregateId: reportId,
            payload: { reportId, recipientUserId: report.candidateUserId, category: 'REPORT', eventKey: 'REPORT_DISMISSED' },
          },
        });
      }
    });
    response.json({ success: true, data: { reportId, status: 'DISMISSED' }, requestId: requestId(response) });
  });

  router.patch('/v1/admin/recruiters/:userId/account-status', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Admin database is not configured.');
    const targetId = z.uuid().parse(request.params.userId);
    const input = z.object({ status: z.enum(['ACTIVE', 'LOCKED']), reason: z.string().trim().min(1).max(2_000) }).strict().parse(request.body);
    const actor = adminActor(request);
    const target = await options.prisma.user.findUnique({ where: { id: targetId }, select: { id: true, role: true, status: true, firebaseUid: true } });
    if (!target || target.role !== UserRole.RECRUITER) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Recruiter was not found.');
    if (input.status === 'LOCKED' && (!options.revokeRefreshTokens || !options.disconnectUserSockets)) {
      throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Session revocation is not configured.');
    }
    const changed = await options.prisma.$transaction(async (transaction) => {
      const current = await transaction.user.findUnique({ where: { id: targetId }, select: { id: true, role: true, status: true, firebaseUid: true } });
      if (!current || current.role !== UserRole.RECRUITER) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Recruiter was not found.');
      if (current.status === input.status) return false;
      const updated = await transaction.user.updateMany({ where: { id: targetId, status: current.status }, data: { status: input.status } });
      if (updated.count !== 1) throw new HttpError(409, 'RESOURCE_CONFLICT', 'The Recruiter account status changed before this action completed.');
      await transaction.accountStatusHistory.create({
        data: { userId: targetId, fromStatus: current.status, toStatus: input.status, actorType: 'USER', actorUserId: actor.id, reason: input.reason, occurredAt: now() },
      });
      await transaction.auditLog.create({
        data: {
          actorUserId: actor.id,
          action: input.status === 'LOCKED' ? 'RECRUITER_ACCOUNT_LOCKED' : 'RECRUITER_ACCOUNT_UNLOCKED',
          resourceType: 'USER',
          resourceId: targetId,
          reason: input.reason,
          requestId: requestId(response),
          metadata: { fromStatus: current.status, toStatus: input.status },
        },
      });
      return true;
    });
    if (input.status === 'LOCKED') {
      try {
        await options.revokeRefreshTokens!(target.firebaseUid);
        options.disconnectUserSockets!(targetId);
      } catch {
        throw new HttpError(503, 'DEPENDENCY_UNAVAILABLE', 'The account is locked, but session revocation needs to be retried.');
      }
    }
    response.json({ success: true, data: { userId: targetId, status: input.status, changed }, requestId: requestId(response) });
  });

  router.get('/v1/admin/audit-logs', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Admin database is not configured.');
    const query = PageQuery.extend({ actorUserId: z.uuid().optional(), resourceId: z.uuid().optional() }).strict().parse(request.query);
    const where: Prisma.AuditLogWhereInput = {
      ...(query.actorUserId ? { actorUserId: query.actorUserId } : {}),
      ...(query.resourceId ? { resourceId: query.resourceId } : {}),
    };
    const [items, total] = await Promise.all([
      options.prisma.auditLog.findMany({
        where,
        include: { actor: { select: { id: true, email: true, displayName: true } } },
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      options.prisma.auditLog.count({ where }),
    ]);
    response.json({ success: true, data: items, meta: { page: query.page, pageSize: query.pageSize, total }, requestId: requestId(response) });
  });

  router.get('/v1/admin/cases/:caseId/conversations/:conversationId', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Admin database is not configured.');
    const caseId = z.uuid().parse(request.params.caseId);
    const conversationId = z.uuid().parse(request.params.conversationId);
    const reason = z.string().trim().min(1).max(2_000).parse(request.query.reason);
    const actor = adminActor(request);
    await requireCapability(options.prisma, actor, AdminPermissionCode.CAN_READ_CASE_CHAT);
    const report = await options.prisma.jobReport.findUnique({ where: { id: caseId }, select: { id: true, jobId: true, candidateUserId: true, status: true } });
    const conversation = await options.prisma.conversation.findUnique({
      where: { id: conversationId },
      select: { id: true, jobId: true, candidateUserId: true, messages: { orderBy: [{ createdAt: 'asc' }, { id: 'asc' }] } },
    });
    if (!report || !conversation || report.jobId !== conversation.jobId || report.candidateUserId !== conversation.candidateUserId) {
      throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The case conversation was not found.');
    }
    await options.prisma.auditLog.create({
      data: {
        actorUserId: actor.id,
        action: 'ADMIN_READ_CASE_CONVERSATION',
        resourceType: 'CONVERSATION',
        resourceId: conversationId,
        caseId,
        reason,
        requestId: requestId(response),
        metadata: { reportStatus: report.status },
      },
    });
    response.json({
      success: true,
      data: {
        caseId,
        conversationId,
        reportStatus: report.status,
        readOnly: true,
        messages: conversation.messages.map(({ id, senderUserId, body, createdAt }) => ({ id, conversationId, senderUserId, text: body, createdAt })),
      },
      requestId: requestId(response),
    });
  });

  router.patch('/v1/admin/companies/:companyId/verification', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Admin database is not configured.');
    const companyId = z.uuid().parse(request.params.companyId);
    const input = z.object({
      status: z.enum(['VERIFIED', 'REJECTED']),
      note: z.string().trim().max(1000).optional(),
    }).strict().parse(request.body);
    const actor = adminActor(request);
    const occurredAt = now();

    const updated = await options.prisma.$transaction(async (transaction) => {
      const existing = await transaction.company.findUnique({
        where: { id: companyId },
        include: { recruiters: { where: { endedAt: null }, select: { recruiterUserId: true } } },
      });
      if (!existing) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Company was not found.');

      const company = await transaction.company.update({
        where: { id: companyId },
        data: {
          verificationStatus: input.status,
          verificationNote: input.note ?? null,
          verifiedAt: input.status === 'VERIFIED' ? occurredAt : null,
          verifiedById: actor.id,
        },
      });
      await transaction.auditLog.create({
        data: {
          actorUserId: actor.id,
          action: input.status === 'VERIFIED' ? 'COMPANY_VERIFIED' : 'COMPANY_VERIFICATION_REJECTED',
          resourceType: 'Company',
          resourceId: companyId,
          reason: input.note ?? input.status,
          requestId: requestId(response),
          metadata: { status: input.status },
        },
      });
      for (const link of existing.recruiters) {
        const title = input.status === 'VERIFIED'
          ? 'Công ty đã được xác minh'
          : 'Yêu cầu xác minh công ty bị từ chối';
        const body = input.status === 'VERIFIED'
          ? `${existing.name} đã được gắn huy hiệu xác minh.`
          : `${existing.name}: ${input.note ?? 'Vui lòng cập nhật lại thông tin xác minh.'}`;
        const notification = await transaction.notification.create({
          data: {
            userId: link.recruiterUserId,
            category: 'REPORT',
            eventKey: 'COMPANY_VERIFICATION_UPDATED',
            title,
            body,
            resourceType: 'COMPANY',
            resourceId: companyId,
            createdAt: occurredAt,
          },
        });
        await transaction.outboxEvent.create({
          data: {
            eventType: 'COMPANY_VERIFICATION_UPDATED',
            aggregateType: 'COMPANY',
            aggregateId: companyId,
            payload: {
              recipientUserId: link.recruiterUserId,
              notificationId: notification.id,
              title,
              body,
              category: 'REPORT',
              targetType: 'COMPANY',
              targetId: companyId,
            },
            createdAt: occurredAt,
          },
        });
      }
      return company;
    });

    response.json({
      success: true,
      data: {
        id: updated.id,
        verificationStatus: updated.verificationStatus,
        verificationNote: updated.verificationNote,
        verifiedAt: updated.verifiedAt,
      },
      requestId: requestId(response),
    });
  });

  router.get('/v1/admin/analytics', identity, account, admin, async (_request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Admin database is not configured.');
    const [
      totalUsers,
      lockedUsers,
      totalCompanies,
      pendingVerifications,
      verifiedCompanies,
      activeJobs,
      totalApplications,
      openReports,
    ] = await Promise.all([
      options.prisma.user.count(),
      options.prisma.user.count({ where: { status: 'LOCKED' } }),
      options.prisma.company.count(),
      options.prisma.company.count({ where: { verificationStatus: 'PENDING' } }),
      options.prisma.company.count({ where: { verificationStatus: 'VERIFIED' } }),
      options.prisma.job.count({ where: { status: 'ACTIVE', moderationStatus: 'NORMAL' } }),
      options.prisma.application.count(),
      options.prisma.jobReport.count({ where: { status: { in: ['SUBMITTED', 'REVIEWING'] } } }),
    ]);

    response.json({
      success: true,
      data: {
        totalUsers,
        lockedUsers,
        totalCompanies,
        pendingVerifications,
        verifiedCompanies,
        activeJobs,
        totalApplications,
        openReports,
      },
      requestId: requestId(response),
    });
  });

  return router;
}
