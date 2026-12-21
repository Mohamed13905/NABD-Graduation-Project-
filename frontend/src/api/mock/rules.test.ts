import { describe, expect, it } from 'vitest';
import type { Appointment, ReviewCase } from '../types';
import { applyCaseAction, byPriority, releasedText } from './caseMachine';
import { isRedFlag } from './redflags';
import { createSeed } from './seed';
import { blocksSlot, slotsFor, workingDates } from './slots';

describe('red flags', () => {
  it.each([
    'I have chest pain', 'There is pressure in my chest', "I can't breathe", 'shortness of breath since morning', 'I think it is a stroke', 'he passed out',
    'severe bleeding from the wound', 'I want to kill myself', 'my throat is swelling', 'worst headache of my life',
    'عندي ألم في الصدر', 'ألم شديد بالصدر', 'صدري بيوجعني', 'مش قادر اتنفس', 'ضيق في التنفس', 'عندي صعوبة في التنفس', 'أُغمي عليه', 'فقدان الوعي', 'نزيف شديد', 'أفكر في الانتحار', 'تورّم في الوجه',
  ])('raises an alert for: %s', (text) => expect(isRedFlag(text)).toBe(true));

  it.each(['mild headache since 3 days', 'I have a skin rash', 'my knee hurts after running', 'صداع', 'منذ 3 أيام', 'لا توجد حساسية', 'ألم في الركبة', 'عندي كحة وزكام'])('stays quiet for: %s', (text) => expect(isRedFlag(text)).toBe(false));
});

describe('case review', () => {
  const at = '2026-01-01T10:00:00.000Z';
  const base = (extra: Partial<ReviewCase> = {}): ReviewCase => ({
    id: 'c', kind: 'Triage', patientId: 'p', patientNameEn: '', patientNameAr: '', specialtyKey: 'ent', state: 'pending_doctor_review', urgency: 'routine', createdAt: at,
    summary: '', draft: 'AI draft', recommendations: [], warningSigns: [], sources: [], messages: [], attachments: [], rowVersion: '1', audit: [], ...extra,
  });
  const opts = (extra = {}) => ({ doctorId: 'd1', rowVersion: '1', at, ...extra });

  it('keeps the AI response and the doctor’s text apart, and releases only the doctor’s', () => {
    const c = applyCaseAction(base(), 'edit', opts({ text: 'Edited' }));
    expect(c).toMatchObject({ state: 'edited', editedResponse: 'Edited', draft: 'AI draft' });
    expect(releasedText(c)).toBe('Edited');
  });
  it('releases the AI response unchanged on confirm', () => {
    const c = applyCaseAction(base(), 'confirm', opts());
    expect(c).toMatchObject({ state: 'confirmed', draft: 'AI draft' });
    expect(releasedText(c)).toBe('AI draft');
  });
  it('refuses an empty or unchanged edit', () => {
    expect(() => applyCaseAction(base(), 'edit', opts({ text: '  ' }))).toThrow('Change the response');
    expect(() => applyCaseAction(base(), 'edit', opts({ text: 'AI draft ' }))).toThrow('Change the response');
  });
  it('records the reason for an appointment and releases no text', () => {
    const c = applyCaseAction(base(), 'request-appointment', opts({ text: 'Needs an exam' }));
    expect(c).toMatchObject({ state: 'appointment_required', decision: { action: 'request-appointment', reason: 'Needs an exam', doctorId: 'd1' } });
    expect(releasedText(c)).toBeUndefined();
    expect(() => applyCaseAction(base(), 'request-appointment', opts())).toThrow('reason');
  });
  it('acts only once, and never on an outdated copy', () => {
    const done = applyCaseAction(base(), 'confirm', opts());
    expect(() => applyCaseAction(done, 'edit', opts({ rowVersion: '2', text: 'x' }))).toThrow('already been reviewed');
    expect(() => applyCaseAction(base({ rowVersion: '2' }), 'confirm', opts())).toThrow('Another doctor has updated');
  });
  it('cannot confirm an empty AI response', () => {
    expect(() => applyCaseAction(base({ draft: '' }), 'confirm', opts())).toThrow('no AI response');
  });
  it('sorts waiting items first, then emergencies, then oldest', () => {
    const list = [base({ id: 'new', createdAt: '2026-01-03' }), base({ id: 'done', state: 'confirmed', createdAt: '2026-01-01' }), base({ id: 'old', createdAt: '2026-01-02' }), base({ id: 'sos', urgency: 'emergency', createdAt: '2026-01-04' })];
    expect(list.sort(byPriority).map((c) => c.id)).toEqual(['sos', 'old', 'new', 'done']);
  });
});

describe('slots', () => {
  const now = new Date('2026-06-01T08:00');
  const doctor = createSeed(now).doctors[0];
  const date = workingDates(doctor, now)[0];
  const first = slotsFor(doctor, date, [], now)[0].startsAt;
  const taken = (status: Appointment['status'], holdExpiresAt?: string) => ({ doctorId: doctor.id, startsAt: first, status, holdExpiresAt }) as Appointment;

  it('blocks a live hold and frees an expired one', () => {
    expect(blocksSlot(taken('Held', '2026-06-01T23:59:00.000Z'), now)).toBe(true);
    expect(slotsFor(doctor, date, [taken('Held', '2026-05-01T00:00:00.000Z')], now)[0].available).toBe(true);
  });
  it('frees a cancelled booking', () => {
    expect(slotsFor(doctor, date, [taken('Confirmed')], now)[0].available).toBe(false);
    expect(slotsFor(doctor, date, [taken('Cancelled')], now)[0].available).toBe(true);
  });
});
