import { describe, expect, it } from 'vitest';
import { assertReleaseConfig } from '../../scripts/release-config.mjs';

const config = {
  APP_ENV: 'production', API_BASE_URL: 'https://interngo-development.onrender.com/api',
  USE_FIREBASE_AUTH_EMULATOR: false, FIREBASE_PROJECT_ID: 'interngo-real',
  FIREBASE_API_KEY: 'public-client-key', FIREBASE_APP_ID: '1:123:android:abcdef',
  FIREBASE_MESSAGING_SENDER_ID: '123',
};
const native = {
  project_info: { project_id: 'interngo-real', project_number: '123' },
  client: [{
    client_info: { android_client_info: { package_name: 'vn.interngo.interngo_mobile' }, mobilesdk_app_id: config.FIREBASE_APP_ID },
    api_key: [{ current_key: config.FIREBASE_API_KEY }],
    oauth_client: [{ client_id: '123-web.apps.googleusercontent.com', client_type: 3 }],
  }],
};
describe('signed release client boundary', () => {
  it('accepts only matching native Firebase options with a public HTTPS endpoint', () => {
    expect(assertReleaseConfig(config, native).origin).toBe('https://interngo-development.onrender.com');
    expect(() => assertReleaseConfig(config, { ...native, project_info: { project_id: 'wrong' } })).toThrow(/must match/);
  });
  it.each([
    'http://interngo-development.onrender.com/api', 'https://localhost/api',
    'https://10.0.2.2/api', 'https://192.168.1.2/api', 'https://127.9.0.1/api',
    'https://[::1]/api', 'https://api.internal/api', 'https://api.example.com/api',
    'https://user:password@api.interngo.vn/api', 'https://api.interngo.vn/api?token=x',
    'https://api.interngo.vn/api#x', 'https://api.interngo.vn:4000/api',
  ])('refuses unsafe release target %s', (url) => {
    expect(() => assertReleaseConfig({ ...config, API_BASE_URL: url }, native)).toThrow();
  });
  it('refuses emulator settings, demo identities, placeholders and server credentials', () => {
    for (const extra of [
      { USE_FIREBASE_AUTH_EMULATOR: true }, { FIREBASE_PROJECT_ID: 'demo-interngo' },
      { FIREBASE_AUTH_EMULATOR_HOST: 'localhost:9099' }, { DATABASE_URL: 'server-secret' },
      { SUPABASE_STORAGE_KEY: 'server-secret' }, { FIREBASE_PRIVATE_KEY: 'server-secret' },
      { FIREBASE_API_KEY: 'YOUR-KEY' }, { APP_ENV: 'development' },
    ]) expect(() => assertReleaseConfig({ ...config, ...extra }, native)).toThrow();
  });
});
