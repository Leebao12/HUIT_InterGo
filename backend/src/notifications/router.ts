import { createHash } from 'node:crypto';
import { Router, type Request } from 'express';
import { z } from 'zod';
import type { Prisma, PrismaClient } from '../generated/prisma/client.js';
import { NotificationCategory } from '../generated/prisma/enums.js';
import { allowRoles, createAccountMiddleware, createIdentityMiddleware } from '../auth/identity-middleware.js';
import type { FirebaseTokenVerifier } from '../auth/types.js';
import { HttpError } from '../shared/http-error.js';

const Categories = Object.values(NotificationCategory) as [NotificationCategory, ...NotificationCategory[]];
const CategorySchema = z.enum(Categories);
const QuerySchema = z.object({
  unreadOnly: z.enum(['true', 'false']).optional().transform((value) => value === 'true'),
  page: z.coerce.number().int().min(1).default(1),
  pageSize: z.coerce.number().int().min(1).max(100).default(20),
}).strict();

const PreferenceInput = z.object({
  preferences: z.array(z.object({ category: CategorySchema, pushEnabled: z.boolean() }).strict()).max(Categories.length),
}).strict().superRefine((value, context) => {
  const seen = new Set<string>();
  value.preferences.forEach(({ category }, index) => {
    if (seen.has(category)) context.addIssue({ code: 'custom', path: ['preferences', index, 'category'], message: 'A category may appear only once.' });
    seen.add(category);
  });
});

const DeviceTokenInput = z.object({
  token: z.string().trim().min(20).max(4096),
  platform: z.literal('ANDROID'),
}).strict();

export interface NotificationsRouterOptions {
  prisma: PrismaClient | undefined;
  identityVerifier: FirebaseTokenVerifier | undefined;
  now?: () => Date;
}

function requestId(response: { getHeader(name: string): number | string | string[] | undefined }): string {
  return String(response.getHeader('X-Request-Id'));
}

function requireUserId(request: Request): string {
  const user = request.authenticatedUser;
  if (!user) throw new HttpError(401, 'AUTHENTICATION_REQUIRED', 'A valid account is required.');
  return user.id;
}

function tokenHash(token: string): string {
  return createHash('sha256').update(token).digest('hex');
}

function mapNotification(notification: {
  id: string;
  category: string;
  eventKey: string;
  title: string;
  body: string;
  resourceType: string;
  resourceId: string;
  readAt: Date | null;
  createdAt: Date;
}) {
  return {
    id: notification.id,
    category: notification.category,
    eventKey: notification.eventKey,
    title: notification.title,
    body: notification.body,
    resourceType: notification.resourceType,
    resourceId: notification.resourceId,
    createdAt: notification.createdAt,
    isRead: notification.readAt !== null,
  };
}

export function createNotificationsRouter(options: NotificationsRouterOptions): Router {
  const router = Router();
  const identity = createIdentityMiddleware(options.identityVerifier);
  const account = createAccountMiddleware(options.prisma);
  const authenticated = allowRoles('CANDIDATE', 'RECRUITER', 'ADMIN');

  router.get('/v1/notifications', identity, account, authenticated, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Notification database is not configured.');
    const query = QuerySchema.parse(request.query);
    const userId = requireUserId(request);
    const where: Prisma.NotificationWhereInput = {
      userId,
      ...(query.unreadOnly ? { readAt: null } : {}),
    };
    const [notifications, total, unreadCount] = await Promise.all([
      options.prisma.notification.findMany({
        where,
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
        skip: (query.page - 1) * query.pageSize,
        take: query.pageSize,
      }),
      options.prisma.notification.count({ where }),
      query.unreadOnly
        ? Promise.resolve<number | null>(null)
        : options.prisma.notification.count({ where: { userId, readAt: null } }),
    ]);
    response.json({
      success: true,
      data: notifications.map(mapNotification),
      meta: {
        page: query.page,
        pageSize: query.pageSize,
        total,
        unreadCount: unreadCount ?? total,
      },
      requestId: requestId(response),
    });
  });

  router.post('/v1/notifications/read-all', identity, account, authenticated, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Notification database is not configured.');
    const userId = requireUserId(request);
    await options.prisma.notification.updateMany({
      where: { userId, readAt: null },
      data: { readAt: (options.now ?? (() => new Date()))() },
    });
    response.status(204).end();
  });

  router.post('/v1/notifications/:notificationId/read', identity, account, authenticated, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Notification database is not configured.');
    const notificationId = z.uuid().parse(request.params.notificationId);
    const userId = requireUserId(request);
    const notification = await options.prisma.notification.findFirst({
      where: { id: notificationId, userId },
      select: { id: true, readAt: true },
    });
    if (!notification) throw new HttpError(404, 'RESOURCE_NOT_FOUND', 'The notification was not found.');
    if (notification.readAt === null) {
      await options.prisma.notification.updateMany({
        where: { id: notificationId, userId, readAt: null },
        data: { readAt: (options.now ?? (() => new Date()))() },
      });
    }
    response.status(204).end();
  });

  router.get('/v1/notification-preferences', identity, account, authenticated, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Notification database is not configured.');
    const userId = requireUserId(request);
    const stored = await options.prisma.notificationPreference.findMany({ where: { userId } });
    const preferences = new Map(stored.map((item) => [item.category, item.pushEnabled]));
    response.json({
      success: true,
      data: Categories.map((category) => ({ category, pushEnabled: preferences.get(category) ?? true })),
      requestId: requestId(response),
    });
  });

  router.put('/v1/notification-preferences', identity, account, authenticated, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Notification database is not configured.');
    const { preferences } = PreferenceInput.parse(request.body);
    const userId = requireUserId(request);
    await options.prisma.$transaction(async (transaction) => {
      for (const preference of preferences) {
        await transaction.notificationPreference.upsert({
          where: { userId_category: { userId, category: preference.category } },
          create: { userId, category: preference.category, pushEnabled: preference.pushEnabled },
          update: { pushEnabled: preference.pushEnabled },
        });
      }
    });
    const stored = await options.prisma.notificationPreference.findMany({ where: { userId } });
    const values = new Map(stored.map((item) => [item.category, item.pushEnabled]));
    response.json({
      success: true,
      data: Categories.map((category) => ({ category, pushEnabled: values.get(category) ?? true })),
      requestId: requestId(response),
    });
  });

  router.put('/v1/device-tokens', identity, account, authenticated, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Device database is not configured.');
    const input = DeviceTokenInput.parse(request.body);
    const userId = requireUserId(request);
    const hash = tokenHash(input.token);
    const now = (options.now ?? (() => new Date()))();
    await options.prisma.deviceToken.upsert({
      where: { tokenHash: hash },
      create: { userId, token: input.token, tokenHash: hash, platform: input.platform, lastSeenAt: now },
      update: { userId, token: input.token, platform: input.platform, revokedAt: null, lastSeenAt: now },
    });
    response.status(204).end();
  });

  router.delete('/v1/device-tokens', identity, account, authenticated, async (request, response) => {
    if (!options.prisma) throw new HttpError(503, 'SERVICE_NOT_CONFIGURED', 'The Device database is not configured.');
    const input = DeviceTokenInput.parse(request.body);
    const userId = requireUserId(request);
    await options.prisma.deviceToken.updateMany({
      where: { userId, tokenHash: tokenHash(input.token), revokedAt: null },
      data: { revokedAt: (options.now ?? (() => new Date()))() },
    });
    response.status(204).end();
  });

  return router;
}
