import { useEffect, useRef, type RefObject } from 'react';
import type { DirectMessage } from '../../api';
import type { LiveChange } from '../../services/signalrService';

/** Applies a live receipt to the messages on screen. A message only moves forward, so a late "delivered" cannot undo "read". */
export function applyReceipt(list: DirectMessage[], { messageIds = [], deliveredAt, readAt }: LiveChange): DirectMessage[] {
  const ids = new Set(messageIds);
  return list.map((m) => {
    if (!ids.has(m.id) || m.status === 'read') return m;
    if (readAt) return { ...m, status: 'read', readAt, deliveredAt: m.deliveredAt ?? readAt };
    return deliveredAt ? { ...m, status: 'delivered', deliveredAt: m.deliveredAt ?? deliveredAt } : m;
  });
}

const SETTLE_MS = 400;

/**
 * Calls mark with the newest unread message on screen, once it has stayed there a moment and the tab is visible.
 * Each message ends with an element that has data-message; seeing that counts, so a long message can be read too.
 * @param unread ids of the received messages that are not read yet, oldest first.
 */
export function useMarkRead(box: RefObject<HTMLElement>, unread: string[], mark: (lastId: string) => Promise<void>): void {
  const latest = useRef(mark);
  useEffect(() => { latest.current = mark; });
  const key = unread.join();
  useEffect(() => {
    if (!key || !box.current || typeof IntersectionObserver === 'undefined') return;
    const ids = key.split(',');
    const onScreen = new Set<string>();
    let sent = -1;
    let timer: ReturnType<typeof setTimeout>;
    const flush = () => {
      if (document.visibilityState !== 'visible') return;
      const last = ids.reduce((at, id, i) => (onScreen.has(id) ? i : at), -1);
      if (last <= sent) return;
      const before = sent;
      sent = last;
      // After a failure, the next scroll or return to the tab tries again.
      latest.current(ids[last]).catch(() => { sent = before; });
    };
    const soon = () => { clearTimeout(timer); timer = setTimeout(flush, SETTLE_MS); };
    const watch = new IntersectionObserver((entries) => {
      entries.forEach((e) => { const id = (e.target as HTMLElement).dataset.message!; if (e.isIntersecting) onScreen.add(id); else onScreen.delete(id); });
      soon();
    }, { root: box.current });
    box.current.querySelectorAll<HTMLElement>('[data-message]').forEach((el) => { if (ids.includes(el.dataset.message!)) watch.observe(el); });
    document.addEventListener('visibilitychange', soon);
    return () => { clearTimeout(timer); watch.disconnect(); document.removeEventListener('visibilitychange', soon); };
  }, [key, box]);
}
