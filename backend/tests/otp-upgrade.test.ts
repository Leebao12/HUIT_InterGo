import express from 'express';
import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createAuthRouter } from '../src/auth/router.js';
import { createOtpService } from '../src/auth/otp-service.js';
import { hashOtpCode, type OtpChallengeIssue, type OtpChallengeStore } from '../src/auth/password-reset-service.js';
import { errorHandler } from '../src/shared/http-error.js';
import { parseRuntimeConfig } from '../src/config/env.js';

function createMemoryOtpStore(): OtpChallengeStore & { challenges: Map<string, OtpChallengeIssue> } {
  const challenges = new Map<string, OtpChallengeIssue>();
  return {
    challenges,
    async issue(challenge) {
      challenges.set(challenge.id, challenge);
    },
    async invalidate(id) {
      challenges.delete(id);
    },
    async complete(input) {
      const latest = [...challenges.values()]
        .filter((c) => c.email === input.email && (c.purpose ?? 'PASSWORD_RESET') === (input.purpose ?? 'PASSWORD_RESET'))
        .at(-1);
      if (!latest) return false;
      const expected = hashOtpCode(input.secret, latest.id, input.code);
      if (expected !== latest.codeHash) return false;
      await input.onValid();
      challenges.delete(latest.id);
      return true;
    },
  };
}

describe('Multi-purpose OTP verification & password change', () => {
  it('supports EMAIL_VERIFY and SENSITIVE_ACTION password-change flows', async () => {
    const store = createMemoryOtpStore();
    const sentEmails: Array<{ email: string; code: string; purpose?: string }> = [];
    const verifiedUsers: Array<{ userId: string; at: Date }> = [];
    const updatePassword = vi.fn(async () => undefined);
    const revokeRefreshTokens = vi.fn(async () => undefined);

    const otpService = createOtpService({
      store,
      mailer: {
        async sendPasswordReset(email, code) {
          sentEmails.push({ email, code, purpose: 'PASSWORD_RESET' });
        },
        async sendOtp(email, code, purpose) {
          sentEmails.push({ email, code, purpose });
        },
      },
      hmacSecret: '12345678901234567890123456789012',
      maxRequestsPerIp: 10,
      ipWindowSeconds: 900,
      markEmailVerified: async (userId, at) => {
        verifiedUsers.push({ userId, at });
      },
      firebase: { updatePassword, revokeRefreshTokens },
    });

    const prisma = {
      user: {
        findUnique: vi.fn(async () => ({
          id: 'user-1',
          firebaseUid: 'fb-1',
          email: 'user@example.com',
          displayName: 'Test User',
          role: 'CANDIDATE',
          status: 'ACTIVE',
          emailVerifiedAt: null,
        })),
      },
    } as never;

    const app = express();
    app.use(express.json());
    app.use('/api', createAuthRouter({
      prisma,
      identityVerifier: { verify: async () => ({ uid: 'fb-1', email: 'user@example.com' }) },
      otpService,
    }));
    app.use(errorHandler);

    // 1. Request email verification OTP
    const reqEmail = await request(app)
      .post('/api/v1/auth/email-verification/request')
      .set('Authorization', 'Bearer token');
    expect(reqEmail.status).toBe(202);
    expect(reqEmail.body.data.purpose).toBe('EMAIL_VERIFY');
    expect(sentEmails[0]?.purpose).toBe('EMAIL_VERIFY');
    const emailCode = sentEmails[0]!.code;

    // 2. Wrong code rejected
    const badVerify = await request(app)
      .post('/api/v1/auth/email-verification/verify')
      .set('Authorization', 'Bearer token')
      .send({ code: '000000' === emailCode ? '111111' : '000000' });
    expect(badVerify.status).toBe(422);
    expect(badVerify.body.error.code).toBe('OTP_INVALID_OR_EXPIRED');

    // 3. Valid email verification OTP succeeds
    const goodVerify = await request(app)
      .post('/api/v1/auth/email-verification/verify')
      .set('Authorization', 'Bearer token')
      .send({ code: emailCode });
    expect(goodVerify.status).toBe(200);
    expect(goodVerify.body.data.verified).toBe(true);
    expect(verifiedUsers).toHaveLength(1);

    // 4. Request sensitive action OTP & change password
    const reqSensitive = await request(app)
      .post('/api/v1/auth/otp/sensitive/request')
      .set('Authorization', 'Bearer token');
    expect(reqSensitive.status).toBe(202);
    expect(sentEmails[1]?.purpose).toBe('SENSITIVE_ACTION');

    const changeRes = await request(app)
      .post('/api/v1/auth/password-change')
      .set('Authorization', 'Bearer token')
      .send({ code: sentEmails[1]!.code, newPassword: 'NewStrongPassword123!' });
    expect(changeRes.status).toBe(200);
    expect(changeRes.body.data.changed).toBe(true);
    expect(updatePassword).toHaveBeenCalledWith('fb-1', 'NewStrongPassword123!');
    expect(revokeRefreshTokens).toHaveBeenCalledWith('fb-1');
  });

  it('parses OTP_MAILER_MODE configuration cleanly', () => {
    const cfg = parseRuntimeConfig({
      NODE_ENV: 'development',
      OTP_MAILER_MODE: 'brevo',
    });
    expect(cfg.otpMailerMode).toBe('brevo');
  });
});
