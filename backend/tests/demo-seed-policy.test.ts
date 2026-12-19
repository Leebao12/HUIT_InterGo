import { describe, expect, it } from 'vitest';
import { assertLocalDemoSeedEnvironment } from '../src/dev/demo-seed-policy.js';

describe('local demo seed guard', () => {
  it('allows only a development Firebase demo project using the Auth Emulator', () => {
    expect(() => assertLocalDemoSeedEnvironment({
      nodeEnv: 'development',
      firebaseProjectId: 'demo-interngo',
      firebaseAuthEmulatorHost: '127.0.0.1:9099',
      firebaseStorageEmulatorHost: '127.0.0.1:9199',
    })).not.toThrow();

    expect(() => assertLocalDemoSeedEnvironment({
      nodeEnv: 'production',
      firebaseProjectId: 'demo-interngo',
      firebaseAuthEmulatorHost: '127.0.0.1:9099',
      firebaseStorageEmulatorHost: '127.0.0.1:9199',
    })).toThrow(/development/i);
    expect(() => assertLocalDemoSeedEnvironment({
      nodeEnv: 'development',
      firebaseProjectId: 'interngo-prod',
      firebaseAuthEmulatorHost: '127.0.0.1:9099',
      firebaseStorageEmulatorHost: '127.0.0.1:9199',
    })).toThrow(/demo Firebase project/i);
    expect(() => assertLocalDemoSeedEnvironment({
      nodeEnv: 'development',
      firebaseProjectId: 'demo-interngo',
      firebaseAuthEmulatorHost: undefined,
      firebaseStorageEmulatorHost: '127.0.0.1:9199',
    })).toThrow(/Auth Emulator/i);
    expect(() => assertLocalDemoSeedEnvironment({
      nodeEnv: 'development',
      firebaseProjectId: 'demo-interngo',
      firebaseAuthEmulatorHost: '127.0.0.1:9099',
      firebaseStorageEmulatorHost: undefined,
    })).toThrow(/Storage Emulator/i);
  });
});
