import { useQuery } from '@tanstack/react-query';
import { useState } from 'react';
import { api } from '../../api';
import { Empty, Load } from '../../components/ui';
import { useLang } from '../../i18n';

export function SlotPicker({ doctorId, value, onChange }: { doctorId: string; value: string | null; onChange: (startsAt: string | null) => void }) {
  const { t, dayShort, time } = useLang();
  const [picked, setPicked] = useState<string | null>(null);
  const dates = useQuery({ queryKey: ['dates', doctorId], queryFn: () => api.doctorDates(doctorId) });
  const date = picked ?? dates.data?.[0] ?? '';
  const slots = useQuery({ queryKey: ['slots', doctorId, date], queryFn: () => api.slots(doctorId, date), enabled: !!date });
  return (
    <Load q={dates}>
      {(days) => (
        <>
          <div className="d-flex flex-wrap gap-2 mb-3" role="group" aria-label={t('Day')}>
            {days.map((d) => (
              <button key={d} type="button" aria-pressed={d === date} className={`btn btn-sm ${d === date ? 'btn-primary' : 'btn-outline-primary'}`} onClick={() => { setPicked(d); onChange(null); }}>{dayShort(d)}</button>
            ))}
          </div>
          <Load q={slots}>
            {(list) => list.every((s) => !s.available) ? <Empty>{t('No times left on this day. Choose another day.')}</Empty> : (
              <div className="row row-cols-3 row-cols-md-5 g-2" role="group" aria-label={t('Time')}>
                {list.map((s) => (
                  <div className="col" key={s.startsAt}>
                    <button type="button" aria-pressed={value === s.startsAt} disabled={!s.available} className={`btn w-100 px-1 ${value === s.startsAt ? 'btn-primary' : 'btn-outline-secondary'}`} onClick={() => onChange(s.startsAt)}>{time(s.startsAt)}</button>
                  </div>
                ))}
              </div>
            )}
          </Load>
        </>
      )}
    </Load>
  );
}
