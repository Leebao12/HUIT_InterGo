import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app.js';
import { createCompaniesRouter } from '../src/companies/router.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';

const catalogs = {
  jobTypes: [],
  workModes: [],
  industries: [{ key: 'TECH', label: 'Technology' }],
  educationLevels: [],
  salaryPeriods: [],
  interviewModes: [],
};

const company = {
  id: '30000000-0000-4000-8000-000000000001',
  name: 'InternGo Labs',
  industryKey: 'TECH',
  description: 'A technology company.',
  address: 'Ho Chi Minh City',
  contactEmail: 'private@interngo.example',
  contactPhone: '0900000000',
  website: 'https://interngo.example',
  taxCode: 'PRIVATE-TAX-CODE',
  logoFileId: null,
  coverFileId: null,
};

function makeCompanyPrisma(role = 'RECRUITER', overrides: Record<string, unknown> = {}) {
  const prisma = {
    user: {
      findUnique: vi.fn().mockResolvedValue({
        id: 'user-1', firebaseUid: 'firebase-1', email: 'recruiter@example.test',
        displayName: 'Recruiter', role, status: 'ACTIVE',
      }),
    },
    company: {
      findMany: vi.fn().mockResolvedValue([company]),
      findFirst: vi.fn().mockResolvedValue(company),
      create: vi.fn().mockResolvedValue(company),
      update: vi.fn().mockResolvedValue(company),
    },
    storedFile: { findFirst: vi.fn().mockResolvedValue({ id: 'file-1' }) },
    ...overrides,
  };
  return prisma as unknown as PrismaClient;
}

function companyApp(prisma: PrismaClient) {
  return createApp({
    apiRouter: createCompaniesRouter({
      prisma,
      identityVerifier: { verify: async () => ({ uid: 'firebase-1', email: 'recruiter@example.test' }) },
      catalogs,
      now: () => new Date('2026-10-07T00:00:00.000Z'),
    }),
  });
}

describe('Company API', () => {
  it('creates a Company and links the Recruiter as its current owner', async () => {
    const prisma = makeCompanyPrisma();
    const response = await request(companyApp(prisma))
      .post('/api/v1/companies')
      .set('Authorization', 'Bearer valid-token')
      .send({
        name: 'InternGo Labs', industry: 'TECH', description: 'A technology company.',
        address: 'Ho Chi Minh City', contactEmail: 'PRIVATE@INTERNGO.EXAMPLE', phone: '0900000000',
      });

    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({
      id: company.id, industry: 'TECH', contactEmail: 'private@interngo.example', phone: '0900000000',
    });
    expect(prisma.company.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        recruiters: { create: { recruiterUserId: 'user-1' } },
        contactEmail: 'private@interngo.example',
      }),
    }));
  });

  it('returns only public Company fields to a Candidate when a public Job qualifies', async () => {
    const prisma = makeCompanyPrisma('CANDIDATE');
    const response = await request(companyApp(prisma))
      .get('/api/v1/companies/30000000-0000-4000-8000-000000000001')
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data).toMatchObject({ id: company.id, name: 'InternGo Labs', industry: 'TECH' });
    expect(response.body.data).not.toHaveProperty('contactEmail');
    expect(response.body.data).not.toHaveProperty('phone');
    expect(response.body.data).not.toHaveProperty('taxCode');
    expect(prisma.company.findFirst).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ jobs: { some: expect.objectContaining({ status: 'ACTIVE', moderationStatus: 'NORMAL' }) } }),
    }));
  });

  it('hides a Company with no eligible public Job from a Candidate', async () => {
    const companyModel = {
      findMany: vi.fn(),
      findFirst: vi.fn().mockResolvedValue(null),
      create: vi.fn(),
      update: vi.fn(),
    };
    const prisma = makeCompanyPrisma('CANDIDATE', { company: companyModel });
    const response = await request(companyApp(prisma))
      .get('/api/v1/companies/30000000-0000-4000-8000-000000000001')
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(404);
    expect(response.body.error.code).toBe('RESOURCE_NOT_FOUND');
  });

  it('does not let a Recruiter edit a Company they do not currently manage', async () => {
    const companyModel = {
      findMany: vi.fn(),
      findFirst: vi.fn().mockResolvedValue(null),
      create: vi.fn(),
      update: vi.fn(),
    };
    const prisma = makeCompanyPrisma('RECRUITER', { company: companyModel });
    const response = await request(companyApp(prisma))
      .patch('/api/v1/companies/30000000-0000-4000-8000-000000000001')
      .set('Authorization', 'Bearer valid-token')
      .send({ name: 'Changed' });

    expect(response.status).toBe(404);
    expect(companyModel.update).not.toHaveBeenCalled();
  });
});
