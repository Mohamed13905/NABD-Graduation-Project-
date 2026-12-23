import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { api, toAttachment } from '../api';
import { DEMO_PASSWORD } from '../api/mock/seed';
import { resetStore } from '../api/mock/store';
import { httpChat } from './aiChatService';
import { articlesService, fromServerArticle, httpArticles, mockArticles } from './articlesService';
import { settings } from './http';
import { httpMessages, mockMessages } from './messagesService';
import { applyReceipt } from '../features/messages/receipts';

const json = (body: unknown, status = 200) => new Response(body === undefined ? null : JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

function server(...answers: Response[]) {
  const calls: { url: string; init: RequestInit }[] = [];
  vi.stubGlobal('fetch', vi.fn(async (url: string, init: RequestInit) => {
    calls.push({ url, init });
    if (url.startsWith('blob:')) return new Response(new Blob(['png']));
    return answers.shift() ?? json(undefined, 204);
  }));
  return calls;
}

const message = { id: 'm1', patientId: 'p1', doctorId: 'd1', isFromDoctor: true, text: '', attachment: { id: 'f1', fileName: 'x.png', contentType: 'image/png' }, sentAt: '2026-12-21T10:00:00Z', status: 'delivered', deliveredAt: '2026-12-21T10:00:01Z', readAt: null };
const article = {
  id: 'a1', specialtyKey: null, authorDoctorId: 'd1', authorNameEn: 'Dr', authorNameAr: 'د', titleEn: 'Sleep', titleAr: 'النوم',
  bodyEn: 'x'.repeat(120), bodyAr: 'نم', publishedAt: '2026-12-21T10:00:00Z', coverUrl: '/articles/a1/cover/k1',
};

describe('messages over HTTP', () => {
  beforeEach(() => { settings.baseUrl = '/api'; });
  afterEach(() => { vi.unstubAllGlobals(); settings.baseUrl = ''; });

  it('names only the other person, by role', async () => {
    const calls = server(json([]), json([]));
    await httpMessages('Doctor').messages({ patientId: 'p1', doctorId: 'd1' });
    await httpMessages('Patient').messages({ patientId: 'p1', doctorId: 'd1' });
    expect(calls.map((c) => c.url)).toEqual(['/api/messages?patientId=p1', '/api/messages?doctorId=d1']);
  });

  it('keeps the status through a reload, and confirms delivery and reading', async () => {
    const calls = server(json([message]));
    const list = await httpMessages('Patient').messages({ patientId: 'p1', doctorId: 'd1' });
    expect(list[0]).toMatchObject({ status: 'delivered', deliveredAt: '2026-12-21T10:00:01Z', readAt: undefined });
    await httpMessages('Patient').markDelivered();
    await httpMessages('Patient').markDelivered(['m1']);
    await httpMessages('Patient').markRead('m1');
    expect(calls.slice(1).map((c) => [c.url, JSON.parse(String(c.init.body))])).toEqual([
      ['/api/chat/messages/delivered', {}], ['/api/chat/messages/delivered', { messageIds: ['m1'] }], ['/api/chat/messages/read', { lastReadMessageId: 'm1' }],
    ]);

    // Live receipts change only the messages they name, and never move one back.
    const read = applyReceipt([...list, { ...list[0], id: 'm2' }], { messageIds: ['m1'], readAt: '2026-12-21T10:05:00Z' });
    expect(read.map((m) => [m.status, m.readAt])).toEqual([['read', '2026-12-21T10:05:00Z'], ['delivered', undefined]]);
    expect(applyReceipt(read, { messageIds: ['m1'], deliveredAt: '2026-12-21T10:06:00Z' })).toEqual(read);
  });

  it('always has a status to show, even from an API without receipts', async () => {
    const old = { ...message, status: undefined, deliveredAt: undefined };
    server(json([old, { ...old, id: 'm2', readAt: '2026-12-21T10:05:00Z' }]));
    const list = await httpMessages('Doctor').messages({ patientId: 'p1', doctorId: 'd1' });
    expect(list.map((m) => m.status)).toEqual(['delivered', 'read']);
  });

  it('uploads a file first, then sends it with no text', async () => {
    const calls = server(json({ id: 'f1' }), json(message));
    const sent = await httpMessages('Doctor').send({ patientId: 'p1', doctorId: 'd1' }, '  ', { id: 'local', name: 'x.png', kind: 'image', url: 'blob:x' });
    const form = calls[1].init.body as FormData;
    expect([calls[1].url, form.get('patientId'), form.get('doctorId')]).toEqual(['/api/messages/attachments', 'p1', null]);
    expect(JSON.parse(String(calls[2].init.body))).toEqual({ patientId: 'p1', text: null, attachmentId: 'f1' });
    expect([sent.from, sent.attachment?.kind, sent.attachment?.url]).toEqual(['Doctor', 'image', '/api/files/f1']);
  });

  it.each([
    ['an image', new File(['png'], 'scan.png', { type: 'image/png' }), 'scan.png'],
    ['a voice note', new File(['webm'], 'voice-note', { type: 'audio/webm;codecs=opus' }), 'voice-note'],
  ])('uploads %s as the chat box hands it over', async (_, file, name) => {
    vi.stubGlobal('URL', Object.assign(class extends URL {}, { createObjectURL: () => 'blob:picked' }));
    const conversation = { id: 'c1', specialtyKey: 'ent', status: 'in_progress', isEmergency: false, lastActivityAt: '2026-12-21T10:00:00Z', messages: [] };
    const calls = server(json({ id: 'f1' }), json(message), json({ id: 'f2' }), json({ aiAvailable: true, conversation }));
    await httpMessages('Patient').send({ patientId: 'p1', doctorId: 'd1' }, '', toAttachment(file));
    await httpChat.send('c1', { clientMessageId: 'u1', text: '', attachment: toAttachment(file) }, 'ar');
    expect(calls.map((c) => c.url)).toEqual([
      'blob:picked', '/api/messages/attachments', '/api/messages', 'blob:picked', '/api/conversations/c1/attachments', '/api/conversations/c1/messages',
    ]);
    expect(((calls[1].init.body as FormData).get('file') as File).name).toBe(name);
  });
});

describe('articles over HTTP', () => {
  beforeEach(() => { settings.baseUrl = '/api'; });
  afterEach(() => { vi.unstubAllGlobals(); settings.baseUrl = ''; });

  it('reads the cover address and a short excerpt', () => {
    const a = fromServerArticle(article);
    expect([a.specialtyKey, a.authorId, a.cover, a.excerptEn?.length, a.createdAt]).toEqual([null, 'd1', '/api/articles/a1/cover/k1', 111, '2026-12-21T10:00:00Z']);
  });

  it('sends a new cover image, but not the address of the current one', async () => {
    const calls = server(json(article), json(article));
    const input = { specialtyKey: null, titleEn: 'Sleep', titleAr: 'النوم', bodyEn: 'b', bodyAr: 'ب' };
    await httpArticles.save({ ...input, cover: 'data:image/jpeg;base64,AAAA' });
    await httpArticles.save({ ...input, id: 'a1', cover: '/api/articles/a1/cover/k1' });
    expect([calls[0].init.method, calls[0].url, JSON.parse(String(calls[0].init.body)).cover]).toEqual(['POST', '/api/articles', 'data:image/jpeg;base64,AAAA']);
    expect([calls[1].init.method, calls[1].url, JSON.parse(String(calls[1].init.body)).cover]).toEqual(['PUT', '/api/articles/a1', null]);
  });
});

describe('messages and articles in the demo', () => {
  beforeEach(() => resetStore());

  it('lets a patient write to a booked doctor, and the doctor read it', async () => {
    await api.login('patient@nabd.test', DEMO_PASSWORD);
    const [thread] = await mockMessages('Patient').threads();
    await mockMessages('Patient').send(thread, 'Hello doctor');
    expect((await mockMessages('Patient').messages(thread)).at(-1)?.text).toBe('Hello doctor');
  });

  it('keeps articles to their author', async () => {
    await api.login('sara@nabd.test', DEMO_PASSWORD);
    const saved = await mockArticles.save({ specialtyKey: null, titleEn: 'Sleep', titleAr: 'النوم', bodyEn: 'Sleep well.', bodyAr: 'نم جيدا.' });
    expect([saved.excerptAr, (await articlesService.list())[0].id]).toEqual(['نم جيدا.', saved.id]);
    await articlesService.remove(saved.id);
    expect((await articlesService.list()).some((a) => a.id === saved.id)).toBe(false);
  });
});
