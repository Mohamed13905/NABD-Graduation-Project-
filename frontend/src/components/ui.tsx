import type { UseQueryResult } from '@tanstack/react-query';
import { useEffect, useRef, useSyncExternalStore, type ButtonHTMLAttributes, type ReactNode } from 'react';
import { createPortal } from 'react-dom';
import { useLang } from '../i18n';

const KINDS = {
  p: 'tw-bg-[#0B8FAC] tw-text-white hover:tw-bg-[#097a93]',
  n: 'tw-bg-[#444444] tw-text-white hover:tw-bg-[#333333]',
  g: 'tw-bg-[#2FB67C] tw-text-white hover:tw-opacity-90',
  o: 'tw-border tw-border-[#333333]/30 tw-bg-white tw-text-[#333333] hover:tw-bg-[#D2EBE7]',
  d: 'tw-bg-[#E0575B] tw-text-white hover:tw-opacity-90',
  ow: 'tw-border tw-border-white/70 tw-bg-transparent tw-text-white hover:tw-bg-white/15',
  ob: 'tw-border tw-border-[#0B8FAC] tw-bg-white tw-text-[#0B8FAC] hover:tw-bg-[#D2EBE7]',
};
type Kind = keyof typeof KINDS;

/** Button classes, for links that look like buttons. */
export const btn = (k: Kind = 'p', cls = '') => `tw-inline-flex tw-items-center tw-justify-center tw-gap-2 tw-rounded-full tw-px-5 tw-py-2.5 tw-text-sm tw-font-semibold tw-transition disabled:tw-opacity-40 ${KINDS[k]} ${cls}`;

export function Btn({ k, cls, ...rest }: { k?: Kind; cls?: string } & ButtonHTMLAttributes<HTMLButtonElement>) {
  return <button type="button" {...rest} className={btn(k, cls)} />;
}

/** Lift and glow of every card on hover. */
export const HOVER = 'tw-transition-all tw-duration-300 hover:-tw-translate-y-1 hover:tw-border-[#7BC1B7] hover:tw-shadow-[0_8px_25px_rgba(123,193,183,0.35)]';

export function Card({ children, cls = '' }: { children: ReactNode; cls?: string }) {
  return <div className={`tw-rounded-2xl tw-border tw-border-[#333333]/10 tw-bg-white tw-p-4 tw-shadow-sm ${HOVER} ${cls}`}>{children}</div>;
}

export const Tag = ({ c, children }: { c: string; children: ReactNode }) => <span className={`tw-rounded-full tw-px-2.5 tw-py-0.5 tw-text-[11px] tw-font-medium ${c}`}>{children}</span>;

export function Draft() {
  const { t } = useLang();
  return <span className="tw-inline-flex tw-rounded-full tw-bg-[#F2A93B] tw-px-2.5 tw-py-0.5 tw-text-[11px] tw-font-medium tw-text-[#333333]">{t('AI DRAFT – REVIEW REQUIRED')}</span>;
}

export function Unavailable() {
  const { t } = useLang();
  return <span className="tw-text-xs tw-text-[#E0575B]">{t('Unavailable')}</span>;
}

/** Page heading for screen readers. The design shows none on these pages. */
export const PageName = ({ children }: { children: ReactNode }) => <h1 className="visually-hidden">{children}</h1>;

/** Width and spacing of the patient pages. */
export const Page = ({ name, children }: { name: string; children: ReactNode }) => <div className="tw-mx-auto tw-max-w-5xl tw-p-4 md:tw-p-8"><PageName>{name}</PageName>{children}</div>;

export const Muted = ({ children }: { children: ReactNode }) => <div className="tw-text-sm tw-text-slate-500">{children}</div>;

export function Loading() {
  const { t } = useLang();
  return <div className="tw-flex tw-justify-center tw-p-12"><div className="spinner-border" role="status"><span className="visually-hidden">{t('Loading…')}</span></div></div>;
}

export function ErrorNote({ error, onRetry }: { error: unknown; onRetry?: () => void }) {
  const { t } = useLang();
  if (!error) return null;
  const text = error instanceof Error && error.message ? t(error.message) : t('Something went wrong. Try again.');
  return (
    <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-2 tw-rounded-xl tw-bg-[#E0575B]/10 tw-p-2 tw-text-sm tw-text-[#E0575B]" role="alert" data-error>
      <span>{text}</span>
      {onRetry && <button type="button" className="tw-rounded-full tw-border tw-border-[#E0575B] tw-px-3 tw-py-1 tw-text-xs" onClick={onRetry}>{t('Try again')}</button>}
    </div>
  );
}

/** Shows loading and error states, then the data. */
export function Load<D>({ q, children }: { q: UseQueryResult<D>; children: (data: D) => ReactNode }) {
  if (q.isPending) return <Loading />;
  if (q.isError) return <ErrorNote error={q.error} onRetry={() => void q.refetch()} />;
  return <>{children(q.data)}</>;
}

export function Toggle({ checked, onChange, label }: { checked: boolean; onChange: (v: boolean) => void; label: string }) {
  return (
    <button type="button" role="switch" aria-checked={checked} aria-label={label} onClick={() => onChange(!checked)} className={`tw-relative tw-inline-flex tw-h-6 tw-w-11 tw-items-center tw-rounded-full tw-transition ${checked ? 'tw-bg-[#0B8FAC]' : 'tw-bg-[#DDDDDD]'}`}>
      <span className={`tw-inline-block tw-h-5 tw-w-5 tw-rounded-full tw-bg-white tw-shadow tw-transition ${checked ? 'tw-translate-x-5 rtl:-tw-translate-x-5' : 'tw-translate-x-0.5 rtl:-tw-translate-x-0.5'}`} />
    </button>
  );
}

const FOCUSABLE = 'a[href],button:not([disabled]),input:not([disabled]),select:not([disabled]),textarea:not([disabled])';

/** Dark backdrop that keeps keyboard focus inside. `className` places the content, and clicking outside it closes unless `keepOpen`. */
export function Overlay({ label, onClose, className = 'tw-z-50 tw-items-center tw-bg-black/50 tw-p-4', keepOpen, children }: { label: string; onClose: () => void; className?: string; keepOpen?: boolean; children: ReactNode }) {
  const box = useRef<HTMLDivElement>(null);
  const close = useRef(onClose);
  close.current = onClose;
  useEffect(() => {
    const before = document.activeElement as HTMLElement | null;
    const el = box.current!;
    el.focus({ preventScroll: true });
    const onKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') close.current();
      if (e.key !== 'Tab') return;
      const items = el.querySelectorAll<HTMLElement>(FOCUSABLE);
      const [first, last] = [items[0], items[items.length - 1]];
      if (e.shiftKey && (document.activeElement === first || document.activeElement === el)) { e.preventDefault(); last?.focus(); }
      else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); first?.focus(); }
    };
    document.addEventListener('keydown', onKey);
    return () => { document.removeEventListener('keydown', onKey); before?.focus({ preventScroll: true }); };
  }, []);
  return createPortal(
    <div ref={box} role="dialog" aria-modal="true" aria-label={label} tabIndex={-1} className={`tw-fixed tw-inset-0 tw-flex tw-justify-center tw-outline-none ${className}`} onClick={(e) => !keepOpen && e.target === e.currentTarget && onClose()}>{children}</div>,
    document.body,
  );
}

/** Returns a small copy of an image, as text that can be stored. */
export async function shrinkImage(file: File, max: number): Promise<string> {
  const bmp = await createImageBitmap(file);
  const scale = Math.min(1, max / Math.max(bmp.width, bmp.height));
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(bmp.width * scale);
  canvas.height = Math.round(bmp.height * scale);
  canvas.getContext('2d')!.drawImage(bmp, 0, 0, canvas.width, canvas.height);
  return canvas.toDataURL('image/jpeg', 0.8);
}

/** A hidden file input, and the function that opens it. */
export function useFilePicker(accept: string, onPick: (files: File[]) => void, multiple = false): [ReactNode, () => void] {
  const input = useRef<HTMLInputElement>(null);
  const change = (e: { target: HTMLInputElement }) => {
    const files = [...(e.target.files ?? [])];
    e.target.value = '';
    if (files.length) onPick(files);
  };
  return [<input key="file" ref={input} type="file" hidden multiple={multiple} accept={accept} data-testid="file" onChange={change} />, () => input.current?.click()];
}

// ---- Toast ----
let message = '';
let timer: ReturnType<typeof setTimeout>;
const subs = new Set<() => void>();
const setMessage = (m: string) => { message = m; subs.forEach((s) => s()); };
export function toast(text: string) {
  clearTimeout(timer);
  setMessage(text);
  timer = setTimeout(() => setMessage(''), 2500);
}
export function ToastHost() {
  const text = useSyncExternalStore((s) => { subs.add(s); return () => subs.delete(s); }, () => message);
  return <div role="status" aria-live="polite" className="tw-pointer-events-none tw-fixed tw-inset-x-0 tw-bottom-20 tw-z-[60] tw-flex tw-justify-center">{text && <div className="tw-rounded-xl tw-bg-[#333333] tw-px-4 tw-py-2 tw-text-sm tw-text-white">{text}</div>}</div>;
}
