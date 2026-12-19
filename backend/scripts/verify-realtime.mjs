import { randomUUID } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { config as loadDotEnv } from 'dotenv';
import { io } from 'socket.io-client';

loadDotEnv({ path: fileURLToPath(new URL('../../.env', import.meta.url)) });

const apiBaseUrl = (process.env.API_BASE_URL ?? 'http://127.0.0.1:4000/api').replace(/\/$/, '');
const authEmulatorHost = process.env.FIREBASE_AUTH_EMULATOR_HOST;
const authEmulatorUrl = authEmulatorHost ? `http://${authEmulatorHost}` : undefined;
const candidateEmail = process.env.DEMO_CANDIDATE_EMAIL ?? 'candidate@interngo.dev';
const candidatePassword = process.env.DEMO_CANDIDATE_PASSWORD ?? 'Candidate123!';
const recruiterEmail = process.env.DEMO_RECRUITER_EMAIL ?? 'recruiter@interngo.dev';
const recruiterPassword = process.env.DEMO_RECRUITER_PASSWORD ?? 'Recruiter123!';

async function signIn(email, password) {
  if (!authEmulatorUrl) throw new Error('FIREBASE_AUTH_EMULATOR_HOST is required for local realtime verification.');
  const response = await fetch(`${authEmulatorUrl}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-api-key`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ email, password, returnSecureToken: true }),
    signal: AbortSignal.timeout(10_000),
  });
  if (!response.ok) throw new Error(`Firebase Emulator sign-in failed with HTTP ${response.status}.`);
  return (await response.json()).idToken;
}

async function apiRequest(path, token, init = {}) {
  const response = await fetch(`${apiBaseUrl}${path}`, {
    ...init,
    headers: {
      authorization: `Bearer ${token}`,
      ...(init.body ? { 'content-type': 'application/json' } : {}),
      ...init.headers,
    },
    signal: AbortSignal.timeout(10_000),
  });
  if (!response.ok) throw new Error(`API ${init.method ?? 'GET'} ${path} failed with HTTP ${response.status}.`);
  if (response.status === 204) return undefined;
  return response.json();
}

function connectSocket(token, role) {
  const socket = io(new URL(apiBaseUrl).origin, {
    auth: { token },
    transports: ['websocket'],
    reconnection: false,
    timeout: 5_000,
  });
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error(`${role} Socket.IO connection timed out.`)), 8_000);
    socket.once('connect', () => {
      clearTimeout(timer);
      resolve(socket);
    });
    socket.once('connect_error', (error) => {
      clearTimeout(timer);
      reject(new Error(`${role} Socket.IO authentication failed: ${error.message}`));
    });
  });
}

function authorizeConversation(socket, conversationId, role) {
  return new Promise((resolve, reject) => {
    socket.timeout(5_000).emit('chat:authorize', { conversationId }, (error, acknowledgement) => {
      if (error) return reject(new Error(`${role} Chat authorization timed out.`));
      if (!acknowledgement?.success) {
        return reject(new Error(`${role} Chat authorization failed: ${acknowledgement?.error?.code ?? 'UNKNOWN'}.`));
      }
      resolve();
    });
  });
}

async function main() {
  const [candidateToken, recruiterToken] = await Promise.all([
    signIn(candidateEmail, candidatePassword),
    signIn(recruiterEmail, recruiterPassword),
  ]);
  const conversations = await apiRequest('/v1/conversations?page=1&pageSize=20', candidateToken);
  const conversation = conversations.data[0];
  if (!conversation) throw new Error('The demo Candidate has no seeded Conversation.');
  if (conversation.isReadOnly) throw new Error('The seeded Conversation is read-only.');

  const [candidateSocket, recruiterSocket] = await Promise.all([
    connectSocket(candidateToken, 'Candidate'),
    connectSocket(recruiterToken, 'Recruiter'),
  ]);
  try {
    await Promise.all([
      authorizeConversation(candidateSocket, conversation.id, 'Candidate'),
      authorizeConversation(recruiterSocket, conversation.id, 'Recruiter'),
    ]);

    const text = `Realtime acceptance ${new Date().toISOString()}`;
    const received = new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error('Recruiter did not receive the Socket.IO message event.')), 8_000);
      recruiterSocket.once('chat:message', (message) => {
        clearTimeout(timer);
        resolve(message);
      });
    });
    const sent = await apiRequest(`/v1/conversations/${conversation.id}/messages`, candidateToken, {
      method: 'POST',
      headers: { 'Idempotency-Key': `realtime-acceptance-${randomUUID()}` },
      body: JSON.stringify({ text }),
    });
    const event = await received;
    const persisted = await apiRequest(`/v1/conversations/${conversation.id}/messages?limit=20`, recruiterToken);
    if (event.text !== text || sent.data.text !== text || !persisted.data.some((message) => message.text === text)) {
      throw new Error('Socket.IO delivery and persisted message history do not match the sent message.');
    }
    process.stdout.write(JSON.stringify({
      candidateConnected: candidateSocket.connected,
      recruiterConnected: recruiterSocket.connected,
      candidateAuthorized: true,
      recruiterAuthorized: true,
      messageDeliveredInRealtime: true,
      messagePersistedInPostgreSQL: true,
    }) + '\n');
  } finally {
    candidateSocket.disconnect();
    recruiterSocket.disconnect();
  }
}

main().catch((error) => {
  process.stderr.write(`Realtime verification failed: ${error instanceof Error ? error.message : 'unknown error'}\n`);
  process.exitCode = 1;
});
