import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { api } from '../api';
import { DEMO_PASSWORD } from '../api/mock/seed';
import { resetStore } from '../api/mock/store';
import { settings } from './http';
import { fromServerDocument, httpRecords, mockRecords } from './recordsService';

const json = (body: unknown, status = 200) => new Response(body === undefined ? null : JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

function server(...answers: Response[]) {
  const calls: { url: string; init: RequestInit }[] = [];
  vi.stubGlobal('fetch', vi.fn(async (url: string, init: RequestInit) => { calls.push({ url, init }); return answers.shift() ?? json(undefined, 204); }));
  return calls;
}

const prescription = {
  id: 'rx1', patientId: 'p1', doctorId: 'd1', doctorNameEn: 'Dr', doctorNameAr: 'د', specialtyKey: 'cardiology', issuedAt: '2026-12-21T10:00:00Z',
  diagnosis: 'Hypertension', notes: null, medications: [{ name: 'Amlodipine', dosage: '5 mg', frequency: 'Daily', duration: null, instructions: null }],
  tests: [{ name: 'Lipid panel', kind: 'lab' }],
};

describe('records over HTTP', () => {
  beforeEach(() => { settings.baseUrl = '/api'; });
  afterEach(() => { vi.unstubAllGlobals(); settings.baseUrl = ''; });

  it('reads prescriptions as visits and sends a new one', async () => {
    const calls = server(json([prescription]), json(prescription));
    const [visit] = await httpRecords.visits('p1');
    expect(visit).toMatchObject({
      id: 'rx1', doctorId: 'd1', specialtyKey: 'cardiology', diagnosisEn: 'Hypertension', diagnosisAr: 'Hypertension', notes: '',
      medications: [{ name: 'Amlodipine', dosage: '5 mg', frequency: 'Daily', duration: '', instructions: '' }], tests: [{ name: 'Lipid panel', kind: 'lab' }],
    });
    expect(visit.date).toMatch(/^2026-12-2[01]$/);
    await httpRecords.prescribe({ patientId: 'p1', diagnosis: 'Hypertension', notes: '', medications: visit.medications, tests: visit.tests });
    expect(calls[0].url).toBe('/api/prescriptions?patientId=p1');
    expect(calls[1].init.method).toBe('POST');
    expect(JSON.parse(String(calls[1].init.body))).toMatchObject({ patientId: 'p1', diagnosis: 'Hypertension', notes: null });
  });

  it('uploads a file as a form with its kind and specialty', async () => {
    const calls = server(json({}));
    await httpRecords.upload(new File(['%PDF-1.7'], 'cbc.pdf', { type: 'application/pdf' }), { kind: 'lab', specialtyKey: 'cardiology', note: ' ' });
    const form = calls[0].init.body as FormData;
    expect([calls[0].url, form.get('kind'), form.get('specialtyKey'), form.get('note'), (form.get('file') as File).name]).toEqual(['/api/documents', 'lab', 'cardiology', null, 'cbc.pdf']);
  });

  it('shows documents through the guarded file address', () => {
    const d = fromServerDocument({ id: 'f1', patientId: 'p1', fileName: 'scan.png', contentType: 'image/png', kind: 'radiology', specialtyKey: 'cardiology', patientNote: 'Pain', doctorComment: null, reviewedAt: null, createdAt: '2026-12-21T10:00:00Z' });
    expect(d).toMatchObject({ attachment: { id: 'f1', name: 'scan.png', kind: 'image', url: '/api/files/f1' }, kind: 'radiology', note: 'Pain', doctorComment: undefined });
  });

  it('lists the doctor\'s patients from the first page', async () => {
    server(json({ items: [{ id: 'p1', nameEn: 'Mona', nameAr: 'منى', dateOfBirth: '1990-05-01', gender: 'female' }], total: 1 }));
    expect(await httpRecords.patients()).toEqual([{ id: 'p1', nameEn: 'Mona', nameAr: 'منى', dob: '1990-05-01' }]);
  });
});

describe('records in the demo data', () => {
  afterEach(() => resetStore());

  it('lets a doctor of the chosen specialty open and comment on a sent file', async () => {
    resetStore();
    await api.login('patient@nabd.test', DEMO_PASSWORD);
    await mockRecords.upload(new File(['%PDF-1.7'], 'rash.pdf', { type: 'application/pdf' }), { kind: 'lab', specialtyKey: 'dermatology', note: 'Itchy' });
    const sent = (await mockRecords.documents()).find((d) => d.attachment.name === 'rash.pdf')!;
    expect(sent).toMatchObject({ kind: 'lab', specialtyKey: 'dermatology', note: 'Itchy' });

    await api.login('hala@nabd.test', DEMO_PASSWORD);
    expect((await mockRecords.patients()).map((p) => p.id)).toContain('p1');
    await expect(mockRecords.review(sent.id, ' ')).rejects.toThrow('Write a comment for the patient.');
    await mockRecords.review(sent.id, 'Contact dermatitis. Avoid the new soap.');

    await api.login('patient@nabd.test', DEMO_PASSWORD);
    expect((await mockRecords.documents()).find((d) => d.id === sent.id)?.doctorComment).toBe('Contact dermatitis. Avoid the new soap.');
    expect((await api.notifications())[0].kind).toBe('record_updated');
  });
});
