import { Card } from '../../components/ui';
import { useLang } from '../../i18n';

export interface Range { from: string; to: string }

export function DateRange({ range, onChange }: { range: Range; onChange: (r: Range) => void }) {
  const { t } = useLang();
  return (
    <Card>
      <div className="tw-flex tw-flex-wrap tw-items-center tw-gap-2 tw-text-sm">
        <label htmlFor="r-from">{t('From')}</label><input id="r-from" type="date" max={range.to} value={range.from} onChange={(e) => e.target.value && onChange({ ...range, from: e.target.value })} className="tw-rounded-xl tw-border tw-p-2" />
        <label htmlFor="r-to">{t('To')}</label><input id="r-to" type="date" min={range.from} value={range.to} onChange={(e) => e.target.value && onChange({ ...range, to: e.target.value })} className="tw-rounded-xl tw-border tw-p-2" />
      </div>
    </Card>
  );
}

export function Stats({ items }: { items: [string, string | number][] }) {
  return <div className="tw-grid tw-grid-cols-3 tw-gap-3">{items.map(([label, value]) => <Card key={label}><div className="tw-text-xs tw-text-slate-500">{label}</div><div className="tw-mt-1 tw-text-2xl tw-font-medium tw-text-[#444444]">{value}</div></Card>)}</div>;
}
