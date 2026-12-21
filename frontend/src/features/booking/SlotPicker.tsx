import { useQuery } from '@tanstack/react-query';
import { useState } from 'react';
import { Btn, Load, Loading, Muted } from '../../components/ui';
import { useLang } from '../../i18n';
import { bookingService } from '../../services/bookingService';

const useDates = (doctorId: string, branchId?: string) => useQuery({ queryKey: ['dates', doctorId, branchId], queryFn: () => bookingService.dates(doctorId, branchId) });
/** Days shown at first, and added by each "More days", so the times stay near the top. */
const PAGE = 14;
const useSlots = (doctorId: string, date: string, branchId?: string) =>
  useQuery({ queryKey: ['slots', doctorId, branchId, date], queryFn: () => bookingService.slots(doctorId, date, branchId), enabled: !!date });

/** Day and time buttons of the booking window. */
export function SlotPicker({ doctorId, branchId, value, onChange }: { doctorId: string; branchId?: string; value: string | null; onChange: (startsAt: string | null) => void }) {
  const { t, day, time } = useLang();
  const [date, setDate] = useState('');
  const [shown, setShown] = useState(PAGE);
  const dates = useDates(doctorId, branchId);
  const slots = useSlots(doctorId, date, branchId);
  return (
    <Load q={dates}>
      {(days) => (
        <>
          <div className="tw-flex tw-flex-wrap tw-gap-2" role="group" aria-label={t('Day')}>
            {days.slice(0, shown).map((d) => <button key={d} type="button" aria-pressed={d === date} onClick={() => { setDate(d); onChange(null); }} className={`tw-rounded-lg tw-border tw-px-3 tw-py-1.5 tw-text-sm tw-font-medium ${d === date ? 'tw-border-brand tw-bg-brand-soft' : ''}`}>{day(d)}</button>)}
            {days.length > shown && <button type="button" onClick={() => setShown(shown + PAGE)} className="tw-rounded-lg tw-px-3 tw-py-1.5 tw-text-sm tw-font-medium tw-text-brand">{t('More days')}</button>}
          </div>
          {date && (
            <Load q={slots}>
              {(list) => list.every((s) => !s.available) ? <Muted>{t('No times left on this day. Choose another day.')}</Muted> : (
                <div className="tw-grid tw-grid-cols-3 tw-gap-2" role="group" aria-label={t('Time')}>
                  {list.map((s) => <Btn key={s.startsAt} k={value === s.startsAt ? 'p' : 'o'} aria-pressed={value === s.startsAt} disabled={!s.available} onClick={() => onChange(s.startsAt)}>{time(s.startsAt)}</Btn>)}
                </div>
              )}
            </Load>
          )}
        </>
      )}
    </Load>
  );
}

/** Two lists and a save button, for moving an appointment. */
export function SlotSelects({ doctorId, branchId, busy, onSave }: { doctorId: string; branchId?: string; busy: boolean; onSave: (startsAt: string) => void }) {
  const { t, day, time } = useLang();
  const [picked, setPicked] = useState('');
  const [at, setAt] = useState('');
  const dates = useDates(doctorId, branchId);
  const date = picked || (dates.data?.[0] ?? '');
  const slots = useSlots(doctorId, date, branchId);
  const free = slots.data?.filter((s) => s.available) ?? [];
  const chosen = free.some((s) => s.startsAt === at) ? at : (free[0]?.startsAt ?? '');
  if (!dates.data) return <Loading />;
  return (
    <div className="tw-mt-2 tw-flex tw-flex-wrap tw-gap-2 tw-rounded-lg tw-bg-brand-soft tw-p-2 tw-text-[#444444]">
      <select aria-label={t('Day')} value={date} onChange={(e) => setPicked(e.target.value)} className="tw-rounded tw-border tw-p-1">{dates.data.map((d) => <option key={d} value={d}>{day(d)}</option>)}</select>
      <select aria-label={t('Time')} value={chosen} onChange={(e) => setAt(e.target.value)} className="tw-rounded tw-border tw-p-1">{free.map((s) => <option key={s.startsAt} value={s.startsAt}>{time(s.startsAt)}</option>)}</select>
      <Btn k="g" cls="!tw-px-3 !tw-py-1" disabled={!chosen || busy} onClick={() => onSave(chosen)}>{t('Save')}</Btn>
    </div>
  );
}
