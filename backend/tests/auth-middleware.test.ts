import express, { type Request, type Response } from 'express';
import request from 'supertest';
import { describe, expect, it } from 'vitest';
import { createIdentityMiddleware } from '../src/auth/identity-middleware.js';
import { errorHandler } from '../src/shared/http-error.js';

function testApp(verifier?: { verify(token: string): Promise<{ uid: string; email: string }> }) {
  const app = express();
  app.get('/protected', createIdentityMiddleware(verifier), (req: Request, res: Response) => {
    res.json({ uid: req.firebaseIdentity?.uid, email: req.firebaseIdentity?.email });
  });
  app.use(errorHandler);
  return app;
}

describe('Firebase identity middleware', () => {
  it('rejects a missing bearer token with the standard error envelope', async () => {
    const response = await request(testApp({ verify: async () => ({ uid: 'u1', email: 'a@example.com' }) }))
      .get('/protected');

    expect(response.status).toBe(401);
    expect(response.body.error.code).toBe('AUTHENTICATION_REQUIRED');
    expect(response.body.requestId).toBeTypeOf('string');
  });

  it('rejects Firebase verification failures without exposing provider errors', async () => {
    const response = await request(testApp({ verify: async () => { throw new Error('private-provider-detail'); } }))
      .get('/protected')
      .set('Authorization', 'Bearer invalid-token');

    expect(response.status).toBe(401);
    expect(JSON.stringify(response.body)).not.toContain('private-provider-detail');
  });

  it('returns service-not-configured when Firebase is not set up', async () => {
    const response = await request(testApp())
      .get('/protected')
      .set('Authorization', 'Bearer token');

    expect(response.status).toBe(503);
    expect(response.body.error.code).toBe('SERVICE_NOT_CONFIGURED');
  });

  it('attaches the Firebase UID and normalized email for a valid token', async () => {
    const response = await request(testApp({ verify: async (token) => ({
      uid: token,
      email: 'Candidate@Example.com',
    }) }))
      .get('/protected')
      .set('Authorization', 'Bearer firebase-uid');

    expect(response.status).toBe(200);
    expect(response.body).toEqual({ uid: 'firebase-uid', email: 'candidate@example.com' });
  });
});
