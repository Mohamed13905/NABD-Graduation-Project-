import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Bell } from 'lucide-react';
import { useEffect, useRef, useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import type { AppNotification } from '../../api';
import { useAuth } from '../../app/auth';
import { Muted } from '../../components/ui';
import { useLang } from '../../i18n';
import { notificationService } from '../../services/notificationService';
import { onNotificationCreated } from '../../services/signalrService';

/** The signed-in patient's notifications. The key holds the user, so nobody sees another person's list. */
export function NotificationBell() {
  const { t, pick, dayMonth, time } = useLang();
  const { user } = useAuth();
  const qc = useQueryClient();
  const navigate = useNavigate();
  const loc = useLocation();
  const bell = useRef<HTMLButtonElement>(null);
  // On small screens the list is pinned under the bell across the whole width, so it never runs off the screen.
  const [top, setTop] = useState<number | null>(null);
  const open = top !== null;
  const setOpen = (v: boolean) => setTop(v ? Math.round(bell.current?.getBoundingClientRect().bottom ?? 0) + 8 : null);
  const key = ['notifications', user?.id];
  const q = useQuery({ queryKey: key, queryFn: notificationService.list, enabled: !!user });
  const read = useMutation({ mutationFn: notificationService.markRead, onSuccess: () => qc.invalidateQueries({ queryKey: ['notifications'] }) });
  // New notifications arrive live. Stops listening when the bell leaves the page.
  useEffect(() => onNotificationCreated(() => {
    void qc.invalidateQueries({ queryKey: ['notifications'] });
    void qc.invalidateQueries({ queryKey: ['conversations'] });
    void qc.invalidateQueries({ queryKey: ['conversation'] });
    void qc.invalidateQueries({ queryKey: ['my-cases'] });
  }), [qc]);
  useEffect(() => setTop(null), [loc]);
  const list = q.data ?? [];
  const unread = list.filter((n) => !n.isRead).length;
  const go = (n: AppNotification) => {
    if (!n.isRead) read.mutate(n.id);
    setOpen(false);
    void navigate(n.conversationId ? `/triage?c=${n.conversationId}` : n.appointmentId ? '/appointments' : '/records');
  };
  const label = t('Notifications');
  return (
    <div className="tw-relative" onBlur={(e) => !e.currentTarget.contains(e.relatedTarget) && setOpen(false)} onKeyDown={(e) => e.key === 'Escape' && setOpen(false)}>
      <button ref={bell} type="button" aria-expanded={open} aria-label={unread ? t('{{label}}, {{n}} unread', { label, n: unread }) : label} title={label} onClick={() => setOpen(!open)} className="tw-relative tw-flex tw-h-10 tw-w-10 tw-items-center tw-justify-center tw-rounded-full tw-border tw-text-[#444444]">
        <Bell size={18} aria-hidden />
        {!!unread && <span className="tw-absolute -tw-end-1 -tw-top-1 tw-min-w-[18px] tw-rounded-full tw-bg-[#E0575B] tw-px-1 tw-text-center tw-text-[10px] tw-leading-[18px] tw-text-white" aria-hidden>{unread}</span>}
      </button>
      {open && (
        <div style={{ top: top ?? undefined }} className="nabd-panel tw-fixed tw-inset-x-3 tw-z-40 tw-rounded-xl sm:tw-absolute sm:!tw-top-full sm:tw-end-0 sm:tw-start-auto sm:tw-mt-2 sm:tw-w-80 tw-border tw-bg-white tw-p-2 tw-shadow-lg">
          <div className="tw-px-2 tw-py-1 tw-text-sm tw-font-medium">{label}</div>
          {!list.length && <div className="tw-px-2 tw-py-3"><Muted>{t('No notifications yet.')}</Muted></div>}
          <div className="tw-max-h-96 tw-overflow-y-auto">
            {list.map((n) => (
              <button key={n.id} type="button" onClick={() => go(n)} className={`tw-block tw-w-full tw-rounded-lg tw-px-2 tw-py-2 tw-text-start tw-text-xs tw-leading-5 hover:tw-bg-[#D2EBE7] ${n.isRead ? 'tw-text-slate-500' : 'tw-text-[#444444]'}`}>
                <span className="tw-flex tw-items-start tw-gap-2">{!n.isRead && <span className="tw-mt-1.5 tw-h-2 tw-w-2 tw-shrink-0 tw-rounded-full tw-bg-[#0B8FAC]" aria-label={t('Unread')} />}<span dir="auto">{pick(n.bodyEn, n.bodyAr)}</span></span>
                <span className="tw-mt-1 tw-block tw-text-[10px] tw-text-slate-500">{dayMonth(n.createdAt)} · {time(n.createdAt)}</span>
              </button>
            ))}
          </div>
        </div>
      )}
    </div>
  );
}
