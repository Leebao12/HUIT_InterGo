import type { Prisma, PrismaClient } from '../generated/prisma/client.js';
import { NotificationCategory } from '../generated/prisma/enums.js';

const outboxLockClass = 1_328_076_561;
const outboxLockId = 2;
const leaseMilliseconds = 120_000;
const maximumBackoffMilliseconds = 30 * 60_000;
const permanentTokenErrors = new Set([
  'messaging/invalid-registration-token',
  'messaging/registration-token-not-registered',
]);

export interface PushSendMessage {
  tokens: string[];
  notification: { title: string; body: string };
  data: Record<string, string>;
}

export interface PushSendResult {
  responses: Array<{ success: boolean; error?: { code?: string } }>;
}

export interface PushSender {
  sendEachForMulticast(message: PushSendMessage): Promise<PushSendResult>;
}

export interface NotificationOutboxPassResult {
  acquired: boolean;
  processed: number;
  pushMessages: number;
  retried: number;
}

type ClaimedOutboxEvent = {
  id: string;
  eventType: string;
  aggregateType: string;
  aggregateId: string;
  payload: Prisma.JsonValue;
  attempts: number;
};

function asRecord(value: Prisma.JsonValue): Record<string, Prisma.JsonValue> | undefined {
  if (typeof value !== 'object' || value === null || Array.isArray(value)) return undefined;
  return value as Record<string, Prisma.JsonValue>;
}

function stringValue(value: Prisma.JsonValue | undefined): string | undefined {
  return typeof value === 'string' ? value : undefined;
}

const validNotificationCategories = new Set<string>(Object.values(NotificationCategory));

function asNotificationCategory(value: string | undefined): NotificationCategory | undefined {
  if (!value || !validNotificationCategories.has(value)) return undefined;
  return value as NotificationCategory;
}

function recipientIds(payload: Record<string, Prisma.JsonValue>): string[] {
  const single = stringValue(payload.recipientUserId);
  const multiple = Array.isArray(payload.recipientUserIds)
    ? payload.recipientUserIds.filter((value): value is string => typeof value === 'string')
    : [];
  return [...new Set([...(single ? [single] : []), ...multiple])];
}

async function claimEvents(
  prisma: PrismaClient,
  occurredAt: Date,
  batchSize: number,
): Promise<ClaimedOutboxEvent[] | undefined> {
  return prisma.$transaction(async (transaction) => {
    const locks = await transaction.$queryRaw<Array<{ locked: boolean }>>`
      SELECT pg_try_advisory_xact_lock(${outboxLockClass}, ${outboxLockId}) AS locked
    `;
    if (!locks[0]?.locked) return undefined;

    const events = await transaction.outboxEvent.findMany({
      where: { deliveredAt: null, availableAt: { lte: occurredAt } },
      orderBy: [{ availableAt: 'asc' }, { createdAt: 'asc' }, { id: 'asc' }],
      take: batchSize,
      select: { id: true, eventType: true, aggregateType: true, aggregateId: true, payload: true, attempts: true },
    });
    const claimed: ClaimedOutboxEvent[] = [];
    const leaseUntil = new Date(occurredAt.getTime() + leaseMilliseconds);
    for (const event of events) {
      const result = await transaction.outboxEvent.updateMany({
        where: { id: event.id, deliveredAt: null, availableAt: { lte: occurredAt } },
        data: { attempts: { increment: 1 }, availableAt: leaseUntil },
      });
      if (result.count === 1) claimed.push(event);
    }
    return claimed;
  }, { timeout: 30_000 });
}

async function deliverEvent(
  prisma: PrismaClient,
  sender: PushSender,
  event: ClaimedOutboxEvent,
  occurredAt: Date,
): Promise<{ pushMessages: number; retry: boolean }> {
  const payload = asRecord(event.payload);
  const category = asNotificationCategory(stringValue(payload?.category));
  const eventKey = stringValue(payload?.eventKey) ?? event.eventType;
  const ids = payload ? recipientIds(payload) : [];
  if (!payload || !category || ids.length === 0) {
    await prisma.outboxEvent.update({
      where: { id: event.id },
      data: { deliveredAt: occurredAt, lastErrorCode: null },
    });
    return { pushMessages: 0, retry: false };
  }

  const users = await prisma.user.findMany({
    where: { id: { in: ids }, status: 'ACTIVE' },
    select: {
      id: true,
      deviceTokens: {
        where: { revokedAt: null },
        select: { id: true, token: true },
      },
      notificationPreferences: {
        where: { category },
        select: { pushEnabled: true },
      },
    },
  });
  const eligibleUsers = users.filter((user) =>
    (user.notificationPreferences[0]?.pushEnabled ?? true) && user.deviceTokens.length > 0,
  );
  if (eligibleUsers.length === 0) {
    await prisma.outboxEvent.update({
      where: { id: event.id },
      data: { deliveredAt: occurredAt, lastErrorCode: null },
    });
    return { pushMessages: 0, retry: false };
  }

  const notification = await prisma.notification.findFirst({
    where: {
      userId: { in: eligibleUsers.map((user) => user.id) },
      category,
      eventKey,
      resourceId: event.aggregateId,
    },
    orderBy: [{ createdAt: 'desc' }],
    select: { title: true, body: true, resourceType: true, resourceId: true },
  });
  if (!notification) {
    await prisma.outboxEvent.update({
      where: { id: event.id },
      data: { deliveredAt: occurredAt, lastErrorCode: null },
    });
    return { pushMessages: 0, retry: false };
  }

  const devices = eligibleUsers.flatMap((user) => user.deviceTokens.map((device) => ({ userId: user.id, ...device })));
  let failedTransiently = false;
  let pushMessages = 0;
  for (let start = 0; start < devices.length; start += 500) {
    const batch = devices.slice(start, start + 500);
    try {
      const result = await sender.sendEachForMulticast({
        tokens: batch.map((device) => device.token),
        notification: { title: notification.title, body: notification.body },
        data: {
          eventId: event.id,
          category,
          eventKey,
          resourceType: notification.resourceType,
          resourceId: notification.resourceId,
        },
      });
      pushMessages += 1;
      for (const [index, response] of result.responses.entries()) {
        if (response.success) continue;
        const errorCode = response.error?.code ?? '';
        if (permanentTokenErrors.has(errorCode)) {
          await prisma.deviceToken.updateMany({
            where: { id: batch[index]!.id, revokedAt: null },
            data: { revokedAt: occurredAt },
          });
        } else {
          failedTransiently = true;
        }
      }
    } catch {
      failedTransiently = true;
    }
  }

  if (failedTransiently) {
    const attempt = event.attempts + 1;
    const delay = Math.min(5_000 * 2 ** Math.min(attempt, 8), maximumBackoffMilliseconds);
    await prisma.outboxEvent.update({
      where: { id: event.id },
      data: {
        availableAt: new Date(occurredAt.getTime() + delay),
        lastErrorCode: 'FCM_SEND_FAILED',
      },
    });
    return { pushMessages, retry: true };
  }

  await prisma.outboxEvent.update({
    where: { id: event.id },
    data: { deliveredAt: occurredAt, lastErrorCode: null },
  });
  return { pushMessages, retry: false };
}

export async function runNotificationOutboxPass(
  prisma: PrismaClient,
  sender: PushSender | undefined,
  occurredAt = new Date(),
  batchSize = 100,
): Promise<NotificationOutboxPassResult> {
  if (!sender) return { acquired: false, processed: 0, pushMessages: 0, retried: 0 };
  const events = await claimEvents(prisma, occurredAt, batchSize);
  if (!events) return { acquired: false, processed: 0, pushMessages: 0, retried: 0 };
  let pushMessages = 0;
  let retried = 0;
  for (const event of events) {
    try {
      const result = await deliverEvent(prisma, sender, event, occurredAt);
      pushMessages += result.pushMessages;
      if (result.retry) retried += 1;
    } catch {
      const attempt = event.attempts + 1;
      const delay = Math.min(5_000 * 2 ** Math.min(attempt, 8), maximumBackoffMilliseconds);
      await prisma.outboxEvent.update({
        where: { id: event.id },
        data: {
          availableAt: new Date(occurredAt.getTime() + delay),
          lastErrorCode: 'OUTBOX_DELIVERY_FAILED',
        },
      });
      retried += 1;
    }
  }
  return { acquired: true, processed: events.length, pushMessages, retried };
}
