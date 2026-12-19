import { Router, type Request } from 'express';
import { z } from 'zod';
import { Prisma, type PrismaClient } from '../generated/prisma/client.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from '../auth/identity-middleware.js';
import type { FirebaseTokenVerifier } from '../auth/types.js';
import type { ConfiguredCatalogs } from '../config/env.js';
import type { AuthenticatedUser } from '../auth/types.js';
import { publicJobWhere } from '../jobs/public-job-policy.js';
import { HttpError } from '../shared/http-error.js';

const ConversationInclude = {
  candidate: { select: { displayName: true } },
  job: {
    include: {
      company: {
        include: {
          recruiters: {
            where: { endedAt: null },
            include: { recruiter: { select: { id: true, status: true } } },
          },
        },
      },
    },
  },
  application: { select: { id: true, status: true } },
} satisfies Prisma.ConversationInclude;

type ConversationWithAccess = Prisma.ConversationGetPayload<{ include: typeof ConversationInclude }>;
type MessageWithConversation = Prisma.ChatMessageGetPayload<{
  include: {
    conversation: { select: { id: true, jobId: true } };
  };
}> & {
  replyToMessage?: { id: string; senderUserId: string; body: string; recalledAt?: Date | null } | null;
};

const PageQuery = z.object({
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(100).default(20),
}).strict();

const MessageQuery = z.object({
  cursor: z.string().min(1).max(500).optional(),
  limit: z.coerce.number().int().min(1).max(100).default(20),
}).strict();

const MessageInput = z.object({
  text: z.string().trim().min(1).max(4000),
  replyToMessageId: z.uuid().optional(),
}).strict();
const ReadInput = z.object({ lastReadMessageId: z.uuid() }).strict();
const IdempotencyKey = z.string().trim().min(16).max(128);
const terminalApplicationStatuses = new Set(['HIRED', 'REJECTED', 'WITHDRAWN']);
const eligibleMessageRoles = ['CANDIDATE', 'RECRUITER'] as const;

export interface ChatRouterOptions {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  catalogs: ConfiguredCatalogs;
  now?: () => Date;
  publishMessage?: (conversationId: string, message: ChatMessageView, recipientUserId: string) => void | Promise<void>;
  publishMessageUpdate?: (conversationId: string, message: ChatMessageView, recipientUserId: string) => void | Promise<void>;
  publishReadReceipt?: (
    receipt: { conversationId: string; readerUserId: string; lastReadMessageId: string; lastReadAt: Date },
    recipientUserId: string,
  ) => void | Promise<void>;
}

export interface ChatMessageReplyView {
  id: string;
  senderUserId: string;
  text: string;
  isRecalled: boolean;
}

export interface ChatMessageView {
  id: string;
  conversationId: string;
  senderUserId: string;
  text: string;
  isRecalled: boolean;
  recalledAt: Date | null;
  replyToMessageId: string | null;
  replyTo: ChatMessageReplyView | null;
  createdAt: Date;
}

function requestId(response: { getHeader(name: string): number | string | string[] | undefined }): string {
  return String(response.getHeader('X-Request-Id'));
}

function requireUserId(request: Request): string {
  const user = request.authenticatedUser;
  if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
  return user.id;
}

function requireIdempotencyKey(request: Request): string {
  return IdempotencyKey.parse(request.header('Idempotency-Key'));
}

export type ChatActor = Pick<AuthenticatedUser, 'id' | 'role'>;

function canReadConversation(conversation: ConversationWithAccess, user: ChatActor): boolean {
  if (user.role === 'CANDIDATE') return conversation.candidateUserId === user.id;
  if (user.role === 'RECRUITER') {
    return conversation.job.company.recruiters.some((item) => item.recruiterUserId === user.id);
  }
  return false;
}

function isReadOnly(conversation: ConversationWithAccess, now: Date): boolean {
  const activeRecruiter = conversation.job.company.recruiters.some((item) => item.recruiter.status === 'ACTIVE');
  return conversation.job.status !== 'ACTIVE' ||
    conversation.job.moderationStatus !== 'NORMAL' ||
    conversation.job.applicationDeadline <= now ||
    !activeRecruiter ||
    (conversation.application !== null && terminalApplicationStatuses.has(conversation.application.status));
}

function mapConversation(
  conversation: ConversationWithAccess,
  now: Date,
  unreadCount = 0,
  peerReadState?: { lastReadMessageId: string | null; lastReadAt: Date | null } | null,
) {
  return {
    id: conversation.id,
    candidateUserId: conversation.candidateUserId,
    jobId: conversation.jobId,
    applicationId: conversation.applicationId,
    createdAt: conversation.createdAt,
    jobTitle: conversation.job.title,
    companyName: conversation.job.company.name,
    candidateName: conversation.candidate.displayName,
    isReadOnly: isReadOnly(conversation, now),
    unreadCount,
    ...(peerReadState ? {
      peerLastReadMessageId: peerReadState.lastReadMessageId,
      peerLastReadAt: peerReadState.lastReadAt,
    } : {}),
  };
}

const ReplyToSelect = {
  select: { id: true, senderUserId: true, body: true, recalledAt: true },
} as const;

function mapMessage(message: {
  id: string;
  conversationId: string;
  senderUserId: string;
  body: string;
  recalledAt?: Date | null;
  replyToMessageId?: string | null;
  replyToMessage?: { id: string; senderUserId: string; body: string; recalledAt?: Date | null } | null;
  createdAt: Date;
}): ChatMessageView {
  const recalledAt = message.recalledAt ?? null;
  const isRecalled = recalledAt !== null;
  return {
    id: message.id,
    conversationId: message.conversationId,
    senderUserId: message.senderUserId,
    text: isRecalled ? '' : message.body,
    isRecalled,
    recalledAt,
    replyToMessageId: message.replyToMessageId ?? null,
    replyTo: message.replyToMessage
      ? {
        id: message.replyToMessage.id,
        senderUserId: message.replyToMessage.senderUserId,
        text: message.replyToMessage.recalledAt ? '' : message.replyToMessage.body,
        isRecalled: Boolean(message.replyToMessage.recalledAt),
      }
      : null,
    createdAt: message.createdAt,
  };
}

async function getPeerReadState(
  prisma: PrismaClient,
  conversationId: string,
  currentUserId: string,
): Promise<{ lastReadMessageId: string | null; lastReadAt: Date | null } | null> {
  if (typeof prisma.conversationReadState?.findFirst !== 'function') return null;
  return prisma.conversationReadState.findFirst({
    where: { conversationId, userId: { not: currentUserId } },
    orderBy: { lastReadAt: 'desc' },
    select: { lastReadMessageId: true, lastReadAt: true },
  });
}

function parseCursor(cursor: string | undefined): { createdAt: Date; id: string } | undefined {
  if (cursor === undefined) return undefined;
  try {
    const parsed: unknown = JSON.parse(Buffer.from(cursor, 'base64url').toString('utf8'));
    const value = z.tuple([z.string().datetime({ offset: true }), z.uuid()]).parse(parsed);
    return { createdAt: new Date(value[0]), id: value[1] };
  } catch {
    throw new HttpError(400, 'VALIDATION_ERROR', 'The message cursor is invalid.', { field: 'cursor' });
  }
}

function encodeCursor(message: { createdAt: Date; id: string }): string {
  return Buffer.from(JSON.stringify([message.createdAt.toISOString(), message.id]), 'utf8').toString('base64url');
}

async function loadConversation(
  prisma: PrismaClient,
  conversationId: string,
  user: NonNullable<Request['authenticatedUser']>,
): Promise<ConversationWithAccess> {
  const conversation = await prisma.conversation.findUnique({
    where: { id: conversationId },
    include: ConversationInclude,
  });
  if (!conversation || !canReadConversation(conversation, user)) {
    throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The conversation was not found.');
  }
  return conversation;
}

async function getUnreadCount(prisma: PrismaClient, conversationId: string, userId: string): Promise<number> {
  const readState = await prisma.conversationReadState.findUnique({
    where: { conversationId_userId: { conversationId, userId } },
    include: { lastReadMessage: { select: { id: true, createdAt: true } } },
  });
  const marker = readState?.lastReadMessage;
  return prisma.chatMessage.count({
    where: {
      conversationId,
      senderUserId: { not: userId },
      ...(marker ? {
        OR: [
          { createdAt: { gt: marker.createdAt } },
          { createdAt: marker.createdAt, id: { gt: marker.id } },
        ],
      } : {}),
    },
  });
}

async function getUnreadCounts(
  prisma: PrismaClient,
  conversationIds: string[],
  userId: string,
): Promise<Map<string, number>> {
  const counts = new Map<string, number>();
  if (conversationIds.length === 0) return counts;
  if (typeof prisma.$queryRaw !== 'function') {
    const entries = await Promise.all(
      conversationIds.map(async (id) => [id, await getUnreadCount(prisma, id, userId)] as const),
    );
    return new Map(entries);
  }
  const rows = await prisma.$queryRaw<Array<{ conversationId: string; unreadCount: number }>>`
    SELECT
      m.conversation_id::text AS "conversationId",
      COUNT(*)::int AS "unreadCount"
    FROM chat_messages m
    LEFT JOIN conversation_read_states rs
      ON rs.conversation_id = m.conversation_id AND rs.user_id = ${userId}::uuid
    LEFT JOIN chat_messages marker
      ON marker.id = rs.last_read_message_id
    WHERE m.conversation_id IN (${Prisma.join(conversationIds.map((id) => Prisma.sql`${id}::uuid`))})
      AND m.sender_user_id <> ${userId}::uuid
      AND (
        marker.id IS NULL
        OR m.created_at > marker.created_at
        OR (m.created_at = marker.created_at AND m.id > marker.id)
      )
    GROUP BY m.conversation_id
  `;
  for (const row of rows) {
    counts.set(row.conversationId, Number(row.unreadCount));
  }
  return counts;
}

async function lockCandidateJobPair(
  transaction: Prisma.TransactionClient,
  candidateUserId: string,
  jobId: string,
): Promise<void> {
  await transaction.$queryRaw`
    SELECT pg_advisory_xact_lock(hashtextextended(${`candidate-job:${candidateUserId}:${jobId}`}, 0))::text AS lock_acquired
  `;
}

async function lockChatResources(
  transaction: Prisma.TransactionClient,
  conversation: ConversationWithAccess,
  senderUserId: string,
): Promise<ConversationWithAccess> {
  await lockCandidateJobPair(transaction, conversation.candidateUserId, conversation.jobId);
  await transaction.$queryRaw`SELECT id FROM users WHERE id = ${senderUserId}::uuid FOR SHARE`;
  const sender = await transaction.user.findUnique({ where: { id: senderUserId }, select: { role: true, status: true } });
  if (!sender || sender.status !== 'ACTIVE') {
    throw new HttpError(403, sender?.status === 'LOCKED' ? 'ACCOUNT_LOCKED' : 'ACCOUNT_DISABLED', 'The account is not active.');
  }
  await transaction.$queryRaw`SELECT id FROM jobs WHERE id = ${conversation.jobId}::uuid FOR SHARE`;
  return refreshConversationUnderLocks(transaction, conversation, {
    id: senderUserId,
    role: sender.role,
  });
}

async function refreshConversationUnderLocks(
  transaction: Prisma.TransactionClient,
  conversation: ConversationWithAccess,
  sender: ChatActor,
): Promise<ConversationWithAccess> {
  await transaction.$queryRaw`
    SELECT id FROM recruiter_companies WHERE company_id = ${conversation.job.companyId}::uuid AND ended_at IS NULL FOR SHARE
  `;
  const current = await transaction.conversation.findUnique({
    where: { id: conversation.id },
    include: ConversationInclude,
  });
  if (!current) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The conversation was not found.');
  if (!canReadConversation(current, sender)) {
    throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The conversation was not found.');
  }
  return current;
}

async function persistMessage(
  transaction: Prisma.TransactionClient,
  conversation: ConversationWithAccess,
  senderUserId: string,
  text: string,
  idempotencyKey: string,
  now: Date,
  replyToMessageId?: string,
): Promise<{ message: MessageWithConversation; replayed: boolean; recipientUserId: string }> {
  const prior = await transaction.chatMessage.findUnique({
    where: { senderUserId_clientIdempotencyKey: { senderUserId, clientIdempotencyKey: idempotencyKey } },
    include: { conversation: { select: { id: true, jobId: true } }, replyToMessage: ReplyToSelect },
  });
  if (prior) {
    if (prior.conversationId !== conversation.id || prior.body !== text) {
      throw new HttpError(400, 'IDEMPOTENCY_KEY_REUSED', 'The Idempotency-Key was already used with a different message.');
    }
    return {
      message: prior,
      replayed: true,
      recipientUserId: senderUserId === conversation.candidateUserId
        ? conversation.job.company.recruiters[0]?.recruiterUserId ?? conversation.candidateUserId
        : conversation.candidateUserId,
    };
  }

  if (isReadOnly(conversation, now)) {
    throw new HttpError(409, 'CHAT_READ_ONLY', 'This conversation is read-only.');
  }
  const owner = conversation.job.company.recruiters.find((item) => item.recruiter.status === 'ACTIVE');
  if (!owner) throw new HttpError(409, 'CHAT_READ_ONLY', 'This conversation is read-only.');
  if (replyToMessageId) {
    const replyTarget = await transaction.chatMessage.findFirst({
      where: { id: replyToMessageId, conversationId: conversation.id },
      select: { id: true },
    });
    if (!replyTarget) {
      throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The replied message was not found.');
    }
  }
  const recipientUserId = senderUserId === conversation.candidateUserId
    ? owner.recruiterUserId
    : conversation.candidateUserId;
  const message = await transaction.chatMessage.create({
    data: {
      conversationId: conversation.id,
      senderUserId,
      body: text,
      clientIdempotencyKey: idempotencyKey,
      ...(replyToMessageId ? { replyToMessageId } : {}),
    },
    include: { conversation: { select: { id: true, jobId: true } }, replyToMessage: ReplyToSelect },
  });
  await transaction.conversation.update({ where: { id: conversation.id }, data: { updatedAt: now } });
  const existingUnreadChatNotification = typeof transaction.notification?.findFirst === 'function'
    ? await transaction.notification.findFirst({
      where: {
        userId: recipientUserId,
        category: 'CHAT',
        resourceType: 'CONVERSATION',
        resourceId: conversation.id,
        readAt: null,
      },
      select: { id: true },
    })
    : null;
  if (existingUnreadChatNotification && typeof transaction.notification?.update === 'function') {
    await transaction.notification.update({
      where: { id: existingUnreadChatNotification.id },
      data: { createdAt: now },
    });
  } else {
    await transaction.notification.create({
      data: {
        userId: recipientUserId,
        category: 'CHAT',
        eventKey: 'CHAT_MESSAGE_CREATED',
        title: 'Bạn có tin nhắn mới',
        body: 'Mở InternGo để xem cuộc trò chuyện.',
        resourceType: 'CONVERSATION',
        resourceId: conversation.id,
      },
    });
  }
  await transaction.outboxEvent.create({
    data: {
      eventType: 'CHAT_MESSAGE_CREATED',
      aggregateType: 'CONVERSATION',
      aggregateId: conversation.id,
      payload: {
        conversationId: conversation.id,
        messageId: message.id,
        recipientUserId,
        category: 'CHAT',
        eventKey: 'CHAT_MESSAGE_CREATED',
      },
    },
  });
  return { message, replayed: false, recipientUserId };
}

async function publish(
  options: ChatRouterOptions,
  conversationId: string,
  result: { message: MessageWithConversation; replayed: boolean; recipientUserId: string },
): Promise<void> {
  try {
    await options.publishMessage?.(conversationId, mapMessage(result.message), result.recipientUserId);
  } catch {
    // The database commit and outbox entry are durable; reconnecting clients refetch REST history.
  }
}

export async function authorizeConversationRead(
  prisma: PrismaClient,
  conversationId: string,
  user: ChatActor,
): Promise<{ id: string; isReadOnly: boolean }> {
  const conversation = await prisma.conversation.findUnique({
    where: { id: conversationId },
    include: ConversationInclude,
  });
  if (!conversation || !canReadConversation(conversation, user)) {
    throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The conversation was not found.');
  }
  return { id: conversation.id, isReadOnly: isReadOnly(conversation, new Date()) };
}

export function createChatRouter(options: ChatRouterOptions): Router {
  const router = Router();
  const identity = createIdentityMiddleware(options.identityVerifier);
  const account = createAccountMiddleware(options.prisma);
  const candidateOrRecruiter = allowRoles(...eligibleMessageRoles);

  router.get('/v1/conversations', identity, account, candidateOrRecruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Chat database is not configured.');
    const page = PageQuery.parse(request.query);
    const user = request.authenticatedUser!;
    const where: Prisma.ConversationWhereInput = user.role === 'CANDIDATE'
      ? { candidateUserId: user.id }
      : {
        job: {
          is: {
            company: {
              is: { recruiters: { some: { recruiterUserId: user.id, endedAt: null } } },
            },
          },
        },
      };
    const [conversations, total] = await Promise.all([
      options.prisma.conversation.findMany({
        where,
        include: ConversationInclude,
        orderBy: [{ updatedAt: 'desc' }, { id: 'desc' }],
        skip: (page.page - 1) * page.pageSize,
        take: page.pageSize,
      }),
      options.prisma.conversation.count({ where }),
    ]);
    const now = (options.now ?? (() => new Date()))();
    const unreadCounts = await getUnreadCounts(
      options.prisma,
      conversations.map((conversation) => conversation.id),
      user.id,
    );
    const data = conversations.map((conversation) => mapConversation(
      conversation,
      now,
      unreadCounts.get(conversation.id) ?? 0,
    ));
    response.json({
      success: true,
      data,
      meta: { page: page.page, pageSize: page.pageSize, total },
      requestId: requestId(response),
    });
  });

  router.get('/v1/jobs/:jobId/conversation', identity, account, allowRoles('CANDIDATE'), async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Chat database is not configured.');
    const jobId = z.uuid().parse(request.params.jobId);
    const userId = requireUserId(request);
    const conversation = await options.prisma.conversation.findUnique({
      where: { candidateUserId_jobId: { candidateUserId: userId, jobId } },
      include: ConversationInclude,
    });
    if (!conversation) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The conversation was not found.');
    response.json({
      success: true,
      data: mapConversation(
        conversation,
        (options.now ?? (() => new Date()))(),
        await getUnreadCount(options.prisma, conversation.id, userId),
        await getPeerReadState(options.prisma, conversation.id, userId),
      ),
      requestId: requestId(response),
    });
  });

  router.get('/v1/conversations/:conversationId', identity, account, candidateOrRecruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Chat database is not configured.');
    const conversationId = z.uuid().parse(request.params.conversationId);
    const user = request.authenticatedUser!;
    const conversation = await loadConversation(options.prisma, conversationId, user);
    response.json({
      success: true,
      data: mapConversation(
        conversation,
        (options.now ?? (() => new Date()))(),
        await getUnreadCount(options.prisma, conversation.id, user.id),
        await getPeerReadState(options.prisma, conversation.id, user.id),
      ),
      requestId: requestId(response),
    });
  });

  router.post('/v1/jobs/:jobId/messages', identity, account, allowRoles('CANDIDATE'), async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Chat database is not configured.');
    const jobId = z.uuid().parse(request.params.jobId);
    const input = MessageInput.parse(request.body);
    const idempotencyKey = requireIdempotencyKey(request);
    const candidateUserId = requireUserId(request);
    const now = (options.now ?? (() => new Date()))();
    const result = await options.prisma.$transaction(async (transaction) => {
      await lockCandidateJobPair(transaction, candidateUserId, jobId);
      await transaction.$queryRaw`SELECT id FROM users WHERE id = ${candidateUserId}::uuid FOR SHARE`;
      const candidate = await transaction.user.findUnique({ where: { id: candidateUserId }, select: { role: true, status: true } });
      if (!candidate || candidate.role !== 'CANDIDATE' || candidate.status !== 'ACTIVE') {
        throw new HttpError(403, candidate?.status === 'LOCKED' ? 'ACCOUNT_LOCKED' : 'ACCOUNT_DISABLED', 'The Candidate account is not active.');
      }
      await transaction.$queryRaw`SELECT id FROM jobs WHERE id = ${jobId}::uuid FOR SHARE`;
      const prior = await transaction.chatMessage.findUnique({
        where: { senderUserId_clientIdempotencyKey: { senderUserId: candidateUserId, clientIdempotencyKey: idempotencyKey } },
        include: { conversation: { select: { id: true, jobId: true } } },
      });
      if (prior) {
        if (prior.conversation.jobId !== jobId || prior.body !== input.text) {
          throw new HttpError(400, 'IDEMPOTENCY_KEY_REUSED', 'The Idempotency-Key was already used with a different message.');
        }
        const current = await transaction.conversation.findUnique({ where: { id: prior.conversationId }, include: ConversationInclude });
        if (!current || current.candidateUserId !== candidateUserId) {
          throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The conversation was not found.');
        }
        return {
          conversation: current,
          result: {
            message: prior,
            replayed: true,
            recipientUserId: current.job.company.recruiters[0]?.recruiterUserId ?? candidateUserId,
          },
        };
      }

      const existing = await transaction.conversation.findUnique({
        where: { candidateUserId_jobId: { candidateUserId, jobId } },
        include: ConversationInclude,
      });
      let conversation = existing;
      if (conversation) {
        if (isReadOnly(conversation, now)) throw new HttpError(409, 'CHAT_READ_ONLY', 'This conversation is read-only.');
      } else {
        const job = await transaction.job.findFirst({
          where: { AND: [{ id: jobId }, publicJobWhere(now, options.catalogs)] },
          select: { id: true },
        });
        if (!job) throw new HttpError(409, 'CHAT_READ_ONLY', 'This Job is not accepting new messages.');
        const application = await transaction.application.findUnique({
          where: { candidateUserId_jobId: { candidateUserId, jobId } },
          select: { id: true },
        });
        conversation = await transaction.conversation.upsert({
          where: { candidateUserId_jobId: { candidateUserId, jobId } },
          create: { candidateUserId, jobId, ...(application ? { applicationId: application.id } : {}) },
          update: {},
          include: ConversationInclude,
        });
      }
      if (!conversation) throw new HttpError(500, 'INTERNAL_ERROR', 'The conversation could not be created.');
      const locked = await refreshConversationUnderLocks(transaction, conversation, {
        id: candidateUserId,
        role: candidate.role,
      });
      const messageResult = await persistMessage(
        transaction,
        locked,
        candidateUserId,
        input.text,
        idempotencyKey,
        now,
        input.replyToMessageId,
      );
      return { conversation: locked, result: messageResult };
    }, { timeout: 15_000 });
    await publish(options, result.conversation.id, result.result);
    response.status(201).json({ success: true, data: mapMessage(result.result.message), requestId: requestId(response) });
  });

  router.get('/v1/conversations/:conversationId/messages', identity, account, candidateOrRecruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Chat database is not configured.');
    const conversationId = z.uuid().parse(request.params.conversationId);
    const user = request.authenticatedUser!;
    const query = MessageQuery.parse(request.query);
    const cursor = parseCursor(query.cursor);
    await loadConversation(options.prisma, conversationId, user);
    const messages = await options.prisma.chatMessage.findMany({
      where: {
        conversationId,
        deletions: { none: { userId: user.id } },
        ...(cursor ? {
          OR: [
            { createdAt: { lt: cursor.createdAt } },
            { createdAt: cursor.createdAt, id: { lt: cursor.id } },
          ],
        } : {}),
      },
      include: { replyToMessage: ReplyToSelect },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: query.limit + 1,
    });
    const hasMore = messages.length > query.limit;
    const pageMessages = hasMore ? messages.slice(0, query.limit) : messages;
    const nextCursor = hasMore && pageMessages.length > 0 ? encodeCursor(pageMessages.at(-1)!) : null;
    response.json({
      success: true,
      data: pageMessages.map(mapMessage),
      meta: { nextCursor },
      requestId: requestId(response),
    });
  });

  router.post('/v1/conversations/:conversationId/messages', identity, account, candidateOrRecruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Chat database is not configured.');
    const conversationId = z.uuid().parse(request.params.conversationId);
    const input = MessageInput.parse(request.body);
    const idempotencyKey = requireIdempotencyKey(request);
    const senderUserId = requireUserId(request);
    const now = (options.now ?? (() => new Date()))();
    const result = await options.prisma.$transaction(async (transaction) => {
      const initial = await transaction.conversation.findUnique({ where: { id: conversationId }, include: ConversationInclude });
      if (!initial) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The conversation was not found.');
      if (!canReadConversation(initial, request.authenticatedUser!)) {
        throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The conversation was not found.');
      }
      const current = await lockChatResources(transaction, initial, senderUserId);
      const messageResult = await persistMessage(
        transaction,
        current,
        senderUserId,
        input.text,
        idempotencyKey,
        now,
        input.replyToMessageId,
      );
      return { conversation: current, result: messageResult };
    }, { timeout: 15_000 });
    await publish(options, result.conversation.id, result.result);
    response.status(201).json({ success: true, data: mapMessage(result.result.message), requestId: requestId(response) });
  });

  router.post('/v1/conversations/:conversationId/messages/:messageId/recall', identity, account, candidateOrRecruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Chat database is not configured.');
    const conversationId = z.uuid().parse(request.params.conversationId);
    const messageId = z.uuid().parse(request.params.messageId);
    const user = request.authenticatedUser!;
    const now = (options.now ?? (() => new Date()))();
    const result = await options.prisma.$transaction(async (transaction) => {
      const initial = await transaction.conversation.findUnique({ where: { id: conversationId }, include: ConversationInclude });
      if (!initial || !canReadConversation(initial, user)) {
        throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The conversation was not found.');
      }
      const current = await lockChatResources(transaction, initial, user.id);
      if (isReadOnly(current, now)) {
        throw new HttpError(409, 'CHAT_READ_ONLY', 'This conversation is read-only.');
      }
      const existing = await transaction.chatMessage.findFirst({
        where: { id: messageId, conversationId },
        include: { replyToMessage: ReplyToSelect },
      });
      if (!existing) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The message was not found.');
      if (existing.senderUserId !== user.id) {
        throw new HttpError(403, 'FORBIDDEN', 'Only the sender can recall this message.');
      }
      const updated = existing.recalledAt
        ? existing
        : await transaction.chatMessage.update({
          where: { id: messageId },
          data: { recalledAt: now },
          include: { replyToMessage: ReplyToSelect },
        });
      const owner = current.job.company.recruiters.find((item) => item.recruiter.status === 'ACTIVE');
      const recipientUserId = user.id === current.candidateUserId
        ? owner?.recruiterUserId ?? current.candidateUserId
        : current.candidateUserId;
      return { updated, recipientUserId };
    }, { timeout: 15_000 });
    try {
      await options.publishMessageUpdate?.(conversationId, mapMessage(result.updated), result.recipientUserId);
    } catch {
      // Non-fatal; reconnecting clients refetch REST history.
    }
    response.json({ success: true, data: mapMessage(result.updated), requestId: requestId(response) });
  });

  router.delete('/v1/conversations/:conversationId/messages/:messageId', identity, account, candidateOrRecruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Chat database is not configured.');
    const conversationId = z.uuid().parse(request.params.conversationId);
    const messageId = z.uuid().parse(request.params.messageId);
    const user = request.authenticatedUser!;
    await loadConversation(options.prisma, conversationId, user);
    const message = await options.prisma.chatMessage.findFirst({
      where: { id: messageId, conversationId },
      select: { id: true },
    });
    if (!message) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The message was not found.');
    await options.prisma.chatMessageDeletion.upsert({
      where: { messageId_userId: { messageId, userId: user.id } },
      create: { messageId, userId: user.id },
      update: {},
    });
    response.status(204).end();
  });

  router.post('/v1/conversations/:conversationId/read', identity, account, candidateOrRecruiter, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Chat database is not configured.');
    const conversationId = z.uuid().parse(request.params.conversationId);
    const { lastReadMessageId } = ReadInput.parse(request.body);
    const user = request.authenticatedUser!;
    const conversation = await loadConversation(options.prisma, conversationId, user);
    const receipt = await options.prisma.$transaction(async (transaction) => {
      const current = await lockChatResources(transaction, conversation, user.id);
      const message = await transaction.chatMessage.findFirst({
        where: { id: lastReadMessageId, conversationId },
        select: { id: true, createdAt: true },
      });
      if (!message) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The message was not found.');
      const where = { conversationId_userId: { conversationId, userId: user.id } };
      const prior = await transaction.conversationReadState.findUnique({
        where,
        include: { lastReadMessage: { select: { id: true, createdAt: true } } },
      });
      const priorMessage = prior?.lastReadMessage;
      const isAtOrAfterPrior = !priorMessage || message.createdAt > priorMessage.createdAt ||
        (message.createdAt.getTime() === priorMessage.createdAt.getTime() && message.id >= priorMessage.id);
      if (isAtOrAfterPrior) {
        await transaction.conversationReadState.upsert({
          where,
          create: { conversationId, userId: user.id, lastReadMessageId: message.id, lastReadAt: message.createdAt },
          update: { lastReadMessageId: message.id, lastReadAt: message.createdAt },
        });
      }
      const owner = current.job.company.recruiters.find((item) => item.recruiter.status === 'ACTIVE');
      const recipientUserId = user.id === current.candidateUserId
        ? owner?.recruiterUserId ?? current.candidateUserId
        : current.candidateUserId;
      return {
        shouldPublish: isAtOrAfterPrior,
        lastReadMessageId: message.id,
        lastReadAt: message.createdAt,
        recipientUserId,
      };
    });
    if (receipt.shouldPublish && receipt.recipientUserId !== user.id) {
      try {
        await options.publishReadReceipt?.(
          {
            conversationId,
            readerUserId: user.id,
            lastReadMessageId: receipt.lastReadMessageId,
            lastReadAt: receipt.lastReadAt,
          },
          receipt.recipientUserId,
        );
      } catch {
        // Non-fatal; peer refreshes read state on next fetch.
      }
    }
    response.status(204).end();
  });

  return router;
}
