import assert from 'node:assert/strict';
import test from 'node:test';
import { assertReleaseConfig } from './release-config.mjs';

const googleWebClientId = '123456789.apps.googleusercontent.com';
const config = {
  APP_ENV: 'production',
  API_BASE_URL: 'https://interngo-development.onrender.com/api',
  USE_FIREBASE_AUTH_EMULATOR: false,
  FIREBASE_PROJECT_ID: 'interngo-test',
  FIREBASE_API_KEY: 'client-api-key',
  FIREBASE_APP_ID: '1:1234:android:abcd',
  FIREBASE_MESSAGING_SENDER_ID: '1234',
  GOOGLE_SERVER_CLIENT_ID: googleWebClientId,
};
const native = {
  project_info: { project_id: 'interngo-test', project_number: '1234' },
  client: [{
    client_info: {
      mobilesdk_app_id: '1:1234:android:abcd',
      android_client_info: { package_name: 'vn.interngo.interngo_mobile' },
    },
    api_key: [{ current_key: 'client-api-key' }],
    oauth_client: [{ client_id: googleWebClientId, client_type: 3 }],
  }],
};

test('accepts matching native Firebase and Google Web OAuth configuration', () => {
  assert.equal(
    assertReleaseConfig(config, native).origin,
    'https://interngo-development.onrender.com',
  );
});

test('requires a Web OAuth client for Google Sign-In', () => {
  const nativeWithoutGoogle = structuredClone(native);
  nativeWithoutGoogle.client[0].oauth_client = [];

  assert.throws(
    () => assertReleaseConfig(config, nativeWithoutGoogle),
    /requires a web OAuth client/,
  );
});

test('rejects a Google server client ID that differs from native Firebase config', () => {
  assert.throws(
    () => assertReleaseConfig(
      { ...config, GOOGLE_SERVER_CLIENT_ID: 'other.apps.googleusercontent.com' },
      native,
    ),
    /must match the web OAuth client/,
  );
});
