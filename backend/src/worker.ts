import { loadRootEnvironment, parseRuntimeConfig } from './config/env.js';
import { createPrismaClient } from './db/prisma.js';
import { createLogger } from './shared/logger.js';
import { startBackgroundServices } from './worker/background.js';

async function main(): Promise<void> {
  loadRootEnvironment();
  const config = parseRuntimeConfig();
  const logger = createLogger(config.logLevel);
  const prisma = createPrismaClient(config.databaseUrl, config.databasePoolMax);
  if (!prisma) throw new Error('DATABASE_URL is required for the scheduler worker.');
  const background = startBackgroundServices(prisma, config, logger);
  const stop = () => { void background.stop(); };
  process.once('SIGINT', stop);
  process.once('SIGTERM', stop);
  try { await background.done; }
  finally {
    process.removeListener('SIGINT', stop);
    process.removeListener('SIGTERM', stop);
    await prisma.$disconnect();
  }
}

main().catch((err: unknown) => {
  createLogger('error').fatal({ err }, 'Scheduler worker failed');
  process.exitCode = 1;
});
