import { z } from 'zod';
import { createFirebaseAdminServices } from '../src/auth/firebase-admin.js';
import { loadRootEnvironment, parseRuntimeConfig } from '../src/config/env.js';
import { createPrismaClient } from '../src/db/prisma.js';
import { AdminPermissionCode, UserRole } from '../src/generated/prisma/enums.js';

async function main(): Promise<void> {
  loadRootEnvironment();
  if (process.env.ADMIN_BOOTSTRAP_CONFIRM !== 'BOOTSTRAP_ADMIN') {
    throw new Error('Set ADMIN_BOOTSTRAP_CONFIRM=BOOTSTRAP_ADMIN to run this controlled operation.');
  }

  const input = z.object({
    databaseUrl: z.string().trim().min(1),
    firebaseUid: z.string().trim().min(1),
    email: z.string().trim().toLowerCase().pipe(z.email()),
    reason: z.string().trim().min(1).max(2_000),
    grantCreateAdmin: z.enum(['true', 'false']).default('false'),
  }).parse({
    databaseUrl: process.env.DATABASE_URL,
    firebaseUid: process.env.ADMIN_BOOTSTRAP_FIREBASE_UID,
    email: process.env.ADMIN_BOOTSTRAP_EMAIL,
    reason: process.env.ADMIN_BOOTSTRAP_REASON,
    grantCreateAdmin: process.env.ADMIN_BOOTSTRAP_GRANT_CREATE_ADMIN ?? 'false',
  });

  const config = parseRuntimeConfig();
  const firebase = createFirebaseAdminServices(config);
  if (!firebase) throw new Error('Firebase Admin credentials are required for Admin bootstrap.');
  const firebaseIdentity = await firebase.findUserByEmail(input.email);
  if (!firebaseIdentity || firebaseIdentity.uid !== input.firebaseUid) {
    throw new Error('The Firebase identity could not be verified against the configured UID and email.');
  }

  const prisma = createPrismaClient(input.databaseUrl);
  if (!prisma) throw new Error('Unable to create the database client.');

  try {
    const result = await prisma.$transaction(async (transaction) => {
      await transaction.$queryRaw<Array<{ locked: string }>>`
        SELECT pg_advisory_xact_lock(1328076561, 2)::text AS locked
      `;
      const existing = await transaction.user.findFirst({
        where: { OR: [{ firebaseUid: input.firebaseUid }, { email: input.email }] },
        select: { id: true, firebaseUid: true, email: true, role: true },
      });
      if (existing && (
        existing.firebaseUid !== input.firebaseUid ||
        existing.email.toLowerCase() !== input.email ||
        existing.role !== UserRole.ADMIN
      )) {
        throw new Error('The configured Firebase identity conflicts with an existing InternGo account.');
      }

      if (!existing) {
        const anotherAdmin = await transaction.user.findFirst({
          where: { role: UserRole.ADMIN },
          select: { id: true },
        });
        if (anotherAdmin) {
          throw new Error('An Admin already exists. Use the authorized Admin API for further account changes.');
        }
      }

      const admin = existing ?? await transaction.user.create({
        data: {
          firebaseUid: input.firebaseUid,
          email: input.email,
          displayName: 'Admin',
          role: UserRole.ADMIN,
        },
        select: { id: true, firebaseUid: true, email: true, role: true },
      });

      if (!existing) {
        await transaction.auditLog.create({
          data: {
            actorUserId: admin.id,
            action: 'ADMIN_BOOTSTRAPPED',
            resourceType: 'User',
            resourceId: admin.id,
            reason: input.reason,
            metadata: { role: UserRole.ADMIN, source: 'secure_bootstrap_script' },
          },
        });
      }

      if (input.grantCreateAdmin === 'true') {
        const activeGrant = await transaction.adminPermission.findFirst({
          where: {
            adminUserId: admin.id,
            code: AdminPermissionCode.CAN_CREATE_ADMIN,
            revokedAt: null,
          },
          select: { id: true },
        });
        if (!activeGrant) {
          await transaction.adminPermission.create({
            data: {
              adminUserId: admin.id,
              code: AdminPermissionCode.CAN_CREATE_ADMIN,
              grantedById: admin.id,
              reason: input.reason,
            },
          });
          await transaction.auditLog.create({
            data: {
              actorUserId: admin.id,
              action: 'ADMIN_PERMISSION_GRANTED',
              resourceType: 'AdminPermission',
              resourceId: admin.id,
              reason: input.reason,
              metadata: { permission: AdminPermissionCode.CAN_CREATE_ADMIN, source: 'secure_bootstrap_script' },
            },
          });
        }
      }

      return { created: !existing, email: admin.email, role: admin.role };
    }, { maxWait: 10_000, timeout: 15_000 });

    process.stdout.write(`${result.created ? 'Created' : 'Verified'} bootstrap Admin ${result.email} (${result.role}).\n`);
    if (input.grantCreateAdmin === 'true') {
      process.stdout.write('CAN_CREATE_ADMIN is enabled by the explicit bootstrap setting.\n');
    } else {
      process.stdout.write('No Admin permission was implicitly granted.\n');
    }
  } finally {
    await prisma.$disconnect();
  }
}

main().catch((error: unknown) => {
  process.stderr.write(`Admin bootstrap failed: ${error instanceof Error ? error.message : 'unknown error'}\n`);
  process.exitCode = 1;
});
