import { readFile, readdir } from 'node:fs/promises';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { PGlite } from '@electric-sql/pglite';

const currentDirectory = fileURLToPath(new URL('.', import.meta.url));
const migrationsDirectory = resolve(currentDirectory, '../prisma/migrations');
const migrations = (await readdir(migrationsDirectory, { withFileTypes: true }))
  .filter((entry) => entry.isDirectory())
  .map((entry) => entry.name)
  .sort();
if (migrations.length === 0) throw new Error('No committed migrations found.');
const database = new PGlite();

try {
  for (const migration of migrations) {
    const sql = await readFile(resolve(migrationsDirectory, migration, 'migration.sql'), 'utf8');
    await database.exec(sql);
    console.log(`Applied ${migration}.`);
  }
  const result = await database.query(`
    SELECT count(*)::integer AS table_count
    FROM information_schema.tables
    WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
  `);
  const tableCount = result.rows[0]?.table_count;
  if (typeof tableCount !== 'number' || tableCount < 30) {
    throw new Error('Migrations did not create the expected relational schema.');
  }
  console.log(`${migrations.length} migrations applied successfully (${tableCount} tables).`);
} finally {
  await database.close();
}
