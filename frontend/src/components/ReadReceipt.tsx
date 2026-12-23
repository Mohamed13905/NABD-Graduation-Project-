import type { MessageStatus } from '../api';
import { useLang } from '../i18n';

/**
 * One check for sent, two for delivered, two in the clinic's colour for read. The colours are in app.css.
 * The second check is always there and only fades in, so nothing beside it moves.
 */
export function ReadReceipt({ status, deliveredAt, readAt }: { status: MessageStatus; deliveredAt?: string; readAt?: string }) {
  const { t, date, time } = useLang();
  const label = status === 'read' ? t('Read') : status === 'delivered' ? t('Delivered') : t('Sent');
  const at = status === 'read' ? readAt : status === 'delivered' ? deliveredAt : undefined;
  const text = at ? `${label} · ${date(at)}, ${time(at)}` : label;
  return (
    <span role="img" aria-label={text} title={text} data-status={status} className="receipt">
      <svg viewBox="0 0 17 12" width="17" height="12" fill="none" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" strokeLinejoin="round" aria-hidden>
        <path d="M1.5 6.5 4.7 9.7 11 2.3" />
        <path className="receipt-second" d="m8.6 9.1.6.6 6.3-7.4" />
      </svg>
    </span>
  );
}
