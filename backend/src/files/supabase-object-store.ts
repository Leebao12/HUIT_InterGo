import { StorageClient } from '@supabase/storage-js';
import { Readable } from 'node:stream';
import type { RuntimeConfig } from '../config/env.js';
import type { PrivateObjectStore } from './private-object-store.js';

/** Server-only credentials; every download still passes the existing API authorization. */
export async function createSupabasePrivateObjectStore(
  config: RuntimeConfig,
  fetcher: typeof fetch = fetch,
): Promise<PrivateObjectStore> {
  if (!config.supabaseUrl || !config.supabaseStorageKey || !config.supabaseStorageBucket) {
    throw new Error('Supabase private storage is not configured.');
  }
  const storage = new StorageClient(`${config.supabaseUrl.replace(/\/$/, '')}/storage/v1`, {
    apikey: config.supabaseStorageKey,
    Authorization: `Bearer ${config.supabaseStorageKey}`,
  }, fetcher);
  const metadata = await storage.getBucket(config.supabaseStorageBucket);
  if (metadata.error || !metadata.data || metadata.data.public !== false) {
    throw new Error('Supabase storage bucket must exist and be private.');
  }
  const bucket = storage.from(config.supabaseStorageBucket);
  const validatePath = (path: string) => {
    if (!path || path.startsWith('/') || path.includes('\\') || path.split('/').some((part) => !part || part === '.' || part === '..')) {
      throw new Error('Invalid private object path.');
    }
  };
  return {
    async save(path, bytes, mediaType) {
      validatePath(path);
      const result = await bucket.upload(path, bytes, { contentType: mediaType, upsert: true, cacheControl: '0' });
      if (result.error) throw new Error('Private object upload failed.');
    },
    async copy(sourcePath, targetPath) {
      validatePath(sourcePath); validatePath(targetPath);
      const result = await bucket.copy(sourcePath, targetPath);
      if (result.error) throw new Error('Private object copy failed.');
    },
    openReadStream(path) {
      validatePath(path);
      // Current uploads are bounded (CV 5 MiB; configured images at most 20 MiB).
      // SDK downloads a Blob; the returned stream propagates failures to the API.
      return Readable.from((async function* () {
        const result = await bucket.download(path);
        if (result.error || !result.data) throw new Error('Private object download failed.');
        yield Buffer.from(await result.data.arrayBuffer());
      })());
    },
    async delete(path) {
      validatePath(path);
      const result = await bucket.remove([path]);
      if (result.error) throw new Error('Private object deletion failed.');
    },
  };
}
