import { createHash, randomUUID } from 'node:crypto';
import multer from 'multer';
import { Router, type Request, type Response } from 'express';
import { z } from 'zod';
import type { Prisma, PrismaClient } from '../generated/prisma/client.js';
import { FilePurpose } from '../generated/prisma/enums.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from '../auth/identity-middleware.js';
import type { FirebaseTokenVerifier } from '../auth/types.js';
import { HttpError } from '../shared/http-error.js';
import type { PrivateObjectStore } from '../files/private-object-store.js';

const ReportInclude = {
  job: { select: { id: true, title: true, companyId: true } },
  evidence: { include: { file: true }, orderBy: { createdAt: 'asc' } },
  actions: { orderBy: { createdAt: 'asc' } },
} satisfies Prisma.JobReportInclude;

type ReportWithDetails = Prisma.JobReportGetPayload<{ include: typeof ReportInclude }>;

const PageQuery = z.object({
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(100).default(20),
}).strict();
const AdminReportQuery = PageQuery.extend({ status: z.enum(['SUBMITTED', 'REVIEWING', 'RESOLVED', 'DISMISSED']).optional() }).strict();
const ReportFields = z.object({
  jobId: z.uuid(),
  reasonCode: z.enum(['FAKE_JOB', 'MISLEADING_INFO', 'INAPPROPRIATE_CONTENT', 'OTHER']),
  description: z.string().trim().min(1).max(20_000),
}).strict();
const IdempotencyKey = z.string().trim().min(16).max(128);

function requestId(response: Response): string {
  return String(response.getHeader('X-Request-Id') ?? 'unknown');
}

function userId(request: Request): string {
  const user = request.authenticatedUser;
  if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
  return user.id;
}

function evidenceMediaType(file: Express.Multer.File): 'image/jpeg' | 'image/png' | 'image/webp' | undefined {
  const buffer = file.buffer;
  if (file.mimetype === 'image/jpeg' && buffer.length >= 3 && buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff) {
    return 'image/jpeg';
  }
  if (file.mimetype === 'image/png' && buffer.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) {
    return 'image/png';
  }
  if (file.mimetype === 'image/webp' && buffer.length >= 12 && buffer.toString('ascii', 0, 4) === 'RIFF' && buffer.toString('ascii', 8, 12) === 'WEBP') {
    return 'image/webp';
  }
  return undefined;
}

function storedFileView(file: { id: string; purpose: FilePurpose; mediaType: string; byteSize: bigint; createdAt: Date }) {
  return { id: file.id, purpose: file.purpose, mediaType: file.mediaType, sizeBytes: Number(file.byteSize), createdAt: file.createdAt };
}

function mapMyReport(report: Pick<ReportWithDetails, 'id' | 'jobId' | 'reason' | 'description' | 'status' | 'resolutionReason' | 'createdAt'>) {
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

function mapAdminReport(report: ReportWithDetails) {
  return {
    ...mapMyReport(report),
    reporterUserId: report.candidateUserId,
    evidence: report.evidence.map(({ file }) => storedFileView(file)),
    resolutionActions: report.actions.map(({ action }) => action),
  };
}

function reportResponse(report: ReportWithDetails) {
  return { success: true, data: mapMyReport(report) };
}

function isUniqueConflict(error: unknown): boolean {
  return typeof error === 'object' && error !== null && 'code' in error && error.code === 'P2002';
}

export function createReportsRouter(options: {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  objectStore: PrivateObjectStore | undefined;
  evidenceLimits: { maxFiles: number | undefined; maxBytesPerFile: number | undefined };
  idempotencyTtlSeconds: number;
  now?: () => Date;
}): Router {
  const router = Router();
  const identity = createIdentityMiddleware(options.identityVerifier);
  const account = createAccountMiddleware(options.prisma);
  const candidate = allowRoles('CANDIDATE');
  const admin = allowRoles('ADMIN');
  const now = options.now ?? (() => new Date());
  const uploadLimit = multer({
    storage: multer.memoryStorage(),
    limits: {
      fileSize: options.evidenceLimits.maxBytesPerFile ?? 5 * 1024 * 1024,
      files: options.evidenceLimits.maxFiles ?? 3,
      fields: 3,
      fieldSize: 20_000,
      parts: (options.evidenceLimits.maxFiles ?? 3) + 3,
    },
  }).array('evidenceFiles', options.evidenceLimits.maxFiles ?? 3);

  router.post('/v1/reports', identity, account, candidate, uploadLimit, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Report database is not configured.');
    const key = IdempotencyKey.parse(request.header('Idempotency-Key'));
    const input = ReportFields.parse(request.body);
    const evidenceFiles = (request.files ?? []) as Express.Multer.File[];
    if (evidenceFiles.length > 0 && (options.evidenceLimits.maxFiles === undefined || options.evidenceLimits.maxBytesPerFile === undefined)) {
      throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Report evidence limits are not configured.');
    }
    const mediaTypes = evidenceFiles.map((file) => {
      const mediaType = evidenceMediaType(file);
      if (!mediaType) throw new HttpError(415, 'UNSUPPORTED_MEDIA_TYPE', 'Evidence must be a valid JPEG, PNG, or WebP image.');
      if (options.evidenceLimits.maxBytesPerFile !== undefined && file.size > options.evidenceLimits.maxBytesPerFile) {
        throw new HttpError(413, 'FILE_TOO_LARGE', 'An evidence image exceeds the configured limit.');
      }
      return mediaType;
    });
    const candidateUserId = userId(request);
    const currentTime = now();
    const requestHash = createHash('sha256').update(JSON.stringify({
      ...input,
      evidence: evidenceFiles.map((file) => createHash('sha256').update(file.buffer).digest('hex')),
    })).digest('hex');
    const operation = 'POST:/v1/reports';
    const prior = await options.prisma.idempotencyRecord.findUnique({
      where: { actorUserId_operation_key: { actorUserId: candidateUserId, operation, key } },
    });
    if (prior && prior.expiresAt > currentTime) {
      if (prior.requestHash !== requestHash) {
        throw new HttpError(400, 'IDEMPOTENCY_KEY_REUSED', 'The Idempotency-Key was already used with a different request.');
      }
      if (prior.responseStatus !== 201 || prior.responseBody === null) {
        throw new HttpError(409, 'RESOURCE_CONFLICT', 'The prior idempotent request has no replayable response yet.');
      }
      response.status(201).json({ success: true, data: prior.responseBody, requestId: requestId(response) });
      return;
    }
    if (prior) await options.prisma.idempotencyRecord.delete({ where: { id: prior.id } });

    const job = await options.prisma.job.findUnique({ where: { id: input.jobId }, select: { id: true, moderationStatus: true } });
    if (!job) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job was not found.');
    if (job.moderationStatus === 'HIDDEN') {
      throw new HttpError(409, 'JOB_STATE_INVALID', 'A hidden Job cannot receive a new Report.');
    }
    const openReport = await options.prisma.jobReport.findFirst({
      where: { candidateUserId, jobId: input.jobId, status: { in: ['SUBMITTED', 'REVIEWING'] } },
      select: { id: true },
    });
    if (openReport) throw new HttpError(409, 'REPORT_ALREADY_OPEN', 'A Report is already open for this Candidate and Job.');

    const objectStore = evidenceFiles.length > 0 ? options.objectStore : undefined;
    if (evidenceFiles.length > 0 && !objectStore) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Private file storage is not configured.');
    const reportId = randomUUID();
    const uploads = evidenceFiles.map((file, index) => {
      const fileId = randomUUID();
      const mediaType = mediaTypes[index]!;
      const extension = mediaType === 'image/jpeg' ? 'jpg' : mediaType === 'image/png' ? 'png' : 'webp';
      return {
        id: fileId,
        mediaType,
        buffer: file.buffer,
        byteSize: BigInt(file.size),
        sha256: createHash('sha256').update(file.buffer).digest('hex'),
        objectPath: `private/users/${candidateUserId}/report-evidence/${reportId}/${fileId}.${extension}`,
      };
    });
    try {
      for (const upload of uploads) await objectStore!.save(upload.objectPath, upload.buffer, upload.mediaType);
      const result = await options.prisma.$transaction(async (transaction) => {
        await transaction.$queryRaw`
          SELECT pg_advisory_xact_lock(hashtextextended(${`report:${candidateUserId}:${input.jobId}`}, 0))::text AS lock_acquired
        `;
        const idempotent = await transaction.idempotencyRecord.findUnique({
          where: { actorUserId_operation_key: { actorUserId: candidateUserId, operation, key } },
        });
        if (idempotent && idempotent.expiresAt > currentTime) {
          if (idempotent.requestHash !== requestHash) {
            throw new HttpError(400, 'IDEMPOTENCY_KEY_REUSED', 'The Idempotency-Key was already used with a different request.');
          }
          if (idempotent.responseStatus !== 201 || idempotent.responseBody === null) {
            throw new HttpError(409, 'RESOURCE_CONFLICT', 'The prior idempotent request has no replayable response yet.');
          }
          return { replayed: true as const, data: idempotent.responseBody };
        }
        const currentOpenReport = await transaction.jobReport.findFirst({
          where: { candidateUserId, jobId: input.jobId, status: { in: ['SUBMITTED', 'REVIEWING'] } },
          select: { id: true },
        });
        if (currentOpenReport) throw new HttpError(409, 'REPORT_ALREADY_OPEN', 'A Report is already open for this Candidate and Job.');
        const currentJob = await transaction.job.findUnique({ where: { id: input.jobId }, select: { moderationStatus: true } });
        if (!currentJob) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job was not found.');
        if (currentJob.moderationStatus === 'HIDDEN') throw new HttpError(409, 'JOB_STATE_INVALID', 'A hidden Job cannot receive a new Report.');

        const report = await transaction.jobReport.create({
          data: {
            id: reportId,
            candidateUserId,
            jobId: input.jobId,
            reason: input.reasonCode,
            description: input.description,
          },
          include: ReportInclude,
        });
        await transaction.jobReportHistory.create({
          data: { reportId, fromStatus: null, toStatus: 'SUBMITTED', actorType: 'USER', actorUserId: candidateUserId },
        });
        for (const upload of uploads) {
          await transaction.storedFile.create({
            data: {
              id: upload.id,
              ownerUserId: candidateUserId,
              purpose: FilePurpose.REPORT_EVIDENCE,
              objectPath: upload.objectPath,
              mediaType: upload.mediaType,
              byteSize: upload.byteSize,
              sha256: upload.sha256,
            },
          });
          await transaction.reportEvidence.create({
            data: { reportId, storedFileId: upload.id, mediaType: upload.mediaType, byteSize: upload.byteSize },
          });
        }
        const body = mapMyReport(report);
        await transaction.idempotencyRecord.create({
          data: {
            actorUserId: candidateUserId,
            operation,
            key,
            requestHash,
            responseStatus: 201,
            responseBody: body as Prisma.InputJsonValue,
            expiresAt: new Date(currentTime.getTime() + options.idempotencyTtlSeconds * 1000),
          },
        });
        return { replayed: false as const, data: body };
      });
      if (result.replayed) {
        await Promise.all(uploads.map((upload) => objectStore!.delete(upload.objectPath).catch(() => undefined)));
      }
      response.status(201).json({ success: true, data: result.data, requestId: requestId(response) });
    } catch (error) {
      await Promise.all(uploads.map((upload) => objectStore!.delete(upload.objectPath).catch(() => undefined)));
      if (isUniqueConflict(error)) throw new HttpError(409, 'REPORT_ALREADY_OPEN', 'A Report is already open for this Candidate and Job.');
      throw error;
    }
  });

  router.get('/v1/reports/mine', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Report database is not configured.');
    const query = PageQuery.parse(request.query);
    const where = { candidateUserId: userId(request) };
    const [reports, total] = await Promise.all([
      options.prisma.jobReport.findMany({
        where,
        include: ReportInclude,
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      options.prisma.jobReport.count({ where }),
    ]);
    response.json({
      success: true,
      data: reports.map(mapMyReport),
      meta: { page: query.page, pageSize: query.pageSize, total },
      requestId: requestId(response),
    });
  });

  router.get('/v1/admin/reports', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Report database is not configured.');
    const query = AdminReportQuery.parse(request.query);
    const where: Prisma.JobReportWhereInput = query.status ? { status: query.status } : {};
    const [reports, total] = await Promise.all([
      options.prisma.jobReport.findMany({
        where,
        include: ReportInclude,
        orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      options.prisma.jobReport.count({ where }),
    ]);
    response.json({
      success: true,
      data: reports.map(mapAdminReport),
      meta: { page: query.page, pageSize: query.pageSize, total },
      requestId: requestId(response),
    });
  });

  router.get('/v1/admin/reports/:reportId', identity, account, admin, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Report database is not configured.');
    const report = await options.prisma.jobReport.findUnique({ where: { id: z.uuid().parse(request.params.reportId) }, include: ReportInclude });
    if (!report) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Report was not found.');
    const conversation = await options.prisma.conversation.findUnique({
      where: { candidateUserId_jobId: { candidateUserId: report.candidateUserId, jobId: report.jobId } },
      select: { id: true },
    });
    response.json({
      success: true,
      data: { ...mapAdminReport(report), caseConversationId: conversation?.id ?? null },
      requestId: requestId(response),
    });
  });

  return router;
}
