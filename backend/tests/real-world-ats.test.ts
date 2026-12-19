import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app.js';
import { createCompaniesRouter } from '../src/companies/router.js';
import { createAdminRouter } from '../src/admin/router.js';
import { createRecruiterAtsRouter } from '../src/recruiter/ats-router.js';
import { createJobsRouter } from '../src/jobs/router.js';
import { createProfileRouter } from '../src/profile/router.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';

const catalogs = {
  jobTypes: [{ key: 'INTERNSHIP', label: 'Internship' }],
  workModes: [{ key: 'HYBRID', label: 'Hybrid' }],
  industries: [{ key: 'TECH', label: 'Technology' }],
  educationLevels: [{ key: 'BACHELOR', label: 'Bachelor' }],
  salaryPeriods: [{ key: 'MONTHLY', label: 'Monthly' }],
  interviewModes: [{ key: 'ONLINE', label: 'Online' }],
};

const verifier = (uid: string) => ({
  verify: vi.fn().mockResolvedValue({ uid, email: `${uid}@interngo.test` }),
});

describe('Real-world ATS enhancements', () => {
  it('submits company KYC verification and lets Admin verify it', async () => {
    const companyId = '30000000-0000-4000-8000-000000000001';
    const baseCompany = {
      id: companyId,
      name: 'InternGo Labs',
      industryKey: 'TECH',
      description: 'Tech',
      address: 'HCMC',
      contactEmail: 'hr@interngo.test',
      contactPhone: '0900000000',
      website: null,
      taxCode: '0312345678',
      verificationStatus: 'PENDING',
      verificationNote: 'GPKD',
      verifiedAt: null,
      logoFileId: null,
      coverFileId: null,
      recruiters: [{ recruiterUserId: 'rec-1' }],
    };

    const tx = {
      company: {
        findUnique: vi.fn().mockResolvedValue(baseCompany),
        update: vi.fn().mockImplementation(async ({ data }: { data: Record<string, unknown> }) => ({
          ...baseCompany,
          ...data,
        })),
      },
      auditLog: { create: vi.fn().mockResolvedValue({}) },
      notification: { create: vi.fn().mockResolvedValue({ id: 'notif-1' }) },
      outboxEvent: { create: vi.fn().mockResolvedValue({}) },
    };

    const prisma = {
      user: {
        findUnique: vi.fn().mockImplementation(async ({ where }: { where: { firebaseUid: string } }) => (
          where.firebaseUid === 'admin-fb'
            ? { id: 'admin-1', firebaseUid: 'admin-fb', email: 'admin@interngo.test', displayName: 'Admin', role: 'ADMIN', status: 'ACTIVE' }
            : { id: 'rec-1', firebaseUid: 'rec-fb', email: 'rec@interngo.test', displayName: 'Rec', role: 'RECRUITER', status: 'ACTIVE' }
        )),
      },
      company: {
        findFirst: vi.fn().mockResolvedValue(baseCompany),
      },
      $transaction: vi.fn(async (fn: (t: typeof tx) => Promise<unknown>) => fn(tx)),
    } as unknown as PrismaClient;

    const appRec = createApp({ apiRouter: createCompaniesRouter({ prisma, identityVerifier: verifier('rec-fb'), catalogs }) });
    const submitRes = await request(appRec)
      .post(`/api/v1/companies/${companyId}/verification`)
      .set('Authorization', 'Bearer tok')
      .send({ taxCode: '0312345678', note: 'GPKD' });
    expect(submitRes.status).toBe(200);
    expect(submitRes.body.data.verificationStatus).toBe('PENDING');

    const appAdmin = createApp({ apiRouter: createAdminRouter({ prisma, identityVerifier: verifier('admin-fb') }) });
    const verifyRes = await request(appAdmin)
      .patch(`/api/v1/admin/companies/${companyId}/verification`)
      .set('Authorization', 'Bearer tok')
      .send({ status: 'VERIFIED', note: 'Verified MST' });
    expect(verifyRes.status).toBe(200);
    expect(verifyRes.body.data.verificationStatus).toBe('VERIFIED');
    expect(tx.notification.create).toHaveBeenCalledTimes(1);
    expect(tx.outboxEvent.create).toHaveBeenCalledTimes(1);
  });

  it('returns recruiter analytics and open-to-work candidate sourcing list', async () => {
    const prisma = {
      user: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'rec-1', firebaseUid: 'rec-fb', email: 'rec@interngo.test', displayName: 'Rec', role: 'RECRUITER', status: 'ACTIVE',
        }),
      },
      job: {
        findMany: vi.fn().mockResolvedValue([
          { id: 'j1', status: 'ACTIVE', moderationStatus: 'NORMAL', viewCount: 42 },
          { id: 'j2', status: 'PAUSED', moderationStatus: 'NORMAL', viewCount: 8 },
        ]),
      },
      application: {
        groupBy: vi.fn().mockResolvedValue([
          { status: 'SUBMITTED', _count: { _all: 3 } },
          { status: 'INTERVIEW', _count: { _all: 2 } },
        ]),
      },
      interview: { count: vi.fn().mockResolvedValue(2) },
      candidateProfile: {
        findMany: vi.fn().mockResolvedValue([
          {
            userId: 'cand-1',
            fullName: 'Nguyen Van A',
            introduction: 'Flutter developer',
            desiredIndustryKey: 'TECH',
            desiredEducationKey: 'BACHELOR',
            desiredLocation: 'HCMC',
            desiredJobTypeKey: 'INTERNSHIP',
            avatarFileId: null,
            skills: [{ skill: { id: 's1', name: 'Flutter' } }],
          },
        ]),
        count: vi.fn().mockResolvedValue(1),
      },
    } as unknown as PrismaClient;

    const app = createApp({ apiRouter: createRecruiterAtsRouter({ prisma, identityVerifier: verifier('rec-fb') }) });
    const analytics = await request(app).get('/api/v1/recruiter/analytics').set('Authorization', 'Bearer tok');
    expect(analytics.status).toBe(200);
    expect(analytics.body.data).toMatchObject({
      totalJobs: 2,
      activeJobs: 1,
      totalViews: 50,
      totalApplications: 5,
      upcomingInterviews: 2,
    });

    const sourcing = await request(app).get('/api/v1/recruiter/candidates?q=Flutter').set('Authorization', 'Bearer tok');
    expect(sourcing.status).toBe(200);
    expect(sourcing.body.data).toHaveLength(1);
    expect(sourcing.body.data[0].fullName).toBe('Nguyen Van A');
  });

  it('supports JobAlert CRUD and CV skill parsing', async () => {
    const alertId = '40000000-0000-4000-8000-000000000001';
    const prisma = {
      user: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'cand-1', firebaseUid: 'cand-fb', email: 'cand@interngo.test', displayName: 'Cand', role: 'CANDIDATE', status: 'ACTIVE',
        }),
      },
      jobAlert: {
        create: vi.fn().mockResolvedValue({
          id: alertId,
          candidateUserId: 'cand-1',
          keyword: 'Flutter',
          industryKey: 'TECH',
          location: 'HCMC',
          jobTypeKey: 'INTERNSHIP',
          workModeKey: 'HYBRID',
          salaryMin: 5000000,
          createdAt: new Date(),
        }),
        findMany: vi.fn().mockResolvedValue([]),
        deleteMany: vi.fn().mockResolvedValue({ count: 1 }),
      },
      candidateProfile: {
        findUnique: vi.fn().mockResolvedValue({
          introduction: 'Experienced in Flutter and TypeScript. Phone: 0912345678',
          phone: null,
          contactEmail: 'cand@interngo.test',
          primaryCvFile: { objectPath: 'private/cv.pdf' },
        }),
      },
      skill: {
        findMany: vi.fn().mockResolvedValue([
          { id: 's1', name: 'Flutter', normalizedName: 'flutter' },
          { id: 's2', name: 'Python', normalizedName: 'python' },
        ]),
      },
    } as unknown as PrismaClient;

    const jobsApp = createApp({
      apiRouter: createJobsRouter({ prisma, identityVerifier: verifier('cand-fb'), catalogs, editableStatuses: ['DRAFT'] }),
    });
    const created = await request(jobsApp)
      .post('/api/v1/job-alerts')
      .set('Authorization', 'Bearer tok')
      .send({ keyword: 'Flutter', industryKey: 'TECH', salaryMin: 5000000 });
    expect(created.status).toBe(201);
    expect(created.body.data.keyword).toBe('Flutter');

    const del = await request(jobsApp)
      .delete(`/api/v1/job-alerts/${alertId}`)
      .set('Authorization', 'Bearer tok');
    expect(del.status).toBe(204);

    const profileApp = createApp({
      apiRouter: createProfileRouter({ prisma, identityVerifier: verifier('cand-fb'), catalogs }),
    });
    const parsed = await request(profileApp)
      .post('/api/v1/candidate/profile/cv-parse')
      .set('Authorization', 'Bearer tok')
      .send({ text: 'Flutter developer. Email: CV@interngo.test. Phone: 0912345678' });
    expect(parsed.status).toBe(200);
    expect(parsed.body.data.suggestedPhone).toBe('0912345678');
    expect(parsed.body.data.suggestedEmail).toBe('cv@interngo.test');
    expect(parsed.body.data.suggestedSkills.map((s: { name: string }) => s.name)).toEqual(['Flutter']);
  });
});
