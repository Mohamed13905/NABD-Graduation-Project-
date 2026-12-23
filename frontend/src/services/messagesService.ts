import { api, ApiError, type Attachment, type DirectMessage, type MessageStatus, type ThreadInfo } from '../api';
import { fileKind } from './aiChatService';
import { request, settings, usesServer } from './http';

export interface ThreadKey { patientId: string; doctorId: string }

/**
 * Messages between a patient and a doctor. Patients write to doctors they have a visit with; doctors to their patients.
 * New messages arrive through onMessageCreated in signalrService, and receipts through onReceipt.
 */
export interface MessagesService {
  threads(): Promise<ThreadInfo[]>;
  messages(thread: ThreadKey): Promise<DirectMessage[]>;
  send(thread: ThreadKey, text: string, attachment?: Attachment): Promise<DirectMessage>;
  /** This browser has these messages. Without ids, every message waiting for the signed-in user. */
  markDelivered(ids?: string[]): Promise<void>;
  /** The user has seen the conversation up to and including this message. */
  markRead(lastReadMessageId: string): Promise<void>;
}

export const mockMessages = (role: 'Patient' | 'Doctor'): MessagesService => ({
  threads: async () => (await api.threads()).map((t) => ({
    patientId: t.patientId, doctorId: t.doctorId, lastMessageAt: t.messages.at(-1)?.at, lastMessage: t.messages.at(-1),
    unread: t.messages.filter((m) => m.from !== role && m.status && m.status !== 'read').length,
  })),
  messages: async (thread) => (await api.threads()).find((t) => t.patientId === thread.patientId && t.doctorId === thread.doctorId)?.messages ?? [],
  send: (thread, text, attachment) => api.sendDirect(thread, text, attachment),
  markDelivered: (ids) => api.markDelivered(ids),
  markRead: (id) => api.markRead(id),
});

interface ServerFile { id: string; fileName: string; contentType: string }
interface ServerThread {
  patientId: string; doctorId: string; patientNameEn: string; patientNameAr: string; doctorNameEn: string; doctorNameAr: string;
  lastMessageAt?: string | null; unread: number;
  lastMessage?: { text: string; isFromDoctor: boolean; attachment?: ServerFile | null } | null;
}
interface ServerMessage {
  id: string; patientId: string; doctorId: string; isFromDoctor: boolean; text: string;
  attachment?: ServerFile | null; sentAt: string; status?: MessageStatus | null; deliveredAt?: string | null; readAt?: string | null;
}

const fromServerFile = (f?: ServerFile | null): Attachment | undefined =>
  f ? { id: f.id, name: f.fileName, kind: fileKind(f.contentType), url: `${settings.baseUrl}/files/${f.id}` } : undefined;

/** An API from before receipts sends no status. Its messages then show as delivered until readAt says more, never as nothing. */
export const fromServerMessage = (m: ServerMessage): DirectMessage => ({
  id: m.id, patientId: m.patientId, doctorId: m.doctorId, from: m.isFromDoctor ? 'Doctor' : 'Patient', text: m.text, at: m.sentAt,
  attachment: fromServerFile(m.attachment), status: m.status ?? (m.readAt ? 'read' : 'delivered'), deliveredAt: m.deliveredAt ?? undefined, readAt: m.readAt ?? undefined,
});

/** The server knows which side the caller is on, so it gets only the other person's id. */
const other = (thread: ThreadKey, role: 'Patient' | 'Doctor'): Record<string, string> => (role === 'Doctor' ? { patientId: thread.patientId } : { doctorId: thread.doctorId });

async function upload(to: object, a: Attachment): Promise<string> {
  if (!a.url) throw new ApiError(400, 'The file is no longer available. Attach it again.');
  const form = new FormData();
  form.append('file', await (await fetch(a.url)).blob(), a.name);
  Object.entries(to).forEach(([k, v]) => form.append(k, String(v)));
  return (await request<{ id: string }>('/messages/attachments', { method: 'POST', body: form })).id;
}

/** Built for the signed-in role, which decides whose id the server is sent. */
export const httpMessages = (role: 'Patient' | 'Doctor'): MessagesService => ({
  threads: async () => (await request<ServerThread[]>('/messages/threads')).map((t) => ({
    ...t, lastMessageAt: t.lastMessageAt ?? undefined,
    lastMessage: t.lastMessage ? { from: t.lastMessage.isFromDoctor ? 'Doctor' : 'Patient', text: t.lastMessage.text, attachment: fromServerFile(t.lastMessage.attachment) } : undefined,
  })),
  messages: async (thread) => (await request<ServerMessage[]>(`/messages?${new URLSearchParams(other(thread, role))}`)).map(fromServerMessage),
  send: async (thread, text, attachment) => {
    const to = other(thread, role);
    const attachmentId = attachment ? await upload(to, attachment) : null;
    return fromServerMessage(await request<ServerMessage>('/messages', { method: 'POST', body: JSON.stringify({ ...to, text: text.trim() || null, attachmentId }) }));
  },
  markDelivered: (messageIds) => request('/chat/messages/delivered', { method: 'POST', body: JSON.stringify({ messageIds }) }),
  markRead: (lastReadMessageId) => request('/chat/messages/read', { method: 'POST', body: JSON.stringify({ lastReadMessageId }) }),
});

export const messagesService = (role: 'Patient' | 'Doctor'): MessagesService => (usesServer() ? httpMessages(role) : mockMessages(role));
