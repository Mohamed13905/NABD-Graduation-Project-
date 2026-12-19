import type { LucideIcon } from 'lucide-react';
import type { ReactNode } from 'react';
import { NavLink } from 'react-router-dom';

export interface SideLink { to: string; label: string; icon: LucideIcon; count?: number }

/** Side menu for staff. On small screens it becomes a scrolling row. */
export function SideLayout({ label, links, children }: { label: string; links: SideLink[]; children: ReactNode }) {
  return (
    <div className="container-xl py-4">
      <div className="row g-4">
        <nav className="col-lg-3 nabd-side" aria-label={label}>
          <div className="nav nav-pills flex-nowrap flex-lg-column gap-1 scroll-x pb-2">
            {links.map(({ to, label: text, icon: Icon, count }) => (
              <NavLink key={to} to={to} className="nav-link text-nowrap"><Icon size={18} aria-hidden />{text}{!!count && <span className="badge text-bg-danger rounded-pill">{count}</span>}</NavLink>
            ))}
          </div>
        </nav>
        <div className="col-lg-9">{children}</div>
      </div>
    </div>
  );
}
