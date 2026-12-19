import { createServer } from 'node:http';
import { createApp } from './app.js';
import { loadRootEnvironment, parseRuntimeConfig } from './config/env.js';
import { createDatabaseReadinessProbe } from './db/health.js';
import { createPrismaClient } from './db/prisma.js';
import { createLogger } from './shared/logger.js';
import { createAuthRouter } from './auth/router.js';
import { createFirebaseAdminServices } from './auth/firebase-admin.js';
import { createConfiguredOtpService, createConfiguredPasswordResetService } from './auth/create-password-reset.js';
import { Router } from 'express';
import { createCatalogsRouter } from './catalogs/router.js';
import { createProfileRouter } from './profile/router.js';
import { createCompaniesRouter } from './companies/router.js';
import { createJobsRouter } from './jobs/router.js';
import { createApplicationsRouter } from './applications/router.js';
import { createFilesRouter } from './files/router.js';
import { createFirebasePrivateObjectStore } from './files/firebase-object-store.js';
import { createSupabasePrivateObjectStore } from './files/supabase-object-store.js';
import { startBackgroundServices } from './worker/background.js';
import { createInterviewsRouter } from './interviews/router.js';
import { createChatRouter } from './chat/router.js';
import { createChatRealtimePublisher, createChatSocketServer, disconnectUserSockets, userSocketRoom } from './chat/socket.js';
import { createNotificationsRouter } from './notifications/router.js';
import { createRecruiterAtsRouter } from './recruiter/ats-router.js';
import { createReportsRouter } from './reports/router.js';
import { createAdminRouter } from './admin/router.js';

async function main(): Promise<void> {
  loadRootEnvironment();
  const config = parseRuntimeConfig();
  const logger = createLogger(config.logLevel);
  const prisma = createPrismaClient(config.databaseUrl, config.databasePoolMax);
  if (config.schedulerEnabled && !prisma) throw new Error('DATABASE_URL is required when RUN_SCHEDULER=true.');
  let background: ReturnType<typeof startBackgroundServices> | undefined;
  const databaseReady = createDatabaseReadinessProbe(prisma ? () => prisma.$queryRaw`SELECT 1` : undefined);
  const firebase = createFirebaseAdminServices(config);
  const objectStore = config.storageProvider === 'supabase'
    ? await createSupabasePrivateObjectStore(config)
    : createFirebasePrivateObjectStore(config);
  const apiRouter = Router();
  apiRouter.use(createAuthRouter({
    prisma,
    identityVerifier: firebase,
    adminAccountProvisioner: firebase,
    passwordResetService: createConfiguredPasswordResetService({ config, prisma, firebase, logger }),
    otpService: createConfiguredOtpService({ config, prisma, firebase, logger }),
  }));
  apiRouter.use(createCatalogsRouter({
    prisma,
    identityVerifier: firebase,
    catalogs: config.catalogs,
  }));
  apiRouter.use(createProfileRouter({
    prisma,
    identityVerifier: firebase,
    catalogs: config.catalogs,
    objectStore,
    cvMaxBytes: config.cvMaxBytes,
  }));
  apiRouter.use(createFilesRouter({
    prisma,
    identityVerifier: firebase,
    objectStore,
    catalogs: config.catalogs,
    cvMaxBytes: config.cvMaxBytes,
    companyImageMaxBytes: config.companyImageMaxBytes,
  }));
  apiRouter.use(createCompaniesRouter({
    prisma,
    identityVerifier: firebase,
    catalogs: config.catalogs,
  }));
  apiRouter.use(createRecruiterAtsRouter({
    prisma,
    identityVerifier: firebase,
  }));
  apiRouter.use(createJobsRouter({
    prisma,
    identityVerifier: firebase,
    catalogs: config.catalogs,
    editableStatuses: config.jobEditableStatuses,
    ...(config.recommendationLocationMatchMode
      ? { recommendationLocationMatchMode: config.recommendationLocationMatchMode }
      : {}),
  }));
  apiRouter.use(createApplicationsRouter({
    prisma,
    identityVerifier: firebase,
    objectStore,
    catalogs: config.catalogs,
    cvMaxBytes: config.cvMaxBytes,
    applicationConsent: config.applicationConsent,
    idempotencyTtlSeconds: config.idempotencyTtlSeconds,
  }));
  apiRouter.use(createInterviewsRouter({
    prisma,
    identityVerifier: firebase,
  }));
  let socketServer: ReturnType<typeof createChatSocketServer> | undefined;
  const chatPublisher = createChatRealtimePublisher({
    prisma,
    getSocketServer: () => socketServer,
  });
  apiRouter.use(createChatRouter({
    prisma,
    identityVerifier: firebase,
    catalogs: config.catalogs,
    publishMessage: chatPublisher.publishMessage,
    publishMessageUpdate: chatPublisher.publishMessageUpdate,
    publishReadReceipt: chatPublisher.publishReadReceipt,
  }));
  apiRouter.use(createNotificationsRouter({ prisma, identityVerifier: firebase }));
  apiRouter.use(createReportsRouter({
    prisma,
    identityVerifier: firebase,
    objectStore,
    evidenceLimits: config.evidenceLimits,
    idempotencyTtlSeconds: config.idempotencyTtlSeconds,
  }));
  apiRouter.use(createAdminRouter({
    prisma,
    identityVerifier: firebase,
    ...(firebase ? { revokeRefreshTokens: (firebaseUid: string) => firebase.revokeRefreshTokens(firebaseUid) } : {}),
    disconnectUserSockets: (userId) => {
      if (socketServer) disconnectUserSockets(socketServer, userId);
    },
  }));
  const app = createApp({
    allowedOrigins: config.corsOrigins,
    trustProxyHops: config.trustProxyHops,
    logger,
    apiRouter,
    readinessProbe: async () => await databaseReady() &&
      (!config.schedulerEnabled || Boolean(background?.isHealthy())),
  });
  const server = createServer(app);
  socketServer = createChatSocketServer(server, {
    prisma,
    identityVerifier: firebase,
    allowedOrigins: config.corsOrigins,
  });
  if (config.schedulerEnabled && prisma) background = startBackgroundServices(prisma, config, logger);
  let isShuttingDown = false;

  server.listen(config.port, '0.0.0.0', () => {
    logger.info({ port: config.port, databaseConfigured: Boolean(config.databaseUrl) }, 'InternGo API started');
  });

  const shutdown = (signal: NodeJS.Signals): void => {
    if (isShuttingDown) return;
    isShuttingDown = true;
    void background?.stop();
    const shutdownDeadline = setTimeout(() => process.exit(1), 8_000);
    shutdownDeadline.unref();
    logger.info({ signal }, 'InternGo API shutting down');
    const onServerClosed = (error?: Error): void => {
      if (error) logger.error({ err: error }, 'HTTP server shutdown failed');
      void Promise.resolve(background?.done).then(() => prisma?.$disconnect()).then(() => {
        clearTimeout(shutdownDeadline);
        process.exitCode = error ? 1 : 0;
      }).catch((shutdownError: unknown) => {
        logger.error({ err: shutdownError }, 'Resource shutdown failed');
        process.exitCode = 1;
      });
    };
    socketServer?.close(() => {
      if (server.listening) server.close(onServerClosed);
      else onServerClosed();
    });
  };

  process.once('SIGINT', shutdown);
  process.once('SIGTERM', shutdown);
}

main().catch((error: unknown) => {
  const logger = createLogger('error');
  logger.fatal({ err: error }, 'InternGo API failed to start');
  process.exitCode = 1;
});
