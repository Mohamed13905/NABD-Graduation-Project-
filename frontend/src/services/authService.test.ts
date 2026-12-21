import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { authService, httpAuth } from './authService';
import { fromServerDoctor, fromServerPatient } from './catalogueService';
import { request, settings } from './http';

const me = { id: 'u1', nameEn: 'Mona Ali', nameAr: 'منى علي', email: 'mona@example.com', role: 'patient', patientId: 'p1', doctorId: null, specialtyKeys: [], canUsePhysicalTherapy: false };
const session = (token: string) => ({ accessToken: token, expiresAt: new Date(Date.now() + 15 * 60_000).toISOString(), user: me });
const json = (body: unknown, status = 200) => new Response(body === undefined ? null : JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
const problem = (status: number, code: string) => json({ status, detail: code, code }, status);

/** Answers each call in turn and records what was sent. */
function server(...answers: Response[]) {
  const calls: { url: string; init: RequestInit }[] = [];
  vi.stubGlobal('fetch', vi.fn(async (url: string, init: RequestInit) => { calls.push({ url, init }); return answers.shift() ?? json(undefined, 204); }));
  return calls;
}
const body = (c: { init: RequestInit }) => JSON.parse(c.init.body as string) as Record<string, unknown>;
const auth = (c: { init: RequestInit }) => new Headers(c.init.headers).get('Authorization');

describe('sign-in over HTTP', () => {
  beforeEach(() => { settings.baseUrl = '/api'; });
  afterEach(async () => {
    server();
    await httpAuth.logout();
    vi.unstubAllGlobals();
    settings.baseUrl = '';
  });

  it('keeps the token in memory, sends it, and gets a new one once after a 401', async () => {
    const calls = server(json(session('t1')), problem(401, 'auth.expired'), json(session('t2')), json({ ok: true }));
    expect(await httpAuth.login(' mona@example.com ', 'Secret-pass-1')).toMatchObject({ role: 'Patient', patientId: 'p1', email: 'mona@example.com' });
    expect(body(calls[0])).toEqual({ email: 'mona@example.com', password: 'Secret-pass-1' });
    expect(calls[0].init.credentials).toBe('include');
    expect(localStorage.length + sessionStorage.length).toBe(0);

    expect(await request('/me')).toEqual({ ok: true });
    expect(calls.map((c) => c.url)).toEqual(['/api/auth/login', '/api/me', '/api/auth/refresh', '/api/me']);
    expect([auth(calls[1]), auth(calls[2]), auth(calls[3])]).toEqual(['Bearer t1', null, 'Bearer t2']);
  });

  it('tries the refresh again when another tab rotated the cookie first, and signs out when it fails', async () => {
    server(json(session('t1')));
    await httpAuth.login('mona@example.com', 'x');
    const calls = server(problem(401, 'auth.expired'), problem(409, 'token.already_rotated'), json(session('t2')), json({ ok: true }));
    expect(await request('/me')).toEqual({ ok: true });
    expect(calls.map((c) => c.url)).toEqual(['/api/me', '/api/auth/refresh', '/api/auth/refresh', '/api/me']);

    server(problem(401, 'auth.expired'), problem(401, 'auth.refresh_invalid'));
    await expect(request('/me')).rejects.toMatchObject({ status: 401 });
    // Signed out now: the next call is not even tried with a token.
    const after = server(problem(401, 'auth.missing'));
    await expect(request('/me')).rejects.toMatchObject({ status: 401 });
    expect(auth(after[0])).toBeNull();
  });

  it('confirms the email with the challenge the server gave', async () => {
    const calls = server(json({ challengeId: 'ch-1' }), json(undefined, 204), json(session('t1')));
    await httpAuth.register({ name: ' Mona Ali ', email: 'Mona@Example.com', password: 'Secret-pass-1', gender: 'f', dob: '1990-05-01' });
    expect(body(calls[0])).toEqual({ nameEn: 'Mona Ali', nameAr: 'Mona Ali', email: 'Mona@Example.com', password: 'Secret-pass-1', dateOfBirth: '1990-05-01', gender: 'female' });
    await httpAuth.resendCode('mona@example.com');
    expect(body(calls[1])).toEqual({ challengeId: 'ch-1' });
    await httpAuth.verifyEmail('mona@example.com', '123456');
    expect(body(calls[2])).toEqual({ challengeId: 'ch-1', code: '123456' });
    await expect(httpAuth.verifyEmail('mona@example.com', '123456')).rejects.toThrow('Ask for a new code first.');
  });

  it('resets a password with the code from forgot-password', async () => {
    const calls = server(json({ challengeId: 'ch-2' }), json(undefined, 204));
    await httpAuth.requestReset('mona@example.com');
    await httpAuth.resetPassword('mona@example.com', '654321', 'New-pass-12');
    expect(calls.map((c) => c.url)).toEqual(['/api/auth/forgot-password', '/api/auth/reset-password']);
    expect(body(calls[1])).toEqual({ challengeId: 'ch-2', code: '654321', newPassword: 'New-pass-12' });
  });

  it('restores the session from the refresh cookie after a reload, and reads roles', async () => {
    server(json({ ...session('t1'), user: { ...me, role: 'doctor', patientId: null, doctorId: 'd1', specialtyKeys: ['dermatology'] } }));
    expect(await authService.me()).toMatchObject({ role: 'Doctor', doctorId: 'd1', specialtyKeys: ['dermatology'] });
    server(problem(401, 'auth.refresh_invalid'));
    await httpAuth.logout();
    server(problem(401, 'auth.refresh_invalid'));
    expect(await httpAuth.me()).toBeNull();
  });
});

describe('server shapes', () => {
  it('reads doctors and profiles', () => {
    expect(fromServerDoctor({
      id: 'd1', nameEn: 'Dr A', nameAr: 'د. أ', titleEn: '', titleAr: '', bioEn: '', bioAr: '', years: 5, fee: 300, currency: 'EGP', isActive: true,
      specialtyKeys: ['ent', 'dermatology'], schedules: [{ day: 'monday' }, { day: 'sunday' }, { day: 'monday' }],
    })).toMatchObject({ specialtyKey: 'ent', weekdays: [0, 1], fee: 300 });
    expect(fromServerPatient({
      id: 'p1', nameEn: 'Mona', nameAr: 'منى', dateOfBirth: '1990-05-01', gender: 'female', phone: null, area: null, bloodType: 'A+', allergies: [], chronic: ['Asthma'], insurance: null,
    }, 'mona@example.com')).toEqual({
      id: 'p1', nameEn: 'Mona', nameAr: 'منى', email: 'mona@example.com', phone: '', dob: '1990-05-01', gender: 'f', area: '', bloodType: 'A+', allergies: [], chronic: ['Asthma'], insurance: undefined,
    });
  });
});
