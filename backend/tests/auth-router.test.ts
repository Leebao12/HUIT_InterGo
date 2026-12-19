import type { PrismaClient } from '../src/generated/prisma/client.js';
import { createApp } from '../src/app.js';
import { createAuthRouter } from '../src/auth/router.js';
import { describe, expect, it, vi } from 'vitest';
import request from 'supertest';

function makePrisma(overrides: Record<string, unknown> = {}) {
  const transaction = {
    user: {
      findFirst: vi.fn().mockResolvedValue(null),
      findUnique: vi.fn().mockResolvedValue({ id: 'admin-target', role: 'ADMIN' }),
      create: vi.fn().mockResolvedValue({
        id: 'user-1',
        email: 'candidate@example.com',
        displayName: 'Nguyen Van A',
        role: 'CANDIDATE',
        status: 'ACTIVE',
      }),
    },
    adminPermission: {
      findFirst: vi.fn().mockResolvedValue(null),
      create: vi.fn().mockResolvedValue({ id: 'permission-1' }),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    },
    auditLog: { create: vi.fn().mockResolvedValue({ id: 'audit-1' }) },
  };
  const prisma = {
    $transaction: vi.fn(async (callback: (tx: typeof transaction) => unknown) => callback(transaction)),
    user: { findUnique: vi.fn() },
    adminPermission: {
      findMany: vi.fn().mockResolvedValue([]),
      findFirst: vi.fn().mockResolvedValue(null),
    },
    auditLog: { create: vi.fn().mockResolvedValue({ id: 'audit-1' }) },
    ...overrides,
  };
  return { prisma: prisma as unknown as PrismaClient, transaction };
}

function authApp(prisma: PrismaClient) {
  return createApp({
    apiRouter: createAuthRouter({
      prisma,
      identityVerifier: { verify: async () => ({ uid: 'firebase-1', email: 'Candidate@Example.com' }) },
    }),
  });
}

function adminApp(
  prisma: PrismaClient,
  adminAccountProvisioner: {
    createUser(input: { email: string; password: string; displayName: string }): Promise<{ uid: string; email: string }>;
    deleteUser(uid: string): Promise<void>;
  },
) {
  return createApp({
    apiRouter: createAuthRouter({
      prisma,
      identityVerifier: { verify: async () => ({ uid: 'firebase-admin', email: 'admin@example.com' }) },
      adminAccountProvisioner,
    }),
  });
}

describe('authentication API', () => {
  it('registers the verified identity once with an immutable Candidate role', async () => {
    const { prisma, transaction } = makePrisma();
    const response = await request(authApp(prisma))
      .post('/api/v1/auth/register')
      .set('Authorization', 'Bearer valid-token')
      .send({ role: 'CANDIDATE', fullName: 'Nguyen Van A', phone: '0900000000' });

    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({
      email: 'candidate@example.com',
      displayName: 'Nguyen Van A',
      role: 'CANDIDATE',
      status: 'ACTIVE',
    });
    expect(transaction.user.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        firebaseUid: 'firebase-1',
        email: 'candidate@example.com',
        role: 'CANDIDATE',
        candidateProfile: expect.any(Object),
      }),
    }));
  });

  it('does not let an existing account select a different role on re-registration', async () => {
    const { prisma, transaction } = makePrisma();
    transaction.user.findFirst.mockResolvedValue({ id: 'user-existing' });
    const response = await request(authApp(prisma))
      .post('/api/v1/auth/register')
      .set('Authorization', 'Bearer valid-token')
      .send({ role: 'RECRUITER', fullName: 'Nguyen Van A' });

    expect(response.status).toBe(409);
    expect(transaction.user.create).not.toHaveBeenCalled();
  });

  it('does not allow public Admin registration', async () => {
    const { prisma } = makePrisma();
    const response = await request(authApp(prisma))
      .post('/api/v1/auth/register')
      .set('Authorization', 'Bearer valid-token')
      .send({ role: 'ADMIN', fullName: 'Admin' });

    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('VALIDATION_ERROR');
  });

  it('blocks locked accounts before returning account data', async () => {
    const { prisma } = makePrisma({
      user: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'user-1', firebaseUid: 'firebase-1', email: 'candidate@example.com',
          displayName: 'Nguyen Van A', role: 'CANDIDATE', status: 'LOCKED',
        }),
      },
    });
    const response = await request(authApp(prisma))
      .get('/api/v1/me')
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(403);
    expect(response.body.error.code).toBe('ACCOUNT_LOCKED');
  });
});

describe('Admin account capabilities', () => {
  it('requires CAN_CREATE_ADMIN before provisioning a Firebase identity', async () => {
    const { prisma } = makePrisma({
      user: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'actor-admin', firebaseUid: 'firebase-admin', email: 'admin@example.com',
          displayName: 'Admin', role: 'ADMIN', status: 'ACTIVE',
        }),
      },
    });
    const provisioner = {
      createUser: vi.fn(),
      deleteUser: vi.fn(),
    };

    const response = await request(adminApp(prisma, provisioner))
      .post('/api/v1/admin/users')
      .set('Authorization', 'Bearer valid-token')
      .send({ email: 'new-admin@example.com', reason: 'Support coverage' });

    expect(response.status).toBe(403);
    expect(response.body.error.code).toBe('FORBIDDEN');
    expect(provisioner.createUser).not.toHaveBeenCalled();
  });

  it('creates and audits an Admin without exposing a temporary password', async () => {
    const { prisma, transaction } = makePrisma({
      user: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'actor-admin', firebaseUid: 'firebase-admin', email: 'admin@example.com',
          displayName: 'Admin', role: 'ADMIN', status: 'ACTIVE',
        }),
      },
      adminPermission: {
        findMany: vi.fn().mockResolvedValue([]),
        findFirst: vi.fn().mockResolvedValue({ id: 'active-grant' }),
      },
    });
    transaction.user.create.mockResolvedValue({
      id: 'new-admin-id', email: 'new-admin@example.com', displayName: 'Admin', role: 'ADMIN', status: 'ACTIVE',
    });
    const provisioner = {
      createUser: vi.fn(async () => ({ uid: 'firebase-new-admin', email: 'new-admin@example.com' })),
      deleteUser: vi.fn(),
    };

    const response = await request(adminApp(prisma, provisioner))
      .post('/api/v1/admin/users')
      .set('Authorization', 'Bearer valid-token')
      .send({ email: 'new-admin@example.com', reason: 'Support coverage' });

    expect(response.status).toBe(201);
    expect(response.body.data).toMatchObject({ email: 'new-admin@example.com', role: 'ADMIN' });
    expect(response.body).not.toHaveProperty('password');
    expect(provisioner.createUser).toHaveBeenCalledWith(expect.objectContaining({
      email: 'new-admin@example.com',
      displayName: 'Admin',
    }));
    const provisionedPassword = provisioner.createUser.mock.calls[0]?.[0]?.password;
    expect(provisionedPassword).toHaveLength(64);
    expect(JSON.stringify(response.body)).not.toContain(provisionedPassword);
    expect(transaction.auditLog.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        actorUserId: 'actor-admin',
        action: 'ADMIN_CREATED',
        resourceId: 'new-admin-id',
        reason: 'Support coverage',
      }),
    }));
  });

  it('removes a newly provisioned Firebase identity if database creation conflicts', async () => {
    const { prisma, transaction } = makePrisma({
      user: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'actor-admin', firebaseUid: 'firebase-admin', email: 'admin@example.com',
          displayName: 'Admin', role: 'ADMIN', status: 'ACTIVE',
        }),
      },
      adminPermission: {
        findMany: vi.fn().mockResolvedValue([]),
        findFirst: vi.fn().mockResolvedValue({ id: 'active-grant' }),
      },
    });
    transaction.user.create.mockRejectedValue({ code: 'P2002' });
    const provisioner = {
      createUser: vi.fn(async () => ({ uid: 'firebase-new-admin', email: 'new-admin@example.com' })),
      deleteUser: vi.fn().mockResolvedValue(undefined),
    };

    const response = await request(adminApp(prisma, provisioner))
      .post('/api/v1/admin/users')
      .set('Authorization', 'Bearer valid-token')
      .send({ email: 'new-admin@example.com', reason: 'Support coverage' });

    expect(response.status).toBe(409);
    expect(provisioner.deleteUser).toHaveBeenCalledWith('firebase-new-admin');
  });

  it('only grants or revokes the explicitly supported CAN_CREATE_ADMIN capability', async () => {
    const { prisma, transaction } = makePrisma({
      user: {
        findUnique: vi.fn().mockResolvedValue({
          id: 'actor-admin', firebaseUid: 'firebase-admin', email: 'admin@example.com',
          displayName: 'Admin', role: 'ADMIN', status: 'ACTIVE',
        }),
      },
      adminPermission: {
        findMany: vi.fn().mockResolvedValue([]),
        findFirst: vi.fn().mockResolvedValue({ id: 'active-grant' }),
      },
    });

    const response = await request(adminApp(prisma, { createUser: vi.fn(), deleteUser: vi.fn() }))
      .put('/api/v1/admin/permissions')
      .set('Authorization', 'Bearer valid-token')
      .send({
        adminUserId: '00000000-0000-4000-8000-000000000002',
        permission: 'CAN_READ_CASE_CHAT',
        granted: true,
        reason: 'Case support',
      });

    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe('VALIDATION_ERROR');
    expect(transaction.adminPermission.create).not.toHaveBeenCalled();
  });
});
