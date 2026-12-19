import { readFile } from 'node:fs/promises';
import { isIP } from 'node:net';
import { pathToFileURL } from 'node:url';

const allowed = new Set([
  'APP_ENV', 'API_BASE_URL', 'USE_FIREBASE_AUTH_EMULATOR',
  'FIREBASE_PROJECT_ID', 'FIREBASE_API_KEY', 'FIREBASE_APP_ID',
  'FIREBASE_MESSAGING_SENDER_ID', 'FIREBASE_AUTH_DOMAIN', 'FIREBASE_STORAGE_BUCKET',
  'GOOGLE_SERVER_CLIENT_ID',
]);
export function assertReleaseConfig(config, native) {
  if (!config || typeof config !== 'object' || Array.isArray(config)) throw new Error('Client configuration must be a JSON object.');
  for (const key of Object.keys(config)) {
    if (!allowed.has(key)) throw new Error(`Unexpected client setting: ${key}. Server credentials and emulator settings are forbidden.`);
    if (typeof config[key] !== 'string' && !(key === 'USE_FIREBASE_AUTH_EMULATOR' && config[key] === false)) {
      throw new Error(`Invalid client setting type: ${key}.`);
    }
    if (/YOUR-|CHANGE_ME|replace[-_]/i.test(String(config[key]))) throw new Error(`Replace placeholder: ${key}.`);
  }
  for (const key of ['API_BASE_URL', 'FIREBASE_PROJECT_ID', 'FIREBASE_API_KEY', 'FIREBASE_APP_ID', 'FIREBASE_MESSAGING_SENDER_ID']) {
    if (typeof config[key] !== 'string' || !config[key].trim()) throw new Error(`Missing client setting: ${key}.`);
  }
  if (config.APP_ENV !== 'production') throw new Error('Release requires APP_ENV=production.');
  if (config.USE_FIREBASE_AUTH_EMULATOR !== false && config.USE_FIREBASE_AUTH_EMULATOR !== 'false') {
    throw new Error('Release requires USE_FIREBASE_AUTH_EMULATOR=false.');
  }
  if (config.FIREBASE_PROJECT_ID.startsWith('demo-')) throw new Error('Demo Firebase projects cannot be used in release.');
  const api = new URL(config.API_BASE_URL);
  const host = api.hostname.replace(/\.$/, '').toLowerCase();
  // Require a public DNS name; this also excludes all IPv4/IPv6 local aliases.
  if (api.protocol !== 'https:' || api.pathname !== '/api' || api.username || api.password || api.search || api.hash ||
      api.port && api.port !== '443' || isIP(host) || host.includes(':') || !host.includes('.') ||
      host === 'localhost' || /\.(localhost|local|internal|test|invalid|example)$/.test(host) ||
      /(^|\.)example\.(com|org|net)$/.test(host)) {
    throw new Error('API_BASE_URL must be a public HTTPS origin ending in /api.');
  }
  if (!native) throw new Error('Native Firebase Android configuration is required.');
  const matches = (native.client ?? []).filter((client) => client.client_info?.android_client_info?.package_name === 'vn.interngo.interngo_mobile');
  if (matches.length !== 1 || native.project_info?.project_id !== config.FIREBASE_PROJECT_ID ||
      String(native.project_info?.project_number) !== config.FIREBASE_MESSAGING_SENDER_ID ||
      matches[0].client_info?.mobilesdk_app_id !== config.FIREBASE_APP_ID ||
      !(matches[0].api_key ?? []).some((entry) => entry.current_key === config.FIREBASE_API_KEY)) {
    throw new Error('Native Firebase and release client options must match the production Android application.');
  }
  const googleWebClientIds = (matches[0].oauth_client ?? [])
    .filter((client) => Number(client.client_type) === 3)
    .map((client) => client.client_id)
    .filter((clientId) => typeof clientId === 'string' && clientId.endsWith('.apps.googleusercontent.com'));
  if (googleWebClientIds.length === 0) {
    throw new Error('Google Sign-In requires a web OAuth client in google-services.json. Enable Google in Firebase Authentication and download the Android config again.');
  }
  if (config.GOOGLE_SERVER_CLIENT_ID && !googleWebClientIds.includes(config.GOOGLE_SERVER_CLIENT_ID)) {
    throw new Error('GOOGLE_SERVER_CLIENT_ID must match the web OAuth client in google-services.json.');
  }
  return api;
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    const [configPath, nativePath] = process.argv.slice(2);
    if (!configPath || !nativePath) throw new Error('Usage: node scripts/release-config.mjs <client.json> <google-services.json>');
    assertReleaseConfig(JSON.parse(await readFile(configPath, 'utf8')), JSON.parse(await readFile(nativePath, 'utf8')));
    console.log('Release client configuration verified (no server credentials).');
  } catch (error) {
    console.error(error instanceof SyntaxError ? 'Invalid client JSON or URL.' : error.message);
    process.exitCode = 1;
  }
}
