import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, extname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const generatedRoot = resolve(
  dirname(fileURLToPath(import.meta.url)),
  '../dist/generated/prisma',
);
const relativeImport = /(\bfrom\s*|\bimport\s*\(\s*)(["'])(\.{1,2}\/[^"']+)\2/g;

function visit(directory) {
  for (const entry of readdirSync(directory, { withFileTypes: true })) {
    const path = resolve(directory, entry.name);
    if (entry.isDirectory()) {
      visit(path);
      continue;
    }
    if (!entry.isFile() || extname(entry.name) !== '.js') continue;

    const original = readFileSync(path, 'utf8');
    const updated = original.replace(relativeImport, (match, prefix, quote, specifier) => {
      if (extname(specifier)) return match;
      const target = resolve(dirname(path), specifier);
      if (existsSync(`${target}.js`)) return `${prefix}${quote}${specifier}.js${quote}`;
      if (existsSync(resolve(target, 'index.js'))) {
        return `${prefix}${quote}${specifier}/index.js${quote}`;
      }
      return match;
    });
    if (updated !== original) writeFileSync(path, updated);
  }
}

if (!existsSync(generatedRoot)) {
  throw new Error('Compiled Prisma Client output was not found. Run TypeScript compilation first.');
}
visit(generatedRoot);
