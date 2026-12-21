import type { ReviewCase } from '../../api';
import { useNames } from '../../components/catalogue';
import { Tag } from '../../components/ui';
import { tk, useLang } from '../../i18n';

export const kindOf = (c: ReviewCase) => (c.kind === 'Triage' ? tk('Briefing') : c.labs ? tk('Lab') : tk('Radiology'));

export function CaseTitle({ c }: { c: ReviewCase }) {
  const { t, pick } = useLang();
  const names = useNames();
  if (c.titleEn) return <>{pick(c.titleEn, c.titleAr ?? c.titleEn)}</>;
  return <>{c.kind === 'Triage' ? t('{{name}} AI triage case', { name: names.specialty(c.specialtyKey) }) : t('Uploaded study (awaiting review)')}</>;
}

export function Emergency({ c }: { c: ReviewCase }) {
  const { t } = useLang();
  return c.urgency === 'routine' ? null : <Tag c={c.urgency === 'emergency' ? 'tw-bg-[#E0575B] tw-text-white' : 'tw-bg-[#F2A93B]/30'}>{c.urgency === 'emergency' ? t('Emergency') : t('Urgent')}</Tag>;
}
