import { renderHook, waitFor } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { httpAuth, onSessionEnded } from './authService';
import { httpEmergencies } from './emergencyService';
import { useFileUrl } from './fileService';
import { settings } from './http';

const json = (body: unknown, status = 200) => new Response(body === undefined ? null : JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

function server(...answers: Response[]) {
  const calls: { url: string; init: RequestInit }[] = [];
  vi.stubGlobal('fetch', vi.fn(async (url: string, init: RequestInit) => { calls.push({ url, init }); return answers.shift() ?? json(undefined, 204); }));
  return calls;
}

afterEach(() => { vi.unstubAllGlobals(); vi.restoreAllMocks(); settings.baseUrl = ''; settings.accessToken = () => null; });

describe('emergencies over HTTP', () => {
  it('lists and acknowledges by conversation', async () => {
    settings.baseUrl = '/api';
    const calls = server(json([{
      conversationId: 'c1', specialtyKey: 'ent', specialtyNameEn: 'ENT', specialtyNameAr: 'أنف وأذن', patientId: 'p1', patientNameEn: 'Mona', patientNameAr: 'منى',
      patientPhone: null, warningSigns: [], raisedAt: '2026-12-21T09:00:00Z', escalatedAt: '2026-12-21T09:05:00Z', acknowledgedAt: null,
    }]));
    expect(await httpEmergencies.list()).toEqual([{
      conversationId: 'c1', specialtyKey: 'ent', patientNameEn: 'Mona', patientNameAr: 'منى', raisedAt: '2026-12-21T09:00:00Z', escalatedAt: '2026-12-21T09:05:00Z', acknowledgedAt: undefined,
    }]);
    await httpEmergencies.acknowledge('c1');
    expect(calls.map((c) => `${c.init.method ?? 'GET'} ${c.url}`)).toEqual(['GET /api/emergencies', 'POST /api/emergencies/c1/acknowledge']);
  });
});

describe('chat files', () => {
  it('fetches a server file with the token and frees the copy afterwards', async () => {
    settings.baseUrl = '/api';
    settings.accessToken = () => 'token-1';
    const calls = server(new Response('x', { headers: { 'Content-Type': 'image/png' } }));
    const create = vi.fn(() => 'blob:local-1');
    const revoke = vi.fn();
    vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: create, revokeObjectURL: revoke }));
    const { result, unmount } = renderHook(() => useFileUrl('/api/files/f1'));
    expect(result.current).toBeUndefined();
    await waitFor(() => expect(result.current).toBe('blob:local-1'));
    expect(new Headers(calls[0].init.headers).get('Authorization')).toBe('Bearer token-1');
    unmount();
    expect(revoke).toHaveBeenCalledWith('blob:local-1');
  });

  it('leaves other addresses alone', () => {
    expect(renderHook(() => useFileUrl('blob:demo')).result.current).toBe('blob:demo');
  });
});

describe('shared sign-in cookie', () => {
  it('tells the app when another tab signed in as someone else', async () => {
    settings.baseUrl = '/api';
    const user = (id: string) => ({ id, nameEn: id, nameAr: id, email: `${id}@example.com`, role: 'patient', specialtyKeys: [], canUsePhysicalTherapy: false });
    const session = (id: string) => json({ accessToken: id, expiresAt: new Date(Date.now() + 15 * 60_000).toISOString(), user: user(id) });
    server(session('u1'));
    await httpAuth.login('u1@example.com', 'x');
    const ended = vi.fn();
    const stop = onSessionEnded(ended);
    server(json(undefined, 401), session('u2'), json({ ok: true }));
    const { request } = await import('./http');
    await request('/me');
    expect(ended).toHaveBeenCalledTimes(1);
    expect(await httpAuth.me()).toMatchObject({ id: 'u2' });
    stop();
    server();
    await httpAuth.logout();
  });
});
