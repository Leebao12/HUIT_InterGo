import type { ErrorRequestHandler } from 'express';
import { ZodError } from 'zod';

export class HttpError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
    readonly details: Record<string, unknown> = {},
  ) {
    super(message);
    this.name = 'HttpError';
  }
}

export const errorHandler: ErrorRequestHandler = (error: unknown, _request, response, _next) => {
  if (response.headersSent) return;

  const requestId = String(response.getHeader('X-Request-Id') ?? 'unknown');
  if (error instanceof HttpError) {
    response.status(error.status).json({
      success: false,
      error: { code: error.code, message: error.message, details: error.details },
      requestId,
    });
    return;
  }

  if (error instanceof ZodError) {
    response.status(400).json({
      success: false,
      error: {
        code: 'VALIDATION_ERROR',
        message: 'The request is invalid.',
        details: { fields: error.issues.map(({ path, message }) => ({ field: path.join('.'), reason: message })) },
      },
      requestId,
    });
    return;
  }

  if (typeof error === 'object' && error !== null && 'name' in error && error.name === 'MulterError') {
    const code = 'code' in error ? String(error.code) : 'UNKNOWN';
    const isSizeLimit = code === 'LIMIT_FILE_SIZE';
    response.status(isSizeLimit ? 413 : 400).json({
      success: false,
      error: {
        code: isSizeLimit ? 'FILE_TOO_LARGE' : 'VALIDATION_ERROR',
        message: isSizeLimit ? 'The uploaded file exceeds the configured limit.' : 'The multipart upload is invalid.',
        details: { uploadCode: code },
      },
      requestId,
    });
    return;
  }

  if (typeof error === 'object' && error !== null && 'type' in error && error.type === 'entity.parse.failed') {
    response.status(400).json({
      success: false,
      error: { code: 'VALIDATION_ERROR', message: 'The request body is invalid.', details: {} },
      requestId,
    });
    return;
  }

  response.status(500).json({
    success: false,
    error: { code: 'INTERNAL_ERROR', message: 'An unexpected error occurred.', details: {} },
    requestId,
  });
};
