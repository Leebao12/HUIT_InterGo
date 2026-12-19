import type { Logger } from 'pino';
import type { OtpPurpose, PasswordResetMailer } from './brevo-mailer.js';

/** Development-only OTP delivery for local use with synthetic accounts. */
export function createDevelopmentPasswordResetMailer(logger: Logger): PasswordResetMailer {
  const sendOtp = async (email: string, code: string, purpose: OtpPurpose) => {
    if (purpose === 'PASSWORD_RESET') {
      logger.info(
        { email, otpCode: code, mode: 'development-only' },
        'Development password reset code generated',
      );
      return;
    }
    logger.info(
      { email, otpCode: code, purpose, mode: 'development-only' },
      `Development ${purpose} OTP code generated`,
    );
  };

  return {
    sendPasswordReset(email, code) {
      return sendOtp(email, code, 'PASSWORD_RESET');
    },
    sendOtp,
  };
}
