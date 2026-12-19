import { readFileSync } from 'node:fs';
import { X509Certificate } from 'node:crypto';
import type { ConnectionOptions } from 'node:tls';
import { Client } from 'pg';
import { describe, expect, it } from 'vitest';
import { trustedPostgresConnectionString } from '../src/db/connection-string.js';

describe('Supabase database TLS configuration', () => {
  it.each([
    'aws-0-ap-southeast-2.pooler.supabase.com',
    'db.testproject.supabase.co',
  ])('loads the provider CA in the actual pg driver for %s', (host) => {
    const connectionString = trustedPostgresConnectionString(
      `postgresql://postgres:test%23password@${host}:5432/postgres?sslmode=require`,
    );
    const client = new Client({ connectionString });
    const ssl = client.ssl as unknown as ConnectionOptions;
    const certificate = new X509Certificate(ssl.ca as string);
    expect(certificate.ca).toBe(true);
    expect(certificate.fingerprint256).toBe(
      '80:70:25:AD:50:D4:ED:21:9D:2C:9C:7D:29:9C:00:4F:82:4E:B0:0C:F7:F6:5A:FE:F6:07:D0:7B:72:E6:CA:FA',
    );
    expect(ssl.rejectUnauthorized).not.toBe(false);
    expect(ssl.checkServerIdentity).toBeUndefined();
    expect(new URL(connectionString).password).toBe('test%23password');
  });

  it('keeps hostname verification with libpq compatibility enabled', () => {
    const client = new Client({ connectionString: trustedPostgresConnectionString(
      'postgresql://postgres:test@aws-0-ap-southeast-2.pooler.supabase.com/postgres?sslmode=require&uselibpqcompat=true',
    ) });
    const ssl = client.ssl as unknown as ConnectionOptions;
    expect(ssl.rejectUnauthorized).not.toBe(false);
    expect(ssl.checkServerIdentity).toBeUndefined();
    expect(ssl.ca).toBeTruthy();
  });

  it('preserves an explicitly configured CA and unrelated database connections', () => {
    const certificatePath = new URL('../assets/certificates/supabase-prod-ca-2021.crt', import.meta.url);
    expect(readFileSync(certificatePath, 'utf8')).toContain('BEGIN CERTIFICATE');
    const explicit = new URL('postgresql://postgres:test@db.testproject.supabase.co/postgres');
    explicit.searchParams.set('sslrootcert', 'custom-ca.crt');
    expect(new URL(trustedPostgresConnectionString(explicit.href)).searchParams.get('sslrootcert')).toBe('custom-ca.crt');
    for (const value of [
      'postgresql://local:local@localhost:5432/test',
      'postgresql://user:test@db.example.com/database?sslmode=verify-full',
      'postgresql://user:test@db.testproject.supabase.co.attacker.test/database',
    ]) expect(trustedPostgresConnectionString(value)).toBe(value);
  });
});
