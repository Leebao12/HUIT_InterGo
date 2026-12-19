import { Router, type Request, type Response } from 'express';
import { randomBytes } from 'node:crypto';
import type { PrismaClient } from '../generated/prisma/client.js';
import { AdminPermissionCode, UserRole } from '../generated/prisma/enums.js';
import { HttpError } from '../shared/http-error.js';
import type { AuthenticatedUser, FirebaseTokenVerifier } from './types.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from './identity-middleware.js';
import type { PasswordResetService } from './password-reset-service.js';
import type { OtpService } from './otp-service.js';
import { requireOtpService, requirePasswordResetService } from './create-password-reset.js';
import { z } from 'zod';

const CreateAdminRequest = z.object({
  email: z.string().trim().toLowerCase().pipe(z.email()),
  reason: z.string().trim().min(1).max(2_000),
}).strict();

const ChangeAdminPermissionRequest = z.object({
  adminUserId: z.uuid(),
  permission: z.literal('CAN_CREATE_ADMIN'),
  granted: z.boolean(),
  reason: z.string().trim().min(1).max(2_000),
}).strict();

const RegistrationRequest = z.object({
  role: z.enum(['CANDIDATE', 'RECRUITER']),
  fullName: z.string().trim().min(1).max(160),
  phone: z.string().trim().max(40).optional(),
}).strict();

function requestId(response: Response): string {
  return String(response.getHeader('X-Request-Id') ?? 'unknown');
}

function isUniqueConflict(error: unknown): boolean {
  return typeof error === 'object' && error !== null && 'code' in error && error.code === 'P2002';
}

function userData(user: {
  id: string;
  email: string;
  displayName: string;
  role: string;
  status: string;
  emailVerifiedAt?: Date | null;
}, permissions: string[] = []) {
  return {
    id: user.id,
    email: user.email,
    displayName: user.displayName,
    role: user.role,
    status: user.status,
    emailVerified: Boolean(user.emailVerifiedAt),
    permissions,
  };
}

export interface AuthRouterOptions {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  adminAccountProvisioner?: {
    createUser(input: { email: string; password: string; displayName: string }): Promise<{ uid: string; email: string }>;
    deleteUser(uid: string): Promise<void>;
  } | undefined;
  passwordResetService?: PasswordResetService | undefined;
  otpService?: OtpService | undefined;
}

async function requireAdminCapability(
  prisma: PrismaClient,
  actor: AuthenticatedUser,
): Promise<void> {
  const permission = await prisma.adminPermission.findFirst({
    where: {
      adminUserId: actor.id,
      code: AdminPermissionCode.CAN_CREATE_ADMIN,
      revokedAt: null,
    },
    select: { id: true },
  });
  if (!permission) throw new HttpError(403, 'FORBIDDEN', 'The CAN_CREATE_ADMIN capability is required.');
}

export function createAuthRouter(options: AuthRouterOptions): Router {
  const router = Router();
  const identity = createIdentityMiddleware(options.identityVerifier);
  const account = createAccountMiddleware(options.prisma);

  router.post('/v1/auth/password-reset/request', async (request: Request, response: Response) => {
    const service = requirePasswordResetService(options.passwordResetService);
    await service.request({ email: request.body?.email, ipAddress: request.ip ?? request.socket.remoteAddress ?? 'unknown' });
    response.status(202).json({ success: true, data: { accepted: true }, requestId: requestId(response) });
  });

  router.post('/v1/auth/password-reset/complete', async (request: Request, response: Response) => {
    const service = requirePasswordResetService(options.passwordResetService);
    const data = await service.complete(request.body);
    response.json({ success: true, data, requestId: requestId(response) });
  });

  router.post('/v1/auth/email-verification/request', identity, account, async (request: Request, response: Response) => {
    const user = request.authenticatedUser;
    if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
    const service = requireOtpService(options.otpService);
    const data = await service.requestEmailVerification({
      email: user.email,
      ipAddress: request.ip ?? request.socket.remoteAddress ?? 'unknown',
    });
    response.status(202).json({ success: true, data, requestId: requestId(response) });
  });

  router.post('/v1/auth/email-verification/verify', identity, account, async (request: Request, response: Response) => {
    const user = request.authenticatedUser;
    if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
    const service = requireOtpService(options.otpService);
    const data = await service.verifyEmail({
      userId: user.id,
      email: user.email,
      body: request.body,
    });
    response.json({ success: true, data, requestId: requestId(response) });
  });

  router.post('/v1/auth/otp/sensitive/request', identity, account, async (request: Request, response: Response) => {
    const user = request.authenticatedUser;
    if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
    const service = requireOtpService(options.otpService);
    const data = await service.requestSensitiveAction({
      email: user.email,
      ipAddress: request.ip ?? request.socket.remoteAddress ?? 'unknown',
    });
    response.status(202).json({ success: true, data, requestId: requestId(response) });
  });

  router.post('/v1/auth/password-change', identity, account, async (request: Request, response: Response) => {
    const user = request.authenticatedUser;
    if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
    const service = requireOtpService(options.otpService);
    const data = await service.changePasswordWithOtp({
      email: user.email,
      firebaseUid: user.firebaseUid,
      body: request.body,
    });
    response.json({ success: true, data, requestId: requestId(response) });
  });

  router.post('/v1/auth/register', identity, async (request: Request, response: Response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The account database is not configured.');
    if (!request.firebaseIdentity) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid Firebase bearer token is required.');

    const input = RegistrationRequest.parse(request.body);
    const identityValue = request.firebaseIdentity;
    const role = input.role === 'CANDIDATE' ? UserRole.CANDIDATE : UserRole.RECRUITER;
    try {
      const user = await options.prisma.$transaction(async (transaction) => {
        const existing = await transaction.user.findFirst({
          where: { OR: [{ firebaseUid: identityValue.uid }, { email: identityValue.email }] },
          select: { id: true },
        });
        if (existing) throw new HttpError(409, 'RESOURCE_CONFLICT', 'This Firebase account is already registered.');

        return transaction.user.create({
          data: {
            firebaseUid: identityValue.uid,
            email: identityValue.email,
            displayName: input.fullName,
            role,
            ...(role === UserRole.CANDIDATE
              ? {
                  candidateProfile: {
                    create: {
                      fullName: input.fullName,
                      ...(input.phone ? { phone: input.phone } : {}),
                      contactEmail: identityValue.email,
                    },
                  },
                }
              : {}),
          },
          select: { id: true, email: true, displayName: true, role: true, status: true },
        });
      });

      response.status(201).json({
        success: true,
        data: userData(user),
        requestId: requestId(response),
      });
    } catch (error) {
      if (isUniqueConflict(error)) {
        throw new HttpError(409, 'RESOURCE_CONFLICT', 'This Firebase account is already registered.');
      }
      throw error;
    }
  });

  router.get('/v1/me', identity, account, async (request: Request, response: Response) => {
    const user = request.authenticatedUser;
    if (!user || !options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The account database is not configured.');

    const permissions = user.role === UserRole.ADMIN
      ? await options.prisma.adminPermission.findMany({
          where: { adminUserId: user.id, revokedAt: null },
          select: { code: true },
        })
      : [];

    response.json({
      success: true,
      data: userData(user, permissions.map(({ code }) => code)),
      requestId: requestId(response),
    });
  });

  router.post('/v1/admin/users', identity, account, allowRoles('ADMIN'), async (request: Request, response: Response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The account database is not configured.');
    if (!options.adminAccountProvisioner) {
      throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Admin identity provisioning is not configured.');
    }
    const actor = request.authenticatedUser;
    if (!actor) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
    await requireAdminCapability(options.prisma, actor);
    const input = CreateAdminRequest.parse(request.body);

    let firebaseIdentity: { uid: string; email: string };
    try {
      firebaseIdentity = await options.adminAccountProvisioner.createUser({
        email: input.email,
        password: randomBytes(48).toString('base64url'),
        displayName: 'Admin',
      });
    } catch (error) {
      if (typeof error === 'object' && error !== null && 'code' in error && error.code === 'auth/email-already-exists') {
        throw new HttpError(409, 'RESOURCE_CONFLICT', 'An identity with this email already exists.');
      }
      throw new HttpError(503, 'DEPENDENCY_UNAVAILABLE', 'Admin identity provisioning is temporarily unavailable.');
    }

    try {
      const user = await options.prisma.$transaction(async (transaction) => {
        const created = await transaction.user.create({
          data: {
            firebaseUid: firebaseIdentity.uid,
            email: firebaseIdentity.email.trim().toLowerCase(),
            displayName: 'Admin',
            role: UserRole.ADMIN,
          },
          select: { id: true, email: true, displayName: true, role: true, status: true },
        });
        await transaction.auditLog.create({
          data: {
            actorUserId: actor.id,
            action: 'ADMIN_CREATED',
            resourceType: 'User',
            resourceId: created.id,
            reason: input.reason,
            requestId: requestId(response),
            metadata: { role: UserRole.ADMIN },
          },
        });
        return created;
      });

      response.status(201).json({
        success: true,
        data: userData(user),
        requestId: requestId(response),
      });
    } catch (error) {
      try {
        await options.adminAccountProvisioner.deleteUser(firebaseIdentity.uid);
      } catch {
        throw new HttpError(503, 'DEPENDENCY_UNAVAILABLE', 'Admin creation failed and identity cleanup needs operator attention.');
      }
      if (isUniqueConflict(error)) {
        throw new HttpError(409, 'RESOURCE_CONFLICT', 'An InternGo account already uses this identity.');
      }
      throw error;
    }
  });

  router.put('/v1/admin/permissions', identity, account, allowRoles('ADMIN'), async (request: Request, response: Response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The account database is not configured.');
    const actor = request.authenticatedUser;
    if (!actor) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
    await requireAdminCapability(options.prisma, actor);
    const input = ChangeAdminPermissionRequest.parse(request.body);

    await options.prisma.$transaction(async (transaction) => {
      const target = await transaction.user.findUnique({
        where: { id: input.adminUserId },
        select: { id: true, role: true },
      });
      if (!target || target.role !== UserRole.ADMIN) {
        throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The Admin account was not found.');
      }

      const activePermission = await transaction.adminPermission.findFirst({
        where: {
          adminUserId: target.id,
          code: AdminPermissionCode.CAN_CREATE_ADMIN,
          revokedAt: null,
        },
        select: { id: true },
      });
      if (input.granted && !activePermission) {
        await transaction.adminPermission.create({
          data: {
            adminUserId: target.id,
            code: AdminPermissionCode.CAN_CREATE_ADMIN,
            grantedById: actor.id,
            reason: input.reason,
          },
        });
      } else if (!input.granted && activePermission) {
        const revoked = await transaction.adminPermission.updateMany({
          where: { id: activePermission.id, revokedAt: null },
          data: { revokedAt: new Date() },
        });
        if (revoked.count !== 1) return;
      } else {
        return;
      }

      await transaction.auditLog.create({
        data: {
          actorUserId: actor.id,
          action: input.granted ? 'ADMIN_PERMISSION_GRANTED' : 'ADMIN_PERMISSION_REVOKED',
          resourceType: 'AdminPermission',
          resourceId: target.id,
          reason: input.reason,
          requestId: requestId(response),
          metadata: { permission: AdminPermissionCode.CAN_CREATE_ADMIN, granted: input.granted },
        },
      });
    });

    response.status(204).send();
  });

  return router;
}
