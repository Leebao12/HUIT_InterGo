import request from 'supertest';
import { describe, expect, it, vi } from 'vitest';
import { createApp } from '../src/app.js';
import { createNotificationsRouter } from '../src/notifications/router.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';

const userId = '10000000-0000-4000-8000-000000000001';
const notificationId = '20000000-0000-4000-8000-000000000001';

function createNotificationsHarness(role: 'CANDIDATE' | 'RECRUITER' | 'ADMIN' = 'CANDIDATE') {
  const notificationRow = {
    id: notificationId,
    category: 'CHAT',
    eventKey: 'CHAT_MESSAGE_CREATED',
    title: 'Bạn có tin nhắn mới',
    body: 'Mở InternGo để xem cuộc trò chuyện.',
    resourceType: 'CONVERSATION',
    resourceId: '30000000-0000-4000-8000-000000000001',
    readAt: null,
    createdAt: new Date('2026-10-07T00:00:00.000Z'),
  };
  const notification = {
    create: vi.fn().mockResolvedValue({}),
    findMany: vi.fn().mockResolvedValue([notificationRow]),
    count: vi.fn().mockResolvedValue(1),
    findFirst: vi.fn().mockResolvedValue(notificationRow),
    updateMany: vi.fn().mockResolvedValue({ count: 1 }),
  };
  const notificationPreference = {
    findMany: vi.fn().mockResolvedValue([]),
    upsert: vi.fn().mockResolvedValue({}),
  };
  const deviceToken = {
    upsert: vi.fn().mockResolvedValue({}),
    updateMany: vi.fn().mockResolvedValue({ count: 1 }),
  };
  const prisma = {
    user: {
      findUnique: vi.fn().mockResolvedValue({
        id: userId,
        firebaseUid: 'firebase-user',
        email: 'user@example.test',
        displayName: 'User',
        role,
        status: 'ACTIVE',
      }),
    },
    notification,
    notificationPreference,
    deviceToken,
    $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback({ notificationPreference })),
  };
  const app = createApp({
    apiRouter: createNotificationsRouter({
      prisma: prisma as unknown as PrismaClient,
      identityVerifier: { verify: async () => ({ uid: 'firebase-user', email: 'user@example.test' }) },
      now: () => new Date('2026-10-07T01:00:00.000Z'),
    }),
  });
  return { app, prisma, notification, notificationPreference, deviceToken, notificationRow };
}

describe('Notification API', () => {
  it('returns only the caller’s notifications with read state and stable page metadata', async () => {
    const { app, notification } = createNotificationsHarness();

    const response = await request(app)
      .get('/api/v1/notifications?unreadOnly=true&page=2&pageSize=10')
      .set('Authorization', 'Bearer valid-token');

    expect(response.status).toBe(200);
    expect(response.body.data[0]).toMatchObject({ category: 'CHAT', isRead: false });
    expect(response.body.meta).toMatchObject({ page: 2, pageSize: 10, total: 1 });
    expect(notification.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { userId, readAt: null },
      skip: 10,
      take: 10,
    }));
  });

  it('updates only supplied push categories without disabling In-App notifications', async () => {
    const { app, notificationPreference, notification } = createNotificationsHarness();

    const response = await request(app)
      .put('/api/v1/notification-preferences')
      .set('Authorization', 'Bearer valid-token')
      .send({ preferences: [{ category: 'CHAT', pushEnabled: false }] });

    expect(response.status).toBe(200);
    expect(notificationPreference.upsert).toHaveBeenCalledWith(expect.objectContaining({
      where: { userId_category: { userId, category: 'CHAT' } },
      update: { pushEnabled: false },
    }));
    expect(notification.create).not.toHaveBeenCalled();
  });

  it('hashes a device token and associates it with the current account before push use', async () => {
    const { app, deviceToken } = createNotificationsHarness();
    const token = 'fcm-device-token-long-enough-for-a-real-device';

    const response = await request(app)
      .put('/api/v1/device-tokens')
      .set('Authorization', 'Bearer valid-token')
      .send({ token, platform: 'ANDROID' });

    expect(response.status).toBe(204);
    expect(deviceToken.upsert).toHaveBeenCalledWith(expect.objectContaining({
      where: { tokenHash: expect.any(String) },
      create: expect.objectContaining({ userId, token, platform: 'ANDROID', tokenHash: expect.any(String) }),
      update: expect.objectContaining({ userId, revokedAt: null }),
    }));
  });

  it('includes JOB_ALERT in notification preferences read and update', async () => {
    const { app, notificationPreference } = createNotificationsHarness();

    const getRes = await request(app)
      .get('/api/v1/notification-preferences')
      .set('Authorization', 'Bearer valid-token');
    expect(getRes.status).toBe(200);
    expect(getRes.body.data.map((item: { category: string }) => item.category)).toContain('JOB_ALERT');

    const putRes = await request(app)
      .put('/api/v1/notification-preferences')
      .set('Authorization', 'Bearer valid-token')
      .send({ preferences: [{ category: 'JOB_ALERT', pushEnabled: false }] });
    expect(putRes.status).toBe(200);
    expect(notificationPreference.upsert).toHaveBeenCalledWith(expect.objectContaining({
      where: { userId_category: { userId, category: 'JOB_ALERT' } },
      update: { pushEnabled: false },
    }));
  });
});
