import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { api } from '../api';
import { DEMO_PASSWORD } from '../api/mock/seed';
import { resetStore } from '../api/mock/store';
import { settings } from './http';
import { fromServerSession, httpPhysio, mockPhysio } from './physioService';

const json = (body: unknown, status = 200) => new Response(body === undefined ? null : JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

function server(...answers: Response[]) {
  const calls: { url: string; init: RequestInit }[] = [];
  vi.stubGlobal('fetch', vi.fn(async (url: string, init: RequestInit) => { calls.push({ url, init }); return answers.shift() ?? json(undefined, 204); }));
  return calls;
}

const session = {
  id: 's1', patientId: 'p1', prescriptionId: 'e1', exerciseKey: 'squat', engine: 'manual', completedAt: '2026-12-21T10:00:00Z',
  setsDone: 3, repsDone: 30, painLevel: 2, formScore: null, measurementCount: 0, confirmedAt: null, doctorComment: null,
};

describe('physiotherapy over HTTP', () => {
  beforeEach(() => { settings.baseUrl = '/api'; });
  afterEach(() => { vi.unstubAllGlobals(); settings.baseUrl = ''; });

  it('logs a session by hand and reads it back without empty values', async () => {
    const calls = server(json(session));
    const s = await httpPhysio.log({ prescriptionId: 'e1', setsDone: 3, repsDone: 30, painLevel: 2 });
    expect(calls[0].url).toBe('/api/physio/sessions');
    expect(JSON.parse(String(calls[0].init.body))).toEqual({ prescriptionId: 'e1', setsDone: 3, repsDone: 30, painLevel: 2, engine: 'manual' });
    expect(s).toEqual({ id: 's1', patientId: 'p1', prescriptionId: 'e1', exerciseKey: 'squat', completedAt: '2026-12-21T10:00:00Z', setsDone: 3, repsDone: 30, painLevel: 2, formScore: undefined, confirmedAt: undefined, doctorComment: undefined });
  });

  it('gives the therapist both lists and sends a review with an empty comment as none', async () => {
    const calls = server(json([{ id: 'e1', patientId: 'p1', doctorId: 'd1', exerciseKey: 'squat', sets: 3, reps: 10, createdAt: '2026-12-21T09:00:00Z' }]), json([session]), json({}));
    const data = await httpPhysio.therapist();
    expect([data.prescriptions[0].exerciseKey, data.sessions[0].id]).toEqual(['squat', 's1']);
    await httpPhysio.confirm('s1', '  ');
    expect([calls[2].url, JSON.parse(String(calls[2].init.body))]).toEqual(['/api/physio/sessions/s1/confirm', { comment: null }]);
  });

  it('asks the server whether the patient may open it', async () => {
    server(json({ canUsePhysicalTherapy: true }));
    expect(await httpPhysio.access()).toBe(true);
  });

  it('keeps the form score of a tracked session', () => {
    expect(fromServerSession({ ...session, formScore: 50 }).formScore).toBe(50);
  });
});

describe('physiotherapy in the demo data', () => {
  afterEach(() => resetStore());

  it('lets the therapist assign an exercise, the patient log it and the therapist confirm it', async () => {
    resetStore();
    // A paid visit with the therapist opens it for both.
    await api.login('patient@nabd.test', DEMO_PASSWORD);
    const date = (await api.doctorDates('d6'))[0];
    const held = await api.hold('d6', 'b1', (await api.slots('d6', date)).find((x) => x.available)!.startsAt);
    await api.simulateWebhook((await api.checkout(held.id, 'card')).id, true);

    await api.login('mariam@nabd.test', DEMO_PASSWORD);
    await mockPhysio.prescribe('p1', 'shoulder_raise', 4, 8);

    await api.login('patient@nabd.test', DEMO_PASSWORD);
    const mine = await mockPhysio.myExercises();
    const raise = mine.filter((e) => e.exerciseKey === 'shoulder_raise');
    expect(raise.map((e) => [e.sets, e.reps])).toEqual([[4, 8]]);
    await expect(mockPhysio.log({ prescriptionId: raise[0].id, setsDone: 4, repsDone: 32, painLevel: 11 })).rejects.toThrow('Pain must be from 0 to 10.');
    const logged = await mockPhysio.log({ prescriptionId: raise[0].id, setsDone: 4, repsDone: 32, painLevel: 3 });

    await api.login('mariam@nabd.test', DEMO_PASSWORD);
    await mockPhysio.confirm(logged.id, 'Keep the elbow straight.');
    await expect(mockPhysio.confirm(logged.id)).rejects.toThrow('already reviewed');

    await api.login('patient@nabd.test', DEMO_PASSWORD);
    expect((await mockPhysio.mySessions()).find((s) => s.id === logged.id)).toMatchObject({ painLevel: 3, doctorComment: 'Keep the elbow straight.' });
    expect((await api.notifications())[0].kind).toBe('physio_updated');
  });
});
