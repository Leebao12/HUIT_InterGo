import request from 'supertest';
import { describe, expect, it } from 'vitest';
import { Router } from 'express';
import { createApp } from '../src/app.js';
import pino from 'pino';
import { vi } from 'vitest';

describe('system health endpoints', () => {
  it('reports process liveness without requiring external services', async () => {
    const response = await request(createApp({ readinessProbe: async () => true }))
      .get('/api/health');

    expect(response.status).toBe(200);
    expect(response.body).toEqual({ status: 'ok' });
    expect(response.headers['x-request-id']).toBeTypeOf('string');
  });

  it('reports readiness when all configured dependencies are reachable', async () => {
    const response = await request(createApp({ readinessProbe: async () => true }))
      .get('/api/v1/health/ready');

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(response.body.data.status).toBe('ready');
    expect(response.body.requestId).toBeTypeOf('string');
  });

  it('reports dependency unavailability without claiming readiness', async () => {
    const response = await request(createApp({ readinessProbe: async () => false }))
      .get('/api/v1/health/ready');

    expect(response.status).toBe(503);
    expect(response.body.success).toBe(false);
    expect(response.body.error.code).toBe('DEPENDENCY_UNAVAILABLE');
    expect(response.body.requestId).toBeTypeOf('string');
  });

  it('uses the configured trusted proxy hop count for client IP extraction', async () => {
    const apiRouter = Router();
    apiRouter.get('/client-address', (request, response) => response.json({ ip: request.ip }));
    const response = await request(createApp({ apiRouter, trustProxyHops: 1 }))
      .get('/api/client-address')
      .set('X-Forwarded-For', '203.0.113.8');

    expect(response.status).toBe(200);
    expect(response.body.ip).toBe('203.0.113.8');
  });

  it('logs unexpected errors without exposing diagnostics while keeping the API response generic', async () => {
    vi.stubEnv('NODE_ENV', 'development');
    const logLines: string[] = [];
    const destination = {
      write(chunk: string) {
        logLines.push(chunk);
        return true;
      },
    };
    const logger = pino({ level: 'error' }, destination);
    const apiRouter = Router();
    apiRouter.get('/failure', () => {
      throw new Error('synthetic database diagnostic');
    });

    try {
      const response = await request(createApp({ apiRouter, logger })).get('/api/failure');

      expect(response.status).toBe(500);
      expect(response.body.error.message).toBe('An unexpected error occurred.');
      expect(logLines.join('')).toContain('"errorName":"Error"');
      expect(logLines.join('')).not.toContain('synthetic database diagnostic');
      expect(logLines.join('')).toContain('Unhandled API error');
    } finally {
      vi.unstubAllEnvs();
    }
  });
});
