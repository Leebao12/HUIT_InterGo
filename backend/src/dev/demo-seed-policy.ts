export interface DemoSeedEnvironment {
  nodeEnv: string;
  firebaseProjectId: string | undefined;
  firebaseAuthEmulatorHost: string | undefined;
  firebaseStorageEmulatorHost: string | undefined;
}

export function assertLocalDemoSeedEnvironment(environment: DemoSeedEnvironment): void {
  if (environment.nodeEnv !== 'development') {
    throw new Error('Demo identity and application seeding is development only.');
  }
  if (!environment.firebaseAuthEmulatorHost) {
    throw new Error('A local Firebase Auth Emulator is required to seed demo accounts.');
  }
  if (!environment.firebaseProjectId?.startsWith('demo-')) {
    throw new Error('Demo account seeding requires a demo Firebase project ID.');
  }
  if (!environment.firebaseStorageEmulatorHost) {
    throw new Error('A local Firebase Storage Emulator is required to seed private application snapshots.');
  }
}
