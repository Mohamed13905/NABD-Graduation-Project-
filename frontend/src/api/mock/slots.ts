import type { Appointment, Doctor, Slot } from '../types';

export const HOLD_MINUTES = 10;
const TIMES = ['10:00', '10:30', '11:00', '12:00', '12:30', '13:30', '16:00', '17:00', '18:30', '20:00'];

/** Local calendar date as YYYY-MM-DD. */
export function localDate(d: Date): string {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

export function addDays(d: Date, n: number): Date {
  const x = new Date(d);
  x.setDate(x.getDate() + n);
  return x;
}

/** An expired hold no longer blocks the slot. */
export function blocksSlot(a: Appointment, now: Date): boolean {
  if (a.status === 'Cancelled') return false;
  return a.status !== 'Held' || (a.holdExpiresAt ?? '') > now.toISOString();
}

export function slotsFor(doctor: Doctor, date: string, taken: Appointment[], now: Date): Slot[] {
  const day = new Date(`${date}T00:00`);
  if (!doctor.weekdays.includes(day.getDay())) return [];
  const busy = new Set(taken.filter((a) => a.doctorId === doctor.id && blocksSlot(a, now)).map((a) => a.startsAt));
  return TIMES.map((t) => {
    const at = new Date(`${date}T${t}`);
    const startsAt = at.toISOString();
    return { startsAt, available: at > now && !busy.has(startsAt) };
  });
}

/** The next dates this doctor works, starting today. */
export function workingDates(doctor: Doctor, now: Date, count = 6): string[] {
  const out: string[] = [];
  for (let i = 0; i < 30 && out.length < count; i++) {
    const d = addDays(now, i);
    if (doctor.weekdays.includes(d.getDay())) out.push(localDate(d));
  }
  return out;
}
