import { beforeEach, describe, expect, it } from 'vitest';
import { mockApi as api, MOCK_OTP, toAttachment } from '.';
import { DEMO_PASSWORD } from './seed';
import { resetStore } from './store';

const as = (name: string) => api.login(`${name}@nabd.test`, DEMO_PASSWORD);
const png = () => toAttachment(new File(['x'], 'scan.png', { type: 'image/png' }));
async function freeSlot(doctor: string) {
  for (const d of await api.doctorDates(doctor)) {
    const s = (await api.slots(doctor, d)).find((x) => x.available);
    if (s) return s.startsAt;
  }
  throw new Error('no free slot');
}
async function newPatient(email: string) {
  await api.register({ name: 'New Patient', email, password: 'Abcdef12', gender: 'f', dob: '2000-01-01' });
  return api.verifyOtp(email, MOCK_OTP);
}

beforeEach(resetStore);

describe('accounts', () => {
  it('always registers patients, and only after the code', async () => {
    await api.register({ name: 'A B', email: 'a@nabd.test', password: 'Abcdef12', gender: 'm', dob: '2000-01-01' });
    await expect(api.login('a@nabd.test', 'Abcdef12')).rejects.toThrow('Confirm your email first.');
    await expect(api.verifyOtp('a@nabd.test', '000000')).rejects.toThrow('incorrect');
    expect((await api.verifyOtp('a@nabd.test', MOCK_OTP)).role).toBe('Patient');
  });
  it('resets a password', async () => {
    await api.resetPassword('patient@nabd.test', MOCK_OTP, 'NewPass12');
    await expect(as('patient')).rejects.toThrow('incorrect');
    expect((await api.login('patient@nabd.test', 'NewPass12')).role).toBe('Patient');
  });
  it('blocks other roles', async () => {
    await expect(api.myCases()).rejects.toThrow('sign in');
    await as('patient');
    await expect(api.reviewCases()).rejects.toThrow('access');
    await expect(api.adminAppointments('2000-01-01', '2100-01-01')).rejects.toThrow('access');
    await as('sara');
    await expect(api.updateSpecialty('ent', { isActive: false })).rejects.toThrow('access');
  });
});

describe('booking', () => {
  it('confirms only after the payment message, and ignores a repeat', async () => {
    await as('patient');
    const held = await api.hold('d2', 'b1', await freeSlot('d2'));
    const pay = await api.checkout(held.id, 'card');
    expect((await api.myAppointments()).some((a) => a.id === held.id)).toBe(false);
    await api.simulateWebhook(pay.id, true);
    expect((await api.simulateWebhook(pay.id, false)).status).toBe('Paid');
    expect((await api.myAppointments()).find((a) => a.id === held.id)?.status).toBe('Confirmed');
  });
  it('does not confirm a failed payment', async () => {
    await as('patient');
    const held = await api.hold('d2', 'b1', await freeSlot('d2'));
    await api.simulateWebhook((await api.checkout(held.id, 'card')).id, false);
    expect((await api.myAppointments()).some((a) => a.id === held.id)).toBe(false);
  });
  it('gives a slot to one patient only', async () => {
    await as('patient');
    const slot = await freeSlot('d2');
    await api.hold('d2', 'b1', slot);
    await newPatient('b@nabd.test');
    await expect(api.hold('d2', 'b1', slot)).rejects.toThrow('no longer available');
  });
});

describe('triage and review gate', () => {
  it('shows the patient nothing from the draft until a doctor releases it', async () => {
    await as('patient');
    const c = await api.startConversation('dermatology', 'en');
    await api.sendMessage(c.id, 'itchy rash', 'en');
    const { id } = await api.submitConversation(c.id, 'en');
    const waiting = (await api.myCases()).find((x) => x.id === id);
    expect(Object.keys(waiting!).sort()).toEqual(['conversationId', 'createdAt', 'id', 'isEmergency', 'kind', 'specialtyKey', 'state']);
    expect(JSON.stringify(waiting)).not.toContain('Demo draft');

    await as('hala');
    await expect(api.caseAction(id, 'edit', '1', ' ')).rejects.toThrow('Change the response');
    const draft = (await api.reviewCases()).find((x) => x.id === id)!.draft;
    await expect(api.caseAction(id, 'edit', '1', draft)).rejects.toThrow('Change the response');
    const edited = await api.caseAction(id, 'edit', '1', 'Use a gentle cream.');
    expect(edited).toMatchObject({ state: 'edited', draft, editedResponse: 'Use a gentle cream.' });
    await expect(api.caseAction(id, 'confirm', edited.rowVersion)).rejects.toThrow('already been reviewed');
    await as('patient');
    const released = (await api.myCases()).find((x) => x.id === id);
    expect(released).toMatchObject({ state: 'edited', releasedText: 'Use a gentle cream.' });
    expect(JSON.stringify(released)).not.toContain('Demo draft');
    const chat = await api.conversation(c.id);
    expect(chat).toMatchObject({ status: 'edited', responseForPatient: 'Use a gentle cream.' });
    expect(JSON.stringify(chat)).not.toContain('Demo draft');
    expect((await api.notifications())[0]).toMatchObject({ kind: 'conversation_reviewed', conversationId: c.id, isRead: false, bodyEn: "Your conversation has been reviewed by the doctor. Please find the doctor's updated response below." });
  });

  it('releases the AI response unchanged when a doctor confirms it', async () => {
    await as('patient');
    const c = await api.startConversation('dermatology', 'en');
    await api.sendMessage(c.id, 'itchy rash', 'en');
    const { id } = await api.submitConversation(c.id, 'en');
    await as('hala');
    const before = (await api.reviewCases()).find((x) => x.id === id)!;
    expect(before.recommendations.length).toBeGreaterThan(0);
    await api.caseAction(id, 'confirm', before.rowVersion);
    await as('patient');
    expect(await api.conversation(c.id)).toMatchObject({ status: 'confirmed', responseForPatient: before.draft });
    expect((await api.notifications())[0].bodyEn).toBe('Your conversation has been reviewed by the doctor. The doctor has confirmed the information and guidance provided by NABD AI.');
  });

  it('keeps review items and notifications to the right doctor and patient', async () => {
    await as('patient');
    const c = await api.startConversation('dermatology', 'en');
    await api.sendMessage(c.id, 'itchy rash', 'en');
    const { id } = await api.submitConversation(c.id, 'en');
    await as('youssef');
    expect((await api.reviewCases()).some((x) => x.id === id)).toBe(false);
    await expect(api.caseAction(id, 'confirm', '1')).rejects.toThrow('Not found');
    await as('hala');
    await api.caseAction(id, 'confirm', '1');
    expect(await api.notifications()).toEqual([]);
    await newPatient('other@nabd.test');
    expect(await api.notifications()).toEqual([]);
    await expect(api.conversation(c.id)).rejects.toThrow('Not found');
  });

  it('follows an appointment request through booking and payment, without confirming early', async () => {
    await as('patient');
    const c = await api.startConversation('dermatology', 'en');
    await api.sendMessage(c.id, 'itchy rash', 'en');
    const { id } = await api.submitConversation(c.id, 'en');
    await as('hala');
    await expect(api.caseAction(id, 'request-appointment', '1', '')).rejects.toThrow('reason');
    const asked = await api.caseAction(id, 'request-appointment', '1', 'Needs an examination');
    expect(asked).toMatchObject({ state: 'appointment_required', decision: { action: 'request-appointment', reason: 'Needs an examination' } });
    await as('patient');
    expect((await api.notifications())[0]).toMatchObject({ kind: 'appointment_requested', conversationId: c.id });
    expect((await api.conversation(c.id)).status).toBe('appointment_required');
    expect(JSON.stringify(await api.myCases())).not.toContain('Needs an examination');
    await expect(api.hold('d3', 'b1', await freeSlot('d3'), c.id)).rejects.toThrow('same specialty');
    const held = await api.hold('d2', 'b1', await freeSlot('d2'), c.id);
    expect(held.conversationId).toBe(c.id);
    expect((await api.conversation(c.id)).status).toBe('appointment_pending');
    const pay = await api.checkout(held.id, 'card');
    expect((await api.conversation(c.id)).status).toBe('appointment_pending');
    await api.simulateWebhook(pay.id, true);
    expect((await api.conversation(c.id)).status).toBe('appointment_confirmed');
  });
  it('locks the chat and alerts the right staff in an emergency', async () => {
    await as('patient');
    const c = await api.startConversation('dermatology', 'ar');
    const after = await api.sendMessage(c.id, 'عندي ألم في الصدر', 'ar');
    expect(after).toMatchObject({ status: 'pending_doctor_review', isEmergency: true });
    expect(after.messages.at(-1)?.text).toContain('123');
    await expect(api.sendMessage(c.id, 'hello', 'ar')).rejects.toThrow('emergency');
    const caseId = (await api.myCases()).find((x) => x.conversationId === c.id)?.id;
    await as('hala');
    expect((await api.reviewCases())[0]).toMatchObject({ id: caseId, urgency: 'emergency' });
    await as('admin');
    expect((await api.reviewCases()).some((x) => x.id === caseId)).toBe(true);
    await as('youssef');
    expect((await api.reviewCases()).some((x) => x.id === caseId)).toBe(false);
  });
  it('lets the patient choose who reviews an upload', async () => {
    await as('patient');
    const { id } = await api.uploadStudy('orthopedics', png(), '');
    await as('ahmed');
    expect((await api.reviewCases()).find((x) => x.id === id)?.draft).toBe('');
  });
});

describe('other rules', () => {
  it('rejects unsupported files', () => {
    expect(() => toAttachment(new File(['x'], 'a.exe', { type: 'application/x-msdownload' }))).toThrow('not supported');
  });
  it('opens physiotherapy only after a physiotherapy booking', async () => {
    await as('patient');
    await expect(api.myExercises()).rejects.toThrow('physical therapy');
    const held = await api.hold('d6', 'b1', await freeSlot('d6'));
    await api.simulateWebhook((await api.checkout(held.id, 'card')).id, true);
    expect((await api.myExercises()).length).toBeGreaterThan(0);
  });
  it('applies a specialty switch everywhere at once', async () => {
    await as('admin');
    await api.updateSpecialty('dermatology', { isActive: false });
    await as('patient');
    await expect(api.startConversation('dermatology', 'en')).rejects.toThrow('not available');
    await expect(api.hold('d2', 'b1', await freeSlot('d2'))).rejects.toThrow('not available');
  });
  it('keeps patient files from unrelated doctors', async () => {
    await as('hala');
    const seen = new Set((await api.patients()).map((p) => p.id));
    await newPatient('c@nabd.test');
    const own = (await api.profile()).id;
    expect(seen.has(own)).toBe(false);
    await as('hala');
    await expect(api.patient(own)).rejects.toThrow('access');
  });
});
