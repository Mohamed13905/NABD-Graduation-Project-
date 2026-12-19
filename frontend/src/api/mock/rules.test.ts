import { describe, expect, it } from 'vitest';
import type { Appointment, ReviewCase } from '../types';
import { applyCaseAction, byPriority } from './caseMachine';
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
    id: 'c', kind: 'Triage', patientId: 'p', patientNameEn: '', patientNameAr: '', specialtyKey: 'ent', state: 'PendingReview', urgency: 'routine', createdAt: at,
    summary: '', draft: 'AI draft', sources: [], messages: [], attachments: [], rowVersion: 1, audit: [], ...extra,
  });
  const claimed = applyCaseAction(base(), 'claim', { doctorId: 'd1', rowVersion: 1, at });

  it('keeps the original draft when a doctor edits it', () => {
    const c = applyCaseAction(claimed, 'release-edited', { doctorId: 'd1', rowVersion: 2, text: 'Edited', at });
    expect(c).toMatchObject({ state: 'ApprovedWithEdits', releasedText: 'Edited', draft: 'AI draft' });
    expect(c.audit.map((x) => x.action)).toEqual(['claim', 'release-edited']);
  });
  it('cannot release before a doctor claims the case', () => {
    expect(() => applyCaseAction(base(), 'approve', { doctorId: 'd1', rowVersion: 1, at })).toThrow('Claim the case');
  });
  it('stops a second doctor', () => {
    expect(() => applyCaseAction(claimed, 'approve', { doctorId: 'd2', rowVersion: 2, at })).toThrow('Another doctor has claimed');
  });
  it('stops an action on an outdated copy', () => {
    expect(() => applyCaseAction(claimed, 'approve', { doctorId: 'd1', rowVersion: 1, at })).toThrow('Another doctor has updated');
  });
  it('never releases text when rejecting or requesting a visit', () => {
    expect(applyCaseAction(claimed, 'reject', { doctorId: 'd1', rowVersion: 2, text: 'why', at }).releasedText).toBeUndefined();
    expect(applyCaseAction(claimed, 'request-appointment', { doctorId: 'd1', rowVersion: 2, at }).releasedText).toBeUndefined();
  });
  it('cannot approve an empty draft', () => {
    expect(() => applyCaseAction({ ...claimed, draft: '' }, 'approve', { doctorId: 'd1', rowVersion: 2, at })).toThrow('no draft');
  });
  it('sorts emergencies first, then oldest', () => {
    const list = [base({ id: 'new', createdAt: '2026-01-03' }), base({ id: 'old', createdAt: '2026-01-02' }), base({ id: 'sos', urgency: 'emergency', createdAt: '2026-01-04' })];
    expect(list.sort(byPriority).map((c) => c.id)).toEqual(['sos', 'old', 'new']);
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
