import type { Readable } from 'node:stream';

export interface PrivateObjectStore {
  save(objectPath: string, content: Buffer, mediaType: string): Promise<void>;
  copy(sourcePath: string, targetPath: string): Promise<void>;
  openReadStream(objectPath: string): Readable;
  delete(objectPath: string): Promise<void>;
}
