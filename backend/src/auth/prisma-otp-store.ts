import { createHash, timingSafeEqual } from 'node:crypto';
import type { Prisma, PrismaClient } from '../generated/prisma/client.js';
import { HttpError } from '../shared/http-error.js';
import type { OtpPurpose } from './brevo-mailer.js';
import { hashOtpCode, type OtpChallengeIssue, type OtpChallengeStore } from './password-reset-service.js';

const DEFAULT_PURPOSE: OtpPurpose = 'PASSWORD_RESET';
const EMAIL_LIMIT_PER_HOUR = 3;
const RESEND_INTERVAL_MS = 60 * 1000;

function advisoryLockId(scope: string): bigint {
  return createHash('sha256').update(scope).digest().readBigInt64BE(0);
}

async function lock(tx: Prisma.TransactionClient, scopes: string[]): Promise<void> {
  const locks = [...new Set(scopes.map(advisoryLockId))].sort((left, right) => left < right ? -1 : left > right ? 1 : 0);
  for (const lockId of locks) {
    await tx.$queryRaw`SELECT pg_advisory_xact_lock(${lockId})::text AS lock_acquired`;
  }
}

export class PrismaOtpChallengeStore implements OtpChallengeStore {
  constructor(private readonly prisma: PrismaClient) {}

  async checkIpRateLimit(input: {
    ipHash: string;
    purpose?: OtpPurpose;
    now: Date;
    maxRequestsPerIp: number;
    ipWindowSeconds: number;
  }): Promise<void> {
    const purpose = input.purpose ?? DEFAULT_PURPOSE;
    const ipWindowStart = new Date(input.now.getTime() - input.ipWindowSeconds * 1000);
    const ipRequestCount = await this.prisma.otpChallenge.count({
      where: { ipHash: input.ipHash, purpose, issuedAt: { gte: ipWindowStart } },
    });
    if (ipRequestCount >= input.maxRequestsPerIp) {
      throw new HttpError(429, 'RATE_LIMITED', 'Too many requests. Try again later.');
    }
  }

  async issue(challenge: OtpChallengeIssue): Promise<void> {
    const purpose = challenge.purpose ?? DEFAULT_PURPOSE;
    await this.prisma.$transaction(async (tx) => {
      await lock(tx, [`otp-email:${challenge.email}`, `otp-ip:${challenge.ipHash}`]);

      const emailWindowStart = new Date(challenge.issuedAt.getTime() - 60 * 60 * 1000);
      const emailRequestCount = await tx.otpChallenge.count({
        where: { email: challenge.email, purpose, issuedAt: { gte: emailWindowStart } },
      });
      if (emailRequestCount >= EMAIL_LIMIT_PER_HOUR) {
        throw new HttpError(429, 'OTP_REQUEST_LIMITED', 'The password reset request limit was reached.');
      }

      const ipWindowStart = new Date(challenge.issuedAt.getTime() - challenge.ipWindowSeconds * 1000);
      const ipRequestCount = await tx.otpChallenge.count({
        where: { ipHash: challenge.ipHash, purpose, issuedAt: { gte: ipWindowStart } },
      });
      if (ipRequestCount >= challenge.maxRequestsPerIp) {
        throw new HttpError(429, 'RATE_LIMITED', 'Too many requests. Try again later.');
      }

      const latest = await tx.otpChallenge.findFirst({
        where: { email: challenge.email, purpose },
        orderBy: { issuedAt: 'desc' },
        select: { nextResendAt: true },
      });
      if (latest && challenge.issuedAt.getTime() < latest.nextResendAt.getTime()) {
        throw new HttpError(429, 'OTP_RESEND_TOO_SOON', 'Wait before requesting another verification code.');
      }

      await tx.otpChallenge.updateMany({
        where: { email: challenge.email, purpose, consumedAt: null, invalidatedAt: null },
        data: { invalidatedAt: challenge.issuedAt },
      });
      await tx.otpChallenge.create({
        data: {
          id: challenge.id,
          email: challenge.email,
          purpose,
          codeHash: challenge.codeHash,
          ipHash: challenge.ipHash,
          issuedAt: challenge.issuedAt,
          expiresAt: challenge.expiresAt,
          nextResendAt: challenge.nextResendAt,
        },
      });
    });
  }

  async invalidate(id: string, at: Date): Promise<void> {
    await this.prisma.otpChallenge.updateMany({
      where: { id, consumedAt: null },
      data: { invalidatedAt: at },
    });
  }

  async complete(input: {
    email: string;
    purpose?: OtpPurpose;
    code: string;
    secret: string;
    now: Date;
    maxAttempts: number;
    onValid: () => Promise<void>;
  }): Promise<boolean> {
    const purpose = input.purpose ?? DEFAULT_PURPOSE;
    return this.prisma.$transaction(async (tx) => {
      await lock(tx, [`otp-email:${input.email}`]);
      const matches = await tx.$queryRaw<Array<{ id: string }>>`
        SELECT "id"::text AS "id"
        FROM "otp_challenges"
        WHERE "email" = ${input.email}
          AND "purpose" = ${purpose}
          AND "consumed_at" IS NULL
          AND "invalidated_at" IS NULL
          AND "expires_at" > ${input.now}
        ORDER BY "issued_at" DESC
        LIMIT 1
        FOR UPDATE
      `;
      const id = matches[0]?.id;
      if (!id) return false;

      const challenge = await tx.otpChallenge.findUnique({ where: { id } });
      if (!challenge || challenge.attempts >= input.maxAttempts) return false;
      const expected = hashOtpCode(input.secret, challenge.id, input.code);
      const stored = challenge.codeHash.trim();
      const correct = timingSafeEqual(Buffer.from(stored, 'utf8'), Buffer.from(expected, 'utf8'));
      if (!correct) {
        await tx.otpChallenge.update({
          where: { id: challenge.id },
          data: { attempts: { increment: 1 } },
        });
        return false;
      }

      await input.onValid();
      await tx.otpChallenge.update({ where: { id: challenge.id }, data: { consumedAt: input.now } });
      return true;
    });
  }
}

export function createPrismaOtpChallengeStore(prisma: PrismaClient | undefined): PrismaOtpChallengeStore | undefined {
  return prisma ? new PrismaOtpChallengeStore(prisma) : undefined;
}
