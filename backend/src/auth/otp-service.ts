import { createHmac, randomInt, randomUUID } from 'node:crypto';
import { z } from 'zod';
import { HttpError } from '../shared/http-error.js';
import type { OtpPurpose, PasswordResetMailer } from './brevo-mailer.js';
import { hashOtpCode, type OtpChallengeStore } from './password-reset-service.js';

const VerifyCodeBody = z.object({
  code: z.string().regex(/^\d{6}$/, 'Verification code must be 6 digits.'),
}).strict();

const ChangePasswordBody = z.object({
  code: z.string().regex(/^\d{6}$/, 'Verification code must be 6 digits.'),
  newPassword: z.string().min(8).max(256),
}).strict();

function hashIp(secret: string, ipAddress: string): string {
  return createHmac('sha256', secret).update(`otp-ip:${ipAddress}`).digest('hex');
}

export interface OtpServiceDependencies {
  store: OtpChallengeStore;
  mailer: PasswordResetMailer;
  hmacSecret: string;
  maxRequestsPerIp: number;
  ipWindowSeconds: number;
  markEmailVerified(userId: string, verifiedAt: Date): Promise<void>;
  firebase?: {
    updatePassword(uid: string, password: string): Promise<void>;
    revokeRefreshTokens(uid: string): Promise<void>;
  } | undefined;
  now?: () => Date;
  logger?: { warn(data: Record<string, unknown>, message: string): void };
}

export function createOtpService(dependencies: OtpServiceDependencies) {
  const now = dependencies.now ?? (() => new Date());

  async function issueForPurpose(input: {
    email: string;
    ipAddress: string;
    purpose: OtpPurpose;
  }): Promise<{ sent: true; purpose: OtpPurpose; nextResendAfterSeconds: number }> {
    const email = input.email.trim().toLowerCase();
    const issuedAt = now();
    const id = randomUUID();
    const code = randomInt(0, 1_000_000).toString().padStart(6, '0');

    try {
      await dependencies.store.issue({
        id,
        email,
        purpose: input.purpose,
        codeHash: hashOtpCode(dependencies.hmacSecret, id, code),
        ipHash: hashIp(dependencies.hmacSecret, input.ipAddress),
        issuedAt,
        expiresAt: new Date(issuedAt.getTime() + 5 * 60 * 1000),
        nextResendAt: new Date(issuedAt.getTime() + 60 * 1000),
        maxRequestsPerIp: dependencies.maxRequestsPerIp,
        ipWindowSeconds: dependencies.ipWindowSeconds,
      });
    } catch (error) {
      if (error instanceof HttpError) throw error;
      throw new HttpError(503, 'DEPENDENCY_UNAVAILABLE', 'The verification service is temporarily unavailable.');
    }

    try {
      if (dependencies.mailer.sendOtp) {
        await dependencies.mailer.sendOtp(email, code, input.purpose);
      } else {
        await dependencies.mailer.sendPasswordReset(email, code);
      }
    } catch (error) {
      await dependencies.store.invalidate(id, now()).catch(() => undefined);
      dependencies.logger?.warn(
        {
          code: 'OTP_EMAIL_DELIVERY_FAILED',
          purpose: input.purpose,
          errorName: error instanceof Error ? error.name : 'UnknownError',
        },
        'OTP email delivery failed',
      );
      throw new HttpError(502, 'OTP_DELIVERY_FAILED', 'Unable to send verification email. Please try again.');
    }

    return { sent: true, purpose: input.purpose, nextResendAfterSeconds: 60 };
  }

  return {
    requestEmailVerification(input: { email: string; ipAddress: string }) {
      return issueForPurpose({ ...input, purpose: 'EMAIL_VERIFY' });
    },

    async verifyEmail(input: { userId: string; email: string; body: unknown }): Promise<{ verified: true }> {
      const parsed = VerifyCodeBody.parse(input.body);
      const email = input.email.trim().toLowerCase();
      const verifiedAt = now();
      let valid: boolean;
      try {
        valid = await dependencies.store.complete({
          email,
          purpose: 'EMAIL_VERIFY',
          code: parsed.code,
          secret: dependencies.hmacSecret,
          now: verifiedAt,
          maxAttempts: 5,
          onValid: async () => {
            await dependencies.markEmailVerified(input.userId, verifiedAt);
          },
        });
      } catch (error) {
        if (error instanceof HttpError) throw error;
        throw new HttpError(503, 'DEPENDENCY_UNAVAILABLE', 'The verification service is temporarily unavailable.');
      }
      if (!valid) {
        throw new HttpError(422, 'OTP_INVALID_OR_EXPIRED', 'The verification code is invalid or expired.');
      }
      return { verified: true };
    },

    requestSensitiveAction(input: { email: string; ipAddress: string }) {
      return issueForPurpose({ ...input, purpose: 'SENSITIVE_ACTION' });
    },

    async changePasswordWithOtp(input: {
      email: string;
      firebaseUid: string;
      body: unknown;
    }): Promise<{ changed: true }> {
      if (!dependencies.firebase) {
        throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Firebase Auth is not configured.');
      }
      const parsed = ChangePasswordBody.parse(input.body);
      const email = input.email.trim().toLowerCase();
      let valid: boolean;
      try {
        valid = await dependencies.store.complete({
          email,
          purpose: 'SENSITIVE_ACTION',
          code: parsed.code,
          secret: dependencies.hmacSecret,
          now: now(),
          maxAttempts: 5,
          onValid: async () => {
            await dependencies.firebase!.updatePassword(input.firebaseUid, parsed.newPassword);
            await dependencies.firebase!.revokeRefreshTokens(input.firebaseUid);
          },
        });
      } catch (error) {
        if (error instanceof HttpError) throw error;
        throw new HttpError(503, 'DEPENDENCY_UNAVAILABLE', 'The password change service is temporarily unavailable.');
      }
      if (!valid) {
        throw new HttpError(422, 'OTP_INVALID_OR_EXPIRED', 'The verification code is invalid or expired.');
      }
      return { changed: true };
    },
  };
}

export type OtpService = ReturnType<typeof createOtpService>;
