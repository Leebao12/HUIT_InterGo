import { describe, expect, it, vi } from 'vitest';
import type { PrismaClient } from '../src/generated/prisma/client.js';
import { createChatRealtimePublisher } from '../src/chat/socket.js';

describe('Chat realtime publisher query efficiency & delivery', () => {
  it('queries sender and recipient statuses in a single findMany call and emits only to ACTIVE users', async () => {
    const emitted: Array<{ room: string; event: string; payload: unknown }> = [];
    const fakeSocketServer = {
      to(room: string) {
        return {
          emit(event: string, payload: unknown) {
            emitted.push({ room, event, payload });
          },
        };
      },
    };
    const findUnique = vi.fn();
    const findMany = vi.fn().mockResolvedValue([
      { id: 'user-recipient', status: 'ACTIVE' },
      { id: 'user-sender', status: 'LOCKED' },
    ]);
    const prisma = { user: { findUnique, findMany } } as unknown as PrismaClient;

    const publisher = createChatRealtimePublisher({
      prisma,
      getSocketServer: () => fakeSocketServer as never,
    });

    const msg = {
      id: 'msg-1',
      conversationId: 'conv-1',
      senderUserId: 'user-sender',
      text: 'Xin chào',
      isRecalled: false,
      recalledAt: null,
      replyToMessageId: null,
      replyTo: null,
      createdAt: new Date('2026-11-28T00:00:00.000Z'),
    };

    await publisher.publishMessage('conv-1', msg, 'user-recipient');
    await publisher.publishMessageUpdate('conv-1', msg, 'user-recipient');

    expect(findUnique).not.toHaveBeenCalled();
    expect(findMany).toHaveBeenCalledTimes(2);
    expect(findMany).toHaveBeenCalledWith({
      where: { id: { in: ['user-recipient', 'user-sender'] } },
      select: { id: true, status: true },
    });
    expect(emitted).toEqual([
      { room: 'user:user-recipient', event: 'chat:message', payload: msg },
      { room: 'user:user-recipient', event: 'chat:message_updated', payload: msg },
    ]);
  });

  it('deduplicates user IDs when sender equals recipient and skips missing users', async () => {
    const emitted: Array<{ room: string; event: string }> = [];
    const fakeSocketServer = {
      to(room: string) {
        return {
          emit(event: string) {
            emitted.push({ room, event });
          },
        };
      },
    };
    const findMany = vi.fn().mockResolvedValue([{ id: 'user-1', status: 'ACTIVE' }]);
    const prisma = { user: { findMany } } as unknown as PrismaClient;

    const publisher = createChatRealtimePublisher({
      prisma,
      getSocketServer: () => fakeSocketServer as never,
    });

    await publisher.publishMessage('conv-1', {
      id: 'msg-2',
      conversationId: 'conv-1',
      senderUserId: 'user-1',
      text: 'Self check',
      isRecalled: false,
      recalledAt: null,
      replyToMessageId: null,
      replyTo: null,
      createdAt: new Date('2026-11-28T00:00:00.000Z'),
    }, 'user-1');

    expect(findMany).toHaveBeenCalledWith({
      where: { id: { in: ['user-1'] } },
      select: { id: true, status: true },
    });
    expect(emitted).toEqual([{ room: 'user:user-1', event: 'chat:message' }]);

    findMany.mockResolvedValueOnce([]);
    await publisher.publishReadReceipt({
      conversationId: 'conv-1',
      readerUserId: 'user-1',
      lastReadMessageId: 'msg-2',
      lastReadAt: new Date('2026-11-28T00:00:00.000Z'),
    }, 'missing-user');
    expect(emitted).toHaveLength(1);
  });
});
