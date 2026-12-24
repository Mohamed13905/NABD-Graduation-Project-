import { useId, type ReactNode } from 'react';
import { Link } from 'react-router-dom';
import { AiBadge, type AiBadgeKind } from './AiBadge';
import { gradient } from './demoContent';
import { HOVER } from './ui';

interface TileProps {
  icon: ReactNode;
  title: string;
  subtitle: string;
  badges?: AiBadgeKind[];
  /** Picks the colour of the picture area. */
  tone?: number;
  /** Picture beside the text on wide screens, for a tile that has a row to itself. */
  wide?: boolean;
  /** Extra line under the subtitle, such as "Unavailable". */
  note?: ReactNode;
  /** A link when set, otherwise a button that calls onClick. */
  to?: string;
  onClick?: () => void;
  disabled?: boolean;
}

/** Large card that opens one tool. Read out as its title, with the subtitle as the description. */
export function Tile({ icon, title, subtitle, badges = [], tone = 0, wide, note, to, onClick, disabled }: TileProps) {
  const id = useId();
  const cls = `tw-group tw-flex tw-h-full tw-w-full tw-flex-col tw-overflow-hidden tw-rounded-3xl tw-border tw-border-[#333333]/10 tw-bg-white tw-text-start tw-shadow-sm active:tw-scale-[0.98] disabled:tw-pointer-events-none disabled:tw-opacity-60 ${wide ? 'md:tw-flex-row' : ''} ${HOVER}`;
  const label = { 'aria-labelledby': `${id}t`, 'aria-describedby': `${id}s` };
  const body = (
    <>
      <span className={`tw-flex tw-shrink-0 tw-items-center tw-justify-center tw-bg-gradient-to-br tw-py-9 tw-text-white ${gradient(tone)} ${wide ? 'md:tw-w-2/5' : ''}`}>
        <span className="tw-flex tw-h-24 tw-w-24 tw-items-center tw-justify-center tw-rounded-3xl tw-bg-white/15 tw-transition-transform tw-duration-300 group-hover:tw-scale-110">{icon}</span>
      </span>
      <span className={`tw-flex tw-flex-1 tw-flex-col tw-gap-2 tw-p-6 ${wide ? 'md:tw-justify-center md:tw-p-8' : ''}`}>
        {badges.length > 0 && <span className="tw-flex tw-flex-wrap tw-gap-1.5">{badges.map((b) => <AiBadge key={b} kind={b} />)}</span>}
        <span id={`${id}t`} className="tw-text-xl tw-font-medium tw-text-[#444444]">{title}</span>
        <span id={`${id}s`} className="tw-text-sm tw-leading-6 tw-text-slate-500">{subtitle}</span>
        {note}
      </span>
    </>
  );
  return to ? <Link to={to} className={cls} {...label}>{body}</Link> : <button type="button" disabled={disabled} onClick={onClick} className={cls} {...label}>{body}</button>;
}

/** Heading and lead of a group of tiles. */
export function TileSection({ title, lead, children }: { title: string; lead: string; children: ReactNode }) {
  const id = useId();
  return (
    <section aria-labelledby={id} className="tw-space-y-5">
      <div><h2 id={id} className="tw-text-2xl tw-font-medium tw-text-[#444444]">{title}</h2><div className="tw-mt-2 tw-h-1 tw-w-12 tw-rounded-full tw-bg-brand" /><p className="tw-mt-3 tw-text-sm tw-text-slate-500">{lead}</p></div>
      {children}
    </section>
  );
}
