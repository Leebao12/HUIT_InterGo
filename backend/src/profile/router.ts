import { Router, type Request, type Response } from 'express';
import { z } from 'zod';
import type { ConfiguredCatalogs } from '../config/env.js';
import type { PrismaClient } from '../generated/prisma/client.js';
import { FilePurpose } from '../generated/prisma/enums.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from '../auth/identity-middleware.js';
import type { FirebaseTokenVerifier } from '../auth/types.js';
import { HttpError } from '../shared/http-error.js';
import type { PrivateObjectStore } from '../files/private-object-store.js';
import { cvTextLimit, readCvText, suggestCvFields } from './cv-suggestions.js';

const nullableText = (max: number) => z.string().trim().max(max).nullable().optional();
const dateValue = z.iso.date().nullable().optional();

const ProfilePatch = z.object({
  fullName: z.string().trim().min(1).max(160).optional(),
  phone: z.string().trim().max(40).refine((value) => {
    if (value === '') return true;
    const digits = value.replace(/[ .()-]/g, '');
    return /^\+?\d{7,15}$/.test(digits);
  }, { message: 'Phone number must contain 7 to 15 digits.' }).optional(),
  email: z.string().trim().max(320).toLowerCase().pipe(z.email()).optional(),
  introduction: nullableText(10_000),
  desiredLocation: nullableText(160),
  desiredIndustryKey: nullableText(100),
  desiredEducationKey: nullableText(100),
  desiredJobTypeKey: nullableText(100),
  isOpenToWork: z.boolean().optional(),
  avatarFileId: z.uuid().nullable().optional(),
}).strict().refine((value) => Object.keys(value).length > 0, {
  message: 'At least one profile field is required.',
});

const EducationInput = z.object({
  institution: nullableText(200),
  program: nullableText(200),
  degree: nullableText(160),
  startedAt: dateValue,
  endedAt: dateValue,
  description: nullableText(10_000),
}).strict().refine((value) => !value.startedAt || !value.endedAt || value.endedAt >= value.startedAt, {
  message: 'Education end date must not precede its start date.',
});

const ExperienceInput = z.object({
  organization: nullableText(200),
  title: nullableText(160),
  startedAt: dateValue,
  endedAt: dateValue,
  description: nullableText(10_000),
}).strict().refine((value) => !value.startedAt || !value.endedAt || value.endedAt >= value.startedAt, {
  message: 'Experience end date must not precede its start date.',
});

const LinksInput = z.object({
  items: z.array(z.object({
    label: z.string().trim().min(1).max(100),
    url: z.string().trim().url().max(2048).refine((value) => {
      try {
        return ['https:', 'http:'].includes(new URL(value).protocol);
      } catch {
        return false;
      }
    }),
  }).strict()).max(50),
}).strict();

const SkillIdsInput = z.object({ skillIds: z.array(z.uuid()).max(100) }).strict()
  .refine(({ skillIds }) => new Set(skillIds).size === skillIds.length, {
    message: 'Skill IDs must be unique.',
    path: ['skillIds'],
  });

function requestId(response: Response): string {
  return String(response.getHeader('X-Request-Id') ?? 'unknown');
}

function requireCandidateUserId(request: Request): string {
  const user = request.authenticatedUser;
  if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
  return user.id;
}

function validateCatalogKey(
  value: string | null | undefined,
  label: string,
  options: Array<{ key: string; label: string }>,
): void {
  if (value && !options.some(({ key }) => key === value)) {
    throw new HttpError(400, 'VALIDATION_ERROR', `${label} is not in the configured catalog.`, {
      field: label,
      allowedValues: options.map(({ key }) => key),
    });
  }
}

async function loadCandidateProfile(prisma: PrismaClient, userId: string, accountEmail: string) {
  const profile = await prisma.candidateProfile.findUnique({
    where: { userId },
    include: {
      educations: { orderBy: [{ startDate: 'desc' }, { id: 'asc' }] },
      experiences: { orderBy: [{ startDate: 'desc' }, { id: 'asc' }] },
      skills: { include: { skill: true }, orderBy: { skill: { normalizedName: 'asc' } } },
      personalLinks: { orderBy: [{ label: 'asc' }, { id: 'asc' }] },
      primaryCvFile: true,
    },
  });
  if (!profile) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Candidate profile was not found.');

  return {
    userId: profile.userId,
    fullName: profile.fullName,
    email: profile.contactEmail ?? accountEmail,
    phone: profile.phone ?? '',
    introduction: profile.introduction,
    desiredIndustryKey: profile.desiredIndustryKey,
    desiredEducationKey: profile.desiredEducationKey,
    desiredLocation: profile.desiredLocation,
    desiredJobTypeKey: profile.desiredJobTypeKey,
    isOpenToWork: profile.isOpenToWork,
    avatarFileId: profile.avatarFileId,
    primaryCv: profile.primaryCvFile ? {
      id: profile.primaryCvFile.id,
      purpose: profile.primaryCvFile.purpose,
      mediaType: profile.primaryCvFile.mediaType,
      sizeBytes: Number(profile.primaryCvFile.byteSize),
      createdAt: profile.primaryCvFile.createdAt,
    } : null,
    isComplete: Boolean(profile.contactEmail || profile.phone || accountEmail) &&
      profile.educations.length > 0 && profile.skills.length > 0,
    educations: profile.educations.map(({ institution, program, degree, startDate, endDate, description }) => ({
      institution,
      program,
      degree,
      startedAt: dateOnly(startDate),
      endedAt: dateOnly(endDate),
      description,
    })),
    experiences: profile.experiences.map(({ organization, title, startDate, endDate, description }) => ({
      organization,
      title,
      startedAt: dateOnly(startDate),
      endedAt: dateOnly(endDate),
      description,
    })),
    skills: profile.skills.map(({ skill }) => ({ id: skill.id, name: skill.name })),
    links: profile.personalLinks.map(({ label, url }) => ({ label, url })),
  };
}

function dateOnly(value: Date | null): string | null {
  return value ? value.toISOString().slice(0, 10) : null;
}

function asDate(value: string | null | undefined): Date | null | undefined {
  if (value === undefined) return undefined;
  return value === null ? null : new Date(`${value}T00:00:00.000Z`);
}

export function createProfileRouter(options: {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  catalogs: ConfiguredCatalogs;
  objectStore?: PrivateObjectStore | undefined;
  cvMaxBytes?: number;
}): Router {
  const router = Router();
  const identity = createIdentityMiddleware(options.identityVerifier);
  const account = createAccountMiddleware(options.prisma);
  const candidate = allowRoles('CANDIDATE');

  router.get('/v1/candidate/profile', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The profile database is not configured.');
    const data = await loadCandidateProfile(
      options.prisma,
      requireCandidateUserId(request),
      request.authenticatedUser!.email,
    );
    response.json({ success: true, data, requestId: requestId(response) });
  });

  router.patch('/v1/candidate/profile', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The profile database is not configured.');
    const userId = requireCandidateUserId(request);
    const input = ProfilePatch.parse(request.body);
    validateCatalogKey(input.desiredIndustryKey, 'desiredIndustryKey', options.catalogs.industries);
    validateCatalogKey(input.desiredEducationKey, 'desiredEducationKey', options.catalogs.educationLevels);
    validateCatalogKey(input.desiredJobTypeKey, 'desiredJobTypeKey', options.catalogs.jobTypes);

    if (input.avatarFileId) {
      const file = await options.prisma.storedFile.findFirst({
        where: { id: input.avatarFileId, ownerUserId: userId, purpose: FilePurpose.AVATAR },
        select: { id: true },
      });
      if (!file) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Avatar file was not found.');
    }

    const { avatarFileId, ...profileInput } = input;
    const data: Record<string, unknown> = {};
    if (profileInput.fullName !== undefined) data.fullName = profileInput.fullName;
    if (profileInput.phone !== undefined) data.phone = profileInput.phone || null;
    if (profileInput.email !== undefined) data.contactEmail = profileInput.email;
    if (profileInput.introduction !== undefined) data.introduction = profileInput.introduction;
    if (profileInput.desiredLocation !== undefined) data.desiredLocation = profileInput.desiredLocation;
    if (profileInput.desiredIndustryKey !== undefined) data.desiredIndustryKey = profileInput.desiredIndustryKey;
    if (profileInput.desiredEducationKey !== undefined) data.desiredEducationKey = profileInput.desiredEducationKey;
    if (profileInput.desiredJobTypeKey !== undefined) data.desiredJobTypeKey = profileInput.desiredJobTypeKey;
    if (profileInput.isOpenToWork !== undefined) data.isOpenToWork = profileInput.isOpenToWork;
    if (avatarFileId !== undefined) data.avatarFileId = avatarFileId;

    await options.prisma.$transaction(async (transaction) => {
      await transaction.candidateProfile.update({ where: { userId }, data });
      if (profileInput.fullName !== undefined) {
        await transaction.user.update({ where: { id: userId }, data: { displayName: profileInput.fullName } });
      }
    });
    const result = await loadCandidateProfile(options.prisma, userId, request.authenticatedUser!.email);
    response.json({ success: true, data: result, requestId: requestId(response) });
  });

  router.put('/v1/candidate/profile/educations', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The profile database is not configured.');
    const { items } = z.object({ items: z.array(EducationInput).max(100) }).strict().parse(request.body);
    const userId = requireCandidateUserId(request);
    await options.prisma.$transaction(async (transaction) => {
      await transaction.education.deleteMany({ where: { candidateUserId: userId } });
      if (items.length > 0) {
        await transaction.education.createMany({
          data: items.map((item) => ({
            candidateUserId: userId,
            institution: item.institution ?? null,
            program: item.program ?? null,
            degree: item.degree ?? null,
            startDate: asDate(item.startedAt) ?? null,
            endDate: asDate(item.endedAt) ?? null,
            description: item.description ?? null,
          })),
        });
      }
    });
    const data = await loadCandidateProfile(options.prisma, userId, request.authenticatedUser!.email);
    response.json({ success: true, data: data.educations, requestId: requestId(response) });
  });

  router.put('/v1/candidate/profile/experiences', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The profile database is not configured.');
    const { items } = z.object({ items: z.array(ExperienceInput).max(100) }).strict().parse(request.body);
    const userId = requireCandidateUserId(request);
    await options.prisma.$transaction(async (transaction) => {
      await transaction.experience.deleteMany({ where: { candidateUserId: userId } });
      if (items.length > 0) {
        await transaction.experience.createMany({
          data: items.map((item) => ({
            candidateUserId: userId,
            organization: item.organization ?? null,
            title: item.title ?? null,
            startDate: asDate(item.startedAt) ?? null,
            endDate: asDate(item.endedAt) ?? null,
            description: item.description ?? null,
          })),
        });
      }
    });
    const data = await loadCandidateProfile(options.prisma, userId, request.authenticatedUser!.email);
    response.json({ success: true, data: data.experiences, requestId: requestId(response) });
  });

  router.put('/v1/candidate/profile/skills', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The profile database is not configured.');
    const { skillIds } = SkillIdsInput.parse(request.body);
    const userId = requireCandidateUserId(request);
    const existingSkillCount = await options.prisma.skill.count({ where: { id: { in: skillIds } } });
    if (existingSkillCount !== skillIds.length) {
      throw new HttpError(400, 'VALIDATION_ERROR', 'One or more Skill IDs are not available.');
    }
    await options.prisma.$transaction(async (transaction) => {
      await transaction.candidateSkill.deleteMany({ where: { candidateUserId: userId } });
      if (skillIds.length > 0) {
        await transaction.candidateSkill.createMany({
          data: skillIds.map((skillId) => ({ candidateUserId: userId, skillId })),
        });
      }
    });
    const data = await loadCandidateProfile(options.prisma, userId, request.authenticatedUser!.email);
    response.json({ success: true, data: data.skills, requestId: requestId(response) });
  });

  router.put('/v1/candidate/profile/links', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The profile database is not configured.');
    const { items } = LinksInput.parse(request.body);
    const userId = requireCandidateUserId(request);
    await options.prisma.$transaction(async (transaction) => {
      await transaction.personalLink.deleteMany({ where: { candidateUserId: userId } });
      if (items.length > 0) {
        await transaction.personalLink.createMany({
          data: items.map(({ label, url }) => ({ candidateUserId: userId, label, url })),
        });
      }
    });
    const data = await loadCandidateProfile(options.prisma, userId, request.authenticatedUser!.email);
    response.json({ success: true, data: data.links, requestId: requestId(response) });
  });

  router.get('/v1/skills', identity, account, allowRoles('CANDIDATE', 'RECRUITER'), async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Skill database is not configured.');
    const query = z.object({ q: z.string().trim().max(100).optional(), limit: z.coerce.number().int().min(1).max(100).default(20) }).parse(request.query);
    const skills = await options.prisma.skill.findMany({
      ...(query.q ? { where: { name: { contains: query.q, mode: 'insensitive' as const } } } : {}),
      orderBy: { normalizedName: 'asc' },
      take: query.limit,
      select: { id: true, name: true },
    });
    response.json({ success: true, data: skills, requestId: requestId(response) });
  });

  router.post('/v1/candidate/profile/cv-parse', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The profile database is not configured.');
    const input = z.object({ text: z.string().trim().min(1).max(cvTextLimit).optional() })
      .strict().parse(request.body ?? {});
    let sourceText = input.text;
    if (sourceText === undefined) {
      const userId = requireCandidateUserId(request);
      const profile = await options.prisma.candidateProfile.findUnique({
        where: { userId },
        select: {
          primaryCvFile: { select: { objectPath: true, ownerUserId: true, purpose: true, mediaType: true } },
        },
      });
      const file = profile?.primaryCvFile;
      if (!file || file.ownerUserId !== userId || file.purpose !== FilePurpose.CANDIDATE_CV || file.mediaType !== 'application/pdf') {
        throw new HttpError(422, 'CV_TEXT_UNAVAILABLE', 'A primary CV PDF is required.');
      }
      if (!options.objectStore || options.cvMaxBytes === undefined) {
        throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Private file storage is not configured.');
      }
      sourceText = await readCvText(options.objectStore, file.objectPath, options.cvMaxBytes);
      if (!sourceText) throw new HttpError(422, 'CV_TEXT_UNAVAILABLE', 'No text was found in the CV.');
    }
    const catalogSkills = await options.prisma.skill.findMany({
      select: { id: true, name: true, normalizedName: true },
      orderBy: { normalizedName: 'asc' },
    });
    response.json({
      success: true,
      data: suggestCvFields(sourceText, catalogSkills),
      requestId: requestId(response),
    });
  });

  return router;
}
