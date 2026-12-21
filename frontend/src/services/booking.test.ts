import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { resetStore } from '../api/mock/store';
import { api } from '../api';
import { DEMO_PASSWORD } from '../api/mock/seed';
import { bookingService, fromServerAppointment, httpBooking, paymentStatus } from './bookingService';
import { settings } from './http';
import { fromServerTickets, httpQueue, queueService } from './queueService';

const json = (body: unknown, status = 200) => new Response(body === undefined ? null : JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

function server(...answers: Response[]) {
  const calls: { url: string; init: RequestInit }[] = [];
  vi.stubGlobal('fetch', vi.fn(async (url: string, init: RequestInit) => { calls.push({ url, init }); return answers.shift() ?? json(undefined, 204); }));
  return calls;
}
const sent = (c: { url: string; init: RequestInit }) => `${c.init.method ?? 'GET'} ${c.url}${c.init.body ? ` ${String(c.init.body)}` : ''}`;

type AppointmentStatus = Parameters<typeof fromServerAppointment>[0]['status'];
type TicketStatus = Parameters<typeof fromServerTickets>[0][number]['status'];

const appointment = (status: AppointmentStatus, extra = {}) => ({
  id: 'a1', patientId: 'p1', patientNameEn: 'Mona', patientNameAr: 'منى', doctorId: 'd1', doctorNameEn: 'Dr', doctorNameAr: 'د', specialtyKey: 'ent',
  branchId: 'b1', branchNameEn: 'Main', branchNameAr: 'الرئيسي', startsAt: '2026-12-22T08:00:00Z', endsAt: '2026-12-22T08:20:00Z', status, fee: 0, currency: 'EGP',
  holdExpiresAt: null, conversationId: null, ...extra,
});

describe('booking over HTTP', () => {
  beforeEach(() => { settings.baseUrl = '/api'; });
  afterEach(() => { vi.unstubAllGlobals(); settings.baseUrl = ''; });

  it('holds a time at a branch, then confirms a free visit at checkout', async () => {
    const calls = server(
      json(['2026-12-22']),
      json([{ startsAt: '2026-12-22T08:00:00Z', endsAt: '2026-12-22T08:20:00Z', branchId: 'b1', available: true }]),
      json(appointment('held', { holdExpiresAt: '2026-12-21T10:10:00Z' })),
      json({ paymentId: null, checkoutUrl: null, appointmentStatus: 'confirmed' }),
    );
    expect(await httpBooking.dates('d1', 'b1')).toEqual(['2026-12-22']);
    expect(await httpBooking.slots('d1', '2026-12-22', 'b1')).toEqual([{ startsAt: '2026-12-22T08:00:00Z', branchId: 'b1', available: true }]);
    expect(await httpBooking.hold({ doctorId: 'd1', specialtyKey: 'ent', branchId: 'b1', startsAt: '2026-12-22T08:00:00Z' })).toMatchObject({ status: 'Held', holdExpiresAt: '2026-12-21T10:10:00Z' });
    expect(await httpBooking.checkout('a1', 'card')).toEqual({ confirmed: true, paymentId: undefined, checkoutUrl: undefined });
    expect(calls.map(sent)).toEqual([
      'GET /api/doctors/d1/dates?branchId=b1',
      'GET /api/doctors/d1/slots?branchId=b1&date=2026-12-22',
      'POST /api/appointments/hold {"doctorId":"d1","specialtyKey":"ent","branchId":"b1","startsAt":"2026-12-22T08:00:00Z","conversationId":null}',
      'POST /api/payments/checkout {"appointmentId":"a1","method":"card"}',
    ]);
  });

  it('lists bookings without holds, and reads statuses', async () => {
    server(json([appointment('held'), appointment('expired'), { ...appointment('completed'), id: 'a2' }, { ...appointment('no_show'), id: 'a3', startsAt: '2026-12-20T08:00:00Z' }]));
    expect((await httpBooking.mine()).map((a) => [a.id, a.status])).toEqual([['a3', 'NoShow'], ['a2', 'Attended']]);
  });

  it('moves a visit at its own branch and cancels it', async () => {
    const calls = server(json(appointment('confirmed')), json(appointment('cancelled')));
    const booked = fromServerAppointment(appointment('confirmed'));
    await httpBooking.reschedule(booked, '2026-12-23T08:00:00Z');
    expect((await httpBooking.cancel('a1')).status).toBe('Cancelled');
    expect(calls.map(sent)).toEqual([
      'POST /api/appointments/a1/reschedule {"branchId":"b1","startsAt":"2026-12-23T08:00:00Z"}',
      'POST /api/appointments/a1/cancel {"reason":null}',
    ]);
  });

  it('only calls a payment paid when it confirmed the visit', () => {
    const p = { id: 'x', appointmentId: 'a1', amount: 300, method: 'card' as const, needsRefund: false };
    expect(paymentStatus({ ...p, status: 'pending', appointmentStatus: 'held' })).toBe('Pending');
    expect(paymentStatus({ ...p, status: 'paid', appointmentStatus: 'confirmed' })).toBe('Paid');
    expect(paymentStatus({ ...p, status: 'paid', appointmentStatus: 'expired', needsRefund: true })).toBe('Refund');
    expect(paymentStatus({ ...p, status: 'failed', appointmentStatus: 'held' })).toBe('Failed');
  });
});

describe('queue over HTTP', () => {
  beforeEach(() => { settings.baseUrl = '/api'; });
  afterEach(() => { vi.unstubAllGlobals(); settings.baseUrl = ''; });

  it('checks in, then shows the open ticket', async () => {
    const calls = server(json('t1'));
    await httpQueue.checkIn('a1');
    expect(calls.map(sent)).toEqual(['POST /api/queue/check-in {"appointmentId":"a1"}']);
    const ticket = (number: number, status: TicketStatus) => ({ id: `t${number}`, number, status, ahead: 2, servingNumber: 3, appointmentId: 'a1', doctorId: 'd1', doctorNameEn: '', doctorNameAr: '' });
    expect(fromServerTickets([ticket(1, 'done'), ticket(5, 'waiting')])).toMatchObject({ me: { number: 5, status: 'Waiting', doctorId: 'd1' }, ahead: 2, serving: 3 });
    expect(fromServerTickets([])).toBeNull();
  });

  it('calls the next patient and finishes the one inside', async () => {
    const entry = (id: string, status: string) => ({ id, number: 1, status, appointmentId: 'a1', startsAt: '', branchId: 'b1', patientId: 'p1', patientNameEn: 'Mona', patientNameAr: 'منى' });
    const calls = server(json(undefined, 204), json([entry('t1', 'done'), entry('t2', 'in_consultation')]), json(undefined, 204));
    await httpQueue.callNext();
    await httpQueue.finishCurrent();
    expect(calls.map(sent)).toEqual(['POST /api/queue/next {"doctorId":null}', 'GET /api/queue', 'POST /api/queue/t2/finish {}']);
  });
});

describe('demo data', () => {
  afterEach(() => { resetStore(); sessionStorage.clear(); });

  it('checks a patient in once for a visit today', async () => {
    resetStore();
    await api.login('patient@nabd.test', DEMO_PASSWORD);
    const doctor = (await api.doctors())[0];
    const date = (await bookingService.dates(doctor.id))[0];
    const free = (await bookingService.slots(doctor.id, date)).find((s) => s.available)!;
    const held = await bookingService.hold({ doctorId: doctor.id, specialtyKey: doctor.specialtyKey, branchId: (await api.branches())[0].id, startsAt: free.startsAt });
    const { paymentId } = await bookingService.checkout(held.id, 'card');
    await api.simulateWebhook(paymentId!, true);
    const booked = (await bookingService.mine()).find((a) => a.id === held.id)!;
    expect(booked.status).toBe('Confirmed');
    if (new Date(booked.startsAt).toDateString() !== new Date().toDateString()) {
      await expect(queueService.checkIn(booked.id)).rejects.toThrow('This appointment is not today.');
    }
  });
});
