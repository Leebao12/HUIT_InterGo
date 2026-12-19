import { createHash, randomUUID } from 'node:crypto';
import { Router, type Request, type Response } from 'express';
import { z } from 'zod';
import type { Prisma, PrismaClient } from '../generated/prisma/client.js';
import { FilePurpose } from '../generated/prisma/enums.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from '../auth/identity-middleware.js';
import type { FirebaseTokenVerifier } from '../auth/types.js';
import type { ConfiguredCatalogs } from '../config/env.js';
import { HttpError } from '../shared/http-error.js';
import { publicJobWhere } from '../jobs/public-job-policy.js';
import type { PrivateObjectStore } from './private-object-store.js';
import { createMemoryUpload, detectImageMediaType, isPdf } from './upload.js';

const MAX_AVATAR_BYTES = 5 * 1024 * 1024;
const ImagePurposeInput = z.enum(['AVATAR', 'COMPANY_LOGO', 'COMPANY_COVER']);

function requestId(response: Response): string {
  return String(response.getHeader('X-Request-Id') ?? 'unknown');
}

function userId(request: Request): string {
  if (!request.authenticatedUser) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
  return request.authenticatedUser.id;
}

function adminReason(request: Request): string {
  const result = z.string().trim().min(1).max(500).safeParse(request.query.reason);
  if (!result.success) throw new HttpError(400, 'VALIDATION_ERROR', 'A support reason is required for this Admin read.', { field: 'reason' });
  return result.data;
}

function fileView(file: { id: string; purpose: FilePurpose; mediaType: string; byteSize: bigint; createdAt: Date }) {
  return {
    id: file.id,
    purpose: file.purpose,
    mediaType: file.mediaType,
    sizeBytes: Number(file.byteSize),
    createdAt: file.createdAt,
  };
}

async function collectObject(store: PrivateObjectStore, objectPath: string): Promise<Buffer> {
  const chunks: Buffer[] = [];
  return new Promise<Buffer>((resolveBuffer, reject) => {
    const stream = store.openReadStream(objectPath);
    stream.on('data', (chunk: Buffer | string) => chunks.push(Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk)));
    stream.on('end', () => resolveBuffer(Buffer.concat(chunks)));
    stream.on('error', reject);
  });
}

export function createFilesRouter(options: {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  objectStore: PrivateObjectStore | undefined;
  catalogs: ConfiguredCatalogs;
  cvMaxBytes: number;
  companyImageMaxBytes: number | undefined;
  now?: () => Date;
}): Router {
  const router = Router();
  const identity = createIdentityMiddleware(options.identityVerifier);
  const account = createAccountMiddleware(options.prisma);
  const candidate = allowRoles('CANDIDATE');
  const candidateOrRecruiter = allowRoles('CANDIDATE', 'RECRUITER');
  const uploadLimit = createMemoryUpload(Math.max(options.cvMaxBytes, MAX_AVATAR_BYTES, options.companyImageMaxBytes ?? 0));

  router.put('/v1/candidate/cv', identity, account, candidate, uploadLimit.single('file'), async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The file database is not configured.');
    if (!options.objectStore) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Private file storage is not configured.');
    const uploaded = request.file;
    if (!uploaded) throw new HttpError(400, 'VALIDATION_ERROR', 'A PDF file is required.', { field: 'file' });
    if (uploaded.size > options.cvMaxBytes) {
      throw new HttpError(413, 'FILE_TOO_LARGE', 'The CV exceeds the configured 5 MB baseline limit.');
    }
    if (uploaded.mimetype !== 'application/pdf' || !uploaded.originalname.toLowerCase().endsWith('.pdf') || !isPdf(uploaded.buffer)) {
      throw new HttpError(415, 'UNSUPPORTED_MEDIA_TYPE', 'The upload must have a .pdf filename, PDF media type, and valid PDF content.');
    }

    const ownerUserId = userId(request);
    const previousProfile = await options.prisma.candidateProfile.findUnique?.({
      where: { userId: ownerUserId },
      select: { primaryCvFileId: true, primaryCvFile: true },
    });
    const id = randomUUID();
    const objectPath = `private/users/${ownerUserId}/candidate-cv/${id}.pdf`;
    const sha256 = createHash('sha256').update(uploaded.buffer).digest('hex');
    await options.objectStore.save(objectPath, uploaded.buffer, 'application/pdf');
    try {
      const file = await options.prisma.$transaction(async (transaction) => {
        const created = await transaction.storedFile.create({
          data: {
            id,
            ownerUserId,
            purpose: FilePurpose.CANDIDATE_CV,
            objectPath,
            mediaType: 'application/pdf',
            byteSize: BigInt(uploaded.size),
            sha256,
          },
        });
        await transaction.candidateProfile.update({ where: { userId: ownerUserId }, data: { primaryCvFileId: id } });
        return created;
      });
      const previousFile = previousProfile?.primaryCvFile;
      if (previousFile && previousFile.id !== id) {
        await options.objectStore.delete(previousFile.objectPath).catch(() => undefined);
        if (typeof options.prisma.storedFile?.delete === 'function') {
          await options.prisma.storedFile.delete({ where: { id: previousFile.id } }).catch(() => undefined);
        }
      }
      response.json({ success: true, data: fileView(file), requestId: requestId(response) });
    } catch (error) {
      await options.objectStore.delete(objectPath).catch(() => undefined);
      throw error;
    }
  });

  router.delete('/v1/candidate/cv', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The file database is not configured.');
    if (!options.objectStore) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Private file storage is not configured.');
    const ownerUserId = userId(request);
    const profile = await options.prisma.candidateProfile.findUnique({
      where: { userId: ownerUserId },
      select: { primaryCvFileId: true, primaryCvFile: true },
    });
    if (!profile?.primaryCvFileId || !profile.primaryCvFile) {
      response.status(204).end();
      return;
    }
    const file = profile.primaryCvFile;
    let backup: Buffer | undefined;
    try {
      backup = await collectObject(options.objectStore, file.objectPath);
    } catch {
      // If the object is already missing in storage, allow unlinking the database record.
    }
    try {
      await options.objectStore.delete(file.objectPath);
    } catch {
      if (backup !== undefined) {
        throw new HttpError(503, 'DEPENDENCY_UNAVAILABLE', 'Private file storage could not remove the CV.');
      }
    }
    try {
      await options.prisma.$transaction(async (transaction) => {
        const result = await transaction.candidateProfile.updateMany({
          where: { userId: ownerUserId, primaryCvFileId: file.id },
          data: { primaryCvFileId: null },
        });
        if (result.count !== 1) throw new HttpError(409, 'FILE_STATE_INVALID', 'The primary CV changed before deletion.');
        await transaction.storedFile.delete({ where: { id: file.id } });
      });
    } catch (error) {
      if (backup !== undefined) {
        await options.objectStore.save(file.objectPath, backup, file.mediaType).catch(() => undefined);
      }
      throw error;
    }
    response.status(204).end();
  });

  router.post('/v1/files', identity, account, candidateOrRecruiter, uploadLimit.single('file'), async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The file database is not configured.');
    if (!options.objectStore) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Private file storage is not configured.');
    const input = z.object({
      purpose: ImagePurposeInput,
      companyId: z.uuid().optional(),
    }).strict().parse(request.body);
    const uploaded = request.file;
    if (!uploaded) throw new HttpError(400, 'VALIDATION_ERROR', 'An image file is required.', { field: 'file' });
    const user = request.authenticatedUser!;
    const imageType = detectImageMediaType(uploaded.buffer);
    if (!imageType || uploaded.mimetype !== imageType) {
      throw new HttpError(415, 'UNSUPPORTED_MEDIA_TYPE', 'Only valid JPEG or PNG image content is accepted.');
    }

    let ownerUserId = userId(request);
    if (input.purpose === 'AVATAR') {
      if (user.role !== 'CANDIDATE' || input.companyId) {
        throw new HttpError(403, 'FORBIDDEN', 'Only Candidates may upload an Avatar.');
      }
      if (uploaded.size > MAX_AVATAR_BYTES) throw new HttpError(413, 'FILE_TOO_LARGE', 'Avatar images may not exceed 5 MiB.');
    } else {
      if (user.role !== 'RECRUITER' || !input.companyId) {
        throw new HttpError(403, 'FORBIDDEN', 'A current Recruiter and Company are required for a Company image.');
      }
      if (options.companyImageMaxBytes === undefined) {
        throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Company image upload size is not configured.');
      }
      if (uploaded.size > options.companyImageMaxBytes) throw new HttpError(413, 'FILE_TOO_LARGE', 'The image exceeds the configured Company image limit.');
      const company = await options.prisma.company.findFirst({
        where: { id: input.companyId, recruiters: { some: { recruiterUserId: ownerUserId, endedAt: null } } },
        select: { id: true },
      });
      if (!company) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Company was not found.');
    }

    const id = randomUUID();
    const extension = imageType === 'image/jpeg' ? 'jpg' : 'png';
    const objectPath = `private/users/${ownerUserId}/images/${id}.${extension}`;
    const sha256 = createHash('sha256').update(uploaded.buffer).digest('hex');
    await options.objectStore.save(objectPath, uploaded.buffer, imageType);
    try {
      const file = await options.prisma.storedFile.create({
        data: {
          id,
          ownerUserId,
          purpose: FilePurpose[input.purpose],
          objectPath,
          mediaType: imageType,
          byteSize: BigInt(uploaded.size),
          sha256,
        },
      });
      response.status(201).json({ success: true, data: fileView(file), requestId: requestId(response) });
    } catch (error) {
      await options.objectStore.delete(objectPath).catch(() => undefined);
      throw error;
    }
  });

  router.get('/v1/public/files/:fileId', async (request, response, next) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The file database is not configured.');
    if (!options.objectStore) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Private file storage is not configured.');
    const fileId = z.uuid().parse(request.params.fileId);
    const file = await options.prisma.storedFile.findUnique({ where: { id: fileId } });
    if (!file) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The file was not found.');
    if (file.purpose !== FilePurpose.COMPANY_LOGO && file.purpose !== FilePurpose.COMPANY_COVER) {
      throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The file was not found.');
    }
    const relationField = file.purpose === FilePurpose.COMPANY_LOGO ? 'logoFileId' : 'coverFileId';
    const company = await options.prisma.company.findFirst({
      where: {
        [relationField]: fileId,
        jobs: { some: publicJobWhere((options.now ?? (() => new Date()))(), options.catalogs) },
      },
      select: { id: true },
    });
    if (!company) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The file was not found.');
    response.setHeader('Content-Type', file.mediaType);
    response.setHeader('Content-Length', file.byteSize.toString());
    response.setHeader('Cache-Control', 'public, max-age=300');
    response.setHeader('X-Content-Type-Options', 'nosniff');
    const stream = options.objectStore.openReadStream(file.objectPath);
    stream.on('error', (error: unknown) => {
      if (response.headersSent) response.destroy(error instanceof Error ? error : undefined);
      else next(new HttpError(503, 'DEPENDENCY_UNAVAILABLE', 'Private file storage could not read the file.'));
    });
    stream.pipe(response);
  });

  router.get('/v1/files/:fileId', identity, account, allowRoles('CANDIDATE', 'RECRUITER', 'ADMIN'), async (request, response, next) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The file database is not configured.');
    if (!options.objectStore) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Private file storage is not configured.');
    const fileId = z.uuid().parse(request.params.fileId);
    const file = await options.prisma.storedFile.findUnique({ where: { id: fileId } });
    if (!file) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The file was not found.');
    const user = request.authenticatedUser!;
    let allowed = false;
    let applicationId: string | undefined;
    let reportId: string | undefined;

    if (file.purpose === FilePurpose.CANDIDATE_CV) {
      if (user.role === 'CANDIDATE') {
        const profile = await options.prisma.candidateProfile.findFirst({
          where: {
            userId: user.id,
            primaryCvFileId: fileId,
          },
          select: { userId: true },
        });
        allowed = Boolean(profile);
      }
    } else if (file.purpose === FilePurpose.AVATAR) {
      if (user.role === 'CANDIDATE') {
        const profile = await options.prisma.candidateProfile.findFirst({
          where: { userId: user.id, avatarFileId: fileId },
          select: { userId: true },
        });
        allowed = Boolean(profile);
      } else if (user.role === 'RECRUITER') {
        const profile = await options.prisma.candidateProfile.findFirst({
          where: {
            avatarFileId: fileId,
            OR: [
              { isOpenToWork: true },
              {
                user: {
                  is: {
                    applications: {
                      some: {
                        job: {
                          is: {
                            company: {
                              is: {
                                recruiters: {
                                  some: { recruiterUserId: user.id, endedAt: null },
                                },
                              },
                            },
                          },
                        },
                      },
                    },
                  },
                },
              },
            ],
          },
          select: { userId: true },
        });
        allowed = Boolean(profile);
      } else if (user.role === 'ADMIN') {
        allowed = true;
      }
    } else if (file.purpose === FilePurpose.COMPANY_LOGO || file.purpose === FilePurpose.COMPANY_COVER) {
      const relationField = file.purpose === FilePurpose.COMPANY_LOGO ? 'logoFileId' : 'coverFileId';
      if (user.role === 'RECRUITER') {
        const company = await options.prisma.company.findFirst({
          where: { [relationField]: fileId, recruiters: { some: { recruiterUserId: user.id, endedAt: null } } },
          select: { id: true },
        });
        allowed = Boolean(company);
      } else if (user.role === 'CANDIDATE') {
        const company = await options.prisma.company.findFirst({
          where: { [relationField]: fileId, jobs: { some: publicJobWhere((options.now ?? (() => new Date()))(), options.catalogs) } },
          select: { id: true },
        });
        allowed = Boolean(company);
      } else if (user.role === 'ADMIN') {
        allowed = true;
      }
    } else if (file.purpose === FilePurpose.APPLICATION_SNAPSHOT) {
      const snapshot = await options.prisma.applicationSnapshot.findUnique({
        where: { storedFileId: fileId },
        select: { applicationId: true },
      });
      if (snapshot) {
        const applicationWhere: Prisma.ApplicationWhereInput = { id: snapshot.applicationId };
        if (user.role === 'CANDIDATE') applicationWhere.candidateUserId = user.id;
        if (user.role === 'RECRUITER') {
          applicationWhere.job = {
            is: { company: { is: { recruiters: { some: { recruiterUserId: user.id, endedAt: null } } } } },
          };
        }
        const application = await options.prisma.application.findFirst({
          where: applicationWhere,
          select: { id: true },
        });
        allowed = Boolean(application);
        if (allowed) applicationId = snapshot.applicationId;
      }
    } else if (file.purpose === FilePurpose.REPORT_EVIDENCE && user.role === 'ADMIN') {
      const evidence = await options.prisma.reportEvidence.findUnique({
        where: { storedFileId: fileId },
        select: { reportId: true },
      });
      if (evidence) {
        allowed = true;
        reportId = evidence.reportId;
      }
    }

    if (!allowed) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The file was not found.');
    if (user.role === 'ADMIN' && (reportId || applicationId)) {
      const reason = adminReason(request);
      await options.prisma.auditLog.create({
        data: {
          actorUserId: user.id,
          action: reportId ? 'ADMIN_READ_REPORT_EVIDENCE' : 'ADMIN_READ_APPLICATION_SNAPSHOT',
          resourceType: reportId ? 'JOB_REPORT' : 'APPLICATION',
          resourceId: reportId ?? applicationId!,
          ...(reportId ? { caseId: reportId } : {}),
          reason,
          requestId: requestId(response),
        },
      });
    }

    response.setHeader('Content-Type', file.mediaType);
    response.setHeader('Content-Length', file.byteSize.toString());
    response.setHeader('Cache-Control', 'private, no-store');
    response.setHeader('X-Content-Type-Options', 'nosniff');
    const stream = options.objectStore.openReadStream(file.objectPath);
    stream.on('error', (error: unknown) => {
      if (response.headersSent) response.destroy(error instanceof Error ? error : undefined);
      else next(new HttpError(503, 'DEPENDENCY_UNAVAILABLE', 'Private file storage could not read the file.'));
    });
    stream.pipe(response);
  });

  return router;
}
