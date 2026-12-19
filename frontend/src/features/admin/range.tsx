import { useState } from 'react';
import { addDays, localDate } from '../../api/mock/slots';
import { useLang } from '../../i18n';

export function useRange(before: number, after: number) {
  const day = (offset: number) => localDate(addDays(new Date(), offset));
  const [from, setFrom] = useState(day(-before));
  const [to, setTo] = useState(day(after));
  return { from, to, setFrom, setTo };
}

export function RangePicker({ from, to, setFrom, setTo }: ReturnType<typeof useRange>) {
  const { t } = useLang();
  return (
    <>
      <div><label className="form-label small mb-1" htmlFor="r-from">{t('From')}</label><input id="r-from" type="date" className="form-control" max={to} value={from} onChange={(e) => e.target.value && setFrom(e.target.value)} /></div>
      <div><label className="form-label small mb-1" htmlFor="r-to">{t('To')}</label><input id="r-to" type="date" className="form-control" min={from} value={to} onChange={(e) => e.target.value && setTo(e.target.value)} /></div>
    </>
  );
}
