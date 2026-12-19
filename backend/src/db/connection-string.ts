import { fileURLToPath } from 'node:url';

// Public CA downloaded from this project's Supabase Database Settings.
const supabaseRootCertificate = fileURLToPath(new URL(
  '../../assets/certificates/supabase-prod-ca-2021.crt', import.meta.url,
));

export function trustedPostgresConnectionString(connectionString: string): string {
  let url: URL;
  try {
    url = new URL(connectionString);
  } catch {
    return connectionString;
  }
  if (!['postgres:', 'postgresql:'].includes(url.protocol) ||
      !/^(?:db\.[a-z0-9]+\.supabase\.co|[a-z0-9-]+\.pooler\.supabase\.com)$/i.test(url.hostname)) {
    return connectionString;
  }
  // Put CA settings in the URI itself: pg replaces a separate ssl object when
  // the URI contains sslmode. verify-full retains CA and hostname verification.
  url.searchParams.set('sslmode', 'verify-full');
  if (!url.searchParams.has('sslrootcert')) {
    url.searchParams.set('sslrootcert', supabaseRootCertificate);
  }
  return url.toString();
}
