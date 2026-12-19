import { extractText, getDocumentProxy } from 'unpdf';
import { z } from 'zod';
import type { PrivateObjectStore } from '../files/private-object-store.js';
import { HttpError } from '../shared/http-error.js';

export const cvTextLimit = 50_000;
const cvPageLimit = 10;
const emailSchema = z.email().max(320);

export async function readCvText(store: PrivateObjectStore, path: string, maxBytes: number): Promise<string> {
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of store.openReadStream(path)) {
    const bytes = Buffer.isBuffer(chunk) ? chunk : Buffer.from(chunk);
    size += bytes.length;
    if (size > maxBytes) throw new HttpError(413, 'FILE_TOO_LARGE', 'The CV exceeds the file limit.');
    chunks.push(bytes);
  }

  let document: Awaited<ReturnType<typeof getDocumentProxy>> | undefined;
  try {
    document = await getDocumentProxy(Uint8Array.from(Buffer.concat(chunks)), { maxImageSize: 16_777_216 });
    if (document.numPages > cvPageLimit) {
      throw new HttpError(422, 'CV_TEXT_UNAVAILABLE', 'The CV exceeds the page limit for text extraction.');
    }
    const { text } = await extractText(document);
    return text.join('\n').slice(0, cvTextLimit).trim();
  } catch (error) {
    if (error instanceof HttpError) throw error;
    throw new HttpError(422, 'CV_TEXT_UNAVAILABLE', 'The CV PDF could not be read.');
  } finally {
    await document?.loadingTask.destroy();
  }
}

export function suggestCvFields(text: string, skills: readonly { id: string; name: string; normalizedName: string }[]) {
  const normalizedText = normalize(text);
  const email = (text.match(/[\w.'+%-]+@[\w.-]+\.[A-Za-z]{2,}/g) ?? [])
    .find((value) => emailSchema.safeParse(value).success);
  const phone = /(?<![\p{L}\d])(?:\+84[ .-]?|0)[35789](?:[ .-]?\d){8}(?!\d|[ .-]+\d)/u.exec(text);
  const suggestedSkills = skills.filter((skill) => [skill.name, skill.normalizedName].some((name) => {
    const term = normalize(name).trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    return term && new RegExp(`(?<![\\p{L}\\p{N}_])${term}(?![\\p{L}\\p{N}_])`, 'u').test(normalizedText);
  })).slice(0, 100).map(({ id, name }) => ({ id, name }));

  return {
    suggestedEmail: email?.toLowerCase() ?? null,
    suggestedPhone: phone?.[0].replace(/[ .-]/g, '') ?? null,
    suggestedSkills,
  };
}

function normalize(value: string): string {
  return value.normalize('NFKC').toLowerCase().replace(/\s+/g, ' ');
}
