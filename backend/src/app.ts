import cors from 'cors';
import { randomUUID } from 'node:crypto';
import express, { type ErrorRequestHandler, type Express, type NextFunction, type Request, type Response, type Router } from 'express';
import helmet from 'helmet';
import pino, { type Logger } from 'pino';
import pinoHttp from 'pino-http';
import { ZodError } from 'zod';
import { errorHandler, HttpError } from './shared/http-error.js';

export interface AppOptions {
  readinessProbe?: () => Promise<boolean>;
  allowedOrigins?: string[];
  trustProxyHops?: number;
  logger?: Logger;
  apiRouter?: Router;
}

function getRequestId(response: Response): string {
  return String(response.getHeader('X-Request-Id'));
}

function errorResponse(response: Response, status: number, code: string, message: string) {
  return response.status(status).json({
    success: false,
    error: { code, message, details: {} },
    requestId: getRequestId(response),
  });
}

export function createApp(options: AppOptions = {}): Express {
  const app = express();
  const configuredOrigins = options.allowedOrigins ?? (process.env.CORS_ORIGINS ?? '')
    .split(',')
    .map((origin) => origin.trim())
    .filter(Boolean);
  const logger = options.logger ?? pino({
    level: process.env.LOG_LEVEL ?? (process.env.NODE_ENV === 'test' ? 'silent' : 'info'),
    redact: {
      paths: ['req.headers.authorization', 'req.headers.cookie'],
      censor: '[Redacted]',
    },
  });
  const readinessProbe = options.readinessProbe ?? (async () => false);

  const trustProxyHops = options.trustProxyHops ?? Number(process.env.TRUST_PROXY_HOPS ?? 0);
  app.disable('x-powered-by');
  app.set('trust proxy', trustProxyHops);
  app.use(helmet());
  app.use(cors({
    origin: (origin, callback) => callback(null, !origin || configuredOrigins.includes(origin)),
    credentials: true,
  }));
  app.use(pinoHttp({
    logger,
    autoLogging: {
      ignore: (request) =>
        request.url === '/api/health' || request.url === '/api/v1/health/ready',
    },
    genReqId: (_request, response) => {
      const requestId = randomUUID();
      response.setHeader('X-Request-Id', requestId);
      return requestId;
    },
    customProps: (_request, response) => ({ requestId: getRequestId(response) }),
  }));
  app.use(express.json({ limit: '1mb' }));

  app.get('/api/health', (_request: Request, response: Response) => {
    response.json({ status: 'ok' });
  });

  app.get('/api/v1/health/ready', async (_request: Request, response: Response) => {
    try {
      if (!await readinessProbe()) {
        return errorResponse(response, 503, 'DEPENDENCY_UNAVAILABLE', 'A required dependency is unavailable.');
      }
      return response.json({
        success: true,
        data: { status: 'ready' },
        requestId: getRequestId(response),
      });
    } catch (error) {
      logger.error({ err: error, requestId: getRequestId(response) }, 'Readiness probe failed');
      return errorResponse(response, 503, 'DEPENDENCY_UNAVAILABLE', 'A required dependency is unavailable.');
    }
  });

  if (options.apiRouter) app.use('/api', options.apiRouter);

  app.use((_request: Request, _response, next) => {
    next(new HttpError(404, 'RESOURCE_NOT_FOUND', 'The requested resource was not found.'));
  });

  const reportError: ErrorRequestHandler = (error: unknown, _request: Request, response: Response, next: NextFunction) => {
    if (!(error instanceof HttpError) && !(error instanceof ZodError)) {
      const errorCode = typeof error === 'object' && error !== null && 'code' in error
        ? String(error.code)
        : undefined;
      logger.error({
        requestId: getRequestId(response),
        errorName: error instanceof Error ? error.name : 'UnknownError',
        ...(errorCode ? { errorCode } : {}),
      }, 'Unhandled API error');
    }
    errorHandler(error, _request, response, next);
  };
  app.use(reportError);

  return app;
}
