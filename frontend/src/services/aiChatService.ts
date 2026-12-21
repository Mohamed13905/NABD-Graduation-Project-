import { api } from '../api';
import { ApiError } from '../api/types';
import type { Attachment, Conversation, ConversationStatus, ConversationSummary, Lang, TriageMessage } from '../api/types';
import { request, settings, usesServer } from './http';

export interface Outgoing {
  /** New for each message. Sending again with the same id retries without a duplicate. */
  clientMessageId: string;
  text: string;
  attachment?: Attachment;
  /** Set after the attachment was uploaded once, so a retry does not upload it again. */
  attachmentId?: string;
}

export interface SendResult {
  /** False when the message was saved but the AI did not answer. Retry with the same message. */
  aiAvailable: boolean;
  conversation: Conversation;
  retry: Outgoing;
}

/** Every AI chat call the patient screens make. Nothing else talks to the chat endpoints. */
export interface AiChatService {
  list(): Promise<ConversationSummary[]>;
  get(conversationId: string): Promise<Conversation>;
  /** The specialty is fixed for the whole conversation. */
  start(specialtyKey: string, lang: Lang): Promise<Conversation>;
  send(conversationId: string, message: Outgoing, lang: Lang): Promise<SendResult>;
  /** Ends the chat and sends it for doctor review. It stays in the patient's history. */
  end(conversationId: string, lang: Lang): Promise<Conversation>;
}

const summary = (c: Conversation): ConversationSummary => ({
  id: c.id, specialtyKey: c.specialtyKey, status: c.status, isEmergency: c.isEmergency, createdAt: c.createdAt, lastActivityAt: c.lastActivityAt, endedAt: c.endedAt, title: c.title,
});

/** The demo data in the browser. */
export const mockChat: AiChatService = {
  list: async () => (await api.conversations()).map(summary),
  get: (id) => api.conversation(id),
  start: (key, lang) => api.startConversation(key, lang),
  send: async (id, m, lang) => ({ aiAvailable: true, conversation: await api.sendMessage(id, m.text, lang, m.attachment), retry: m }),
  end: async (id, lang) => { await api.submitConversation(id, lang); return api.conversation(id); },
};

// ---- The backend, as described in docs/contracts/api.md ----

export interface ServerMessage {
  id: string;
  role: 'patient' | 'assistant' | 'system';
  kind: 'text' | 'question' | 'assessment' | 'out_of_scope' | 'no_knowledge' | 'emergency_guidance';
  text?: string | null;
  attachment?: { id: string; fileName: string; contentType: string } | null;
  sentAt: string;
}

export interface ServerConversation {
  id: string;
  specialtyKey: string;
  status: ConversationStatus;
  isEmergency: boolean;
  lastActivityAt: string;
  endedAt?: string | null;
  responseForPatient?: string | null;
  messages?: ServerMessage[];
}

const kindOf = (m: ServerMessage): TriageMessage['kind'] =>
  m.kind === 'emergency_guidance' ? 'emergency' : m.role === 'patient' ? 'message' : m.kind === 'question' ? 'question' : 'notice';

export const fileKind = (type: string): Attachment['kind'] =>
  type.startsWith('image/') ? 'image' : type.startsWith('audio/') ? 'voice' : type.startsWith('video/') ? 'video' : 'file';

/** Turns the server's messages into the app's. System messages show as the assistant's. */
export const fromServerMessages = (list: ServerMessage[] = []): TriageMessage[] => list.map((m) => ({
    id: m.id, role: m.role === 'patient' ? 'patient' : 'assistant', kind: kindOf(m), text: m.text ?? '', at: m.sentAt,
    attachment: m.attachment ? { id: m.attachment.id, name: m.attachment.fileName, kind: fileKind(m.attachment.contentType), url: `${settings.baseUrl}/files/${m.attachment.id}` } : undefined,
}));

export function fromServer(c: ServerConversation): Conversation {
  const messages = fromServerMessages(c.messages);
  return {
    id: c.id, specialtyKey: c.specialtyKey, status: c.status, isEmergency: c.isEmergency, lastActivityAt: c.lastActivityAt,
    createdAt: messages[0]?.at ?? c.lastActivityAt, endedAt: c.endedAt ?? undefined, responseForPatient: c.responseForPatient ?? undefined,
    title: messages.find((m) => m.role === 'patient' && m.text)?.text, messages,
  };
}

async function upload(conversationId: string, a: Attachment): Promise<string> {
  if (!a.url) throw new ApiError(400, 'The file is no longer available. Attach it again.');
  const form = new FormData();
  form.append('file', await (await fetch(a.url)).blob(), a.name);
  return (await request<{ id: string }>(`/conversations/${conversationId}/attachments`, { method: 'POST', body: form })).id;
}

export const httpChat: AiChatService = {
  list: async () => (await request<ServerConversation[]>('/conversations')).map((c) => summary(fromServer(c))),
  get: async (id) => fromServer(await request<ServerConversation>(`/conversations/${id}`)),
  start: async (specialtyKey, language) => fromServer(await request<ServerConversation>('/conversations', { method: 'POST', body: JSON.stringify({ specialtyKey, language }) })),
  send: async (id, m) => {
    const attachmentId = m.attachmentId ?? (m.attachment ? await upload(id, m.attachment) : undefined);
    const body = { clientMessageId: m.clientMessageId, text: m.text || null, attachmentId: attachmentId ?? null };
    const r = await request<{ aiAvailable: boolean; conversation: ServerConversation }>(`/conversations/${id}/messages`, { method: 'POST', body: JSON.stringify(body) });
    return { aiAvailable: r.aiAvailable, conversation: fromServer(r.conversation), retry: { ...m, attachmentId } };
  },
  end: async (id) => fromServer(await request<ServerConversation>(`/conversations/${id}/end`, { method: 'POST' })),
};

/** The backend when VITE_API_BASE_URL is set, otherwise the demo data. */
export const aiChatService: AiChatService = {
  list: () => (usesServer() ? httpChat : mockChat).list(),
  get: (id) => (usesServer() ? httpChat : mockChat).get(id),
  start: (key, lang) => (usesServer() ? httpChat : mockChat).start(key, lang),
  send: (id, m, lang) => (usesServer() ? httpChat : mockChat).send(id, m, lang),
  end: (id, lang) => (usesServer() ? httpChat : mockChat).end(id, lang),
};
