import type { RequestHandler } from 'express';
import type { PrismaClient } from '../generated/prisma/client.js';
import { HttpError } from '../shared/http-error.js';
import type { AuthenticatedUser, FirebaseIdentity, FirebaseTokenVerifier } from './types.js';

function bearerToken(header: string | undefined): string | undefined {
  if (!header) return undefined;
  const match = /^Bearer\s+(\S+)$/i.exec(header.trim());
  return match?.[1];
}

export function createIdentityMiddleware(verifier: FirebaseTokenVerifier | undefined): RequestHandler {
  return async (request, _response, next) => {
    if (!verifier) {
      next(new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Authentication is not configured.'));
      return;
    }

    const token = bearerToken(request.get('authorization'));
    if (!token) {
      next(new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid Firebase bearer token is required.'));
      return;
    }

    try {
      const identity: FirebaseIdentity = await verifier.verify(token);
      if (!identity.uid.trim() || !identity.email.trim()) {
        next(new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid Firebase bearer token is required.'));
        return;
      }
      request.firebaseIdentity = { uid: identity.uid, email: identity.email.trim().toLowerCase() };
      next();
    } catch {
      next(new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid Firebase bearer token is required.'));
    }
  };
}

export function createAccountMiddleware(
  prisma: PrismaClient | undefined,
): RequestHandler {
  return async (request, _response, next) => {
    const identity = request.firebaseIdentity;
    if (!identity) {
      next(new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid Firebase bearer token is required.'));
      return;
    }
    if (!prisma) {
      next(new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The account database is not configured.'));
      return;
    }

    try {
      const user = await prisma.user.findUnique({
        where: { firebaseUid: identity.uid },
      });
      if (!user) {
        next(new HttpError(401, 'AUTHENTICATION_REQUIRED', 'The account is not registered with InternGo.'));
        return;
      }
      if (user.status === 'LOCKED') {
        next(new HttpError(403, 'ACCOUNT_LOCKED', 'This account is locked.'));
        return;
      }
      if (user.status === 'DISABLED') {
        next(new HttpError(403, 'ACCOUNT_DISABLED', 'This account is disabled.'));
        return;
      }
      request.authenticatedUser = {
        id: user.id,
        firebaseUid: user.firebaseUid,
        email: user.email,
        displayName: user.displayName,
        role: user.role,
        status: user.status,
        emailVerifiedAt: user.emailVerifiedAt ?? null,
      };
      next();
    } catch (error) {
      next(error);
    }
  };
}

export function allowRoles(...roles: AuthenticatedUser['role'][]): RequestHandler {
  return (request, _response, next) => {
    if (!request.authenticatedUser) {
      next(new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid Firebase bearer token is required.'));
      return;
    }
    if (!roles.includes(request.authenticatedUser.role)) {
      next(new HttpError(403, 'FORBIDDEN', 'This role cannot access the requested resource.'));
      return;
    }
    next();
  };
}
