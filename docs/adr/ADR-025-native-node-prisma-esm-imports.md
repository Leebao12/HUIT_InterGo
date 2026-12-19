# ADR-025: Make compiled Prisma imports load under native Node ESM

- Status: Accepted
- Date: 2026-10-07
- Related: TECH-25

## Context

The Prisma `prisma-client` generator emits extensionless relative imports in generated TypeScript so the existing `tsx` development runner can load the source client. TypeScript preserves those specifiers in the compiled JavaScript. Native Node ESM does not resolve an extensionless relative path, so `npm start` exited before the API could listen.

## Decision

Keep the generated TypeScript and `tsx watch` development path unchanged. After TypeScript compilation, run an idempotent post-build script over `dist/generated/prisma`. It adds `.js` only to relative imports whose compiled target exists, including directory `index.js` targets. Native Node remains the production runtime.

## Consequences

- Development continues to resolve the original Prisma source imports.
- The compiled API can be loaded directly by Node without experimental resolver flags or production dependencies on `tsx`.
- Re-run the native Node API startup test after Prisma or TypeScript generator changes.
- If generated output layout changes, the post-build script must be revised alongside its runtime regression test.
