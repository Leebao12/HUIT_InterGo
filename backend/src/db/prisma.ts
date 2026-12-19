import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient } from '../generated/prisma/client.js';
import { trustedPostgresConnectionString } from './connection-string.js';

export function createPrismaClient(databaseUrl: string | undefined, poolMax = 5): PrismaClient | undefined {
  if (!databaseUrl) return undefined;

  const adapter = new PrismaPg({
    connectionString: trustedPostgresConnectionString(databaseUrl),
    max: poolMax,
    connectionTimeoutMillis: 5_000,
  });
  return new PrismaClient({ adapter });
}
