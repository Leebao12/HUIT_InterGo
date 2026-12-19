const target = new URL(process.argv[2] ?? '');
if (target.protocol !== 'https:' || target.pathname !== '/api' || target.username || target.password || target.search || target.hash) {
  throw new Error('Provide the public HTTPS API base ending in /api.');
}
async function check(path, inspect, idToken) {
  const response = await fetch(`${target.href}${path}`, {
    headers: idToken ? { authorization: `Bearer ${idToken}` } : {},
    signal: AbortSignal.timeout(90_000),
    redirect: 'error',
  });
  if (!response.ok) throw new Error(`${path}: HTTP ${response.status}`);
  const body = await response.json();
  if (!inspect(body)) throw new Error(`${path}: unexpected response contract`);
  console.log(`PASS ${path}`);
}
try {
  await check('/health', (value) => value.status === 'ok');
  await check('/v1/health/ready', (value) => value.success === true && value.data?.status === 'ready');
  await check('/v1/public/catalogs', (value) => value.success === true && Array.isArray(value.data?.industries));
  await check('/v1/jobs', (value) => value.success === true && Array.isArray(value.data));
  if (process.env.FIREBASE_ID_TOKEN) {
    await check('/v1/me', (value) => value.success === true && typeof value.data?.id === 'string', process.env.FIREBASE_ID_TOKEN);
  } else {
    console.log('Auth acceptance pending: no real-user FIREBASE_ID_TOKEN supplied.');
  }
} catch (error) {
  console.error(`Cloud verification failed: ${error.message}`);
  process.exitCode = 1;
}
