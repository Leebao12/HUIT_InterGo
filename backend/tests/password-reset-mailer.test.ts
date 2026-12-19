import { describe, expect, it, vi } from 'vitest';
import type { Logger } from 'pino';
import { createDevelopmentPasswordResetMailer } from '../src/auth/development-mailer.js';
import pino from 'pino';
import type { PrismaClient } from '../src/generated/prisma/client.js';
import type { FirebaseAdminServices } from '../src/auth/firebase-admin.js';
import { parseRuntimeConfig } from '../src/config/env.js';
import { createConfiguredPasswordResetService } from '../src/auth/create-password-reset.js';

describe('development password reset mailer', () => {
  it('logs the OTP only through an explicitly development-only adapter', async () => {
    const info = vi.fn();
    const mailer = createDevelopmentPasswordResetMailer({ info } as unknown as Logger);

    await expect(mailer.sendPasswordReset('candidate@interngo.dev', '123456')).resolves.toBeUndefined();

    expect(info).toHaveBeenCalledWith(
      { email: 'candidate@interngo.dev', otpCode: '123456', mode: 'development-only' },
      'Development password reset code generated',
    );
  });

  it('configures development password reset without Brevo credentials', () => {
    const service = createConfiguredPasswordResetService({
      config: parseRuntimeConfig({ NODE_ENV: 'development', OTP_HMAC_SECRET: 'x'.repeat(32) }),
      prisma: {} as PrismaClient,
      firebase: {} as FirebaseAdminServices,
      logger: pino({ level: 'silent' }),
    });

    expect(service).toBeDefined();
  });
});
