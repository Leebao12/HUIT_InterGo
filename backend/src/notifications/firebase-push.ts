import { getMessaging } from 'firebase-admin/messaging';
import { createAdminApp } from '../auth/firebase-admin.js';
import type { RuntimeConfig } from '../config/env.js';
import type { PushSender } from './outbox.js';

export function createFirebasePushSender(config: RuntimeConfig): PushSender | undefined {
  const app = createAdminApp(config);
  if (!app) return undefined;
  const messaging = getMessaging(app);
  return {
    sendEachForMulticast: (message) => messaging.sendEachForMulticast(message),
  };
}
