import type { LucideIcon } from 'lucide-react';
import type { ReactNode } from 'react';
import { NavLink } from 'react-router-dom';

export interface SideLink { to: string; label: string; icon: LucideIcon; count?: number }

/** Side menu and content area of the doctor and admin pages. */
export function SideLayout({ label, top, links, children }: { label: string; top?: ReactNode; links: SideLink[]; children: ReactNode }) {
  return (
    <div className="tw-mx-auto tw-max-w-6xl tw-p-4 md:tw-p-6">
      <div className="tw-flex tw-flex-col tw-gap-4 md:tw-flex-row">
        <nav className="tw-flex tw-shrink-0 tw-flex-col tw-gap-3 tw-rounded-2xl tw-bg-white tw-p-3 tw-shadow-sm md:tw-w-60" aria-label={label}>
          <div className={`tw-px-3 tw-text-xs tw-text-slate-500 ${top ? 'tw-pt-1' : 'tw-py-2'}`}>{label}</div>
          {top}
          {links.map(({ to, label: text, icon: Icon, count }) => (
            <NavLink key={to} to={to} className={({ isActive }) => `tw-flex tw-w-full tw-items-center tw-gap-3 tw-rounded-xl tw-px-3 tw-py-2.5 tw-text-start tw-text-sm tw-transition-all tw-duration-200 ltr:hover:tw-translate-x-1 rtl:hover:-tw-translate-x-1 ${isActive ? 'tw-bg-[#0B8FAC] tw-text-white' : 'tw-text-[#444444] hover:tw-bg-[#7BC1B7]/30'}`}>
              <Icon size={18} strokeWidth={1.7} aria-hidden /><span className="tw-flex-1">{text}</span>{!!count && <span className="tw-rounded-full tw-bg-[#E0575B] tw-px-2 tw-text-[11px] tw-text-white">{count}</span>}
            </NavLink>
          ))}
        </nav>
        <div className="tw-min-w-0 tw-flex-1">{children}</div>
      </div>
    </div>
  );
}
