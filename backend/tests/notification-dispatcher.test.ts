import { describe, expect, it, vi } from 'vitest';
import { runNotificationOutboxPass } from '../src/notifications/outbox.js';
import type { PrismaClient } from '../src/generated/prisma/client.js';

const userId = '10000000-0000-4000-8000-000000000001';
const eventId = '20000000-0000-4000-8000-000000000001';

function createHarness(pushEnabled: boolean) {
  const event = {
    id: eventId,
    eventType: 'CHAT_MESSAGE_CREATED',
    aggregateType: 'CONVERSATION',
    aggregateId: '30000000-0000-4000-8000-000000000001',
    payload: { recipientUserId: userId, category: 'CHAT', eventKey: 'CHAT_MESSAGE_CREATED' },
    attempts: 0,
  };
  const outboxEvent = {
    findMany: vi.fn().mockResolvedValue([event]),
    update: vi.fn().mockResolvedValue({}),
    updateMany: vi.fn().mockResolvedValue({ count: 1 }),
  };
  const deviceToken = { updateMany: vi.fn().mockResolvedValue({ count: 1 }) };
  const prisma = {
    $transaction: vi.fn(async (callback: (tx: object) => unknown) => callback({
      $queryRaw: vi.fn().mockResolvedValue([{ locked: true }]),
      outboxEvent,
    })),
    outboxEvent,
    user: {
      findMany: vi.fn().mockResolvedValue([{
        id: userId,
        status: 'ACTIVE',
        deviceTokens: [{ id: 'device-1', token: 'fcm-token', tokenHash: 'f'.repeat(64) }],
        notificationPreferences: [{ pushEnabled }],
      }]),
    },
    notification: {
      findFirst: vi.fn().mockResolvedValue({ title: 'Bạn có tin nhắn mới', body: 'Mở InternGo để xem cuộc trò chuyện.' }),
    },
    deviceToken,
  };
  const push = { sendEachForMulticast: vi.fn().mockResolvedValue({ responses: [{ success: true }] }) };
  return { prisma, push, outboxEvent, deviceToken };
}

describe('Notification outbox dispatcher', () => {
  it('sends category-enabled Push only to active unrevoked devices and marks the event delivered', async () => {
    const { prisma, push, outboxEvent } = createHarness(true);

    const result = await runNotificationOutboxPass(
      prisma as unknown as PrismaClient,
      push,
      new Date('2026-10-07T00:00:00.000Z'),
    );

    expect(result).toMatchObject({ acquired: true, processed: 1, pushMessages: 1 });
    expect(push.sendEachForMulticast).toHaveBeenCalledWith(expect.objectContaining({
      tokens: ['fcm-token'],
      notification: { title: 'Bạn có tin nhắn mới', body: 'Mở InternGo để xem cuộc trò chuyện.' },
    }));
    expect(outboxEvent.update).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: eventId },
      data: { deliveredAt: new Date('2026-10-07T00:00:00.000Z'), lastErrorCode: null },
    }));
  });

  it('does not send Push when the category preference is disabled', async () => {
    const { prisma, push, outboxEvent } = createHarness(false);

    const result = await runNotificationOutboxPass(prisma as unknown as PrismaClient, push, new Date());

    expect(push.sendEachForMulticast).not.toHaveBeenCalled();
    expect(outboxEvent.update).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: eventId },
      data: expect.objectContaining({ deliveredAt: expect.any(Date) }),
    }));
    expect(result.processed).toBe(1);
  });

  it('routes JOB_ALERT outbox events using Prisma NotificationCategory without skipping or casting errors', async () => {
    const { prisma, push, outboxEvent } = createHarness(true);
    const jobAlertEvent = {
      id: eventId,
      eventType: 'JOB_ALERT_MATCHED',
      aggregateType: 'JOB',
      aggregateId: '40000000-0000-4000-8000-000000000001',
      payload: { recipientUserId: userId, category: 'JOB_ALERT', eventKey: 'JOB_ALERT_MATCHED' },
      attempts: 0,
    };
    outboxEvent.findMany.mockResolvedValue([jobAlertEvent]);
    prisma.notification.findFirst.mockResolvedValue({
      title: 'Việc làm mới phù hợp với bạn',
      body: 'Backend Intern tại InternGo',
      resourceType: 'JOB',
      resourceId: '40000000-0000-4000-8000-000000000001',
    });

    const result = await runNotificationOutboxPass(
      prisma as unknown as PrismaClient,
      push,
      new Date('2026-11-28T00:00:00.000Z'),
    );

    expect(result).toMatchObject({ acquired: true, processed: 1, pushMessages: 1 });
    expect(prisma.user.findMany).toHaveBeenCalledWith(expect.objectContaining({
      select: expect.objectContaining({
        notificationPreferences: expect.objectContaining({
          where: { category: 'JOB_ALERT' },
        }),
      }),
    }));
    expect(push.sendEachForMulticast).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ category: 'JOB_ALERT', resourceType: 'JOB' }),
    }));
  });
});
