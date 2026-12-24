import { act, cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { MemoryRouter } from 'react-router-dom';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { api } from '../api';
import { DEMO_PASSWORD } from '../api/mock/seed';
import { resetStore } from '../api/mock/store';
import { AudioMessageBubble } from '../components/voice/AudioMessageBubble';
import { flagOf } from '../features/labs/labReference';
import i18n from '../i18n';
import { analysisService, connectAnalysis } from '../services/analysisService';
import { connectPoseTracker, type PoseUpdate } from '../services/poseTrackingService';
import { connectTranscriber } from '../services/voiceService';
import { App } from './App';
import { PrefsProvider } from './prefs';

async function open(path: string, as = 'patient') {
  localStorage.setItem('nabd.lang', 'en');
  await api.login(`${as}@nabd.test`, DEMO_PASSWORD);
  await i18n.changeLanguage('en');
  render(<PrefsProvider><MemoryRouter initialEntries={[path]}><App /></MemoryRouter></PrefsProvider>);
  await waitFor(() => document.querySelector<HTMLLinkElement>('link[rel=stylesheet]')!.dispatchEvent(new Event('load')));
  return userEvent.setup();
}

const stopTrack = vi.fn();
const stream = () => ({ getTracks: () => [{ stop: stopTrack, addEventListener() {} }] }) as unknown as MediaStream;
const media = (getUserMedia: () => Promise<MediaStream>) => vi.stubGlobal('navigator', Object.assign(Object.create(navigator), { mediaDevices: { getUserMedia } }));

class FakeRecorder {
  static isTypeSupported = (type: string) => type.startsWith('audio/webm');
  state = 'inactive';
  mimeType = 'audio/webm;codecs=opus';
  ondataavailable?: (e: { data: Blob }) => void;
  onstop?: () => void;
  start() { this.state = 'recording'; }
  stop() { this.state = 'inactive'; this.ondataavailable?.({ data: new Blob(['sound']) }); this.onstop?.(); }
}

/** Moves the recorder's clock forward without waiting. */
let ahead = 0;
const realNow = performance.now.bind(performance);

beforeEach(async () => { localStorage.clear(); await resetStore(); stopTrack.mockClear(); ahead = 0; });
afterEach(() => { cleanup(); vi.unstubAllGlobals(); vi.restoreAllMocks(); connectTranscriber(null); connectAnalysis({}); connectPoseTracker(null); });

describe('specialties', () => {
  it('offers the new ones for booking only, and keeps RAG to the original four', async () => {
    const list = await api.specialties();
    expect(new Set(list.map((s) => s.key)).size).toBe(list.length);
    const added = ['pediatrics', 'cardiology', 'dentistry', 'ophthalmology', 'neurology', 'obstetrics_gynecology', 'urology', 'psychiatry', 'general_surgery'];
    for (const key of added) {
      expect(list.find((s) => s.key === key)).toMatchObject({ isBookable: true, isActive: true, aiEnabled: false });
      expect((await api.doctors()).some((d) => d.specialtyKey === key)).toBe(true);
    }
    await api.login('patient@nabd.test', DEMO_PASSWORD);
    await expect(api.startConversation('cardiology', 'en')).rejects.toThrow('not available');

    await open('/book');
    const row = await screen.findByRole('button', { name: 'Cardiology' });
    expect(within(row).queryByText('RAG AI')).toBeNull();
    expect(screen.getAllByText('RAG AI').length).toBeGreaterThanOrEqual(4);
    expect(within(screen.getByRole('dialog')).getAllByText('RAG AI')).toHaveLength(4);
  });
});

describe('AI hub', () => {
  it('shows four chats, one camera workspace and two separate lab tools', async () => {
    await open('/triage');
    const chats = within(await screen.findByRole('region', { name: 'Ask About Your Condition' }));
    expect((await chats.findAllByRole('button')).map((b) => document.getElementById(b.getAttribute('aria-labelledby')!)!.textContent).sort()).toEqual(['Dermatology', 'ENT', 'Internal Medicine', 'Orthopedics']);
    expect(screen.getByRole('link', { name: 'Physiotherapy' })).toHaveAttribute('href', '/exercises');
    const labs = within(screen.getByRole('region', { name: 'Scan & Lab Analysis' }));
    expect(labs.getAllByRole('link').map((a) => a.getAttribute('href'))).toEqual(['/check-labs/radiology', '/check-labs/results']);
  });

  it('asks for agreement before starting a chat', async () => {
    const user = await open('/triage');
    await user.click(await screen.findByRole('button', { name: 'ENT' }));
    expect(screen.getByRole('alert')).toHaveTextContent('Tick this box first');
    expect(screen.getByRole('checkbox')).toHaveFocus();
    await user.click(screen.getByRole('checkbox'));
    await user.click(screen.getByRole('button', { name: 'ENT' }));
    expect(await screen.findByRole('textbox')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: 'Record voice note' })).toBeInTheDocument();
  });
});

describe('voice notes', () => {
  beforeEach(() => { vi.stubGlobal('MediaRecorder', FakeRecorder); vi.spyOn(performance, 'now').mockImplementation(() => realNow() + ahead); });
  const chat = async (as = 'patient') => {
    const user = await open(as === 'patient' ? '/messages' : '/doctor/messages', as);
    await user.click(await screen.findByRole('button', { name: as === 'patient' ? /Dr. Sara Nabil/ : /Sara Atef/ }));
    await screen.findByRole('log');
    return user;
  };
  const sent = async () => (await api.threads()).flatMap((x) => x.messages).filter((m) => m.attachment?.kind === 'voice');

  it.each(['patient', 'sara'])('records and sends from a chat, with the transcript when one is connected (%s)', async (as) => {
    media(async () => stream());
    connectTranscriber(async () => 'I feel better');
    const user = await chat(as);
    await user.click(screen.getByRole('button', { name: 'Record voice note' }));
    expect(await screen.findByRole('timer')).toHaveTextContent('0:00');
    ahead = 5000;
    await user.click(screen.getByRole('button', { name: 'Stop and send' }));
    expect(await screen.findByRole('button', { name: 'Play voice note' })).toBeEnabled();
    expect(await sent()).toMatchObject([{ text: 'I feel better', attachment: { durationSec: 5, name: 'voice-note.webm' } }]);
    expect(stopTrack).toHaveBeenCalled();
  });

  it('records in the AI chat too', async () => {
    media(async () => stream());
    const user = await open('/triage');
    await user.click(await screen.findByRole('checkbox'));
    await user.click(await screen.findByRole('button', { name: 'Dermatology' }));
    await user.click(await screen.findByRole('button', { name: 'Record voice note' }));
    await screen.findByRole('timer');
    ahead = 3000;
    await user.click(screen.getByRole('button', { name: 'Stop and send' }));
    expect(await screen.findByRole('group', { name: 'Voice note' })).toHaveTextContent('0:03');
  });

  it('sends nothing when discarded or too short', async () => {
    media(async () => stream());
    const user = await chat();
    await user.click(screen.getByRole('button', { name: 'Record voice note' }));
    await screen.findByRole('timer');
    ahead = 5000;
    await user.click(screen.getByRole('button', { name: 'Discard recording' }));
    expect(screen.queryByRole('alert')).toBeNull();
    await user.click(screen.getByRole('button', { name: 'Record voice note' }));
    await screen.findByRole('timer');
    await user.click(screen.getByRole('button', { name: 'Stop and send' }));
    expect(await screen.findByRole('alert')).toHaveTextContent('too short');
    expect(await sent()).toEqual([]);
  });

  it('keeps a recording that could not be sent, and sends it again', async () => {
    media(async () => stream());
    const user = await chat();
    vi.spyOn(api, 'sendDirect').mockRejectedValueOnce(new Error('Something went wrong. Try again.'));
    await user.click(screen.getByRole('button', { name: 'Record voice note' }));
    await screen.findByRole('timer');
    ahead = 4000;
    await user.click(screen.getByRole('button', { name: 'Stop and send' }));
    await user.click(await screen.findByRole('button', { name: 'Send again' }));
    await waitFor(async () => expect(await sent()).toHaveLength(1));
    await waitFor(() => expect(screen.queryByRole('button', { name: 'Send again' })).toBeNull());
  });

  it.each([['NotAllowedError', 'access is blocked'], ['NotFoundError', 'No microphone was found']])('explains %s', async (name, text) => {
    media(() => Promise.reject(new DOMException('', name)));
    const user = await chat();
    await user.click(screen.getByRole('button', { name: 'Record voice note' }));
    expect(await screen.findByRole('alert')).toHaveTextContent(text);
  });

  it('explains a browser without recording', async () => {
    vi.stubGlobal('MediaRecorder', undefined);
    const user = await chat();
    await user.click(screen.getByRole('button', { name: 'Record voice note' }));
    expect(await screen.findByRole('alert')).toHaveTextContent('cannot record audio');
  });

  it('plays, seeks, and pauses another note that was playing', async () => {
    await i18n.changeLanguage('en');
    vi.spyOn(HTMLMediaElement.prototype, 'play').mockImplementation(function (this: HTMLMediaElement) { fireEvent.play(this); return Promise.resolve(); });
    vi.spyOn(HTMLMediaElement.prototype, 'pause').mockImplementation(function (this: HTMLMediaElement) { fireEvent.pause(this); });
    render(<><AudioMessageBubble url="blob:a" durationSec={8} at="2026-12-20T10:05:00" /><AudioMessageBubble url="blob:b" durationSec={9} /><AudioMessageBubble durationSec={7} /></>);
    const [a, b, gone] = screen.getAllByRole('group', { name: 'Voice note' }).map((g) => within(g));
    expect(a.getByText('10:05')).toBeInTheDocument();
    fireEvent.click(a.getByRole('button', { name: 'Play voice note' }));
    expect(a.getByRole('button', { name: 'Pause voice note' })).toBeInTheDocument();
    fireEvent.click(b.getByRole('button', { name: 'Play voice note' }));
    expect(a.getByRole('button', { name: 'Play voice note' })).toBeInTheDocument();
    fireEvent.change(b.getByRole('slider'), { target: { value: '4' } });
    expect(b.getByRole('slider')).toHaveAttribute('aria-valuetext', '0:04 / 0:09');
    expect(gone.getByRole('button')).toBeDisabled();
  });
});

describe('exercises', () => {
  it('filters, loads and counts an exercise without a camera', async () => {
    media(() => Promise.reject(new DOMException('', 'NotAllowedError')));
    const user = await open('/exercises');
    await user.click(await screen.findByRole('button', { name: 'Start camera' }));
    expect(await screen.findByText('Blocked. Allow the camera in browser settings.')).toBeInTheDocument();
    await user.click(within(screen.getByRole('group', { name: 'Target area' })).getByRole('button', { name: 'Neck' }));
    expect(screen.queryByRole('button', { name: /Squat/ })).toBeNull();
    await user.click(screen.getByRole('button', { name: /Neck tilt/ }));
    await user.click(screen.getByRole('button', { name: 'Start' }));
    for (let i = 0; i < 5; i++) await user.click(screen.getByRole('button', { name: 'Count a rep' }));
    expect(screen.getByText('1 / 2')).toBeInTheDocument();
    for (let i = 0; i < 5; i++) await user.click(screen.getByRole('button', { name: 'Count a rep' }));
    expect(screen.getByText('Well done. You finished this exercise.')).toBeInTheDocument();
    await user.click(screen.getByRole('button', { name: 'Reset' }));
    expect(screen.getByText('0 / 5')).toBeInTheDocument();
    expect(screen.queryByRole('textbox')).toBeNull();
  });

  it('gives the camera to a pose tracker only while exercising, and turns it off on leaving', async () => {
    media(async () => stream());
    let report: (u: PoseUpdate) => void = () => {};
    const stop = vi.fn();
    const track = vi.fn((o: { exerciseKey: string; onUpdate: (u: PoseUpdate) => void }) => { report = o.onUpdate; return stop; });
    connectPoseTracker({ track });
    const user = await open('/exercises');
    await user.click(await screen.findByRole('button', { name: 'Start camera' }));
    const video = await screen.findByLabelText('Live camera');
    expect(video.parentElement).toHaveAttribute('data-mirrored', 'true');
    await user.click(screen.getByRole('button', { name: 'Mirror the picture' }));
    expect(video.parentElement).toHaveAttribute('data-mirrored', 'false');
    await user.click(screen.getByRole('button', { name: /Squat/ }));
    expect(track).not.toHaveBeenCalled();
    await user.click(screen.getByRole('button', { name: 'Start' }));
    expect(track.mock.calls[0][0].exerciseKey).toBe('squat');
    act(() => report({ reps: 4, cue: { en: 'Go lower', ar: '' } }));
    expect(screen.getByText('4 / 10')).toBeInTheDocument();
    expect(screen.getByText('Go lower')).toBeInTheDocument();
    await user.click(screen.getByRole('button', { name: 'Pause' }));
    expect(stop).toHaveBeenCalled();
    cleanup();
    expect(stopTrack).toHaveBeenCalled();
  });
});

describe('scans and labs', () => {
  const pick = (file: File) => fireEvent.change(screen.getByTestId('file'), { target: { files: [file] } });

  it('never invents a scan result, and sends the scan to a doctor', async () => {
    const user = await open('/check-labs/radiology');
    await user.click(await screen.findByRole('button', { name: 'MRI' }));
    await user.click(screen.getByRole('button', { name: 'Show a sample report' }));
    expect(screen.getByRole('note')).toHaveTextContent('SAMPLE ONLY');
    pick(new File(['x'], 'knee.png', { type: 'image/png' }));
    expect(screen.queryByRole('note')).toBeNull();
    await user.click(await screen.findByRole('button', { name: 'Analyze with AI' }));
    expect(await screen.findByText(/nothing was analysed/)).toBeInTheDocument();
    await user.selectOptions(within(screen.getByRole('main')).getByRole('combobox'), 'orthopedics');
    await user.click(screen.getByRole('button', { name: 'Send to doctor' }));
    expect(await screen.findByText(/Sent to the doctor for review/)).toBeInTheDocument();
    expect((await api.documents())[0]).toMatchObject({ kind: 'radiology', specialtyKey: 'orthopedics', note: 'MRI', attachment: { name: 'knee.png' } });
  });

  it('refuses a dropped file of another type', async () => {
    await open('/check-labs/radiology');
    const zone = await screen.findByRole('button', { name: /Drop your scan here/ });
    fireEvent.drop(zone, { dataTransfer: { files: [new File(['x'], 'a.exe', { type: 'application/x-msdownload' })] } });
    expect(await screen.findByRole('alert')).toHaveTextContent('Use a JPG, PNG, WebP or PDF file.');
  });

  it('flags typed values against their range', async () => {
    expect([flagOf(99, 70, 99), flagOf(100, 70, 99), flagOf(39, 40), flagOf(5), flagOf(0, 1)]).toEqual(['normal', 'high', 'low', 'no_range', 'low']);
    const user = await open('/check-labs/results');
    await user.click(await screen.findByRole('button', { name: 'Type the values' }));
    await user.selectOptions(within(screen.getByRole('main')).getByRole('combobox'), 'ldl');
    await user.type(screen.getByLabelText('Your result'), '162{Enter}');
    await user.selectOptions(within(screen.getByRole('main')).getByRole('combobox'), 'hdl');
    await user.type(screen.getByLabelText('Your result'), '48{Enter}');
    expect([...document.querySelectorAll('[data-flag]')].map((x) => x.getAttribute('data-flag'))).toEqual(['high', 'normal']);
    expect(screen.getByText('Outside the range: 1 of 2 results.')).toBeInTheDocument();
  });

  it('fills the table once a report reader is connected', async () => {
    expect(await analysisService.lab(new File([], 'a.pdf'), 'en')).toBeNull();
    connectAnalysis({ lab: async () => [{ name: 'Ferritin', value: 8, unit: 'ng/mL', low: 15, high: 150 }] });
    const user = await open('/check-labs/results');
    await screen.findByRole('heading', { level: 1 });
    pick(new File(['x'], 'cbc.pdf', { type: 'application/pdf' }));
    await user.click(screen.getByRole('button', { name: 'Read the report' }));
    expect(await screen.findByRole('rowheader', { name: 'Ferritin' })).toBeInTheDocument();
    expect(document.querySelector('[data-flag=low]')).toBeInTheDocument();
  });
});
