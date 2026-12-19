import { applicationDefault, cert, getApps, initializeApp, type App } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import type { RuntimeConfig } from '../config/env.js';
import type { FirebaseTokenVerifier } from './types.js';

export interface FirebaseAdminServices extends FirebaseTokenVerifier {
  findUserByEmail(email: string): Promise<{ uid: string; email: string } | undefined>;
  createUser(input: { email: string; password: string; displayName: string }): Promise<{ uid: string; email: string }>;
  deleteUser(uid: string): Promise<void>;
  updatePassword(uid: string, password: string): Promise<void>;
  revokeRefreshTokens(uid: string): Promise<void>;
}

export function createAdminApp(config: RuntimeConfig): App | undefined {
  const existing = getApps().find((app) => app.name === 'interngo');
  if (existing) return existing;

  if (config.firebaseAuthEmulatorHost) {
    if (!config.firebaseProjectId) throw new Error('FIREBASE_PROJECT_ID is required for Firebase Emulator initialization.');
    process.env.FIREBASE_AUTH_EMULATOR_HOST = config.firebaseAuthEmulatorHost;
    if (config.firebaseStorageEmulatorHost) {
      process.env.FIREBASE_STORAGE_EMULATOR_HOST = config.firebaseStorageEmulatorHost;
    }
    return initializeApp({
      projectId: config.firebaseProjectId,
      ...(config.firebaseStorageBucket ? { storageBucket: config.firebaseStorageBucket } : {}),
    }, 'interngo');
  }

  if (config.firebaseCredentialMode !== 'adc' && config.firebaseProjectId && config.firebaseClientEmail && config.firebasePrivateKey) {
    return initializeApp({
      credential: cert({
        projectId: config.firebaseProjectId,
        clientEmail: config.firebaseClientEmail,
        privateKey: config.firebasePrivateKey,
      }),
      projectId: config.firebaseProjectId,
      ...(config.firebaseStorageBucket ? { storageBucket: config.firebaseStorageBucket } : {}),
    }, 'interngo');
  }

  if (config.googleApplicationCredentials || config.firebaseCredentialMode === 'adc') {
    return initializeApp({
      credential: applicationDefault(),
      ...(config.firebaseProjectId ? { projectId: config.firebaseProjectId } : {}),
      ...(config.firebaseStorageBucket ? { storageBucket: config.firebaseStorageBucket } : {}),
    }, 'interngo');
  }

  return undefined;
}

export function createFirebaseAdminServices(config: RuntimeConfig): FirebaseAdminServices | undefined {
  const app = createAdminApp(config);
  if (!app) return undefined;

  const auth = getAuth(app);
  return {
    async verify(token) {
      const decoded = await auth.verifyIdToken(token, true);
      return { uid: decoded.uid, email: decoded.email ?? '' };
    },
    async findUserByEmail(email) {
      try {
        const record = await auth.getUserByEmail(email);
        return record.email ? { uid: record.uid, email: record.email } : undefined;
      } catch (error) {
        if (typeof error === 'object' && error !== null && 'code' in error && error.code === 'auth/user-not-found') {
          return undefined;
        }
        throw error;
      }
    },
    async createUser(input) {
      const record = await auth.createUser(input);
      if (!record.email) throw new Error('Firebase Admin created an identity without an email.');
      return { uid: record.uid, email: record.email };
    },
    async deleteUser(uid) {
      await auth.deleteUser(uid);
    },
    async updatePassword(uid, password) {
      await auth.updateUser(uid, { password });
    },
    async revokeRefreshTokens(uid) {
      await auth.revokeRefreshTokens(uid);
    },
  };
}
