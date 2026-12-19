import type { UseQueryResult } from '@tanstack/react-query';
import { X } from 'lucide-react';
import { useEffect, useRef, useState, useSyncExternalStore, type ReactNode } from 'react';
import { createPortal } from 'react-dom';
import { useLang } from '../i18n';

export function Loading() {
  const { t } = useLang();
  return (
    <div className="d-flex justify-content-center p-5">
      <div className="spinner-border text-primary" role="status"><span className="visually-hidden">{t('Loading…')}</span></div>
    </div>
  );
}

export function ErrorNote({ error, onRetry }: { error: unknown; onRetry?: () => void }) {
  const { t } = useLang();
  if (!error) return null;
  const text = error instanceof Error && error.message ? t(error.message) : t('Something went wrong. Try again.');
  return (
    <div className="alert alert-danger d-flex flex-wrap align-items-center justify-content-between gap-2 py-2 mb-0" role="alert">
      <span>{text}</span>
      {onRetry && <button type="button" className="btn btn-sm btn-outline-danger" onClick={onRetry}>{t('Try again')}</button>}
    </div>
  );
}

/** Shows loading and error states, then the data. */
export function Load<T>({ q, children }: { q: UseQueryResult<T>; children: (data: T) => ReactNode }) {
  if (q.isPending) return <Loading />;
  if (q.isError) return <ErrorNote error={q.error} onRetry={() => void q.refetch()} />;
  return <>{children(q.data)}</>;
}

export function Card({ title, action, children, className = '' }: { title?: ReactNode; action?: ReactNode; children: ReactNode; className?: string }) {
  return (
    <section className={`card nabd-card ${className}`}>
      <div className="card-body">
        {title && (
          <div className="d-flex flex-wrap align-items-center justify-content-between gap-2 mb-3">
            <h2 className="h6 mb-0">{title}</h2>
            {action}
          </div>
        )}
        {children}
      </div>
    </section>
  );
}

export const Empty = ({ children }: { children: ReactNode }) => <p className="text-body-secondary mb-0 py-2">{children}</p>;

export function Stat({ label, value }: { label: string; value: ReactNode }) {
  return (
    <div className="card nabd-card h-100"><div className="card-body">
      <div className="small text-body-secondary">{label}</div>
      <div className="fs-4 fw-bold">{value}</div>
    </div></div>
  );
}

export function PageTitle({ children, lead }: { children: ReactNode; lead?: ReactNode }) {
  return (
    <header className="mb-4">
      <h1 className="h3 mb-1">{children}</h1>
      {lead && <p className="text-body-secondary mb-0">{lead}</p>}
    </header>
  );
}

export function Toggle({ checked, onChange, label, disabled }: { checked: boolean; onChange: (v: boolean) => void; label: string; disabled?: boolean }) {
  return (
    <div className="form-check form-switch mb-0">
      <input className="form-check-input" type="checkbox" role="switch" aria-label={label} checked={checked} disabled={disabled} onChange={(e) => onChange(e.target.checked)} />
    </div>
  );
}

export function Modal({ title, onClose, children }: { title: string; onClose: () => void; children: ReactNode }) {
  const { t } = useLang();
  const box = useRef<HTMLDivElement>(null);
  const close = useRef(onClose);
  close.current = onClose;
  useEffect(() => {
    const before = document.activeElement as HTMLElement | null;
    box.current?.focus();
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') close.current();
      if (e.key !== 'Tab' || !box.current) return;
      const items = box.current.querySelectorAll<HTMLElement>('a[href],button:not([disabled]),input:not([disabled]),select:not([disabled]),textarea:not([disabled])');
      const first = items[0];
      const last = items[items.length - 1];
      if (e.shiftKey && (document.activeElement === first || document.activeElement === box.current)) { e.preventDefault(); last?.focus(); }
      else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); first?.focus(); }
    };
    document.addEventListener('keydown', onKey);
    document.body.style.overflow = 'hidden';
    return () => {
      document.removeEventListener('keydown', onKey);
      document.body.style.overflow = '';
      before?.focus();
    };
  }, []);
  return createPortal(
    <div className="nabd-modal" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div ref={box} className="modal-content nabd-modal-box" role="dialog" aria-modal="true" aria-label={title} tabIndex={-1}>
        <div className="d-flex align-items-center justify-content-between gap-3 p-3 border-bottom">
          <h2 className="h5 mb-0">{title}</h2>
          <button type="button" className="btn btn-sm btn-link text-body" onClick={onClose} aria-label={t('Close')}><X size={20} /></button>
        </div>
        <div className="p-3">{children}</div>
      </div>
    </div>,
    document.body,
  );
}

/** A button that asks once more before acting. */
export function ConfirmButton({ label, question, onConfirm, className = 'btn btn-sm btn-outline-danger' }: { label: string; question: string; onConfirm: () => void; className?: string }) {
  const { t } = useLang();
  const [open, setOpen] = useState(false);
  return (
    <>
      <button type="button" className={className} onClick={() => setOpen(true)}>{label}</button>
      {open && (
        <Modal title={label} onClose={() => setOpen(false)}>
          <p>{question}</p>
          <div className="d-flex justify-content-end gap-2">
            <button type="button" className="btn btn-outline-secondary" onClick={() => setOpen(false)}>{t('Go back')}</button>
            <button type="button" className="btn btn-danger" onClick={() => { setOpen(false); onConfirm(); }}>{label}</button>
          </div>
        </Modal>
      )}
    </>
  );
}

// ---- Toast ----
let message = '';
let timer: ReturnType<typeof setTimeout>;
const subs = new Set<() => void>();
const setMessage = (m: string) => { message = m; subs.forEach((s) => s()); };
export function toast(text: string) {
  clearTimeout(timer);
  setMessage(text);
  timer = setTimeout(() => setMessage(''), 3500);
}
export function ToastHost() {
  const text = useSyncExternalStore((s) => { subs.add(s); return () => subs.delete(s); }, () => message);
  return <div className="nabd-toast" role="status" aria-live="polite">{text && <div>{text}</div>}</div>;
}
