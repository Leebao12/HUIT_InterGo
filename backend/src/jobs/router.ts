import { Router, type Request, type Response } from 'express';
import { z } from 'zod';
import type { Prisma, PrismaClient } from '../generated/prisma/client.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from '../auth/identity-middleware.js';
import type { FirebaseTokenVerifier } from '../auth/types.js';
import type { ConfiguredCatalogs } from '../config/env.js';
import { HttpError } from '../shared/http-error.js';
import { publicJobWhere } from './public-job-policy.js';

const JobInclude = {
  company: true,
  skills: {
    include: { skill: true },
    orderBy: { skill: { normalizedName: 'asc' } },
  },
} as const;

type JobWithDetails = Prisma.JobGetPayload<{ include: typeof JobInclude }>;
type JobRepository = Pick<PrismaClient, 'job'>;
type EditableJobStatus = 'DRAFT' | 'ACTIVE' | 'PAUSED';

const ScreeningQuestionSchema = z.object({
  id: z.string().trim().min(1).max(64),
  question: z.string().trim().min(1).max(500),
  required: z.boolean().default(false),
}).strict();

const JobStatusSchema = z.enum(['DRAFT', 'ACTIVE', 'PAUSED', 'CLOSED', 'EXPIRED']);
const JobFields = z.object({
  title: z.string().trim().max(200).optional(),
  description: z.string().trim().optional(),
  requirements: z.string().trim().optional(),
  benefits: z.string().trim().nullable().optional(),
  educationRequirementKey: z.string().trim().max(100).nullable().optional(),
  jobTypeKey: z.string().trim().max(100).nullable().optional(),
  workModeKey: z.string().trim().max(100).nullable().optional(),
  location: z.string().trim().max(200).nullable().optional(),
  salaryMin: z.number().nonnegative().nullable().optional(),
  salaryMax: z.number().nonnegative().nullable().optional(),
  salaryPeriodKey: z.string().trim().max(100).nullable().optional(),
  applicationDeadline: z.iso.datetime({ offset: true }).optional(),
  screeningQuestions: z.array(ScreeningQuestionSchema).max(5).optional(),
  skillIds: z.array(z.uuid()).max(100).optional().refine((ids) => ids === undefined || new Set(ids).size === ids.length, {
    message: 'Skill IDs must be unique.',
  }),
}).strict();

const JobCreateInput = JobFields.extend({
  companyId: z.uuid(),
  applicationDeadline: z.iso.datetime({ offset: true }),
  skillIds: z.array(z.uuid()).max(100).default([]).refine((ids) => new Set(ids).size === ids.length, {
    message: 'Skill IDs must be unique.',
  }),
}).strict().superRefine((value, context) => {
  if (value.salaryMin != null && value.salaryMax != null && value.salaryMin > value.salaryMax) {
    context.addIssue({ code: 'custom', path: ['salaryMax'], message: 'salaryMax must be greater than or equal to salaryMin.' });
  }
});

const JobPatchInput = JobFields.refine((value) => Object.keys(value).length > 0, {
  message: 'At least one Job field is required.',
}).superRefine((value, context) => {
  if (value.salaryMin != null && value.salaryMax != null && value.salaryMin > value.salaryMax) {
    context.addIssue({ code: 'custom', path: ['salaryMax'], message: 'salaryMax must be greater than or equal to salaryMin.' });
  }
});

const QueryBase = {
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(100).default(20),
};

const SkillIdsQuery = z.preprocess(
  (value) => value === undefined ? [] : Array.isArray(value) ? value : [value],
  z.array(z.uuid()).max(20),
);

const JobListQuery = z.object({
  ...QueryBase,
  q: z.string().trim().max(160).optional(),
  skillIds: SkillIdsQuery,
  location: z.string().trim().max(200).optional(),
  industry: z.string().trim().max(100).optional(),
  jobType: z.string().trim().max(100).optional(),
  workMode: z.string().trim().max(100).optional(),
  salaryMin: z.coerce.number().nonnegative().optional(),
  sort: z.enum(['newest', 'salary_desc']).default('newest'),
});

const CompanyJobQuery = z.object({
  ...QueryBase,
  status: JobStatusSchema.optional(),
});

function requestId(response: Response): string {
  return String(response.getHeader('X-Request-Id') ?? 'unknown');
}

function requireUserId(request: Request): string {
  const user = request.authenticatedUser;
  if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
  return user.id;
}

function mapJob(job: JobWithDetails) {
  return {
    id: job.id,
    companyId: job.companyId,
    company: {
      id: job.company.id,
      name: job.company.name,
      industry: job.company.industryKey,
      description: job.company.description,
      address: job.company.address,
      website: job.company.website,
      verificationStatus: (job.company as { verificationStatus?: string }).verificationStatus ?? 'UNVERIFIED',
      logoFileId: job.company.logoFileId,
      coverFileId: job.company.coverFileId,
    },
    title: job.title,
    description: job.description,
    requirements: job.requirements,
    benefits: job.benefits,
    educationRequirementKey: job.educationRequirementKey,
    jobTypeKey: job.jobTypeKey,
    workModeKey: job.workModeKey,
    location: job.location,
    salaryMin: job.salaryMinimum == null ? null : Number(job.salaryMinimum),
    salaryMax: job.salaryMaximum == null ? null : Number(job.salaryMaximum),
    salaryPeriodKey: job.salaryPeriodKey,
    applicationDeadline: job.applicationDeadline,
    status: job.status,
    moderationStatus: job.moderationStatus,
    viewCount: (job as { viewCount?: number }).viewCount ?? 0,
    screeningQuestions: Array.isArray((job as { screeningQuestions?: unknown }).screeningQuestions)
      ? (job as { screeningQuestions: unknown[] }).screeningQuestions
      : [],
    skillIds: job.skills.map(({ skillId }) => skillId),
    skills: job.skills.map(({ skill }) => ({ id: skill.id, name: skill.name })),
    createdAt: job.createdAt,
  };
}

function ownedJobWhere(jobId: string, userId: string): Prisma.JobWhereInput {
  return {
    id: jobId,
    company: { is: { recruiters: { some: { recruiterUserId: userId, endedAt: null } } } },
  };
}

async function findOwnedJob(repository: JobRepository, userId: string, jobId: string) {
  return repository.job.findFirst({ where: ownedJobWhere(jobId, userId), include: JobInclude });
}

function validateCatalogKey(
  value: string | null | undefined,
  field: string,
  options: Array<{ key: string; label: string }>,
): void {
  if (value != null && !options.some(({ key }) => key === value)) {
    throw new HttpError(400, 'VALIDATION_ERROR', `${field} is not in the configured catalog.`, {
      field,
      allowedValues: options.map(({ key }) => key),
    });
  }
}

async function validateSkillIds(prisma: PrismaClient, skillIds: string[] | undefined): Promise<void> {
  if (!skillIds || skillIds.length === 0) return;
  const count = await prisma.skill.count({ where: { id: { in: skillIds } } });
  if (count !== skillIds.length) throw new HttpError(400, 'VALIDATION_ERROR', 'One or more Skill IDs are not available.');
}

function assertPublishReady(job: JobWithDetails, catalogs: ConfiguredCatalogs, now: Date): void {
  validateCatalogKey(job.company.industryKey, 'industry', catalogs.industries);
  validateCatalogKey(job.jobTypeKey, 'jobTypeKey', catalogs.jobTypes);
  validateCatalogKey(job.workModeKey, 'workModeKey', catalogs.workModes);
  validateCatalogKey(job.educationRequirementKey, 'educationRequirementKey', catalogs.educationLevels);
  validateCatalogKey(job.salaryPeriodKey, 'salaryPeriodKey', catalogs.salaryPeriods);
  const missingFields: string[] = [];
  const required: Array<[string, string | null | undefined]> = [
    ['company.name', job.company.name],
    ['company.industry', job.company.industryKey],
    ['company.description', job.company.description],
    ['company.address', job.company.address],
    ['company.contactEmail', job.company.contactEmail],
    ['company.contactPhone', job.company.contactPhone],
    ['title', job.title],
    ['description', job.description],
    ['requirements', job.requirements],
    ['jobTypeKey', job.jobTypeKey],
    ['workModeKey', job.workModeKey],
    ['location', job.location],
  ];
  for (const [field, value] of required) {
    if (!value?.trim()) missingFields.push(field);
  }
  if (job.applicationDeadline <= now) missingFields.push('applicationDeadline');
  if (job.skills.length === 0) missingFields.push('skillIds');
  if (missingFields.length > 0) {
    throw new HttpError(409, 'JOB_STATE_INVALID', 'The Job is not ready to publish.', { missingFields });
  }
}

function pagination(page: number, pageSize: number, total: number) {
  return { page, pageSize, total };
}

export function createJobsRouter(options: {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  catalogs: ConfiguredCatalogs;
  editableStatuses: EditableJobStatus[];
  recommendationLocationMatchMode?: 'EXACT' | 'CONTAINS_INSENSITIVE';
  now?: () => Date;
}): Router {
  const router = Router();
  const identity = createIdentityMiddleware(options.identityVerifier);
  const account = createAccountMiddleware(options.prisma);
  const candidate = allowRoles('CANDIDATE');
  const recruiter = allowRoles('RECRUITER');
  const candidateOrRecruiter = allowRoles('CANDIDATE', 'RECRUITER');
  const now = options.now ?? (() => new Date());

  router.get('/v1/companies/:companyId/jobs', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const companyId = z.uuid().parse(request.params.companyId);
    const query = CompanyJobQuery.parse(request.query);
    const userId = requireUserId(request);
    const ownedCompany = await options.prisma.company.findFirst({
      where: { id: companyId, recruiters: { some: { recruiterUserId: userId, endedAt: null } } },
      select: { id: true },
    });
    if (!ownedCompany) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Company was not found.');
    const where: Prisma.JobWhereInput = {
      companyId,
      ...(query.status ? { status: query.status } : {}),
    };
    const [jobs, total] = await Promise.all([
      options.prisma.job.findMany({
        where,
        include: JobInclude,
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      options.prisma.job.count({ where }),
    ]);
    response.json({
      success: true,
      data: jobs.map(mapJob),
      meta: pagination(query.page, query.pageSize, total),
      requestId: requestId(response),
    });
  });

  router.get('/v1/jobs', async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const query = JobListQuery.parse(request.query);
    const publicWhere = publicJobWhere(now(), options.catalogs);
    const where: Prisma.JobWhereInput = {
      AND: [
        publicWhere,
        ...(query.q ? [{
          OR: [
            { title: { contains: query.q, mode: 'insensitive' as const } },
            { description: { contains: query.q, mode: 'insensitive' as const } },
            { company: { is: { name: { contains: query.q, mode: 'insensitive' as const } } } },
          ],
        }] : []),
        ...(query.location ? [{ location: { contains: query.location, mode: 'insensitive' as const } }] : []),
        ...(query.industry ? [{ company: { is: { industryKey: query.industry } } }] : []),
        ...(query.jobType ? [{ jobTypeKey: query.jobType }] : []),
        ...(query.workMode ? [{ workModeKey: query.workMode }] : []),
        ...(query.salaryMin !== undefined
          ? [{
              OR: [
                { salaryMaximum: { gte: query.salaryMin } },
                { salaryMinimum: { gte: query.salaryMin } },
              ],
            }]
          : []),
        ...(query.skillIds.length > 0 ? [{ skills: { some: { skillId: { in: query.skillIds } } } }] : []),
      ],
    };
    const orderBy: Prisma.JobOrderByWithRelationInput[] = query.sort === 'salary_desc'
      ? [{ salaryMaximum: { sort: 'desc', nulls: 'last' } }, { salaryMinimum: { sort: 'desc', nulls: 'last' } }, { createdAt: 'desc' }]
      : [{ createdAt: 'desc' }, { id: 'desc' }];
    const [jobs, total] = await Promise.all([
      options.prisma.job.findMany({
        where,
        include: JobInclude,
        orderBy,
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      options.prisma.job.count({ where }),
    ]);
    response.json({
      success: true,
      data: jobs.map(mapJob),
      meta: pagination(query.page, query.pageSize, total),
      requestId: requestId(response),
    });
  });

  router.get('/v1/public/jobs/:jobId', async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const jobId = z.uuid().parse(request.params.jobId);
    const publicJob = await options.prisma.job.findFirst({
      where: { AND: [{ id: jobId }, publicJobWhere(now(), options.catalogs)] },
      include: JobInclude,
    });
    if (!publicJob) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job was not found.');
    if (typeof options.prisma.job.updateMany === 'function') {
      try {
        await options.prisma.job.updateMany({ where: { id: jobId }, data: { viewCount: { increment: 1 } } });
      } catch {
        // Ignore view count increment errors on read
      }
    }
    response.json({ success: true, data: mapJob(publicJob), requestId: requestId(response) });
  });

  router.get('/v1/jobs/recommendations', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const query = z.object(QueryBase).parse(request.query);
    const userId = requireUserId(request);
    const profile = await options.prisma.candidateProfile.findUnique({
      where: { userId },
      select: {
        desiredIndustryKey: true,
        desiredEducationKey: true,
        desiredLocation: true,
        desiredJobTypeKey: true,
        skills: { select: { skillId: true } },
      },
    });
    const skillIds = profile?.skills.map(({ skillId }) => skillId) ?? [];
    if (skillIds.length === 0) {
      response.json({
        success: true,
        data: [],
        meta: pagination(query.page, query.pageSize, 0),
        requestId: requestId(response),
      });
      return;
    }
    const preferredLocation = profile?.desiredLocation?.trim();
    if (preferredLocation && !options.recommendationLocationMatchMode) {
      throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Recommendation location matching is not configured.', { openItem: 'BIZ-09' });
    }
    const where: Prisma.JobWhereInput = {
      AND: [
        publicJobWhere(now(), options.catalogs),
        { skills: { some: { skillId: { in: skillIds } } } },
        { applications: { none: { candidateUserId: userId } } },
      ],
    };
    const matchedJobs = await options.prisma.job.findMany({
      where,
      include: JobInclude,
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    });
    const matchesLocation = (jobLocation: string | null | undefined) => {
      if (!preferredLocation || !jobLocation) return false;
      const a = jobLocation.trim().toLowerCase();
      const b = preferredLocation.toLowerCase();
      return options.recommendationLocationMatchMode === 'EXACT' ? a === b : a.includes(b);
    };
    const scoreFor = (job: JobWithDetails) => {
      let score = job.skills.filter(({ skillId }) => skillIds.includes(skillId)).length * 3;
      if (profile?.desiredIndustryKey && job.company.industryKey === profile.desiredIndustryKey) score += 2;
      if (profile?.desiredEducationKey && job.educationRequirementKey === profile.desiredEducationKey) score += 1;
      if (profile?.desiredJobTypeKey && job.jobTypeKey === profile.desiredJobTypeKey) score += 1;
      if (matchesLocation(job.location)) score += 2;
      return score;
    };
    const sortedJobs = [...matchedJobs].sort((a, b) => scoreFor(b) - scoreFor(a));
    const total = sortedJobs.length;
    const start = (query.page - 1) * query.pageSize;
    const jobs = sortedJobs.slice(start, start + query.pageSize);
    const reasonsFor = (job: JobWithDetails) => [
      ...job.skills.filter(({ skillId }) => skillIds.includes(skillId)).map(({ skill }) => `Kỹ năng phù hợp: ${skill.name}`),
      ...(profile?.desiredIndustryKey && job.company.industryKey === profile.desiredIndustryKey
        ? [`Ngành nghề phù hợp: ${options.catalogs.industries.find(({ key }) => key === profile.desiredIndustryKey)?.label ?? profile.desiredIndustryKey}`]
        : []),
      ...(profile?.desiredEducationKey && job.educationRequirementKey === profile.desiredEducationKey
        ? [`Trình độ phù hợp: ${options.catalogs.educationLevels.find(({ key }) => key === profile.desiredEducationKey)?.label ?? profile.desiredEducationKey}`]
        : []),
      ...(profile?.desiredJobTypeKey && job.jobTypeKey === profile.desiredJobTypeKey
        ? [`Loại công việc phù hợp: ${options.catalogs.jobTypes.find(({ key }) => key === profile.desiredJobTypeKey)?.label ?? profile.desiredJobTypeKey}`]
        : []),
      ...(matchesLocation(job.location) ? [`Địa điểm phù hợp: ${job.location}`] : []),
    ];
    response.json({
      success: true,
      data: jobs.map((job) => ({ ...mapJob(job), matchReasons: reasonsFor(job) })),
      meta: pagination(query.page, query.pageSize, total),
      requestId: requestId(response),
    });
  });

  router.post('/v1/jobs', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const input = JobCreateInput.parse(request.body);
    validateCatalogKey(input.educationRequirementKey, 'educationRequirementKey', options.catalogs.educationLevels);
    validateCatalogKey(input.jobTypeKey, 'jobTypeKey', options.catalogs.jobTypes);
    validateCatalogKey(input.workModeKey, 'workModeKey', options.catalogs.workModes);
    validateCatalogKey(input.salaryPeriodKey, 'salaryPeriodKey', options.catalogs.salaryPeriods);
    const userId = requireUserId(request);
    const ownedCompany = await options.prisma.company.findFirst({
      where: { id: input.companyId, recruiters: { some: { recruiterUserId: userId, endedAt: null } } },
      select: { id: true },
    });
    if (!ownedCompany) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Company was not found.');
    await validateSkillIds(options.prisma, input.skillIds);
    const job = await options.prisma.job.create({
      data: {
        company: { connect: { id: input.companyId } },
        title: input.title ?? '',
        description: input.description ?? '',
        requirements: input.requirements ?? '',
        benefits: input.benefits ?? null,
        educationRequirementKey: input.educationRequirementKey ?? null,
        jobTypeKey: input.jobTypeKey ?? null,
        workModeKey: input.workModeKey ?? null,
        location: input.location ?? null,
        salaryMinimum: input.salaryMin ?? null,
        salaryMaximum: input.salaryMax ?? null,
        salaryPeriodKey: input.salaryPeriodKey ?? null,
        applicationDeadline: new Date(input.applicationDeadline),
        ...(input.screeningQuestions !== undefined ? { screeningQuestions: input.screeningQuestions } : {}),
        skills: { create: input.skillIds.map((skillId) => ({ skill: { connect: { id: skillId } } })) },
        statusHistory: { create: { fromStatus: null, toStatus: 'DRAFT', actorType: 'USER', actorUserId: userId } },
      },
      include: JobInclude,
    });
    response.status(201).json({ success: true, data: mapJob(job), requestId: requestId(response) });
  });

  router.get('/v1/jobs/:jobId', identity, account, candidateOrRecruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const jobId = z.uuid().parse(request.params.jobId);
    const userId = requireUserId(request);
    const ownedJob = request.authenticatedUser!.role === 'RECRUITER'
      ? await findOwnedJob(options.prisma, userId, jobId)
      : null;
    if (ownedJob) {
      response.json({ success: true, data: mapJob(ownedJob), requestId: requestId(response) });
      return;
    }
    const publicJob = await options.prisma.job.findFirst({
      where: { AND: [{ id: jobId }, publicJobWhere(now(), options.catalogs)] },
      include: JobInclude,
    });
    if (!publicJob) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job was not found.');
    if (typeof options.prisma.job.updateMany === 'function') {
      try {
        await options.prisma.job.updateMany({ where: { id: jobId }, data: { viewCount: { increment: 1 } } });
      } catch {
        // Ignore view count increment errors on read
      }
    }
    let isSaved: boolean | undefined;
    if (request.authenticatedUser!.role === 'CANDIDATE' && typeof options.prisma.savedJob?.findUnique === 'function') {
      const saved = await options.prisma.savedJob.findUnique({
        where: { candidateUserId_jobId: { candidateUserId: userId, jobId } },
        select: { jobId: true },
      });
      isSaved = Boolean(saved);
    }
    response.json({
      success: true,
      data: isSaved === undefined ? mapJob(publicJob) : { ...mapJob(publicJob), isSaved },
      requestId: requestId(response),
    });
  });

  router.patch('/v1/jobs/:jobId', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const jobId = z.uuid().parse(request.params.jobId);
    const input = JobPatchInput.parse(request.body);
    if (options.editableStatuses.length === 0) {
      throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Job editing is disabled until BIZ-16 is configured.', { openItem: 'BIZ-16' });
    }
    validateCatalogKey(input.educationRequirementKey, 'educationRequirementKey', options.catalogs.educationLevels);
    validateCatalogKey(input.jobTypeKey, 'jobTypeKey', options.catalogs.jobTypes);
    validateCatalogKey(input.workModeKey, 'workModeKey', options.catalogs.workModes);
    validateCatalogKey(input.salaryPeriodKey, 'salaryPeriodKey', options.catalogs.salaryPeriods);
    const userId = requireUserId(request);
    if (input.skillIds !== undefined) await validateSkillIds(options.prisma, input.skillIds);

    const updated = await options.prisma.$transaction(async (transaction) => {
      const current = await findOwnedJob(transaction as unknown as JobRepository, userId, jobId);
      if (!current) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job was not found.');
      if (current.moderationStatus === 'HIDDEN') {
        throw new HttpError(409, 'JOB_STATE_INVALID', 'A hidden Job cannot be edited.');
      }
      if (!options.editableStatuses.includes(current.status as EditableJobStatus)) {
        throw new HttpError(409, 'JOB_STATE_INVALID', 'This Job lifecycle state does not permit editing.', { status: current.status });
      }
      const salaryMin = input.salaryMin === undefined ? current.salaryMinimum == null ? null : Number(current.salaryMinimum) : input.salaryMin;
      const salaryMax = input.salaryMax === undefined ? current.salaryMaximum == null ? null : Number(current.salaryMaximum) : input.salaryMax;
      if (salaryMin != null && salaryMax != null && salaryMin > salaryMax) {
        throw new HttpError(400, 'VALIDATION_ERROR', 'salaryMin must be less than or equal to salaryMax.', { field: 'salaryMin' });
      }
      const { skillIds, applicationDeadline } = input;
      const data = {
        ...(input.title === undefined ? {} : { title: input.title }),
        ...(input.description === undefined ? {} : { description: input.description }),
        ...(input.requirements === undefined ? {} : { requirements: input.requirements }),
        ...(input.benefits === undefined ? {} : { benefits: input.benefits }),
        ...(input.educationRequirementKey === undefined ? {} : { educationRequirementKey: input.educationRequirementKey }),
        ...(input.jobTypeKey === undefined ? {} : { jobTypeKey: input.jobTypeKey }),
        ...(input.workModeKey === undefined ? {} : { workModeKey: input.workModeKey }),
        ...(input.location === undefined ? {} : { location: input.location }),
        ...(input.salaryPeriodKey === undefined ? {} : { salaryPeriodKey: input.salaryPeriodKey }),
        ...(input.salaryMin === undefined ? {} : { salaryMinimum: input.salaryMin }),
        ...(input.salaryMax === undefined ? {} : { salaryMaximum: input.salaryMax }),
        ...(input.screeningQuestions === undefined ? {} : { screeningQuestions: input.screeningQuestions }),
        ...(applicationDeadline === undefined ? {} : { applicationDeadline: new Date(applicationDeadline) }),
      };
      const updateResult = await transaction.job.updateMany({
        where: {
          ...ownedJobWhere(jobId, userId),
          status: current.status,
          moderationStatus: 'NORMAL',
        },
        data,
      });
      if (updateResult.count !== 1) throw new HttpError(409, 'JOB_STATE_INVALID', 'The Job changed before the edit was saved.');
      if (skillIds !== undefined) {
        await transaction.jobSkill.deleteMany({ where: { jobId } });
        if (skillIds.length > 0) {
          await transaction.jobSkill.createMany({ data: skillIds.map((skillId) => ({ jobId, skillId })) });
        }
      }
      const updatedJob = await transaction.job.findUnique({ where: { id: jobId }, include: JobInclude });
      if (!updatedJob) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job was not found.');
      return updatedJob as JobWithDetails;
    });
    response.json({ success: true, data: mapJob(updated), requestId: requestId(response) });
  });

  router.post('/v1/jobs/:jobId/publish', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const jobId = z.uuid().parse(request.params.jobId);
    const userId = requireUserId(request);
    const published = await options.prisma.$transaction(async (transaction) => {
      const job = await findOwnedJob(transaction as unknown as JobRepository, userId, jobId);
      if (!job) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job was not found.');
      if (job.status !== 'DRAFT' || job.moderationStatus !== 'NORMAL') {
        throw new HttpError(409, 'JOB_STATE_INVALID', 'Only a normal DRAFT Job can be published.');
      }
      const transitionAt = now();
      assertPublishReady(job, options.catalogs, transitionAt);
      const result = await transaction.job.updateMany({
        where: {
          ...ownedJobWhere(jobId, userId),
          status: 'DRAFT',
          moderationStatus: 'NORMAL',
          applicationDeadline: { gt: transitionAt },
        },
        data: { status: 'ACTIVE' },
      });
      if (result.count !== 1) throw new HttpError(409, 'JOB_STATE_INVALID', 'The Job changed before it could be published.');
      await transaction.jobStatusHistory.create({
        data: { jobId, fromStatus: 'DRAFT', toStatus: 'ACTIVE', actorType: 'USER', actorUserId: userId },
      });
      if (typeof (transaction as unknown as { jobAlert?: { findMany?: unknown } }).jobAlert?.findMany === 'function') {
        const alerts = await transaction.jobAlert.findMany({
          where: { candidate: { status: 'ACTIVE' } },
          take: 200,
        });
        const jobSalary = Number(job.salaryMaximum ?? job.salaryMinimum ?? 0);
        const titleLower = `${job.title} ${job.description}`.toLowerCase();
        const locationLower = (job.location ?? '').toLowerCase();
        const matchedUsers = new Set<string>();
        for (const alert of alerts) {
          if (alert.industryKey && alert.industryKey !== job.company.industryKey) continue;
          if (alert.jobTypeKey && alert.jobTypeKey !== job.jobTypeKey) continue;
          if (alert.workModeKey && alert.workModeKey !== job.workModeKey) continue;
          if (alert.location && !locationLower.includes(alert.location.toLowerCase())) continue;
          if (alert.keyword && !titleLower.includes(alert.keyword.toLowerCase())) continue;
          if (alert.salaryMin != null && jobSalary < Number(alert.salaryMin)) continue;
          matchedUsers.add(alert.candidateUserId);
        }
        for (const recipientUserId of matchedUsers) {
          const title = 'Việc làm mới phù hợp với bạn';
          const body = `${job.title} tại ${job.company.name}`;
          const notification = await transaction.notification.create({
            data: {
              userId: recipientUserId,
              category: 'JOB_ALERT',
              eventKey: 'JOB_ALERT_MATCHED',
              title,
              body,
              resourceType: 'JOB',
              resourceId: jobId,
              createdAt: transitionAt,
            },
          });
          await transaction.outboxEvent.create({
            data: {
              eventType: 'JOB_ALERT_MATCHED',
              aggregateType: 'JOB',
              aggregateId: jobId,
              payload: {
                recipientUserId,
                notificationId: notification.id,
                title,
                body,
                category: 'JOB_ALERT',
                targetType: 'JOB',
                targetId: jobId,
              },
              createdAt: transitionAt,
            },
          });
        }
      }
      return transaction.job.findUnique({ where: { id: jobId }, include: JobInclude }) as Promise<JobWithDetails | null>;
    });
    if (!published) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job was not found.');
    response.json({ success: true, data: mapJob(published), requestId: requestId(response) });
  });

  router.patch('/v1/jobs/:jobId/lifecycle', identity, account, recruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const jobId = z.uuid().parse(request.params.jobId);
    const { action } = z.object({ action: z.enum(['PAUSE', 'RESUME', 'CLOSE']) }).strict().parse(request.body);
    const userId = requireUserId(request);
    const resultJob = await options.prisma.$transaction(async (transaction) => {
      const current = await findOwnedJob(transaction as unknown as JobRepository, userId, jobId);
      if (!current) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job was not found.');
      if (current.moderationStatus === 'HIDDEN') {
        throw new HttpError(409, 'JOB_STATE_INVALID', 'A hidden Job cannot be changed.');
      }
      const transitionAt = now();
      if (current.applicationDeadline <= transitionAt) {
        throw new HttpError(409, 'JOB_STATE_INVALID', 'The Job deadline has passed and is awaiting system expiry.');
      }
      let fromStatus: 'ACTIVE' | 'PAUSED';
      let toStatus: 'ACTIVE' | 'PAUSED' | 'CLOSED';
      if (action === 'PAUSE' && current.status === 'ACTIVE') {
        fromStatus = 'ACTIVE';
        toStatus = 'PAUSED';
      } else if (action === 'RESUME' && current.status === 'PAUSED') {
        assertPublishReady(current, options.catalogs, transitionAt);
        fromStatus = 'PAUSED';
        toStatus = 'ACTIVE';
      } else if (action === 'CLOSE' && (current.status === 'ACTIVE' || current.status === 'PAUSED')) {
        fromStatus = current.status;
        toStatus = 'CLOSED';
      } else {
        throw new HttpError(409, 'JOB_STATE_INVALID', `Action ${action} is not allowed from ${current.status}.`, { status: current.status, action });
      }
      const updated = await transaction.job.updateMany({
        where: {
          ...ownedJobWhere(jobId, userId),
          status: fromStatus,
          moderationStatus: 'NORMAL',
          applicationDeadline: { gt: transitionAt },
        },
        data: { status: toStatus },
      });
      if (updated.count !== 1) throw new HttpError(409, 'JOB_STATE_INVALID', 'The Job changed before the lifecycle transition completed.');
      await transaction.jobStatusHistory.create({
        data: { jobId, fromStatus, toStatus, actorType: 'USER', actorUserId: userId },
      });
      return transaction.job.findUnique({ where: { id: jobId }, include: JobInclude }) as Promise<JobWithDetails | null>;
    });
    if (!resultJob) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job was not found.');
    response.json({ success: true, data: mapJob(resultJob), requestId: requestId(response) });
  });

  router.put('/v1/jobs/:jobId/save', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const jobId = z.uuid().parse(request.params.jobId);
    const job = await options.prisma.job.findFirst({
      where: { AND: [{ id: jobId }, publicJobWhere(now(), options.catalogs)] },
      select: { id: true },
    });
    if (!job) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job is not available to save.');
    await options.prisma.savedJob.createMany({
      data: [{ candidateUserId: requireUserId(request), jobId }],
      skipDuplicates: true,
    });
    response.status(204).end();
  });

  router.delete('/v1/jobs/:jobId/save', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const jobId = z.uuid().parse(request.params.jobId);
    await options.prisma.savedJob.deleteMany({ where: { candidateUserId: requireUserId(request), jobId } });
    response.status(204).end();
  });

  router.get('/v1/saved-jobs', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const query = z.object(QueryBase).parse(request.query);
    const where = {
      candidateUserId: requireUserId(request),
      job: { is: publicJobWhere(now(), options.catalogs) },
    };
    const [savedJobs, total] = await Promise.all([
      options.prisma.savedJob.findMany({
        where,
        include: { job: { include: JobInclude } },
        orderBy: [{ createdAt: 'desc' }, { jobId: 'desc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      options.prisma.savedJob.count({ where }),
    ]);
    response.json({
      success: true,
      data: savedJobs.map(({ job }) => mapJob(job)),
      meta: pagination(query.page, query.pageSize, total),
      requestId: requestId(response),
    });
  });

  router.get('/v1/job-alerts', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const alerts = await options.prisma.jobAlert.findMany({
      where: { candidateUserId: requireUserId(request) },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: 20,
    });
    response.json({
      success: true,
      data: alerts.map((a) => ({
        id: a.id,
        keyword: a.keyword,
        industryKey: a.industryKey,
        location: a.location,
        jobTypeKey: a.jobTypeKey,
        workModeKey: a.workModeKey,
        salaryMin: a.salaryMin == null ? null : Number(a.salaryMin),
        createdAt: a.createdAt,
      })),
      requestId: requestId(response),
    });
  });

  router.post('/v1/job-alerts', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const input = z.object({
      keyword: z.string().trim().max(160).nullable().optional(),
      industryKey: z.string().trim().max(100).nullable().optional(),
      location: z.string().trim().max(160).nullable().optional(),
      jobTypeKey: z.string().trim().max(100).nullable().optional(),
      workModeKey: z.string().trim().max(100).nullable().optional(),
      salaryMin: z.number().nonnegative().nullable().optional(),
    }).strict().parse(request.body);
    validateCatalogKey(input.industryKey, 'industryKey', options.catalogs.industries);
    validateCatalogKey(input.jobTypeKey, 'jobTypeKey', options.catalogs.jobTypes);
    validateCatalogKey(input.workModeKey, 'workModeKey', options.catalogs.workModes);

    const alert = await options.prisma.jobAlert.create({
      data: {
        candidateUserId: requireUserId(request),
        keyword: input.keyword ?? null,
        industryKey: input.industryKey ?? null,
        location: input.location ?? null,
        jobTypeKey: input.jobTypeKey ?? null,
        workModeKey: input.workModeKey ?? null,
        salaryMin: input.salaryMin ?? null,
      },
    });
    response.status(201).json({
      success: true,
      data: {
        id: alert.id,
        keyword: alert.keyword,
        industryKey: alert.industryKey,
        location: alert.location,
        jobTypeKey: alert.jobTypeKey,
        workModeKey: alert.workModeKey,
        salaryMin: alert.salaryMin == null ? null : Number(alert.salaryMin),
        createdAt: alert.createdAt,
      },
      requestId: requestId(response),
    });
  });

  router.delete('/v1/job-alerts/:alertId', identity, account, candidate, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Job database is not configured.');
    const alertId = z.uuid().parse(request.params.alertId);
    const deleted = await options.prisma.jobAlert.deleteMany({
      where: { id: alertId, candidateUserId: requireUserId(request) },
    });
    if (deleted.count === 0) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Job alert was not found.');
    response.status(204).end();
  });

  return router;
}
