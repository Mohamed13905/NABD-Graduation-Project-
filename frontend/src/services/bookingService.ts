import { api, type Appointment, type AppointmentStatus, type Payment, type PaymentMethod, type Slot } from '../api';
import { request, usesServer } from './http';

/** What happened after "Pay": a free visit is confirmed at once, a paid one goes to the payment page. */
export interface CheckoutResult {
  confirmed: boolean;
  paymentId?: string;
  /** Paymob's hosted page. Empty in demo mode, where /checkout/:id stands in for it. */
  checkoutUrl?: string;
}

export type PaymentWithAppointment = Payment & { appointment: Appointment };

/** Every booking and payment call the screens make. */
export interface BookingService {
  /** Days with free times, optionally at one branch. */
  dates(doctorId: string, branchId?: string): Promise<string[]>;
  slots(doctorId: string, date: string, branchId?: string): Promise<Slot[]>;
  /** Holds a time for 10 minutes. `conversationId` answers a doctor's appointment request. */
  hold(input: { doctorId: string; specialtyKey: string; branchId: string; startsAt: string; conversationId?: string }): Promise<Appointment>;
  paymentMethods(): Promise<PaymentMethod[]>;
  checkout(appointmentId: string, method: PaymentMethod): Promise<CheckoutResult>;
  payment(paymentId: string): Promise<PaymentWithAppointment>;
  /** The patient's own bookings, without unpaid or expired holds. */
  mine(): Promise<Appointment[]>;
  /** Doctors get their own, admins every doctor's. Dates are YYYY-MM-DD. */
  staffList(from: string, to: string): Promise<Appointment[]>;
  reschedule(a: Appointment, startsAt: string): Promise<Appointment>;
  cancel(appointmentId: string): Promise<Appointment>;
}

const mockBooking: BookingService = {
  dates: (doctorId) => api.doctorDates(doctorId),
  slots: (doctorId, date) => api.slots(doctorId, date),
  hold: (x) => api.hold(x.doctorId, x.branchId, x.startsAt, x.conversationId),
  paymentMethods: () => api.paymentMethods(),
  checkout: async (id, method) => ({ confirmed: false, paymentId: (await api.checkout(id, method)).id }),
  payment: (id) => api.payment(id),
  mine: () => api.myAppointments(),
  staffList: async (from, to) => {
    const me = await api.me();
    return me?.role === 'Doctor' ? api.doctorAppointments() : api.adminAppointments(from, to);
  },
  reschedule: (a, at) => api.reschedule(a.id, at),
  cancel: (id) => api.cancelAppointment(id),
};

// ---- The backend. See docs/contracts/api.md ----

type ServerStatus = 'held' | 'confirmed' | 'completed' | 'no_show' | 'cancelled' | 'expired';

interface ServerAppointment {
  id: string; patientId: string; patientNameEn: string; patientNameAr: string; doctorId: string; specialtyKey: string; branchId: string;
  startsAt: string; status: ServerStatus; fee: number; currency: string; holdExpiresAt?: string | null; conversationId?: string | null;
}

const STATUS: Record<Exclude<ServerStatus, 'expired'>, AppointmentStatus> = {
  held: 'Held', confirmed: 'Confirmed', completed: 'Attended', no_show: 'NoShow', cancelled: 'Cancelled',
};

/** An expired hold was never a booking, so lists leave it out. It reads as cancelled if asked for alone. */
export const fromServerAppointment = (a: ServerAppointment): Appointment => ({
  id: a.id, patientId: a.patientId, patientNameEn: a.patientNameEn, patientNameAr: a.patientNameAr, doctorId: a.doctorId, branchId: a.branchId,
  startsAt: a.startsAt, status: a.status === 'expired' ? 'Cancelled' : STATUS[a.status], fee: a.fee,
  holdExpiresAt: a.holdExpiresAt ?? undefined, conversationId: a.conversationId ?? undefined,
});

const bookings = (list: ServerAppointment[]) =>
  list.filter((a) => a.status !== 'held' && a.status !== 'expired').map(fromServerAppointment).sort((a, b) => a.startsAt.localeCompare(b.startsAt));

interface ServerPayment {
  id: string; appointmentId: string; amount: number; method: PaymentMethod; status: 'pending' | 'paid' | 'failed' | 'refunded';
  needsRefund: boolean; appointmentStatus: ServerStatus;
}

/** A payment that arrived after the hold ended does not confirm the visit. The clinic returns it. */
export const paymentStatus = (p: ServerPayment): Payment['status'] =>
  p.status === 'pending' ? 'Pending'
    : p.status === 'paid' && p.appointmentStatus !== 'held' && p.appointmentStatus !== 'expired' && p.appointmentStatus !== 'cancelled' ? 'Paid'
      : p.status === 'failed' ? 'Failed' : 'Refund';

const query = (params: Record<string, string | undefined>) => {
  const q = new URLSearchParams(Object.entries(params).filter((e): e is [string, string] => !!e[1])).toString();
  return q ? `?${q}` : '';
};
const post = <T>(path: string, body: object) => request<T>(path, { method: 'POST', body: JSON.stringify(body) });

const httpBooking: BookingService = {
  dates: (doctorId, branchId) => request<string[]>(`/doctors/${doctorId}/dates${query({ branchId })}`),
  slots: async (doctorId, date, branchId) =>
    (await request<{ startsAt: string; branchId: string; available: boolean }[]>(`/doctors/${doctorId}/slots${query({ branchId, date })}`))
      .map((s) => ({ startsAt: s.startsAt, branchId: s.branchId, available: s.available })),
  hold: async (x) => fromServerAppointment(await post<ServerAppointment>('/appointments/hold', {
    doctorId: x.doctorId, specialtyKey: x.specialtyKey, branchId: x.branchId, startsAt: x.startsAt, conversationId: x.conversationId ?? null,
  })),
  paymentMethods: () => request<PaymentMethod[]>('/payments/methods'),
  checkout: async (appointmentId, method) => {
    const r = await post<{ paymentId?: string | null; checkoutUrl?: string | null; appointmentStatus: ServerStatus }>('/payments/checkout', { appointmentId, method });
    return { confirmed: r.appointmentStatus === 'confirmed', paymentId: r.paymentId ?? undefined, checkoutUrl: r.checkoutUrl ?? undefined };
  },
  payment: async (id) => {
    const p = await request<ServerPayment>(`/payments/${id}`);
    const appointment = fromServerAppointment(await request<ServerAppointment>(`/appointments/${p.appointmentId}`));
    return { id: p.id, appointmentId: p.appointmentId, amount: p.amount, method: p.method, status: paymentStatus(p), appointment };
  },
  mine: async () => bookings(await request<ServerAppointment[]>('/appointments/mine')),
  staffList: async (from, to) => bookings(await request<ServerAppointment[]>(`/appointments${query({ from, to })}`)),
  reschedule: async (a, startsAt) => fromServerAppointment(await post<ServerAppointment>(`/appointments/${a.id}/reschedule`, { branchId: a.branchId, startsAt })),
  cancel: async (id) => fromServerAppointment(await post<ServerAppointment>(`/appointments/${id}/cancel`, { reason: null })),
};

const pick = () => (usesServer() ? httpBooking : mockBooking);

/** The backend when VITE_API_BASE_URL is set, otherwise the demo data. */
export const bookingService: BookingService = {
  dates: (d, b) => pick().dates(d, b),
  slots: (d, date, b) => pick().slots(d, date, b),
  hold: (x) => pick().hold(x),
  paymentMethods: () => pick().paymentMethods(),
  checkout: (id, m) => pick().checkout(id, m),
  payment: (id) => pick().payment(id),
  mine: () => pick().mine(),
  staffList: (from, to) => pick().staffList(from, to),
  reschedule: (a, at) => pick().reschedule(a, at),
  cancel: (id) => pick().cancel(id),
};

/** Paymob sends the patient back to one fixed address, so the payment being made is kept for the return. */
const RETURN_KEY = 'nabd.payment';
export const rememberPayment = (paymentId: string) => sessionStorage.setItem(RETURN_KEY, paymentId);
export const returningPayment = () => sessionStorage.getItem(RETURN_KEY);

export { httpBooking, mockBooking };
