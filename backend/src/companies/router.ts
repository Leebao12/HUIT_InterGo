import { Router, type Request, type Response } from 'express';
import { z } from 'zod';
import type { PrismaClient } from '../generated/prisma/client.js';
import { FilePurpose } from '../generated/prisma/enums.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from '../auth/identity-middleware.js';
import type { FirebaseTokenVerifier } from '../auth/types.js';
import type { ConfiguredCatalogs } from '../config/env.js';
import { HttpError } from '../shared/http-error.js';

const requiredText = (max: number) => z.string().trim().min(1).max(max);
const optionalUrl = z.string().trim().url().max(2048).nullable().optional()
  .refine((value) => {
    if (value == null) return true;
    try {
      return ['https:', 'http:'].includes(new URL(value).protocol);
    } catch {
      return false;
    }
  });

const CompanyCreateInput = z.object({
  name: requiredText(200),
  industry: requiredText(100),
  description: requiredText(20_000),
  address: requiredText(500),
  contactEmail: z.string().trim().max(320).email().transform((value) => value.toLowerCase()),
  phone: requiredText(40),
  website: optionalUrl,
  taxCode: z.string().trim().max(100).nullable().optional(),
  logoFileId: z.uuid().nullable().optional(),
  coverFileId: z.uuid().nullable().optional(),
}).strict();

const CompanyPatchInput = CompanyCreateInput.partial().strict().refine((value) => Object.keys(value).length > 0, {
  message: 'At least one Company field is required.',
});

type CompanyData = {
  id: string;
  name: string;
  industryKey: string;
  description: string;
  address: string;
  contactEmail: string;
  contactPhone: string;
  website: string | null;
  taxCode: string | null;
  verificationStatus: string;
  verificationNote: string | null;
  verifiedAt: Date | null;
  logoFileId: string | null;
  coverFileId: string | null;
};

const CompanyVerificationSubmitInput = z.object({
  taxCode: requiredText(100),
  note: z.string().trim().max(1000).nullable().optional(),
}).strict();

function requestId(response: Response): string {
  return String(response.getHeader('X-Request-Id') ?? 'unknown');
}

function requireUserId(request: Request): string {
  const user = request.authenticatedUser;
  if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
  return user.id;
}

function mapPrivateCompany(company: CompanyData) {
  return {
    id: company.id,
    name: company.name,
    industry: company.industryKey,
    description: company.description,
    address: company.address,
    contactEmail: company.contactEmail,
    phone: company.contactPhone,
    website: company.website,
    taxCode: company.taxCode,
    verificationStatus: company.verificationStatus,
    verificationNote: company.verificationNote,
    verifiedAt: company.verifiedAt,
    logoFileId: company.logoFileId,
    coverFileId: company.coverFileId,
  };
}

function mapPublicCompany(company: CompanyData) {
  return {
    id: company.id,
    name: company.name,
    industry: company.industryKey,
    description: company.description,
    address: company.address,
    website: company.website,
    verificationStatus: company.verificationStatus,
    verifiedAt: company.verifiedAt,
    logoFileId: company.logoFileId,
    coverFileId: company.coverFileId,
  };
}

function validateIndustry(value: string | undefined, catalogs: ConfiguredCatalogs): void {
  if (value && !catalogs.industries.some(({ key }) => key === value)) {
    throw new HttpError(400, 'VALIDATION_ERROR', 'industry is not in the configured catalog.', {
      field: 'industry',
      allowedValues: catalogs.industries.map(({ key }) => key),
    });
  }
}

async function validateOwnedImage(
  prisma: PrismaClient,
  userId: string,
  id: string | null | undefined,
  purpose: typeof FilePurpose.COMPANY_LOGO | typeof FilePurpose.COMPANY_COVER,
): Promise<void> {
  if (!id) return;
  const file = await prisma.storedFile.findFirst({
    where: { id, ownerUserId: userId, purpose },
    select: { id: true },
  });
  if (!file) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Company image file was not found.');
}

export function createCompaniesRouter(options: {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  catalogs: ConfiguredCatalogs;
  now?: () => Date;
}): Router {
  const router = Router();
  const identity = createIdentityMiddleware(options.identityVerifier);
  const account = createAccountMiddleware(options.prisma);
  const recruiter = allowRoles('RECRUITER');
  const candidateOrRecruiter = allowRoles('CANDIDATE', 'RECRUITER');
  const now = options.now ?? (() => new Date());

  router.get('/v1/companies', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Company database is not configured.');
    const companies = await options.prisma.company.findMany({
      where: { recruiters: { some: { recruiterUserId: requireUserId(request), endedAt: null } } },
      orderBy: [{ name: 'asc' }, { id: 'asc' }],
    });
    response.json({ success: true, data: companies.map(mapPrivateCompany), requestId: requestId(response) });
  });

  router.post('/v1/companies', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Company database is not configured.');
    const input = CompanyCreateInput.parse(request.body);
    validateIndustry(input.industry, options.catalogs);
    const userId = requireUserId(request);
    await Promise.all([
      validateOwnedImage(options.prisma, userId, input.logoFileId, FilePurpose.COMPANY_LOGO),
      validateOwnedImage(options.prisma, userId, input.coverFileId, FilePurpose.COMPANY_COVER),
    ]);
    const company = await options.prisma.company.create({
      data: {
        name: input.name,
        industryKey: input.industry,
        description: input.description,
        address: input.address,
        contactEmail: input.contactEmail,
        contactPhone: input.phone,
        website: input.website ?? null,
        taxCode: input.taxCode ?? null,
        logoFileId: input.logoFileId ?? null,
        coverFileId: input.coverFileId ?? null,
        recruiters: { create: { recruiterUserId: userId } },
      },
    });
    response.status(201).json({ success: true, data: mapPrivateCompany(company), requestId: requestId(response) });
  });

  router.get('/v1/companies/:companyId/moderation-notices', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The moderation notice database is not configured.');
    const companyId = z.uuid().parse(request.params.companyId);
    const userId = requireUserId(request);
    const company = await options.prisma.company.findFirst({
      where: { id: companyId, recruiters: { some: { recruiterUserId: userId, endedAt: null } } },
      select: { id: true },
    });
    if (!company) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Company was not found.');
    const query = z.object({
      page: z.coerce.number().int().min(1).default(1),
      pageSize: z.coerce.number().int().min(1).max(100).default(20),
    }).strict().parse(request.query);
    const where = {
      publishedAt: { not: null },
      report: { status: 'RESOLVED' as const, job: { is: { companyId } } },
    };
    const [actions, total] = await Promise.all([
      options.prisma.moderationAction.findMany({
        where,
        include: { report: { include: { job: { select: { id: true, title: true } } } } },
        orderBy: [{ publishedAt: 'desc' }, { id: 'desc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      options.prisma.moderationAction.count({ where }),
    ]);
    response.json({
      success: true,
      data: actions.map(({ action, reason, publishedAt, report }) => ({
        action,
        moderationReason: reason,
        publishedReason: report.resolutionReason,
        jobId: report.job.id,
        jobTitle: report.job.title,
        publishedAt,
      })),
      meta: { page: query.page, pageSize: query.pageSize, total },
      requestId: requestId(response),
    });
  });

  router.get('/v1/companies/:companyId', identity, account, candidateOrRecruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Company database is not configured.');
    const companyId = z.uuid().parse(request.params.companyId);
    const userId = requireUserId(request);
    const ownedCompany = request.authenticatedUser!.role === 'RECRUITER'
      ? await options.prisma.company.findFirst({
        where: { id: companyId, recruiters: { some: { recruiterUserId: userId, endedAt: null } } },
      })
      : null;
    if (ownedCompany) {
      response.json({ success: true, data: mapPrivateCompany(ownedCompany), requestId: requestId(response) });
      return;
    }

    const publicCompany = await options.prisma.company.findFirst({
      where: {
        id: companyId,
        name: { not: '' },
        industryKey: { in: options.catalogs.industries.map(({ key }) => key) },
        description: { not: '' },
        address: { not: '' },
        contactEmail: { not: '' },
        contactPhone: { not: '' },
        recruiters: { some: { endedAt: null, recruiter: { status: 'ACTIVE' } } },
        jobs: {
          some: {
            status: 'ACTIVE',
            moderationStatus: 'NORMAL',
            applicationDeadline: { gt: now() },
            title: { not: '' },
            description: { not: '' },
            requirements: { not: '' },
            jobTypeKey: { in: options.catalogs.jobTypes.map(({ key }) => key) },
            workModeKey: { in: options.catalogs.workModes.map(({ key }) => key) },
            location: { not: '' },
            skills: { some: {} },
          },
        },
      },
    });
    if (!publicCompany) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Company was not found.');
    response.json({ success: true, data: mapPublicCompany(publicCompany), requestId: requestId(response) });
  });

  router.patch('/v1/companies/:companyId', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Company database is not configured.');
    const companyId = z.uuid().parse(request.params.companyId);
    const input = CompanyPatchInput.parse(request.body);
    validateIndustry(input.industry, options.catalogs);
    const userId = requireUserId(request);
    const ownedCompany = await options.prisma.company.findFirst({
      where: { id: companyId, recruiters: { some: { recruiterUserId: userId, endedAt: null } } },
      select: { id: true },
    });
    if (!ownedCompany) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Company was not found.');
    await Promise.all([
      validateOwnedImage(options.prisma, userId, input.logoFileId, FilePurpose.COMPANY_LOGO),
      validateOwnedImage(options.prisma, userId, input.coverFileId, FilePurpose.COMPANY_COVER),
    ]);

    const data = {
      ...(input.name === undefined ? {} : { name: input.name }),
      ...(input.industry === undefined ? {} : { industryKey: input.industry }),
      ...(input.description === undefined ? {} : { description: input.description }),
      ...(input.address === undefined ? {} : { address: input.address }),
      ...(input.contactEmail === undefined ? {} : { contactEmail: input.contactEmail }),
      ...(input.phone === undefined ? {} : { contactPhone: input.phone }),
      ...(input.website === undefined ? {} : { website: input.website }),
      ...(input.taxCode === undefined ? {} : { taxCode: input.taxCode }),
      ...(input.logoFileId === undefined ? {} : {
        logoFile: input.logoFileId === null ? { disconnect: true } : { connect: { id: input.logoFileId } },
      }),
      ...(input.coverFileId === undefined ? {} : {
        coverFile: input.coverFileId === null ? { disconnect: true } : { connect: { id: input.coverFileId } },
      }),
    };
    const company = await options.prisma.company.update({ where: { id: companyId }, data });
    response.json({ success: true, data: mapPrivateCompany(company), requestId: requestId(response) });
  });

  router.post('/v1/companies/:companyId/verification', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Company database is not configured.');
    const companyId = z.uuid().parse(request.params.companyId);
    const input = CompanyVerificationSubmitInput.parse(request.body);
    const userId = requireUserId(request);
    const ownedCompany = await options.prisma.company.findFirst({
      where: { id: companyId, recruiters: { some: { recruiterUserId: userId, endedAt: null } } },
      select: { id: true, verificationStatus: true },
    });
    if (!ownedCompany) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Company was not found.');

    const updated = await options.prisma.$transaction(async (transaction) => {
      const company = await transaction.company.update({
        where: { id: companyId },
        data: {
          taxCode: input.taxCode,
          verificationStatus: 'PENDING',
          verificationNote: input.note ?? null,
          verifiedAt: null,
          verifiedById: null,
        },
      });
      await transaction.auditLog.create({
        data: {
          actorUserId: userId,
          action: 'COMPANY_VERIFICATION_SUBMITTED',
          resourceType: 'Company',
          resourceId: companyId,
          reason: input.note ?? `Submitted tax code ${input.taxCode}`,
          requestId: requestId(response),
          metadata: { taxCode: input.taxCode },
        },
      });
      return company;
    });
    response.json({ success: true, data: mapPrivateCompany(updated), requestId: requestId(response) });
  });

  return router;
}
