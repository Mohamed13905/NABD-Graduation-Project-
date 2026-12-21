import { render, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { MemoryRouter } from 'react-router-dom';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { api } from '../api';
import { DEMO_PASSWORD } from '../api/mock/seed';
import { resetStore } from '../api/mock/store';
import { clock } from '../components/duration';
import { telHref, whatsappHref } from '../features/auth/validation';
import { ageOf } from '../features/records/age';
import i18n from '../i18n';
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

beforeEach(async () => { localStorage.clear(); await resetStore(); });

describe('every page opens', () => {
  it.each<[string, string?]>([
    ['/', undefined], ['/login', undefined], ['/register', undefined], ['/forgot-password', undefined], ['/nowhere', undefined], ['/articles', undefined],
    ...['/book', '/appointments', '/queue', '/records', '/uploads', '/messages', '/triage', '/physio', '/profile', '/insurance'].map((p): [string, string] => [p, 'patient']),
    ...['overview', 'review', 'review/c-demo1', 'queue', 'patients', 'prescriptions?patient=p2', 'messages', 'articles'].map((p): [string, string] => [`/doctor/${p}`, 'sara']),
    ['/doctor/exercises', 'mariam'], ['/doctor/physio', 'mariam'],
    ...['appointments', 'payments', 'noshow', 'doctors', 'clinic', 'powerbi', 'analytics', 'emergencies'].map((p): [string, string] => [`/admin/${p}`, 'admin']),
  ])('%s', async (path, as) => {
    await open(path, as, 'ar');
    expect((await screen.findAllByRole('heading', { level: 1 })).length).toBeGreaterThan(0);
    await waitFor(() => expect(document.querySelector('.spinner-border')).toBeNull());
    expect(document.querySelector('main .alert-danger')).toBeNull();
    expect(document.documentElement.dir).toBe('rtl');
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

it('lets a doctor edit and release a case', async () => {
  const user = await open('/doctor/review/c-demo1', 'sara');
  await user.click(await screen.findByRole('button', { name: 'Start review' }));
  await user.click(await screen.findByRole('button', { name: 'Edit' }));
  const box = screen.getByLabelText('Text the patient will receive');
  await user.clear(box);
  await user.type(box, 'Please test your blood sugar.');
  await user.click(screen.getByRole('button', { name: 'Approve & Release to Patient' }));
  expect(await screen.findByText('APPROVED · RELEASED TO PATIENT')).toBeInTheDocument();
  expect(screen.getByText('Please test your blood sugar.')).toBeInTheDocument();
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
    expect(within(screen.getByRole('navigation', { name: 'Main menu' })).getAllByRole('link')).toHaveLength(6);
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
