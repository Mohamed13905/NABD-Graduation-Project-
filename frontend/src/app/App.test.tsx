import { cleanup, render, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import axe from 'axe-core';
import { MemoryRouter } from 'react-router-dom';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { api } from '../api';
import { DEMO_PASSWORD } from '../api/mock/seed';
import { addDays, localDate } from '../api/mock/slots';
import { resetStore } from '../api/mock/store';
import { clock } from '../components/duration';
import { telHref, whatsappHref } from '../features/auth/validation';
import { ageOf } from '../features/records/age';
import i18n from '../i18n';
import { bookingService } from '../services/bookingService';
import { App } from './App';
import { PrefsProvider } from './prefs';

async function open(path: string, as?: string, lang: 'ar' | 'en' = 'en') {
  localStorage.setItem('nabd.lang', lang);
  if (as) await api.login(`${as}@nabd.test`, DEMO_PASSWORD);
  await i18n.changeLanguage(lang);
  render(<PrefsProvider><MemoryRouter initialEntries={[path]}><App /></MemoryRouter></PrefsProvider>);
  // jsdom does not load stylesheets, so finish the load by hand.
  await waitFor(() => document.querySelector<HTMLLinkElement>('link[rel=stylesheet]')!.dispatchEvent(new Event('load')));
  return userEvent.setup();
}

afterEach(() => { vi.unstubAllGlobals(); vi.restoreAllMocks(); });
beforeEach(async () => { localStorage.clear(); await resetStore(); });

describe('every page opens', () => {
  it.each<[string, string?]>([
    ['/', undefined], ['/login', undefined], ['/register', undefined], ['/forgot-password', undefined], ['/nowhere', undefined], ['/articles', undefined],
    ...['/book', '/appointments', '/queue', '/records', '/uploads', '/messages', '/triage', '/physio', '/exercises', '/check-labs', '/check-labs/radiology', '/check-labs/results', '/profile', '/insurance'].map((p): [string, string] => [p, 'patient']),
    ...['overview', 'review', 'review/c-demo1', 'queue', 'patients', 'prescriptions?patient=p2', 'messages', 'articles'].map((p): [string, string] => [`/doctor/${p}`, 'sara']),
    ['/doctor/exercises', 'mariam'], ['/doctor/physio', 'mariam'],
    ...['appointments', 'payments', 'noshow', 'doctors', 'clinic', 'powerbi', 'analytics', 'emergencies'].map((p): [string, string] => [`/admin/${p}`, 'admin']),
  ])('%s', async (path, as) => {
    await open(path, as, 'ar');
    expect((await screen.findAllByRole('heading', { level: 1 })).length).toBeGreaterThan(0);
    await waitFor(() => expect(document.querySelector('.spinner-border')).toBeNull());
    expect(document.querySelector('main .alert-danger')).toBeNull();
    expect(document.documentElement.dir).toBe('rtl');
    // jsdom has no layout, so contrast is checked by eye in the browser instead.
    const found = await axe.run(document, { rules: { 'color-contrast': { enabled: false } } });
    expect(found.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target.join(' ')).slice(0, 3).join(' | ')}`)).toEqual([]);
  });
});

it('sends visitors to sign in, and keeps roles apart', async () => {
  await open('/appointments');
  expect(await screen.findByRole('heading', { name: 'Welcome Back!' })).toBeInTheDocument();
});

it('keeps a patient out of the doctor area', async () => {
  await open('/doctor/review', 'patient');
  expect(await screen.findByRole('heading', { name: 'Your health is our priority' })).toBeInTheDocument();
});

it('lets a patient reset a password', async () => {
  const user = await open('/forgot-password');
  const box = within(await screen.findByRole('dialog'));
  await user.type(box.getByLabelText('Email Address'), 'patient@nabd.test');
  await user.click(box.getByRole('button', { name: 'Send code' }));
  await user.type(await box.findByLabelText('6-digit code'), '123456');
  await user.type(box.getByLabelText('New password'), 'Another12');
  await user.click(box.getByRole('button', { name: 'Change password' }));
  expect(await screen.findByRole('heading', { name: 'Welcome Back!' })).toBeInTheDocument();
});

it('books and pays', async () => {
  const user = await open('/book?doctor=d2', 'patient');
  await user.click(await screen.findByRole('button', { name: /Maadi Branch/ }));
  const times = await screen.findByRole('group', { name: 'Time' }).catch(async () => {
    await user.click(within(screen.getByRole('group', { name: 'Day' })).getAllByRole('button')[1]);
    return screen.findByRole('group', { name: 'Time' });
  });
  await user.click(within(times).getAllByRole('button').find((b) => !(b as HTMLButtonElement).disabled)!);
  await user.click(screen.getByRole('button', { name: 'Continue to payment' }));
  await user.click(await screen.findByRole('button', { name: /^Pay / }));
  await user.click(await screen.findByRole('button', { name: 'Simulate successful payment' }));
  expect(await screen.findByText('Booking confirmed')).toBeInTheDocument();
  expect((await api.myAppointments()).some((a) => a.doctorId === 'd2' && a.status === 'Confirmed')).toBe(true);
});

it('shows two weeks of days at a time, so the times stay in view', async () => {
  const days = Array.from({ length: 20 }, (_, i) => localDate(addDays(new Date(), i)));
  const dates = vi.spyOn(bookingService, 'dates').mockResolvedValue(days);
  try {
    const user = await open('/book?doctor=d2', 'patient');
    await user.click(await screen.findByRole('button', { name: /Maadi Branch/ }));
    const group = await screen.findByRole('group', { name: 'Day' });
    expect(within(group).getAllByRole('button', { pressed: false })).toHaveLength(14);
    await user.click(within(group).getByRole('button', { name: 'More days' }));
    expect(within(group).getAllByRole('button', { pressed: false })).toHaveLength(20);
    expect(within(group).queryByRole('button', { name: 'More days' })).not.toBeInTheDocument();
  } finally {
    dates.mockRestore();
  }
});

it('lists the coming weeks of appointments for the admin', async () => {
  await open('/admin/appointments', 'admin');
  expect(await screen.findByLabelText('To')).toHaveValue(localDate(addDays(new Date(), 30)));
});

it('stops the chat on a red flag and offers a call', async () => {
  const user = await open('/triage', 'patient');
  await user.click(await screen.findByRole('checkbox'));
  await user.click(await screen.findByRole('button', { name: 'ENT' }));
  await user.type(await screen.findByRole('textbox'), 'I have chest pain{Enter}');
  const alert = await screen.findByRole('alert');
  expect(within(alert).getByText('Warning signs found')).toBeInTheDocument();
  expect(within(alert).getByRole('link', { name: 'Call 123' })).toHaveAttribute('href', 'tel:123');
  expect(screen.queryByRole('textbox')).toBeNull();
  expect(screen.queryByRole('button', { name: 'End Conversation' })).toBeNull();
});

it('keeps each doctor’s messages in their own conversation', async () => {
  const user = await open('/messages', 'patient');
  const list = within(await screen.findByRole('region', { name: 'Conversations' }));
  expect(screen.getByText('Choose a conversation')).toBeInTheDocument();
  await user.click(await list.findByRole('button', { name: /Dr. Sara Nabil/ }));
  await screen.findByRole('log');
  await user.type(screen.getByRole('textbox', { name: 'Write a message…' }), 'Better, thanks{Enter}');
  expect(await list.findByText('You:')).toBeInTheDocument();
  expect(await within(screen.getByRole('log')).findByText('Better, thanks')).toBeInTheDocument();

  await user.type(list.getByRole('searchbox'), 'internal');
  expect(list.getByRole('button', { name: /Dr. Sara Nabil/ })).toBeInTheDocument();
  await user.type(list.getByRole('searchbox'), 'zzz');
  expect(list.getByText('No matching conversations')).toBeInTheDocument();
});

it('shows a message as delivered, then as read once the doctor sees it in a visible tab', async () => {
  let tab: DocumentVisibilityState = 'hidden';
  vi.spyOn(document, 'visibilityState', 'get').mockImplementation(() => tab);
  // jsdom has no layout, so everything counts as on screen.
  vi.stubGlobal('IntersectionObserver', class {
    constructor(private seen: (entries: object[]) => void) {}
    observe(target: Element) { queueMicrotask(() => this.seen([{ target, isIntersecting: true }])); }
    disconnect() {}
  });
  const statusOf = async () => (await api.threads()).flatMap((x) => x.messages).find((m) => m.text === 'Any side effects?')?.status;

  const patient = await open('/messages', 'patient');
  await patient.click(await screen.findByRole('button', { name: /Dr. Sara Nabil/ }));
  await patient.type(await screen.findByRole('textbox', { name: 'Write a message…' }), 'Any side effects?{Enter}');
  expect(await screen.findByRole('img', { name: 'Sent' })).toBeInTheDocument();
  cleanup();

  const doctor = await open('/doctor/messages', 'sara');
  await doctor.click(await screen.findByRole('button', { name: /1 unread/ }));
  await within(await screen.findByRole('log')).findByText('Any side effects?');
  await waitFor(async () => expect(await statusOf()).toBe('delivered'));
  await new Promise((done) => setTimeout(done, 600));
  expect(await statusOf()).toBe('delivered');
  tab = 'visible';
  document.dispatchEvent(new Event('visibilitychange'));
  await waitFor(async () => expect(await statusOf()).toBe('read'), { timeout: 3000 });
  await waitFor(() => expect(screen.queryByText('1 unread')).toBeNull());
  cleanup();

  const again = await open('/messages', 'patient');
  await again.click(await screen.findByRole('button', { name: /Dr. Sara Nabil/ }));
  expect(await screen.findByRole('img', { name: /^Read · / })).toHaveAttribute('data-status', 'read');
});

it('ends a conversation only after the patient confirms, and keeps it in history', async () => {
  const user = await open('/triage', 'patient');
  await user.click(await screen.findByRole('checkbox'));
  await user.click(await screen.findByRole('button', { name: 'Dermatology' }));
  expect(await screen.findByText('Another specialty? Start a new conversation')).toBeInTheDocument();
  await user.type(await screen.findByRole('textbox'), 'Itchy rash on my arm{Enter}');
  await screen.findByText('Itchy rash on my arm');

  await user.click(screen.getByRole('button', { name: 'End Conversation' }));
  let dialog = within(await screen.findByRole('dialog', { name: 'End this conversation?' }));
  await user.click(dialog.getByRole('button', { name: 'Keep chatting' }));
  expect(screen.getByRole('textbox')).toBeInTheDocument();

  await user.click(screen.getByRole('button', { name: 'End Conversation' }));
  dialog = within(await screen.findByRole('dialog', { name: 'End this conversation?' }));
  await user.click(dialog.getByRole('button', { name: 'End Conversation' }));
  expect(await screen.findByText('This conversation has ended and was sent for medical review.')).toBeInTheDocument();
  expect(screen.queryByRole('textbox')).toBeNull();
  expect(screen.getAllByText('Awaiting doctor review').length).toBeGreaterThan(0);

  await user.click(screen.getByTitle('Previous chats'));
  const drawer = within(screen.getByRole('complementary', { name: 'Previous chats' }));
  expect(await drawer.findByText('Itchy rash on my arm')).toBeInTheDocument();
});

it('lets a doctor edit an AI response, keeping the original for reference', async () => {
  const user = await open('/doctor/review/c-demo1', 'sara');
  expect(await screen.findByText('cv-demo1')).toBeInTheDocument();
  for (const title of ['AI summary', 'AI preliminary assessment (original AI response)', 'AI recommendations', 'Conversation transcript']) expect(screen.getByText(title)).toBeInTheDocument();
  expect(screen.getByText('p2')).toBeInTheDocument();
  expect(screen.queryByRole('button', { name: /Reject|Start review/ })).toBeNull();

  await user.click(screen.getByRole('button', { name: 'Edit AI Response' }));
  const send = screen.getByRole('button', { name: 'Send edited response' });
  expect(send).toBeDisabled();
  const box = screen.getByLabelText('Your response to the patient');
  await user.clear(box);
  expect(send).toBeDisabled();
  await user.type(box, 'Please test your blood sugar.');
  expect(send).toBeEnabled();
  await user.click(send);
  expect(await screen.findByText('Doctor’s edited response (sent to the patient)')).toBeInTheDocument();
  expect(screen.getByText('Please test your blood sugar.')).toBeInTheDocument();
  expect(screen.getAllByText('Edited by doctor').length).toBeGreaterThan(0);
  expect(screen.getByText(/الأعراض المذكورة تحتاج إلى قياس سكر الدم/)).toBeInTheDocument();
  expect(screen.queryByRole('button', { name: 'Edit AI Response' })).toBeNull();
});

it('asks for a reason before requesting an appointment', async () => {
  const user = await open('/doctor/review/c-demo1', 'sara');
  await user.click(await screen.findByRole('button', { name: 'Request Patient Appointment' }));
  const send = screen.getByRole('button', { name: 'Send appointment request' });
  expect(send).toBeDisabled();
  await user.type(screen.getByLabelText('Reason for the appointment (staff only)'), 'Needs a blood test and exam');
  await user.click(send);
  expect(await screen.findByText(/Requested an appointment/)).toBeInTheDocument();
  expect(screen.getAllByText('Appointment required').length).toBeGreaterThan(0);
});

it('notifies only the patient and shows the doctor’s edited response', async () => {
  await api.login('patient@nabd.test', DEMO_PASSWORD);
  const c = await api.startConversation('dermatology', 'en');
  await api.sendMessage(c.id, 'itchy rash', 'en');
  await api.submitConversation(c.id, 'en');
  const { id } = (await api.myCases()).find((x) => x.conversationId === c.id)!;
  await api.login('hala@nabd.test', DEMO_PASSWORD);
  await api.caseAction(id, 'edit', '1', 'Apply a gentle cream twice a day.');
  const user = await open('/', 'patient');
  await user.click(await screen.findByRole('button', { name: 'Notifications, 1 unread' }));
  await user.click(await screen.findByText("Your conversation has been reviewed by the doctor. Please find the doctor's updated response below."));
  expect(await screen.findByText('Apply a gentle cream twice a day.')).toBeInTheDocument();
  expect(screen.getByText('Doctor’s response')).toBeInTheDocument();
  expect(screen.queryByText(/Demo draft/)).toBeNull();
  expect(await screen.findByRole('button', { name: 'Notifications' })).toBeInTheDocument();
});

it('links a booking to the doctor’s appointment request', async () => {
  await api.login('patient@nabd.test', DEMO_PASSWORD);
  const c = await api.startConversation('dermatology', 'en');
  await api.sendMessage(c.id, 'itchy rash', 'en');
  await api.submitConversation(c.id, 'en');
  const { id } = (await api.myCases()).find((x) => x.conversationId === c.id)!;
  await api.login('hala@nabd.test', DEMO_PASSWORD);
  await api.caseAction(id, 'request-appointment', '1', 'Exam needed');
  const user = await open(`/triage?c=${c.id}`, 'patient');
  expect(await screen.findByText(/the doctor recommends scheduling an appointment/)).toBeInTheDocument();
  expect(screen.queryByText('Exam needed')).toBeNull();
  await user.click(screen.getByRole('link', { name: 'Book Appointment' }));
  expect(await screen.findByText('Your doctor asked to see you. This booking answers that request.')).toBeInTheDocument();
});

it('shows an unanswered emergency as overdue until someone responds', async () => {
  const user = await open('/admin/emergencies', 'admin');
  expect(await screen.findByText(/No response for over 5 minutes/)).toBeInTheDocument();
  await user.click(screen.getByRole('button', { name: 'I’m responding' }));
  await waitFor(() => expect(screen.queryByText('Emergency cases waiting for a response')).toBeNull());
});

it('formats durations, ages and phone links', () => {
  expect(clock(75)).toBe('1:15');
  expect(ageOf('2000-06-15', new Date('2026-06-14T12:00'))).toBe(25);
  expect(telHref('+20 2 5550 0001')).toBe('tel:+20255500001');
  expect(whatsappHref('+20 2 5550 0001', 'hi')).toBe('https://wa.me/20255500001?text=hi');
});

it('signs a patient in from the login form', async () => {
  const user = await open('/login');
  await user.type(await screen.findByLabelText('Email Address'), 'patient@nabd.test');
  await user.type(screen.getByLabelText('Password'), DEMO_PASSWORD);
  await user.click(screen.getByRole('button', { name: 'Login' }));
  expect(await screen.findByRole('heading', { name: 'Your health is our priority' })).toBeInTheDocument();
});

describe('top bar and physiotherapy access', () => {
  afterEach(() => api.setPhysioDemo(null));

  it('keeps blog and physiotherapy links off the home page, even with a booking', async () => {
    api.setPhysioDemo(true);
    await open('/', 'patient');
    expect((await screen.findAllByText('Dermatology')).length).toBeGreaterThan(0);
    expect(document.querySelector('a[href="/physio"], a[href="/articles"], #blog')).toBeNull();
    expect(within(screen.getByRole('navigation', { name: 'Main menu' })).getAllByRole('link')).toHaveLength(8);
  });

  it.each([[true, 1], [false, 0]])('opens the exercise camera from appointments only with a booking (%s)', async (booked, links) => {
    api.setPhysioDemo(booked);
    await open('/appointments', 'patient');
    await screen.findByText('Upcoming appointments');
    await waitFor(() => expect(screen.queryAllByRole('link', { name: 'Open assistant' })).toHaveLength(links));
  });

  it('shows physiotherapy pages to therapists only', async () => {
    await open('/doctor/physio', 'sara');
    expect(await screen.findByRole('heading', { level: 1, name: /Dr. Sara Nabil/ })).toBeInTheDocument();
    expect(screen.queryByRole('link', { name: 'Smart Physical Therapy' })).toBeNull();
  });

  it('gives therapists their physiotherapy menu', async () => {
    await open('/doctor/overview', 'mariam');
    expect(await screen.findByRole('link', { name: 'Smart Physical Therapy' })).toBeInTheDocument();
  });
});
