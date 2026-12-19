import { describe, expect, it } from 'vitest';
import { parseRuntimeConfig } from '../src/config/env.js';

describe('runtime configuration', () => {
  it('labels evidence limits as development defaults while BIZ-02 is open', () => {
    const config = parseRuntimeConfig({ NODE_ENV: 'development' });

    expect(config.evidenceLimits).toEqual({
      maxFiles: 3,
      maxBytesPerFile: 5 * 1024 * 1024,
      source: 'development-default',
    });
    expect(config.trustProxyHops).toBe(0);
    expect(config.schedulerIntervalMs).toBe(30_000);
    expect(config.schedulerBatchSize).toBe(100);
    expect(config.jobEditableStatuses).toEqual(['DRAFT']);
    expect(config.recommendationLocationMatchMode).toBe('CONTAINS_INSENSITIVE');
    expect(config.applicationConsent).toEqual({
      mode: 'REQUIRED',
      textVersion: 'DEVELOPMENT_UNAPPROVED',
      source: 'development-default',
    });
  });

  it('accepts the Firebase Auth Emulator only as a development integration', () => {
    const config = parseRuntimeConfig({
      NODE_ENV: 'development',
      FIREBASE_PROJECT_ID: 'demo-interngo',
      FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099',
    });

    expect(config.firebaseAuthEmulatorHost).toBe('127.0.0.1:9099');
    expect(() => parseRuntimeConfig({
      NODE_ENV: 'production',
      DATABASE_URL: 'postgresql://user:password@db.example.test:5432/interngo',
      CATALOGS_JSON: JSON.stringify({ jobTypes: [], workModes: [], industries: [], educationLevels: [], salaryPeriods: [], interviewModes: [] }),
      FIREBASE_PROJECT_ID: 'interngo-prod',
      FIREBASE_STORAGE_BUCKET: 'interngo-prod.appspot.com',
      FIREBASE_CLIENT_EMAIL: 'firebase-admin@example.test',
      FIREBASE_PRIVATE_KEY: 'private-key',
      BREVO_API_KEY: 'brevo-key',
      BREVO_SENDER_EMAIL: 'noreply@example.test',
      OTP_HMAC_SECRET: 'x'.repeat(32),
      EVIDENCE_MAX_FILES: '3',
      EVIDENCE_MAX_BYTES: '5242880',
      APPLICATION_CONSENT_MODE: 'NOT_REQUIRED',
      FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099',
    })).toThrow(/development only/i);
  });

  it('requires a project ID when a Firebase Emulator is configured', () => {
    expect(() => parseRuntimeConfig({
      NODE_ENV: 'development',
      FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099',
    })).toThrow(/FIREBASE_PROJECT_ID is required/i);
  });

  it('rejects an invalid API port', () => {
    expect(() => parseRuntimeConfig({ PORT: '70000' })).toThrow();
  });

  it('rejects duplicate keys in a configurable catalog', () => {
    const catalogs = JSON.stringify({
      jobTypes: [{ key: 'FULL_TIME', label: 'Full time' }, { key: 'FULL_TIME', label: 'Another label' }],
      workModes: [], industries: [], educationLevels: [], salaryPeriods: [], interviewModes: [],
    });
    expect(() => parseRuntimeConfig({ CATALOGS_JSON: catalogs })).toThrow(/unique/);
  });

  it('requires explicitly configured integrations and evidence limits in production', () => {
    expect(() => parseRuntimeConfig({ NODE_ENV: 'production' })).toThrow(/DATABASE_URL/);
    expect(() => parseRuntimeConfig({ NODE_ENV: 'production' })).toThrow(/EVIDENCE_MAX_FILES/);
    expect(() => parseRuntimeConfig({ NODE_ENV: 'production' })).toThrow(/FIREBASE_STORAGE_BUCKET/);
    expect(() => parseRuntimeConfig({ NODE_ENV: 'production' })).toThrow(/APPLICATION_CONSENT_MODE/);
  });

  it('requires a version identifier when production config requires Apply consent', () => {
    expect(() => parseRuntimeConfig({
      NODE_ENV: 'production',
      DATABASE_URL: 'postgresql://user:password@db.example.test:5432/interngo',
      CATALOGS_JSON: JSON.stringify({ jobTypes: [], workModes: [], industries: [], educationLevels: [], salaryPeriods: [], interviewModes: [] }),
      FIREBASE_PROJECT_ID: 'interngo-prod',
      FIREBASE_STORAGE_BUCKET: 'interngo-prod.appspot.com',
      FIREBASE_CLIENT_EMAIL: 'firebase-admin@example.test',
      FIREBASE_PRIVATE_KEY: 'private-key',
      BREVO_API_KEY: 'brevo-key',
      BREVO_SENDER_EMAIL: 'noreply@example.test',
      OTP_HMAC_SECRET: 'x'.repeat(32),
      EVIDENCE_MAX_FILES: '3',
      EVIDENCE_MAX_BYTES: '5242880',
      APPLICATION_CONSENT_MODE: 'REQUIRED',
    })).toThrow(/APPLICATION_CONSENT_TEXT_VERSION/);
  });

  it('does not turn open Job policies into production defaults', () => {
    const config = parseRuntimeConfig({
      NODE_ENV: 'production',
      DATABASE_URL: 'postgresql://user:password@db.example.test:5432/interngo',
      CATALOGS_JSON: JSON.stringify({ jobTypes: [], workModes: [], industries: [], educationLevels: [], salaryPeriods: [], interviewModes: [] }),
      FIREBASE_PROJECT_ID: 'interngo-prod',
      FIREBASE_STORAGE_BUCKET: 'interngo-prod.appspot.com',
      FIREBASE_CLIENT_EMAIL: 'firebase-admin@example.test',
      FIREBASE_PRIVATE_KEY: 'private-key',
      BREVO_API_KEY: 'brevo-key',
      BREVO_SENDER_EMAIL: 'noreply@example.test',
      OTP_HMAC_SECRET: 'x'.repeat(32),
      EVIDENCE_MAX_FILES: '3',
      EVIDENCE_MAX_BYTES: '5242880',
      APPLICATION_CONSENT_MODE: 'NOT_REQUIRED',
    });

    expect(config.jobEditableStatuses).toEqual([]);
    expect(config.recommendationLocationMatchMode).toBeUndefined();
  });
});
