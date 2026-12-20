import type { ReviewCase } from '../../api';
import { useNames } from '../../components/catalogue';
import { Draft, Tag } from '../../components/ui';
import { useLang } from '../../i18n';

export const kindOf = (c: ReviewCase) => (c.kind === 'Triage' ? 'Briefing' : c.labs ? 'Lab' : 'Radiology');

export function CaseTitle({ c }: { c: ReviewCase }) {
  const { t, pick } = useLang();
  const names = useNames();
  if (c.titleEn) return <>{pick(c.titleEn, c.titleAr ?? c.titleEn)}</>;
  return <>{c.kind === 'Triage' ? t('{{name}} AI triage case', { name: names.specialty(c.specialtyKey) }) : t('Uploaded study (awaiting review)')}</>;
}

/** Large status label on the case screen. */
export function CaseStatus({ c }: { c: ReviewCase }) {
  const { t } = useLang();
  if (c.state === 'PendingReview' || c.state === 'InReview') return <Draft />;
  if (c.state === 'Rejected') return <Tag c="tw-bg-[#E0575B] tw-text-white">{t('REJECTED')}</Tag>;
  if (c.state === 'AppointmentRequested') return <Tag c="tw-bg-[#0B8FAC] tw-text-white">{t('Visit requested')}</Tag>;
  return <Tag c="tw-bg-[#2FB67C] tw-text-white">{t('APPROVED · RELEASED TO PATIENT')}</Tag>;
}

/** Short status used in lists. */
export function CaseStatusText({ c }: { c: ReviewCase }) {
  const { t } = useLang();
  const text = { PendingReview: t('Awaiting review'), InReview: t('In review'), Approved: t('Approved'), ApprovedWithEdits: t('Approved with edits'), AppointmentRequested: t('Visit requested'), Rejected: t('Rejected') }[c.state];
  return <span className="tw-text-xs tw-font-semibold">{text}</span>;
}

export function Emergency({ c }: { c: ReviewCase }) {
  const { t } = useLang();
  return c.urgency === 'routine' ? null : <Tag c={c.urgency === 'emergency' ? 'tw-bg-[#E0575B] tw-text-white' : 'tw-bg-[#F2A93B]/30'}>{c.urgency === 'emergency' ? t('Emergency') : t('Urgent')}</Tag>;
}
