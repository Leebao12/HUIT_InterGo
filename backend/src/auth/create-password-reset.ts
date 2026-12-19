import type { Logger } from 'pino';
import type { PrismaClient } from '../generated/prisma/client.js';
import type { RuntimeConfig } from '../config/env.js';
import { HttpError } from '../shared/http-error.js';
import type { FirebaseAdminServices } from './firebase-admin.js';
import { createBrevoPasswordResetMailer, type PasswordResetMailer } from './brevo-mailer.js';
import { createDevelopmentPasswordResetMailer } from './development-mailer.js';
import { createOtpService } from './otp-service.js';
import { createPasswordResetService } from './password-reset-service.js';
import { createPrismaOtpChallengeStore } from './prisma-otp-store.js';

function resolveOtpMailer(config: RuntimeConfig, logger: Logger): PasswordResetMailer | undefined {
  const mode = config.otpMailerMode ?? 'auto';
  if (mode === 'log') {
    return createDevelopmentPasswordResetMailer(logger);
  }
  if (mode === 'brevo') {
    return createBrevoPasswordResetMailer({
      apiKey: config.brevoApiKey,
      senderEmail: config.brevoSenderEmail,
      senderName: config.brevoSenderName,
    });
  }
  return config.nodeEnv === 'development'
    ? createDevelopmentPasswordResetMailer(logger)
    : createBrevoPasswordResetMailer({
        apiKey: config.brevoApiKey,
        senderEmail: config.brevoSenderEmail,
        senderName: config.brevoSenderName,
      });
}

export function createConfiguredPasswordResetService(input: {
  config: RuntimeConfig;
  prisma: PrismaClient | undefined;
  firebase: FirebaseAdminServices | undefined;
  logger: Logger;
}) {
  const store = createPrismaOtpChallengeStore(input.prisma);
  const mailer = resolveOtpMailer(input.config, input.logger);
  const secret = input.config.otpHmacSecret;
  const firebase = input.firebase;

  if (!store || !mailer || !secret || !firebase || secret.length < 32) return undefined;
  if (!input.prisma) return undefined;

  return createPasswordResetService({
    store,
    users: {
      async findByEmail(email) {
        const user = await input.prisma!.user.findUnique({
          where: { email },
          select: { firebaseUid: true, email: true, status: true },
        });
        return user ?? undefined;
      },
    },
    firebase,
    mailer,
    hmacSecret: secret,
    maxRequestsPerIp: input.config.otpIpMaxRequests,
    ipWindowSeconds: input.config.otpIpWindowSeconds,
    logger: input.logger,
  });
}

export function createConfiguredOtpService(input: {
  config: RuntimeConfig;
  prisma: PrismaClient | undefined;
  firebase: FirebaseAdminServices | undefined;
  logger: Logger;
}) {
  const store = createPrismaOtpChallengeStore(input.prisma);
  const mailer = resolveOtpMailer(input.config, input.logger);
  const secret = input.config.otpHmacSecret;
  if (!store || !mailer || !secret || secret.length < 32 || !input.prisma) return undefined;

  return createOtpService({
    store,
    mailer,
    hmacSecret: secret,
    maxRequestsPerIp: input.config.otpIpMaxRequests,
    ipWindowSeconds: input.config.otpIpWindowSeconds,
    markEmailVerified: async (userId, verifiedAt) => {
      await input.prisma!.user.update({
        where: { id: userId },
        data: { emailVerifiedAt: verifiedAt },
      });
    },
    firebase: input.firebase,
    logger: input.logger,
  });
}

export function requirePasswordResetService(service: ReturnType<typeof createConfiguredPasswordResetService>) {
  if (!service) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'Password reset is not configured.');
  return service;
}

export function requireOtpService(service: ReturnType<typeof createConfiguredOtpService>) {
  if (!service) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'OTP verification is not configured.');
  return service;
}
