import { getStorage } from 'firebase-admin/storage';
import type { RuntimeConfig } from '../config/env.js';
import { createAdminApp } from '../auth/firebase-admin.js';
import type { PrivateObjectStore } from './private-object-store.js';

export function createFirebasePrivateObjectStore(config: RuntimeConfig): PrivateObjectStore | undefined {
  const app = createAdminApp(config);
  if (!app) return undefined;
  const bucket = getStorage(app).bucket(config.firebaseStorageBucket);

  return {
    async save(objectPath, content, mediaType) {
      await bucket.file(objectPath).save(content, {
        resumable: false,
        validation: 'crc32c',
        metadata: { contentType: mediaType, cacheControl: 'private, no-store' },
      });
    },
    async copy(sourcePath, targetPath) {
      await bucket.file(sourcePath).copy(bucket.file(targetPath));
    },
    openReadStream(objectPath) {
      return bucket.file(objectPath).createReadStream();
    },
    async delete(objectPath) {
      await bucket.file(objectPath).delete({ ignoreNotFound: true });
    },
  };
}
