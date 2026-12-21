import { afterEach, describe, expect, it, vi } from 'vitest';
import { api } from '../api';
import { MOCK_OTP } from '../api/mock';
import { DEMO_PASSWORD } from '../api/mock/seed';
import { resetStore } from '../api/mock/store';
import { httpChat, mockChat } from './aiChatService';
import { settings } from './http';
import { onConversationStatusChanged } from './signalrService';

const server = {
  id: 'c1', specialtyKey: 'ent', specialtyNameEn: 'ENT', specialtyNameAr: '', language: 'ar', status: 'in_progress', isEmergency: false, hasAssessment: false,
  lastActivityAt: '2026-12-21T09:01:00Z', endedAt: null, responseForPatient: null,
  messages: [
    { id: 'm1', clientMessageId: null, role: 'patient', kind: 'text', text: 'ألم في الأذن', attachment: null, sentAt: '2026-12-21T09:00:00Z' },
    { id: 'm2', clientMessageId: null, role: 'system', kind: 'emergency_guidance', text: 'اتصل بـ 123', attachment: null, sentAt: '2026-12-21T09:01:00Z' },
  ],
};

describe('AI chat over HTTP', () => {
  afterEach(() => { vi.unstubAllGlobals(); settings.baseUrl = ''; settings.accessToken = () => null; });

  function stub(reply: unknown, status = 200) {
    settings.baseUrl = 'https://api.test/api';
    settings.accessToken = () => 'token-1';
    const fetch = vi.fn(async () => new Response(JSON.stringify(reply), { status, headers: { 'Content-Type': 'application/json' } }));
    vi.stubGlobal('fetch', fetch);
    return fetch;
  }
  const call = (f: ReturnType<typeof stub>, i = 0) => {
    const [url, init] = f.mock.calls[i] as unknown as [string, RequestInit];
    return { url, method: init.method ?? 'GET', body: init.body ? JSON.parse(init.body as string) as unknown : undefined, auth: new Headers(init.headers).get('Authorization') };
  };

  it('starts a conversation locked to one specialty', async () => {
    const f = stub(server);
    const c = await httpChat.start('ent', 'ar');
    expect(call(f)).toEqual({ url: 'https://api.test/api/conversations', method: 'POST', body: { specialtyKey: 'ent', language: 'ar' }, auth: 'Bearer token-1' });
    expect(c).toMatchObject({ id: 'c1', specialtyKey: 'ent', status: 'in_progress', title: 'ألم في الأذن' });
    expect(c.messages.map((m) => [m.role, m.kind])).toEqual([['patient', 'message'], ['assistant', 'emergency']]);
  });

  it('sends a message with its own id, and keeps it for a retry', async () => {
    const f = stub({ aiAvailable: false, conversation: server });
    const r = await httpChat.send('c1', { clientMessageId: 'u1', text: 'hello' }, 'ar');
    expect(call(f)).toMatchObject({ url: 'https://api.test/api/conversations/c1/messages', method: 'POST', body: { clientMessageId: 'u1', text: 'hello', attachmentId: null } });
    expect(r).toMatchObject({ aiAvailable: false, retry: { clientMessageId: 'u1', text: 'hello' } });
  });

  it('ends a conversation for doctor review', async () => {
    const f = stub({ ...server, status: 'pending_doctor_review', endedAt: '2026-12-21T09:05:00Z' });
    const c = await httpChat.end('c1', 'ar');
    expect(call(f)).toMatchObject({ url: 'https://api.test/api/conversations/c1/end', method: 'POST' });
    expect(c).toMatchObject({ status: 'pending_doctor_review', endedAt: '2026-12-21T09:05:00Z' });
  });

  it('shows the server’s reason when a call fails', async () => {
    stub({ title: 'Conflict', detail: 'This conversation has ended. Start a new one.' }, 409);
    await expect(httpChat.send('c1', { clientMessageId: 'u2', text: 'x' }, 'ar')).rejects.toMatchObject({ status: 409, message: 'This conversation has ended. Start a new one.' });
  });
});

describe('AI chat on demo data', () => {
  it('keeps each conversation, specialty and patient apart, and keeps ended chats', async () => {
    await resetStore();
    await api.login('patient@nabd.test', DEMO_PASSWORD);
    const skin = await mockChat.start('dermatology', 'en');
    const ear = await mockChat.start('ent', 'en');
    await mockChat.send(skin.id, { clientMessageId: 'a', text: 'itchy rash' }, 'en');
    expect((await mockChat.get(ear.id)).messages.some((m) => m.text === 'itchy rash')).toBe(false);
    const ended = await mockChat.end(skin.id, 'en');
    expect(ended).toMatchObject({ status: 'pending_doctor_review', specialtyKey: 'dermatology' });
    expect(ended.endedAt).toBeTruthy();
    await expect(mockChat.send(skin.id, { clientMessageId: 'b', text: 'more' }, 'en')).rejects.toThrow('ended');
    expect((await mockChat.list()).map((c) => c.id)).toEqual(expect.arrayContaining([skin.id, ear.id]));

    await api.register({ name: 'Other Patient', email: 'other@nabd.test', password: 'Abcdef12', gender: 'f', dob: '2000-01-01' });
    await api.verifyOtp('other@nabd.test', MOCK_OTP);
    const theirs = (await mockChat.list()).map((c) => c.id);
    expect(theirs).not.toContain(skin.id);
    await expect(mockChat.get(skin.id)).rejects.toThrow();
  });
});

describe('live updates', () => {
  it('stops listening when the last listener leaves', async () => {
    await resetStore();
    const seen = vi.fn();
    const stop = onConversationStatusChanged(seen);
    await api.login('patient@nabd.test', DEMO_PASSWORD);
    await mockChat.start('ent', 'en');
    expect(seen).toHaveBeenCalled();
    stop();
    seen.mockClear();
    await mockChat.start('ent', 'en');
    expect(seen).not.toHaveBeenCalled();
  });
});
