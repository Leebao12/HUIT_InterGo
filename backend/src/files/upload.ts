import multer from 'multer';

export function createMemoryUpload(maxFileBytes: number) {
  return multer({
    storage: multer.memoryStorage(),
    limits: { fileSize: maxFileBytes, files: 1, fields: 2, fieldSize: 2048, parts: 4 },
  });
}

export function detectImageMediaType(content: Buffer): 'image/jpeg' | 'image/png' | undefined {
  if (content.length >= 3 && content[0] === 0xff && content[1] === 0xd8 && content[2] === 0xff) {
    return 'image/jpeg';
  }
  if (content.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))) {
    return 'image/png';
  }
  return undefined;
}

export function isPdf(content: Buffer): boolean {
  return content.subarray(0, 1024).includes(Buffer.from('%PDF-'));
}
