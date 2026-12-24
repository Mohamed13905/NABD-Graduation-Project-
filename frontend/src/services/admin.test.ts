import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { api } from '../api';
import { DEMO_PASSWORD } from '../api/mock/seed';
import { resetStore } from '../api/mock/store';
import { brandVariables } from '../app/Branding';
import { adminService, fromServerAdminDoctor, httpAdmin } from './adminService';
import { catalogueService } from './catalogueService';
import { settings } from './http';

const json = (body: unknown, status = 200) => new Response(body === undefined ? null : JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });

function server(...answers: Response[]) {
  const calls: { url: string; init: RequestInit }[] = [];
  vi.stubGlobal('fetch', vi.fn(async (url: string, init: RequestInit) => { calls.push({ url, init }); return answers.shift() ?? json(undefined, 204); }));
  return calls;
}

const clinic = { slug: 'nabd', nameEn: 'Shifa', nameAr: 'الشفاء', contactEmail: 'a@example.com', contactPhone: '+20 2 5550 0000', primaryColor: '#AA3355', secondaryColor: '#FFCC00', theme: 'light' as const, language: 'ar' as const };

describe('branding colours', () => {
  it('keeps the original NABD colours for the default clinic', () => {
    expect(brandVariables('#0B8FAC', '#7BC1B7')).toEqual({
      '--nabd-primary': '11 143 172', '--nabd-primary-deep': '9 122 146', '--nabd-primary-dark': '7 89 107', '--nabd-secondary': '123 193 183', '--nabd-soft': '211 235 231',
    });
  });
});

describe('administration over HTTP', () => {
  beforeEach(() => { settings.baseUrl = '/api'; });
  afterEach(() => { vi.unstubAllGlobals(); settings.baseUrl = ''; });

  it('saves branding, sending no logo when the field is empty', async () => {
    const calls = server(json({ ...clinic, logoUrl: null }));
    const saved = await httpAdmin.saveClinic({ ...clinic, logoUrl: '  ' });
    expect([calls[0].init.method, calls[0].url, JSON.parse(String(calls[0].init.body)).logoUrl, saved.logoUrl]).toEqual(['PUT', '/api/admin/clinic', null, undefined]);
  });

  it('creates a specialty with its key, and edits one by key', async () => {
    const s = { key: 'cardiology', nameEn: 'Cardiology', nameAr: '', descriptionEn: 'Heart', descriptionAr: '', icon: 'Heart', module: 'none' as const, isActive: true, isBookable: true, aiEnabled: false };
    const answer = { specialty: s, qdrantCollectionName: null };
    const calls = server(json(answer), json(answer));
    await httpAdmin.saveSpecialty(s, true);
    const edited = await httpAdmin.saveSpecialty(s, false);
    expect(JSON.parse(String(calls[0].init.body))).toMatchObject({ key: 'cardiology', details: { nameEn: 'Cardiology', nameAr: null, qdrantCollectionName: null } });
    expect([calls[1].init.method, calls[1].url, edited.qdrantCollectionName]).toEqual(['PUT', '/api/admin/specialties/cardiology', undefined]);
  });

  it('reads hours with weekday numbers and sends them back by name', async () => {
    const d = fromServerAdminDoctor({
      id: 'd1', nameEn: 'Dr', nameAr: 'د', titleEn: 'T', titleAr: 'ت', bioEn: 'B', bioAr: 'ب', years: 3, fee: 300, currency: 'EGP', isActive: true,
      specialtyKeys: ['cardiology'], schedules: [{ id: 'h1', branchId: 'b1', day: 'monday', startTime: '09:00:00', endTime: '13:30:00', slotMinutes: 30 }],
    });
    expect([d.weekdays, d.hours[0]]).toEqual([[1], { id: 'h1', branchId: 'b1', day: 1, startTime: '09:00', endTime: '13:30', slotMinutes: 30 }]);
    const calls = server(json({}));
    await httpAdmin.addHours('d1', { branchId: 'b1', day: 6, startTime: '10:00', endTime: '14:00', slotMinutes: 20 });
    expect([calls[0].url, JSON.parse(String(calls[0].init.body)).day]).toEqual(['/api/admin/doctors/d1/schedules', 'saturday']);
  });
});

describe('administration in the demo', () => {
  beforeEach(() => resetStore());

  it('applies a new clinic name and colours, and adds a specialty patients can see', async () => {
    await api.login('admin@nabd.test', DEMO_PASSWORD);
    await adminService.saveClinic({ ...clinic, primaryColor: '#aa3355' });
    expect([(await catalogueService.clinic()).nameAr, (await catalogueService.clinic()).primaryColor]).toEqual(['الشفاء', '#AA3355']);
    await expect(adminService.saveClinic({ ...clinic, primaryColor: 'red' })).rejects.toThrow('Colours must look like #0B8FAC.');

    await adminService.saveSpecialty({ key: 'rheumatology', nameEn: 'Rheumatology', nameAr: 'الروماتيزم', descriptionEn: 'Joints', descriptionAr: 'المفاصل', icon: 'Heart', module: 'none', isActive: true, isBookable: true, aiEnabled: false }, true);
    expect((await catalogueService.specialties()).some((s) => s.key === 'rheumatology')).toBe(true);
  });
});
