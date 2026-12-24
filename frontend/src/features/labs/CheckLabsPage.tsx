import { ArrowLeft, ArrowRight } from 'lucide-react';
import type { ReactNode } from 'react';
import { Link } from 'react-router-dom';
import { AiBadge, type AiBadgeKind } from '../../components/AiBadge';
import { useLang } from '../../i18n';
import { LabTiles } from './LabTiles';

export function CheckLabsPage() {
  const { t } = useLang();
  return (
    <div className="tw-mx-auto tw-max-w-5xl tw-space-y-8 tw-p-4 md:tw-p-8">
      <div className="tw-text-center"><h1 className="tw-text-3xl tw-font-medium tw-text-[#444444]">{t('Check Your Labs')}</h1><p className="tw-mt-2 tw-text-slate-500">{t('What would you like to check?')}</p></div>
      <LabTiles />
    </div>
  );
}

/** Heading, way back and two columns of the scan and lab pages. */
export function LabToolPage({ title, lead, badge, children }: { title: string; lead: string; badge: AiBadgeKind; children: ReactNode }) {
  const { t, lang } = useLang();
  const Back = lang === 'ar' ? ArrowRight : ArrowLeft;
  return (
    <div className="tw-mx-auto tw-max-w-6xl tw-space-y-6 tw-p-4 md:tw-p-8">
      <div>
        <Link to="/check-labs" className="tw-inline-flex tw-items-center tw-gap-1 tw-text-sm tw-text-brand"><Back size={16} aria-hidden />{t('Check Your Labs')}</Link>
        <div className="tw-mt-3 tw-flex tw-flex-wrap tw-items-center tw-gap-3"><h1 className="tw-text-3xl tw-font-medium tw-text-[#444444]">{title}</h1><AiBadge kind={badge} /></div>
        <p className="tw-mt-2 tw-text-sm tw-text-slate-500">{lead}</p>
      </div>
      <div className="tw-grid tw-grid-cols-1 tw-items-start tw-gap-5 lg:tw-grid-cols-2">{children}</div>
    </div>
  );
}
