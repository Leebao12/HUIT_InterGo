import { config as loadDotEnv } from 'dotenv';
import { fileURLToPath } from 'node:url';
import { defineConfig } from 'prisma/config';

if (process.env.NODE_ENV !== 'production' && process.env.NODE_ENV !== 'test') {
  loadDotEnv({ path: fileURLToPath(new URL('../.env', import.meta.url)) });
}

export default defineConfig({
  schema: 'prisma/schema.prisma',
  migrations: { path: 'prisma/migrations' },
  ...((process.env.MIGRATION_DATABASE_URL || process.env.DATABASE_URL)
    ? { datasource: { url: process.env.MIGRATION_DATABASE_URL || process.env.DATABASE_URL! } }
    : {}),
});
