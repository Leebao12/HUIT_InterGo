import request from 'supertest';
import { Readable } from 'node:stream';
import PDFDocument from 'pdfkit';
import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app.js';
import { createProfileRouter } from '../src/profile/router.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';
import type { PrivateObjectStore } from '../src/files/private-object-store.js';

const catalogs = {
  jobTypes: [{ key: 'INTERNSHIP', label: 'Internship' }],
  workModes: [],
  industries: [{ key: 'TECH', label: 'Technology' }],
  educationLevels: [{ key: 'BACHELOR', label: 'Bachelor' }],
  salaryPeriods: [],
  interviewModes: [],
};

function makeProfilePrisma(role = 'CANDIDATE') {
  const profile = {
    userId: 'user-1',
    fullName: 'Nguyen Candidate',
    contactEmail: null,
    phone: '0900000000',
    introduction: null,
    desiredIndustryKey: null,
    desiredEducationKey: null,
    desiredLocation: null,
    desiredJobTypeKey: null,
    avatarFileId: null,
    primaryCvFile: {
      id: 'cv-1', purpose: 'CANDIDATE_CV', mediaType: 'application/pdf',
      byteSize: 2048n, createdAt: new Date('2026-01-01T00:00:00.000Z'), objectPath: 'private/cv.pdf',
    },
    educations: [{
      institution: 'University', program: null, degree: 'BSc',
      startDate: new Date('2022-09-01T00:00:00.000Z'), endDate: null, description: null,
    }],
    experiences: [],
    skills: [{ skill: { id: 'skill-1', name: 'TypeScript' } }],
    personalLinks: [],
  };
  const prisma = {
    user: {
      findUnique: vi.fn().mockResolvedValue({
        id: 'user-1', firebaseUid: 'firebase-1', email: 'account@example.test',
        displayName: 'Nguyen Candidate', role, status: 'ACTIVE',
      }),
      update: vi.fn().mockResolvedValue({}),
    },
    candidateProfile: {
      findUnique: vi.fn().mockResolvedValue(profile),
      update: vi.fn().mockResolvedValue({}),
    },
    storedFile: { findFirst: vi.fn().mockResolvedValue({ id: 'avatar-1' }) },
    skill: { count: vi.fn().mockResolvedValue(1), findMany: vi.fn().mockResolvedValue([]) },
    $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback({
      candidateProfile: { update: vi.fn().mockResolvedValue({}) },
      user: { update: vi.fn().mockResolvedValue({}) },
      education: { deleteMany: vi.fn().mockResolvedValue({ count: 0 }), createMany: vi.fn() },
      experience: { deleteMany: vi.fn().mockResolvedValue({ count: 0 }), createMany: vi.fn() },
      candidateSkill: { deleteMany: vi.fn().mockResolvedValue({ count: 0 }), createMany: vi.fn() },
      personalLink: { deleteMany: vi.fn().mockResolvedValue({ count: 0 }), createMany: vi.fn() },
    })),
  };
  return { prisma: prisma as unknown as PrismaClient, profile };
}

function profileApp(prisma: PrismaClient, roleCatalogs = catalogs, objectStore?: PrivateObjectStore) {
  return createApp({
    apiRouter: createProfileRouter({
      prisma,
      identityVerifier: { verify: async () => ({ uid: 'firebase-1', email: 'account@example.test' }) },
      catalogs: roleCatalogs,
      objectStore,
      cvMaxBytes: 5 * 1024 * 1024,
    }),
  });
}

describe('Candidate profile API', () => {
  it('reads suggestions from the candidate’s private PDF without saving them', async () => {
    const { prisma } = makeProfilePrisma();
    vi.mocked(prisma.candidateProfile.findUnique).mockResolvedValueOnce({
      primaryCvFile: {
        objectPath: 'private/cv.pdf', ownerUserId: 'user-1', purpose: 'CANDIDATE_CV', mediaType: 'application/pdf',
      },
    } as unknown as Awaited<ReturnType<typeof prisma.candidateProfile.findUnique>>);
    vi.mocked(prisma.skill.findMany).mockResolvedValueOnce([
      { id: 'skill-1', name: 'Flutter', normalizedName: 'flutter' },
      { id: 'skill-2', name: 'Java', normalizedName: 'java' },
    ]);
    const pdf = new PDFDocument();
    pdf.text('CV@example.test\nPhone: +84 901 234 567\nFlutter and JavaScript');
    pdf.end();
    const bytes = Buffer.concat(await pdf.toArray());
    const openReadStream = vi.fn(() => Readable.from([bytes]));
    const store = { openReadStream, save: vi.fn(), copy: vi.fn(), delete: vi.fn() };
    const response = await request(profileApp(prisma, catalogs, store))
      .post('/api/v1/candidate/profile/cv-parse')
      .set('Authorization', 'Bearer valid-token')
      .send({});

    expect(response.status).toBe(200);
    expect(response.body.data).toEqual({
      suggestedEmail: 'cv@example.test',
      suggestedPhone: '+84901234567',
      suggestedSkills: [{ id: 'skill-1', name: 'Flutter' }],
    });
    expect(openReadStream).toHaveBeenCalledWith('private/cv.pdf');
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it('returns only private file metadata and derives completeness from contact, education, and skills', async () => {
    const { prisma } = makeProfilePrisma();
    const response = await request(profileApp(prisma))
      .get('/api/v1/candidate/profile')
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data).toMatchObject({
      userId: 'user-1',
      email: 'account@example.test',
      phone: '0900000000',
      isComplete: true,
      primaryCv: { id: 'cv-1', sizeBytes: 2048 },
      skills: [{ id: 'skill-1', name: 'TypeScript' }],
    });
    expect(JSON.stringify(response.body)).not.toContain('private/cv.pdf');
  });

  it('does not allow a Recruiter to read Candidate profile data', async () => {
    const { prisma } = makeProfilePrisma('RECRUITER');
    const response = await request(profileApp(prisma))
      .get('/api/v1/candidate/profile')
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(403);
    expect(response.body.error.code).toBe('FORBIDDEN');
    expect(prisma.candidateProfile.findUnique).not.toHaveBeenCalled();
  });

  it('rejects a desired industry outside the configured catalog', async () => {
    const { prisma } = makeProfilePrisma();
    const response = await request(profileApp(prisma))
      .patch('/api/v1/candidate/profile')
      .set('Authorization', 'Bearer valid-token')
      .send({ desiredIndustryKey: 'UNCONFIGURED' });

    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('VALIDATION_ERROR');
    expect(prisma.candidateProfile.update).not.toHaveBeenCalled();
  });

  it.each([
    { phone: '000' },
    { phone: '0900abc000' },
    { email: 'candidate@' },
    { email: `${'x'.repeat(321)}@example.test` },
  ])('rejects invalid contact information before writing: %j', async (fields) => {
    const { prisma } = makeProfilePrisma();
    const response = await request(profileApp(prisma))
      .patch('/api/v1/candidate/profile')
      .set('Authorization', 'Bearer valid-token')
      .send(fields);

    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('VALIDATION_ERROR');
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });

  it.each(['', '0901234567', '(+84) 901-234-567'])(
    'accepts an optional or formatted phone number: %j', async (phone) => {
      const { prisma } = makeProfilePrisma();
      const response = await request(profileApp(prisma))
        .patch('/api/v1/candidate/profile')
        .set('Authorization', 'Bearer valid-token')
        .send({ phone, email: 'candidate@example.test' });

      expect(response.status).toBe(200);
      expect(prisma.$transaction).toHaveBeenCalledOnce();
    },
  );

  it('rejects reversed education dates before replacing saved education', async () => {
    const { prisma } = makeProfilePrisma();
    const response = await request(profileApp(prisma))
      .put('/api/v1/candidate/profile/educations')
      .set('Authorization', 'Bearer valid-token')
      .send({ items: [{ startedAt: '2024-01-01', endedAt: '2023-12-31' }] });

    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('VALIDATION_ERROR');
    expect(prisma.$transaction).not.toHaveBeenCalled();
  });
});
