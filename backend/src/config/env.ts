import { config as loadDotEnv } from 'dotenv';
import { z } from 'zod';
import { fileURLToPath } from 'node:url';

const optionalString = z.preprocess(
  (value) => typeof value === 'string' && value.trim() === '' ? undefined : value,
  z.string().trim().min(1).optional(),
);

const optionalPositiveInteger = z.preprocess(
  (value) => typeof value === 'string' && value.trim() === '' ? undefined : value,
  z.coerce.number().int().positive().optional(),
);

const CatalogOptionSchema = z.object({
  key: z.string().trim().min(1).max(100),
  label: z.string().trim().min(1).max(160),
}).strict();

const JobEditableStatusSchema = z.enum(['DRAFT', 'ACTIVE', 'PAUSED']);

export const ConfiguredCatalogsSchema = z.object({
  jobTypes: z.array(CatalogOptionSchema),
  workModes: z.array(CatalogOptionSchema),
  industries: z.array(CatalogOptionSchema),
  educationLevels: z.array(CatalogOptionSchema),
  salaryPeriods: z.array(CatalogOptionSchema),
  interviewModes: z.array(CatalogOptionSchema),
}).strict().superRefine((catalogs, context) => {
  for (const [catalogName, values] of Object.entries(catalogs)) {
    const seen = new Set<string>();
    values.forEach(({ key }, index) => {
      if (seen.has(key)) {
        context.addIssue({
          code: 'custom',
          path: [catalogName, index, 'key'],
          message: 'Catalog keys must be unique within each catalog.',
        });
      }
      seen.add(key);
    });
  }
});

export type ConfiguredCatalogs = z.infer<typeof ConfiguredCatalogsSchema>;

const EmptyCatalogs: ConfiguredCatalogs = {
  jobTypes: [],
  workModes: [],
  industries: [],
  educationLevels: [],
  salaryPeriods: [],
  interviewModes: [],
};

const RuntimeEnvironment = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  APP_STAGE: z.enum(['local', 'development', 'production']).optional(),
  FIREBASE_CREDENTIAL_MODE: z.enum(['auto', 'adc', 'service-account']).default('auto'),
  RUN_SCHEDULER: z.enum(['true', 'false']).default('false').transform((value) => value === 'true'),
  DB_POOL_MAX: z.coerce.number().int().min(1).max(50).default(2),
  STORAGE_PROVIDER: z.enum(['firebase', 'supabase']).default('firebase'),
  SUPABASE_URL: z.string().url().optional(),
  SUPABASE_STORAGE_KEY: optionalString,
  SUPABASE_STORAGE_BUCKET: optionalString,
  PORT: z.coerce.number().int().min(1).max(65_535).default(4000),
  LOG_LEVEL: z.enum(['fatal', 'error', 'warn', 'info', 'debug', 'trace', 'silent']).default('info'),
  CORS_ORIGINS: z.string().default(''),
  DATABASE_URL: optionalString,
  CATALOGS_JSON: optionalString,
  JOB_EDITABLE_STATUSES: optionalString,
  RECOMMENDATION_LOCATION_MATCH_MODE: z.preprocess(
    (value) => typeof value === 'string' && value.trim() === '' ? undefined : value,
    z.enum(['EXACT', 'CONTAINS_INSENSITIVE']).optional(),
  ),
  FIREBASE_PROJECT_ID: optionalString,
  FIREBASE_STORAGE_BUCKET: optionalString,
  FIREBASE_AUTH_EMULATOR_HOST: optionalString,
  FIREBASE_STORAGE_EMULATOR_HOST: optionalString,
  FIREBASE_CLIENT_EMAIL: optionalString,
  FIREBASE_PRIVATE_KEY: optionalString,
  GOOGLE_APPLICATION_CREDENTIALS: optionalString,
  BREVO_API_KEY: optionalString,
  BREVO_SENDER_EMAIL: optionalString,
  BREVO_SENDER_NAME: z.string().default('InternGo'),
  OTP_HMAC_SECRET: z.preprocess(
    (value) => typeof value === 'string' && value.trim() === '' ? undefined : value,
    z.string().trim().min(32).optional(),
  ),
  EVIDENCE_MAX_FILES: optionalPositiveInteger,
  EVIDENCE_MAX_BYTES: optionalPositiveInteger,
  OTP_IP_MAX_REQUESTS: z.coerce.number().int().positive().default(10),
  OTP_IP_WINDOW_SECONDS: z.coerce.number().int().positive().default(900),
  OTP_MAILER_MODE: z.enum(['auto', 'brevo', 'log']).default('auto'),
  TRUST_PROXY_HOPS: z.coerce.number().int().min(0).max(10).default(0),
  CV_MAX_BYTES: z.coerce.number().int().positive().max(5 * 1024 * 1024).default(5 * 1024 * 1024),
  COMPANY_IMAGE_MAX_BYTES: z.preprocess(
    (value) => typeof value === 'string' && value.trim() === '' ? undefined : value,
    z.coerce.number().int().positive().max(20 * 1024 * 1024).optional(),
  ),
  APPLICATION_CONSENT_MODE: z.preprocess(
    (value) => typeof value === 'string' && value.trim() === '' ? undefined : value,
    z.enum(['REQUIRED', 'NOT_REQUIRED']).optional(),
  ),
  APPLICATION_CONSENT_TEXT_VERSION: optionalString,
  IDEMPOTENCY_TTL_SECONDS: z.coerce.number().int().positive().default(86_400),
  SCHEDULER_INTERVAL_MS: z.coerce.number().int().min(1_000).default(30_000),
  SCHEDULER_BATCH_SIZE: z.coerce.number().int().min(1).max(500).default(100),
});

export interface RuntimeConfig {
  nodeEnv: 'development' | 'test' | 'production';
  appStage: 'local' | 'development' | 'production';
  firebaseCredentialMode: 'auto' | 'adc' | 'service-account';
  schedulerEnabled: boolean;
  databasePoolMax: number;
  port: number;
  logLevel: string;
  corsOrigins: string[];
  databaseUrl: string | undefined;
  storageProvider: 'firebase' | 'supabase';
  supabaseUrl: string | undefined;
  supabaseStorageKey: string | undefined;
  supabaseStorageBucket: string | undefined;
  catalogs: ConfiguredCatalogs;
  jobEditableStatuses: z.infer<typeof JobEditableStatusSchema>[];
  recommendationLocationMatchMode: 'EXACT' | 'CONTAINS_INSENSITIVE' | undefined;
  firebaseProjectId: string | undefined;
  firebaseStorageBucket: string | undefined;
  firebaseAuthEmulatorHost: string | undefined;
  firebaseStorageEmulatorHost: string | undefined;
  firebaseClientEmail: string | undefined;
  firebasePrivateKey: string | undefined;
  googleApplicationCredentials: string | undefined;
  brevoApiKey: string | undefined;
  brevoSenderEmail: string | undefined;
  brevoSenderName: string;
  otpHmacSecret: string | undefined;
  evidenceLimits: {
    maxFiles: number | undefined;
    maxBytesPerFile: number | undefined;
    source: 'environment' | 'development-default' | 'unconfigured';
  };
  otpIpMaxRequests: number;
  otpIpWindowSeconds: number;
  otpMailerMode: 'auto' | 'brevo' | 'log';
  trustProxyHops: number;
  cvMaxBytes: number;
  companyImageMaxBytes: number | undefined;
  applicationConsent: {
    mode: 'REQUIRED' | 'NOT_REQUIRED';
    textVersion: string | undefined;
    source: 'environment' | 'development-default' | 'unconfigured';
  };
  idempotencyTtlSeconds: number;
  schedulerIntervalMs: number;
  schedulerBatchSize: number;
}

export class RuntimeConfigurationError extends Error {
  constructor(missing: string[]) {
    super(`Missing required production configuration: ${missing.join(', ')}`);
    this.name = 'RuntimeConfigurationError';
  }
}

export function loadRootEnvironment(): void {
  // A cloud process must use its injected environment, never a developer's .env.
  if (process.env.NODE_ENV === 'production' || process.env.NODE_ENV === 'test') return;
  const rootEnvPath = fileURLToPath(new URL('../../../.env', import.meta.url));
  loadDotEnv({ path: rootEnvPath });
}

export function parseRuntimeConfig(source: Record<string, string | undefined> = process.env): RuntimeConfig {
  const parsed = RuntimeEnvironment.parse(source);
  const appStage = parsed.APP_STAGE ?? (parsed.NODE_ENV === 'production' ? 'production' : 'local');
  if (appStage !== 'local' && parsed.NODE_ENV !== 'production') {
    throw new Error('Cloud stages require NODE_ENV=production. Use APP_STAGE=local for local tooling.');
  }
  if (appStage !== 'local' && (parsed.FIREBASE_AUTH_EMULATOR_HOST || parsed.FIREBASE_STORAGE_EMULATOR_HOST)) {
    throw new Error('Firebase Emulators are development only local integrations.');
  }
  if (appStage !== 'local' && parsed.FIREBASE_PROJECT_ID?.startsWith('demo-')) {
    throw new Error('Cloud stages cannot use a demo Firebase project.');
  }
  if (parsed.FIREBASE_AUTH_EMULATOR_HOST && parsed.NODE_ENV !== 'development') {
    throw new Error('FIREBASE_AUTH_EMULATOR_HOST is development only.');
  }
  if (parsed.FIREBASE_STORAGE_EMULATOR_HOST && parsed.NODE_ENV !== 'development') {
    throw new Error('FIREBASE_STORAGE_EMULATOR_HOST is development only.');
  }
  if ((parsed.FIREBASE_AUTH_EMULATOR_HOST || parsed.FIREBASE_STORAGE_EMULATOR_HOST) && !parsed.FIREBASE_PROJECT_ID) {
    throw new Error('FIREBASE_PROJECT_ID is required when a Firebase Emulator is configured.');
  }
  const evidenceFiles = parsed.EVIDENCE_MAX_FILES;
  const evidenceBytes = parsed.EVIDENCE_MAX_BYTES;
  const usesDevelopmentDefaults = parsed.NODE_ENV === 'development' &&
    (evidenceFiles === undefined || evidenceBytes === undefined);
  const evidenceMaxFiles = evidenceFiles ?? (parsed.NODE_ENV === 'development' ? 3 : undefined);
  const evidenceMaxBytes = evidenceBytes ?? (parsed.NODE_ENV === 'development' ? 5 * 1024 * 1024 : undefined);
  const catalogs = parsed.CATALOGS_JSON
    ? ConfiguredCatalogsSchema.parse(JSON.parse(parsed.CATALOGS_JSON))
    : EmptyCatalogs;
  const jobEditableStatuses = parsed.JOB_EDITABLE_STATUSES
    ? z.array(JobEditableStatusSchema).nonempty().parse(
      parsed.JOB_EDITABLE_STATUSES.split(',').map((status) => status.trim()).filter(Boolean),
    )
    : parsed.NODE_ENV === 'development' ? ['DRAFT' as const] : [];
  const applicationConsentMode = parsed.APPLICATION_CONSENT_MODE ??
    (parsed.NODE_ENV === 'production' ? undefined : 'REQUIRED');
  const applicationConsentTextVersion = parsed.APPLICATION_CONSENT_TEXT_VERSION ??
    (parsed.NODE_ENV === 'development' && applicationConsentMode === 'REQUIRED' ? 'DEVELOPMENT_UNAPPROVED' : undefined);

  if (parsed.NODE_ENV === 'production') {
    const missing: string[] = [];
    if (!parsed.DATABASE_URL) missing.push('DATABASE_URL');
    if (parsed.STORAGE_PROVIDER === 'firebase' && !parsed.FIREBASE_STORAGE_BUCKET) missing.push('FIREBASE_STORAGE_BUCKET');
    if (parsed.STORAGE_PROVIDER === 'supabase') {
      if (!parsed.SUPABASE_URL) missing.push('SUPABASE_URL');
      if (!parsed.SUPABASE_STORAGE_KEY) missing.push('SUPABASE_STORAGE_KEY');
      if (!parsed.SUPABASE_STORAGE_BUCKET) missing.push('SUPABASE_STORAGE_BUCKET');
      if (parsed.SUPABASE_URL) {
        const storageUrl = new URL(parsed.SUPABASE_URL);
        if (storageUrl.protocol !== 'https:' || !/^[a-z0-9]+\.supabase\.co$/.test(storageUrl.hostname) ||
            storageUrl.username || storageUrl.password || storageUrl.search || storageUrl.hash || storageUrl.pathname !== '/') {
          throw new Error('SUPABASE_URL must be the HTTPS hosted project origin.');
        }
      }
    }
    if (!parsed.CATALOGS_JSON) missing.push('CATALOGS_JSON');
    const hasFirebaseServiceAccount = Boolean(
      parsed.FIREBASE_PROJECT_ID && parsed.FIREBASE_CLIENT_EMAIL && parsed.FIREBASE_PRIVATE_KEY,
    );
    const hasAdc = parsed.FIREBASE_CREDENTIAL_MODE === 'adc' && Boolean(parsed.FIREBASE_PROJECT_ID);
    const hasCredentials = parsed.FIREBASE_CREDENTIAL_MODE === 'service-account'
      ? hasFirebaseServiceAccount
      : hasAdc || Boolean(parsed.GOOGLE_APPLICATION_CREDENTIALS) || hasFirebaseServiceAccount;
    if (!hasCredentials) {
      missing.push('Firebase Admin credentials');
    }
    if (!parsed.BREVO_API_KEY) missing.push('BREVO_API_KEY');
    if (!parsed.BREVO_SENDER_EMAIL) missing.push('BREVO_SENDER_EMAIL');
    if (!parsed.OTP_HMAC_SECRET) missing.push('OTP_HMAC_SECRET');
    if (evidenceFiles === undefined) missing.push('EVIDENCE_MAX_FILES');
    if (evidenceBytes === undefined) missing.push('EVIDENCE_MAX_BYTES');
    if (applicationConsentMode === undefined) missing.push('APPLICATION_CONSENT_MODE');
    if (applicationConsentMode === 'REQUIRED' && applicationConsentTextVersion === undefined) {
      missing.push('APPLICATION_CONSENT_TEXT_VERSION');
    }
    if (appStage === 'production' && applicationConsentTextVersion === 'DEVELOPMENT_UNAPPROVED') {
      missing.push('Approved APPLICATION_CONSENT_TEXT_VERSION');
    }
    if (missing.length > 0) throw new RuntimeConfigurationError(missing);
  }

  return {
    nodeEnv: parsed.NODE_ENV,
    appStage,
    firebaseCredentialMode: parsed.FIREBASE_CREDENTIAL_MODE,
    schedulerEnabled: parsed.RUN_SCHEDULER,
    databasePoolMax: parsed.DB_POOL_MAX,
    port: parsed.PORT,
    logLevel: parsed.LOG_LEVEL,
    corsOrigins: parsed.CORS_ORIGINS.split(',').map((origin) => origin.trim()).filter(Boolean),
    databaseUrl: parsed.DATABASE_URL,
    storageProvider: parsed.STORAGE_PROVIDER,
    supabaseUrl: parsed.SUPABASE_URL,
    supabaseStorageKey: parsed.SUPABASE_STORAGE_KEY,
    supabaseStorageBucket: parsed.SUPABASE_STORAGE_BUCKET,
    catalogs,
    jobEditableStatuses,
    recommendationLocationMatchMode: parsed.RECOMMENDATION_LOCATION_MATCH_MODE ??
      (parsed.NODE_ENV === 'development' ? 'CONTAINS_INSENSITIVE' : undefined),
    firebaseProjectId: parsed.FIREBASE_PROJECT_ID,
    firebaseStorageBucket: parsed.FIREBASE_STORAGE_BUCKET,
    firebaseAuthEmulatorHost: parsed.FIREBASE_AUTH_EMULATOR_HOST,
    firebaseStorageEmulatorHost: parsed.FIREBASE_STORAGE_EMULATOR_HOST,
    firebaseClientEmail: parsed.FIREBASE_CLIENT_EMAIL,
    firebasePrivateKey: parsed.FIREBASE_PRIVATE_KEY?.replace(/\\n/g, '\n'),
    googleApplicationCredentials: parsed.GOOGLE_APPLICATION_CREDENTIALS,
    brevoApiKey: parsed.BREVO_API_KEY,
    brevoSenderEmail: parsed.BREVO_SENDER_EMAIL,
    brevoSenderName: parsed.BREVO_SENDER_NAME,
    otpHmacSecret: parsed.OTP_HMAC_SECRET,
    evidenceLimits: {
      maxFiles: evidenceMaxFiles,
      maxBytesPerFile: evidenceMaxBytes,
      source: usesDevelopmentDefaults
        ? 'development-default'
        : evidenceFiles !== undefined && evidenceBytes !== undefined
          ? 'environment'
          : 'unconfigured',
    },
    otpIpMaxRequests: parsed.OTP_IP_MAX_REQUESTS,
    otpIpWindowSeconds: parsed.OTP_IP_WINDOW_SECONDS,
    otpMailerMode: parsed.OTP_MAILER_MODE,
    trustProxyHops: parsed.TRUST_PROXY_HOPS,
    cvMaxBytes: parsed.CV_MAX_BYTES,
    companyImageMaxBytes: parsed.COMPANY_IMAGE_MAX_BYTES ??
      (parsed.NODE_ENV === 'development' ? 5 * 1024 * 1024 : undefined),
    applicationConsent: {
      mode: applicationConsentMode ?? 'REQUIRED',
      textVersion: applicationConsentTextVersion,
      source: parsed.APPLICATION_CONSENT_MODE !== undefined
        ? 'environment'
        : parsed.NODE_ENV === 'development'
          ? 'development-default'
          : 'unconfigured',
    },
    idempotencyTtlSeconds: parsed.IDEMPOTENCY_TTL_SECONDS,
    schedulerIntervalMs: parsed.SCHEDULER_INTERVAL_MS,
    schedulerBatchSize: parsed.SCHEDULER_BATCH_SIZE,
  };
}
