export type OtpPurpose = 'PASSWORD_RESET' | 'EMAIL_VERIFY' | 'SENSITIVE_ACTION';

export interface PasswordResetMailer {
  sendPasswordReset(email: string, code: string): Promise<void>;
  sendOtp?(email: string, code: string, purpose: OtpPurpose): Promise<void>;
}

export interface BrevoMailerConfig {
  apiKey: string | undefined;
  senderEmail: string | undefined;
  senderName: string;
}

function otpEmailTemplate(purpose: OtpPurpose, code: string) {
  switch (purpose) {
    case 'EMAIL_VERIFY':
      return {
        subject: 'Mã xác thực email tài khoản InternGo',
        textContent: `Mã xác thực email của bạn là ${code}. Mã có hiệu lực trong 5 phút.`,
        htmlContent: `<p>Chào mừng bạn đến với InternGo!</p><p>Mã xác thực email của bạn là <strong>${code}</strong>.</p><p>Mã có hiệu lực trong 5 phút.</p>`,
      };
    case 'SENSITIVE_ACTION':
      return {
        subject: 'Mã xác nhận thao tác bảo mật InternGo',
        textContent: `Mã xác nhận thao tác bảo mật của bạn là ${code}. Mã có hiệu lực trong 5 phút. Nếu không phải bạn thực hiện, vui lòng bỏ qua email này.`,
        htmlContent: `<p>Mã xác nhận thao tác bảo mật InternGo của bạn là <strong>${code}</strong>.</p><p>Mã có hiệu lực trong 5 phút. Nếu không phải bạn thực hiện, vui lòng bỏ qua email này.</p>`,
      };
    case 'PASSWORD_RESET':
    default:
      return {
        subject: 'Mã xác minh đặt lại mật khẩu InternGo',
        textContent: `Mã xác minh đặt lại mật khẩu của bạn là ${code}. Mã có hiệu lực trong 5 phút.`,
        htmlContent: `<p>Mã xác minh đặt lại mật khẩu của bạn là <strong>${code}</strong>.</p><p>Mã có hiệu lực trong 5 phút.</p>`,
      };
  }
}

export function createBrevoPasswordResetMailer(config: BrevoMailerConfig): PasswordResetMailer | undefined {
  if (!config.apiKey || !config.senderEmail) return undefined;

  const sendOtp = async (email: string, code: string, purpose: OtpPurpose) => {
    const template = otpEmailTemplate(purpose, code);
    const response = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      headers: {
        accept: 'application/json',
        'api-key': config.apiKey!,
        'content-type': 'application/json',
      },
      body: JSON.stringify({
        sender: { email: config.senderEmail, name: config.senderName },
        to: [{ email }],
        subject: template.subject,
        textContent: template.textContent,
        htmlContent: template.htmlContent,
      }),
      signal: AbortSignal.timeout(10_000),
    });
    if (!response.ok) throw new Error(`Brevo rejected the ${purpose} OTP email.`);
  };

  return {
    sendPasswordReset(email, code) {
      return sendOtp(email, code, 'PASSWORD_RESET');
    },
    sendOtp,
  };
}
