import express from 'express';
import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createAuthRouter } from '../src/auth/router.js';
import { createPasswordResetService, hashOtpCode, type OtpChallengeIssue, type OtpChallengeStore } from '../src/auth/password-reset-service.js';
import { createOtpService } from '../src/auth/otp-service.js';
import { errorHandler, HttpError } from '../src/shared/http-error.js';
import { createBrevoPasswordResetMailer } from '../src/auth/brevo-mailer.js';

function createStatefulOtpStore(): OtpChallengeStore & {
  challenges: OtpChallengeIssue[];
  ipHits: number;
} {
  const challenges: OtpChallengeIssue[] = [];
  let lock = Promise.resolve();
  const withLock = async <T>(fn: () => Promise<T>): Promise<T> => {
    const previous = lock;
    let release!: () => void;
    lock = new Promise<void>((resolve) => { release = resolve; });
    await previous;
    try {
      return await fn();
    } finally {
      release();
    }
  };

  return {
    challenges,
    ipHits: 0,
    async checkIpRateLimit(input) {
      const windowStart = input.now.getTime() - input.ipWindowSeconds * 1000;
      const count = challenges.filter((c) => c.ipHash === input.ipHash && c.issuedAt.getTime() >= windowStart).length;
      if (count >= input.maxRequestsPerIp) {
        throw new HttpError(429, 'RATE_LIMITED', 'Too many requests. Try again later.');
      }
    },
    async issue(challenge) {
      return withLock(async () => {
        const emailHourStart = challenge.issuedAt.getTime() - 60 * 60 * 1000;
        const emailCount = challenges.filter(
          (c) => c.email === challenge.email && (c.purpose ?? 'PASSWORD_RESET') === (challenge.purpose ?? 'PASSWORD_RESET') && c.issuedAt.getTime() >= emailHourStart,
        ).length;
        if (emailCount >= 3) {
          throw new HttpError(429, 'OTP_REQUEST_LIMITED', 'The password reset request limit was reached.');
        }

        const ipStart = challenge.issuedAt.getTime() - challenge.ipWindowSeconds * 1000;
        const ipCount = challenges.filter((c) => c.ipHash === challenge.ipHash && c.issuedAt.getTime() >= ipStart).length;
        if (ipCount >= challenge.maxRequestsPerIp) {
          throw new HttpError(429, 'RATE_LIMITED', 'Too many requests. Try again later.');
        }

        const latest = [...challenges]
          .filter((c) => c.email === challenge.email && (c.purpose ?? 'PASSWORD_RESET') === (challenge.purpose ?? 'PASSWORD_RESET'))
          .sort((a, b) => b.issuedAt.getTime() - a.issuedAt.getTime())[0];
        if (latest && challenge.issuedAt.getTime() < latest.nextResendAt.getTime()) {
          throw new HttpError(429, 'OTP_RESEND_TOO_SOON', 'Wait before requesting another verification code.');
        }

        challenges.push({ ...challenge });
      });
    },
    async invalidate(id) {
      const index = challenges.findIndex((c) => c.id === id);
      if (index >= 0) challenges.splice(index, 1);
    },
    async complete(input) {
      return withLock(async () => {
        const latest = [...challenges]
          .filter((c) =>
            c.email === input.email &&
            (c.purpose ?? 'PASSWORD_RESET') === (input.purpose ?? 'PASSWORD_RESET') &&
            c.expiresAt.getTime() > input.now.getTime(),
          )
          .sort((a, b) => b.issuedAt.getTime() - a.issuedAt.getTime())[0];
        if (!latest) return false;
        const expected = hashOtpCode(input.secret, latest.id, input.code);
        if (expected !== latest.codeHash) return false;
        await input.onValid();
        const index = challenges.findIndex((c) => c.id === latest.id);
        if (index >= 0) challenges.splice(index, 1);
        return true;
      });
    },
  };
}

describe('Password reset & OTP security hardening', () => {
  it('returns identical 202 acknowledgement across unknown, locked, disabled, cooldown, and rate-limited emails without sending OTPs', async () => {
    const store = createStatefulOtpStore();
    const sent: Array<{ email: string; code: string }> = [];
    const logs: unknown[] = [];
    let currentTime = new Date('2026-11-28T10:00:00.000Z');

    const usersMap: Record<string, { firebaseUid: string; email: string; status: string }> = {
      'active@example.com': { firebaseUid: 'fb-active', email: 'active@example.com', status: 'ACTIVE' },
      'locked@example.com': { firebaseUid: 'fb-locked', email: 'locked@example.com', status: 'LOCKED' },
      'disabled@example.com': { firebaseUid: 'fb-disabled', email: 'disabled@example.com', status: 'DISABLED' },
    };

    const passwordResetService = createPasswordResetService({
      store,
      users: { findByEmail: async (email) => usersMap[email] },
      firebase: {
        findUserByEmail: async (email) => usersMap[email] ? { uid: usersMap[email].firebaseUid, email } : undefined,
        updatePassword: vi.fn().mockResolvedValue(undefined),
        revokeRefreshTokens: vi.fn().mockResolvedValue(undefined),
      },
      mailer: {
        sendPasswordReset: async (email, code) => { sent.push({ email, code }); },
      },
      hmacSecret: 's'.repeat(40),
      maxRequestsPerIp: 10,
      ipWindowSeconds: 900,
      now: () => currentTime,
      logger: { warn: (data, msg) => logs.push({ data, msg }) },
    });

    const app = express();
    app.use(express.json());
    app.use('/api', createAuthRouter({
      prisma: undefined,
      identityVerifier: undefined,
      passwordResetService,
    }));
    app.use(errorHandler);

    // 1. Active account first request
    const rActive1 = await request(app).post('/api/v1/auth/password-reset/request').send({ email: 'active@example.com' });
    // 2. Active account immediate resend (hits 60s cooldown in store, must still return 202 and NOT send email)
    const rActiveCooldown = await request(app).post('/api/v1/auth/password-reset/request').send({ email: 'active@example.com' });
    // 3. Unknown account
    const rUnknown = await request(app).post('/api/v1/auth/password-reset/request').send({ email: 'unknown@example.com' });
    // 4. Locked account
    const rLocked = await request(app).post('/api/v1/auth/password-reset/request').send({ email: 'locked@example.com' });
    // 5. Disabled account
    const rDisabled = await request(app).post('/api/v1/auth/password-reset/request').send({ email: 'disabled@example.com' });

    for (const res of [rActive1, rActiveCooldown, rUnknown, rLocked, rDisabled]) {
      expect(res.status).toBe(202);
      expect(res.body).toMatchObject({ success: true, data: { accepted: true } });
    }
    // Only the first request for active@example.com sent an OTP
    expect(sent).toHaveLength(1);
    expect(sent[0]?.email).toBe('active@example.com');

    // Advance 61s twice more (total 3 in hour), 4th attempt hits OTP_REQUEST_LIMITED -> still 202 and still 3 total sent
    currentTime = new Date(currentTime.getTime() + 61_000);
    expect((await request(app).post('/api/v1/auth/password-reset/request').send({ email: 'active@example.com' })).status).toBe(202);
    currentTime = new Date(currentTime.getTime() + 61_000);
    expect((await request(app).post('/api/v1/auth/password-reset/request').send({ email: 'active@example.com' })).status).toBe(202);
    currentTime = new Date(currentTime.getTime() + 61_000);
    const rHourlyLimited = await request(app).post('/api/v1/auth/password-reset/request').send({ email: 'active@example.com' });
    expect(rHourlyLimited.status).toBe(202);
    expect(rHourlyLimited.body).toMatchObject({ success: true, data: { accepted: true } });
    expect(sent).toHaveLength(3);

    // Logs must never contain any OTP code
    const serializedLogs = JSON.stringify(logs);
    for (const item of sent) {
      expect(serializedLogs).not.toContain(item.code);
    }
  });

  it('blocks password reset completion for LOCKED and DISABLED accounts even with an active OTP without revealing status', async () => {
    const store = createStatefulOtpStore();
    const issuedAt = new Date('2026-11-28T10:00:00.000Z');
    await store.issue({
      id: 'challenge-locked',
      email: 'locked@example.com',
      purpose: 'PASSWORD_RESET',
      codeHash: hashOtpCode('s'.repeat(40), 'challenge-locked', '123456'),
      ipHash: 'ip-1',
      issuedAt,
      expiresAt: new Date(issuedAt.getTime() + 5 * 60 * 1000),
      nextResendAt: new Date(issuedAt.getTime() + 60 * 1000),
      maxRequestsPerIp: 10,
      ipWindowSeconds: 900,
    });
    const updatePassword = vi.fn().mockResolvedValue(undefined);
    const service = createPasswordResetService({
      store,
      users: {
        findByEmail: async (email) => ({
          firebaseUid: `fb-${email}`,
          email,
          status: email.startsWith('locked') ? 'LOCKED' : 'DISABLED',
        }),
      },
      firebase: {
        findUserByEmail: async (email) => ({ uid: `fb-${email}`, email }),
        updatePassword,
        revokeRefreshTokens: vi.fn().mockResolvedValue(undefined),
      },
      mailer: { sendPasswordReset: vi.fn().mockResolvedValue(undefined) },
      hmacSecret: 's'.repeat(40),
      maxRequestsPerIp: 10,
      ipWindowSeconds: 900,
      now: () => issuedAt,
    });

    await expect(service.complete({
      email: 'locked@example.com',
      code: '123456',
      newPassword: 'ValidPassword123!',
    })).rejects.toMatchObject({ status: 429, code: 'OTP_INVALID_OR_EXPIRED' });

    await expect(service.complete({
      email: 'disabled@example.com',
      code: '123456',
      newPassword: 'ValidPassword123!',
    })).rejects.toMatchObject({ status: 429, code: 'OTP_INVALID_OR_EXPIRED' });

    expect(updatePassword).not.toHaveBeenCalled();
  });

  it('enforces IP rate limit uniformly for both existing and unknown emails', async () => {
    const store = createStatefulOtpStore();
    const sent: string[] = [];
    const now = new Date('2026-11-28T10:00:00.000Z');
    const service = createPasswordResetService({
      store,
      users: {
        findByEmail: async (email) =>
          email === 'a@example.com' ? { firebaseUid: 'fb-a', email, status: 'ACTIVE' } : undefined,
      },
      firebase: {
        findUserByEmail: async (email) => ({ uid: 'fb-a', email }),
        updatePassword: vi.fn(),
        revokeRefreshTokens: vi.fn(),
      },
      mailer: { sendPasswordReset: async (_email, code) => { sent.push(code); } },
      hmacSecret: 's'.repeat(40),
      maxRequestsPerIp: 1,
      ipWindowSeconds: 900,
      now: () => now,
    });

    await expect(service.request({ email: 'a@example.com', ipAddress: '203.0.113.5' })).resolves.toEqual({ accepted: true });
    await expect(service.request({ email: 'unknown@example.com', ipAddress: '203.0.113.5' }))
      .rejects.toMatchObject({ status: 429, code: 'RATE_LIMITED' });
    await expect(service.request({ email: 'a@example.com', ipAddress: '203.0.113.5' }))
      .rejects.toMatchObject({ status: 429, code: 'RATE_LIMITED' });
    expect(sent).toHaveLength(1);
  });

  it('prevents OTP replay and allows only one concurrent completion to succeed', async () => {
    const store = createStatefulOtpStore();
    const sent: string[] = [];
    const updatePassword = vi.fn().mockResolvedValue(undefined);
    const revokeRefreshTokens = vi.fn().mockResolvedValue(undefined);

    const service = createPasswordResetService({
      store,
      users: { findByEmail: async (email) => ({ firebaseUid: 'fb-1', email, status: 'ACTIVE' }) },
      firebase: {
        findUserByEmail: async (email) => ({ uid: 'fb-1', email }),
        updatePassword,
        revokeRefreshTokens,
      },
      mailer: { sendPasswordReset: async (_email, code) => { sent.push(code); } },
      hmacSecret: 's'.repeat(40),
      maxRequestsPerIp: 10,
      ipWindowSeconds: 900,
    });

    await service.request({ email: 'active@example.com', ipAddress: '198.51.100.1' });
    const code = sent[0]!;

    // Concurrent completion attempts with the exact same OTP
    const results = await Promise.allSettled([
      service.complete({ email: 'active@example.com', code, newPassword: 'PasswordA123!' }),
      service.complete({ email: 'active@example.com', code, newPassword: 'PasswordB123!' }),
    ]);

    const fulfilled = results.filter((r) => r.status === 'fulfilled');
    const rejected = results.filter((r) => r.status === 'rejected');
    expect(fulfilled).toHaveLength(1);
    expect(rejected).toHaveLength(1);
    expect(updatePassword).toHaveBeenCalledTimes(1);

    // Replay attempt after consumption fails
    await expect(service.complete({
      email: 'active@example.com',
      code,
      newPassword: 'PasswordC123!',
    })).rejects.toMatchObject({ status: 429, code: 'OTP_INVALID_OR_EXPIRED' });
  });

  it('preserves business HttpError instead of masking it as 503 DEPENDENCY_UNAVAILABLE', async () => {
    const store: OtpChallengeStore = {
      issue: vi.fn(),
      invalidate: vi.fn(),
      complete: vi.fn().mockRejectedValue(new HttpError(429, 'RATE_LIMITED', 'Slow down')),
    };
    const service = createPasswordResetService({
      store,
      users: { findByEmail: async (email) => ({ firebaseUid: 'fb-1', email, status: 'ACTIVE' }) },
      firebase: {
        findUserByEmail: async (email) => ({ uid: 'fb-1', email }),
        updatePassword: vi.fn(),
        revokeRefreshTokens: vi.fn(),
      },
      mailer: { sendPasswordReset: vi.fn() },
      hmacSecret: 's'.repeat(40),
      maxRequestsPerIp: 10,
      ipWindowSeconds: 900,
    });

    await expect(service.complete({
      email: 'active@example.com',
      code: '123456',
      newPassword: 'ValidPassword123!',
    })).rejects.toMatchObject({ status: 429, code: 'RATE_LIMITED' });

    const failingStore: OtpChallengeStore = {
      issue: vi.fn(),
      invalidate: vi.fn(),
      complete: vi.fn().mockRejectedValue(new Error('ECONNREFUSED')),
    };
    const dbDownService = createPasswordResetService({
      store: failingStore,
      users: { findByEmail: async (email) => ({ firebaseUid: 'fb-1', email, status: 'ACTIVE' }) },
      firebase: {
        findUserByEmail: async (email) => ({ uid: 'fb-1', email }),
        updatePassword: vi.fn(),
        revokeRefreshTokens: vi.fn(),
      },
      mailer: { sendPasswordReset: vi.fn() },
      hmacSecret: 's'.repeat(40),
      maxRequestsPerIp: 10,
      ipWindowSeconds: 900,
    });

    await expect(dbDownService.complete({
      email: 'active@example.com',
      code: '123456',
      newPassword: 'ValidPassword123!',
    })).rejects.toMatchObject({ status: 503, code: 'DEPENDENCY_UNAVAILABLE' });
  });

  it('maps infrastructure errors in OtpService to 503 DEPENDENCY_UNAVAILABLE and never logs OTPs on Brevo failures', async () => {
    const warn = vi.fn();
    const otpService = createOtpService({
      store: {
        issue: vi.fn().mockResolvedValue(undefined),
        invalidate: vi.fn().mockResolvedValue(undefined),
        complete: vi.fn().mockRejectedValue(new Error('database connection lost')),
      },
      mailer: {
        sendPasswordReset: vi.fn(),
        sendOtp: vi.fn().mockRejectedValue(new Error('Brevo rejected the EMAIL_VERIFY OTP email.')),
      },
      hmacSecret: 's'.repeat(40),
      maxRequestsPerIp: 10,
      ipWindowSeconds: 900,
      markEmailVerified: vi.fn(),
      firebase: { updatePassword: vi.fn(), revokeRefreshTokens: vi.fn() },
      logger: { warn },
    });

    await expect(otpService.requestEmailVerification({
      email: 'user@example.com',
      ipAddress: '198.51.100.1',
    })).rejects.toMatchObject({ status: 502, code: 'OTP_DELIVERY_FAILED' });

    expect(JSON.stringify(warn.mock.calls)).not.toMatch(/\b\d{6}\b/);

    await expect(otpService.verifyEmail({
      userId: 'u-1',
      email: 'user@example.com',
      body: { code: '123456' },
    })).rejects.toMatchObject({ status: 503, code: 'DEPENDENCY_UNAVAILABLE' });

    expect(createBrevoPasswordResetMailer({ apiKey: undefined, senderEmail: undefined, senderName: 'InternGo' })).toBeUndefined();
  });
});
