import { describe, expect, it } from 'vitest';
import { parseRuntimeConfig } from '../src/config/env.js';

const cloud = {
  NODE_ENV: 'production', APP_STAGE: 'development', FIREBASE_CREDENTIAL_MODE: 'adc',
  DATABASE_URL: 'postgresql://test:test@db.example.test:5432/test',
  FIREBASE_PROJECT_ID: 'test-cloud', FIREBASE_STORAGE_BUCKET: 'test-cloud-bucket',
  CATALOGS_JSON: JSON.stringify({ jobTypes: [], workModes: [], industries: [], educationLevels: [], salaryPeriods: [], interviewModes: [] }),
  BREVO_API_KEY: 'test-key', BREVO_SENDER_EMAIL: 'test@example.test', OTP_HMAC_SECRET: 'x'.repeat(32),
  EVIDENCE_MAX_FILES: '3', EVIDENCE_MAX_BYTES: '5242880', APPLICATION_CONSENT_MODE: 'REQUIRED',
  APPLICATION_CONSENT_TEXT_VERSION: 'DEVELOPMENT_UNAPPROVED', RUN_SCHEDULER: 'true',
};

describe('cloud environment boundaries', () => {
  it('accepts runtime ADC without a private-key file', () => {
    const config = parseRuntimeConfig(cloud);
    expect(config.firebaseCredentialMode).toBe('adc');
    expect(config.googleApplicationCredentials).toBeUndefined();
    expect(config.appStage).toBe('development');
    expect(config.schedulerEnabled).toBe(true);
  });
  it('rejects development-only consent in public production', () => {
    expect(() => parseRuntimeConfig({ ...cloud, APP_STAGE: 'production' })).toThrow(/Approved APPLICATION_CONSENT/);
  });
  it('rejects cloud emulator and demo project leakage', () => {
    expect(() => parseRuntimeConfig({ ...cloud, FIREBASE_AUTH_EMULATOR_HOST: '127.0.0.1:9099' })).toThrow(/local/);
    expect(() => parseRuntimeConfig({ ...cloud, FIREBASE_PROJECT_ID: 'demo-interngo' })).toThrow(/demo/);
  });
  it('rejects cloud execution that would activate the local OTP logger', () => {
    expect(() => parseRuntimeConfig({ ...cloud, NODE_ENV: 'development' })).toThrow(/NODE_ENV=production/);
  });
  it('does not silently fall back to ADC when service-account mode was selected', () => {
    expect(() => parseRuntimeConfig({ ...cloud, FIREBASE_CREDENTIAL_MODE: 'service-account', GOOGLE_APPLICATION_CREDENTIALS: '/ignored.json' })).toThrow(/Firebase Admin credentials/);
  });
  it('accepts private Supabase storage without requiring Firebase Storage billing', () => {
    const config = parseRuntimeConfig({ ...cloud, FIREBASE_STORAGE_BUCKET: '', STORAGE_PROVIDER: 'supabase', SUPABASE_URL: 'https://testproject.supabase.co', SUPABASE_STORAGE_KEY: 'test-secret', SUPABASE_STORAGE_BUCKET: 'private-files' });
    expect(config.storageProvider).toBe('supabase');
    expect(config.firebaseStorageBucket).toBeUndefined();
    expect(() => parseRuntimeConfig({ ...cloud, STORAGE_PROVIDER: 'supabase' })).toThrow(/SUPABASE/);
    expect(() => parseRuntimeConfig({ ...cloud, STORAGE_PROVIDER: 'supabase', SUPABASE_URL: 'https://user:secret@malicious.test', SUPABASE_STORAGE_KEY: 'test', SUPABASE_STORAGE_BUCKET: 'private' })).toThrow(/hosted project origin/);
  });
});
