import type { Logger } from 'pino';
import type { RuntimeConfig } from '../config/env.js';
import type { PrismaClient } from '../generated/prisma/client.js';
import { createFirebasePushSender } from '../notifications/firebase-push.js';
import { runNotificationOutboxPass } from '../notifications/outbox.js';
import { runScheduledPass } from './scheduler.js';
import { startBackgroundRunner } from './background-runner.js';

export function startBackgroundServices(prisma: PrismaClient, config: RuntimeConfig, logger: Logger) {
  const pushSender = createFirebasePushSender(config);
  return startBackgroundRunner({
    intervalMs: config.schedulerIntervalMs,
    pass: async () => {
      const occurredAt = new Date();
      const scheduled = await runScheduledPass(prisma, occurredAt, config.schedulerBatchSize);
      const outbox = await runNotificationOutboxPass(prisma, pushSender, occurredAt, config.schedulerBatchSize);
      if (scheduled.jobsExpired || scheduled.interviewsCancelled || outbox.processed) {
        logger.info({ scheduled, outbox }, 'Background pass completed');
      }
    },
    onError: (err) => logger.error({ err }, 'Background pass failed; retrying after interval'),
  });
}
