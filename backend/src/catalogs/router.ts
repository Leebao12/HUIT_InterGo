import { Router, type Response } from 'express';
import type { PrismaClient } from '../generated/prisma/client.js';
import type { ConfiguredCatalogs } from '../config/env.js';
import type { FirebaseTokenVerifier } from '../auth/types.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from '../auth/identity-middleware.js';

function requestId(response: Response): string {
  return String(response.getHeader('X-Request-Id') ?? 'unknown');
}

export function createCatalogsRouter(options: {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  catalogs: ConfiguredCatalogs;
}): Router {
  const router = Router();
  router.get('/v1/public/catalogs', (_request, response) => {
    response.json({
      success: true,
      data: {
        industries: options.catalogs.industries,
        jobTypes: options.catalogs.jobTypes,
        workModes: options.catalogs.workModes,
      },
      requestId: requestId(response),
    });
  });
  router.get(
    '/v1/catalogs',
    createIdentityMiddleware(options.identityVerifier),
    createAccountMiddleware(options.prisma),
    allowRoles('CANDIDATE', 'RECRUITER'),
    (_request, response) => {
      response.json({
        success: true,
        data: options.catalogs,
        requestId: requestId(response),
      });
    },
  );
  return router;
}
