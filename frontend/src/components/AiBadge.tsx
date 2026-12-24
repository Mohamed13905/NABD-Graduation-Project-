import { Activity, Camera, ScanLine, Sparkles, type LucideIcon } from 'lucide-react';
import { tk, useLang } from '../i18n';

const BADGES = {
  rag: [tk('RAG AI'), Sparkles],
  camera: [tk('Camera AI'), Camera],
  vision: [tk('Vision AI'), ScanLine],
  range: [tk('Range check'), Activity],
} satisfies Record<string, [string, LucideIcon]>;

export type AiBadgeKind = keyof typeof BADGES;

/** Small label for what a tool uses. `rag` marks the specialties whose chat answers from their own medical documents. */
export function AiBadge({ kind }: { kind: AiBadgeKind }) {
  const { t } = useLang();
  const [label, Icon] = BADGES[kind];
  return <span className="tw-inline-flex tw-items-center tw-gap-1 tw-whitespace-nowrap tw-rounded-full tw-bg-brand-soft tw-px-2.5 tw-py-0.5 tw-text-[11px] tw-font-medium tw-text-[#444444]"><Icon size={11} aria-hidden />{t(label)}</span>;
}
