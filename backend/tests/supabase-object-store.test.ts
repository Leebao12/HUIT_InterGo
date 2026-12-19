import { describe, expect, it, vi } from 'vitest';
import { createSupabasePrivateObjectStore } from '../src/files/supabase-object-store.js';
import { parseRuntimeConfig } from '../src/config/env.js';

const config = parseRuntimeConfig({ STORAGE_PROVIDER: 'supabase', SUPABASE_URL: 'https://testproject.supabase.co', SUPABASE_STORAGE_KEY: 'server-only-test-secret', SUPABASE_STORAGE_BUCKET: 'private-files' });
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

describe('Supabase private storage boundary', () => {
  it('refuses public or inaccessible buckets before serving requests', async () => {
    await expect(createSupabasePrivateObjectStore(config, vi.fn(async () => json({ id: 'private-files', public: true })))).rejects.toThrow(/private/);
    await expect(createSupabasePrivateObjectStore(config, vi.fn(async () => json({ message: 'secret must not escape' }, 403)))).rejects.toThrow('Supabase storage bucket must exist and be private.');
  });
  it('preserves upload/copy/private-download/delete operations without public URLs', async () => {
    const calls: Array<{ url: string; init?: RequestInit }> = [];
    const fetcher: typeof fetch = vi.fn(async (url, init) => {
      calls.push({ url: String(url), ...(init ? { init } : {}) });
      if (String(url).includes('/bucket/')) return json({ id: 'private-files', public: false });
      if (init?.method === 'GET') return new Response('verified-bytes');
      return json({ Key: 'private-files/file', path: 'file' });
    });
    const store = await createSupabasePrivateObjectStore(config, fetcher);
    await store.save('owner/cv.pdf', Buffer.from('verified-bytes'), 'application/pdf');
    await store.copy('owner/cv.pdf', 'snapshot/cv.pdf');
    const chunks: Buffer[] = [];
    for await (const chunk of store.openReadStream('snapshot/cv.pdf')) chunks.push(Buffer.from(chunk));
    expect(Buffer.concat(chunks).toString()).toBe('verified-bytes');
    await store.delete('snapshot/cv.pdf');
    expect(calls).toHaveLength(5);
    expect(calls.every(({ url }) => !url.includes('/public/') && !url.includes('server-only-test-secret'))).toBe(true);
    expect(calls[2]?.init?.body).toContain('sourceKey');
  });
  it('propagates download failures as stream errors without provider secrets', async () => {
    const fetcher: typeof fetch = vi.fn(async (url) => String(url).includes('/bucket/')
      ? json({ public: false }) : json({ message: 'server-only-test-secret' }, 500));
    const store = await createSupabasePrivateObjectStore(config, fetcher);
    await expect((async () => { for await (const _ of store.openReadStream('owner/file')) { /* consume */ } })()).rejects.toThrow('Private object download failed.');
    expect(() => store.openReadStream('../file')).toThrow(/path/);
  });
});
