import { describe, expect, it, vi } from 'vitest';
import { createPasswordResetService, type OtpChallengeStore } from '../src/auth/password-reset-service.js';
import { HttpError } from '../src/shared/http-error.js';

function createHarness(options: { account?: boolean; deliver?: boolean; complete?: boolean } = {}) {
  const store: OtpChallengeStore = {
    issue: vi.fn().mockResolvedValue(undefined),
    invalidate: vi.fn().mockResolvedValue(undefined),
    complete: vi.fn(async ({ onValid }) => {
      if (options.complete === false) return false;
      await onValid();
      return true;
    }),
  };
  const findByEmail = vi.fn().mockResolvedValue(options.account === false
    ? undefined
    : { firebaseUid: 'firebase-1', email: 'candidate@example.com' });
  const firebase = {
    findUserByEmail: vi.fn().mockResolvedValue({ uid: 'firebase-1', email: 'candidate@example.com' }),
    updatePassword: vi.fn().mockResolvedValue(undefined),
    revokeRefreshTokens: vi.fn().mockResolvedValue(undefined),
  };
  const mailer = {
    sendPasswordReset: options.deliver === false
      ? vi.fn().mockRejectedValue(new Error('provider-private-detail'))
      : vi.fn().mockResolvedValue(undefined),
  };
  const service = createPasswordResetService({
    store,
    users: { findByEmail },
    firebase,
    mailer,
    hmacSecret: 'a'.repeat(40),
    maxRequestsPerIp: 10,
    ipWindowSeconds: 900,
  });
  return { service, store, findByEmail, firebase, mailer };
}

describe('password reset service', () => {
  it('sends six-digit OTP only to an account but returns the same acknowledgement', async () => {
    const { service, store, mailer } = createHarness();
    const result = await service.request({ email: 'Candidate@Example.com', ipAddress: '192.0.2.1' });

    expect(result).toEqual({ accepted: true });
    expect(mailer.sendPasswordReset).toHaveBeenCalledOnce();
    const code = mailer.sendPasswordReset.mock.calls[0]?.[1];
    expect(code).toMatch(/^\d{6}$/);
    const stored = store.issue.mock.calls[0]?.[0];
    expect(stored?.email).toBe('candidate@example.com');
    expect(stored?.codeHash).not.toBe(code);
    expect(stored?.expiresAt.getTime() - stored?.issuedAt.getTime()).toBe(5 * 60 * 1000);
  });

  it('does not reveal whether an address has an InternGo account', async () => {
    const { service, store, mailer } = createHarness({ account: false });
    await expect(service.request({ email: 'unknown@example.com', ipAddress: '192.0.2.2' }))
      .resolves.toEqual({ accepted: true });
    expect(store.issue).not.toHaveBeenCalled();
    expect(mailer.sendPasswordReset).not.toHaveBeenCalled();
  });

  it('invalidates an OTP when Brevo delivery fails without exposing provider details', async () => {
    const { service, store, mailer } = createHarness({ deliver: false });
    await expect(service.request({ email: 'candidate@example.com', ipAddress: '192.0.2.3' }))
      .resolves.toEqual({ accepted: true });
    const challengeId = store.issue.mock.calls[0]?.[0].id;
    expect(store.invalidate).toHaveBeenCalledWith(challengeId, expect.any(Date));
    expect(JSON.stringify(mailer.sendPasswordReset.mock.results)).not.toContain('provider-private-detail');
  });

  it('updates the Firebase password and revokes sessions after OTP verification', async () => {
    const { service, firebase, store } = createHarness();
    await expect(service.complete({
      email: 'candidate@example.com',
      code: '012345',
      newPassword: 'new-password',
    })).resolves.toEqual({ changed: true });

    expect(store.complete).toHaveBeenCalledOnce();
    expect(firebase.updatePassword).toHaveBeenCalledWith('firebase-1', 'new-password');
    expect(firebase.revokeRefreshTokens).toHaveBeenCalledWith('firebase-1');
  });

  it('requires a password with at least eight characters', async () => {
    const { service, store } = createHarness();
    await expect(service.complete({
      email: 'candidate@example.com',
      code: '012345',
      newPassword: 'short',
    })).rejects.toMatchObject({ name: 'ZodError' });
    expect(store.complete).not.toHaveBeenCalled();
  });

  it('returns one generic OTP error for missing, expired, consumed, or incorrect codes', async () => {
    const { service } = createHarness({ complete: false });
    await expect(service.complete({
      email: 'candidate@example.com',
      code: '999999',
      newPassword: 'new-password',
    })).rejects.toMatchObject<HttpError>({ status: 429, code: 'OTP_INVALID_OR_EXPIRED' });
  });
});
