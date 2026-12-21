import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { ChevronDown, PenLine, UserRound, X } from 'lucide-react';
import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import { useNavigate } from 'react-router-dom';
import type { PatientDocument, PatientRecord } from '../../api';
import { DocTile } from '../../components/Attachment';
import { useNames } from '../../components/catalogue';
import { Btn, Card, ErrorNote, Load, Muted, Overlay } from '../../components/ui';
import { useLang } from '../../i18n';
import { queueService } from '../../services/queueService';
import { recordsService } from '../../services/recordsService';
import { ageOf } from './age';
import { Prescription } from './Prescription';

const OpenPatient = createContext<(id: string) => void>(() => undefined);

export const useOpenPatient = () => useContext(OpenPatient);

/** Patient name that opens the quick record. */
export function PatientLink({ id, nameEn, nameAr }: { id?: string; nameEn: string; nameAr: string }) {
  const { pick } = useLang();
  const open = useOpenPatient();
  return id ? <button type="button" onClick={() => open(id)} className="tw-text-[#0B8FAC] tw-underline-offset-2 hover:tw-underline">{pick(nameEn, nameAr)}</button> : <span>{pick(nameEn, nameAr)}</span>;
}

const CHIP = 'tw-rounded-full tw-bg-red-500/10 tw-px-3 tw-py-1 tw-text-xs tw-text-red-600';

function Summary({ p }: { p: PatientRecord }) {
  const { t, pick } = useLang();
  return (
    <Card cls="tw-space-y-3">
      <div className="tw-flex tw-items-center tw-gap-3"><span className="tw-flex tw-h-12 tw-w-12 tw-items-center tw-justify-center tw-rounded-full tw-bg-[#D2EBE7] tw-text-[#0B8FAC]"><UserRound size={24} aria-hidden /></span><div><div className="tw-text-lg tw-font-medium">{pick(p.nameEn, p.nameAr)}</div><div className="tw-text-sm tw-text-slate-500">{t('Age: ')}{ageOf(p.dob)} · {t('Blood type: ')}<span dir="ltr">{p.bloodType || '—'}</span></div></div></div>
      <div className="tw-flex tw-flex-wrap tw-gap-2">
        {!p.allergies.length && !p.chronic.length && <span className="tw-text-xs tw-text-slate-500">{t('No recorded allergies or chronic conditions')}</span>}
        {p.allergies.map((a) => <span key={a} className={CHIP}>{t('Allergy: ')}{a}</span>)}
        {p.chronic.map((c) => <span key={c} className={CHIP}>{t('Chronic: ')}{c}</span>)}
      </div>
    </Card>
  );
}

function Visits({ p }: { p: PatientRecord }) {
  const { pick, date } = useLang();
  const q = useQuery({ queryKey: ['visits', p.id], queryFn: () => recordsService.visits(p.id) });
  const [open, setOpen] = useState('');
  return (
    <Load q={q}>
      {(list) => (
        <div className="tw-space-y-2">
          {list.map((v) => (
            <div key={v.id} className="tw-overflow-hidden tw-rounded-2xl tw-border">
              <button type="button" aria-expanded={open === v.id} onClick={() => setOpen(open === v.id ? '' : v.id)} className="tw-flex tw-w-full tw-items-center tw-justify-between tw-gap-3 tw-p-3 tw-text-start"><span><div className="tw-text-sm tw-font-medium">{date(v.date)}</div><div className="tw-text-xs tw-text-slate-500">{pick(v.diagnosisEn, v.diagnosisAr)}</div></span><span className={`tw-transition-transform ${open === v.id ? 'tw-rotate-180' : ''}`}><ChevronDown size={18} aria-hidden /></span></button>
              {open === v.id && <div className="tw-border-t tw-p-3"><Prescription visit={v} name={pick(p.nameEn, p.nameAr)} dob={p.dob} /></div>}
            </div>
          ))}
        </div>
      )}
    </Load>
  );
}

/** A file the patient sent to this specialty, with the patient's note and the doctor's comment. */
function Sent({ d }: { d: PatientDocument }) {
  const { t, dayMonth } = useLang();
  const names = useNames();
  const qc = useQueryClient();
  const [comment, setComment] = useState('');
  const review = useMutation({
    mutationFn: () => recordsService.review(d.id, comment.trim()),
    onSuccess: () => { setComment(''); void qc.invalidateQueries({ queryKey: ['documents', d.patientId] }); },
  });
  const label = t('Comment for the patient');
  return (
    <div className="tw-col-span-2 tw-grid tw-grid-cols-[96px_1fr] tw-items-start tw-gap-3 tw-rounded-2xl tw-border tw-p-2 tw-text-sm">
      <DocTile a={d.attachment} small />
      <div className="tw-space-y-2">
        <div className="tw-text-xs tw-text-slate-500">{d.kind === 'radiology' ? t('Radiology') : t('Lab test')} · {names.specialty(d.specialtyKey ?? null)} · {dayMonth(d.createdAt)}</div>
        {d.note && <p className="prewrap" dir="auto">{t('Patient note: ')}{d.note}</p>}
        {d.doctorComment ? <p className="prewrap tw-rounded-xl tw-bg-[#D2EBE7] tw-p-2" dir="auto">{d.doctorComment}</p> : (
          <>
            <textarea value={comment} onChange={(e) => setComment(e.target.value)} rows={2} dir="auto" aria-label={label} placeholder={label} className="tw-w-full tw-rounded-xl tw-border tw-p-2 tw-text-sm" />
            <ErrorNote error={review.error} />
            <Btn k="g" cls="!tw-py-1.5" disabled={!comment.trim() || review.isPending} onClick={() => review.mutate()}>{t('Send comment')}</Btn>
          </>
        )}
      </div>
    </div>
  );
}

function Documents({ id }: { id: string }) {
  const { t } = useLang();
  const q = useQuery({ queryKey: ['documents', id], queryFn: () => recordsService.documents(id) });
  return <Load q={q}>{(docs) => <div className="tw-grid tw-grid-cols-2 tw-gap-3">{!docs.length && <div className="tw-col-span-2"><Muted>{t('No uploaded documents')}</Muted></div>}{docs.map((d) => (d.specialtyKey ? <Sent key={d.id} d={d} /> : <DocTile key={d.id} a={d.attachment} small />))}</div>}</Load>;
}

function Drawer({ id, started, onStart, onClose }: { id: string; started: boolean; onStart: () => void; onClose: () => void }) {
  const { t } = useLang();
  const [shown, setShown] = useState(false);
  const [tab, setTab] = useState(0);
  const patient = useQuery({ queryKey: ['patient', id], queryFn: () => recordsService.patient(id) });
  const queue = useQuery({ queryKey: ['doctor-queue'], queryFn: queueService.doctorQueue });
  useEffect(() => { const timer = setTimeout(() => setShown(true), 15); return () => clearTimeout(timer); }, []);
  const close = () => { setShown(false); setTimeout(onClose, 250); };
  const seen = started || queue.data?.some((x) => x.patientId === id && x.status !== 'Waiting');
  const title = t('Quick Patient Record');
  return (
    <Overlay label={title} onClose={close} className={`tw-z-50 tw-bg-black/40 tw-transition-opacity tw-duration-300 ${shown ? 'tw-opacity-100' : 'tw-opacity-0'}`}>
      <div className={`tw-absolute tw-inset-y-0 tw-end-0 tw-flex tw-w-full tw-max-w-[560px] tw-flex-col tw-rounded-s-2xl tw-bg-white tw-shadow-2xl tw-transition-transform tw-duration-300 ${shown ? 'tw-translate-x-0' : 'ltr:tw-translate-x-full rtl:-tw-translate-x-full'}`}>
        <div className="tw-flex tw-items-center tw-justify-between tw-border-b tw-p-4"><h2 className="tw-font-medium">{title}</h2><button type="button" aria-label={t('Close')} onClick={close} className="tw-rounded-full tw-p-1.5 hover:tw-bg-[#D2EBE7]"><X size={20} /></button></div>
        <div className="tw-flex-1 tw-space-y-4 tw-overflow-y-auto tw-p-4">
          <Load q={patient}>
            {(p) => (
              <>
                <Summary p={p} />
                <div className="tw-grid tw-grid-cols-2 tw-gap-1 tw-rounded-full tw-bg-[#D2EBE7] tw-p-1 tw-text-[#444444]">{[t('Past Visits'), t('Labs & Radiology')].map((x, i) => <button key={x} type="button" aria-pressed={tab === i} onClick={() => setTab(i)} className={`tw-rounded-full tw-py-2 tw-text-sm ${tab === i ? 'tw-bg-[#0B8FAC] tw-text-white' : ''}`}>{x}</button>)}</div>
                {tab === 0 ? <Visits p={p} /> : <Documents id={id} />}
              </>
            )}
          </Load>
        </div>
        {patient.data && !seen && <div className="tw-border-t tw-p-4"><Btn cls="tw-w-full !tw-py-3" onClick={() => { onStart(); close(); }}><PenLine size={16} aria-hidden />بدء الكشف / إضافة تشخيص جديد</Btn></div>}
      </div>
    </Overlay>
  );
}

/** Lets every doctor page open a patient's quick record in a side drawer. */
export function PatientDrawerProvider({ children }: { children: ReactNode }) {
  const navigate = useNavigate();
  const [id, setId] = useState<string | null>(null);
  const [started, setStarted] = useState<string[]>([]);
  return (
    <OpenPatient.Provider value={setId}>
      {children}
      {id && <Drawer key={id} id={id} started={started.includes(id)} onStart={() => { setStarted([...started, id]); void navigate(`/doctor/prescriptions?patient=${id}`); }} onClose={() => setId(null)} />}
    </OpenPatient.Provider>
  );
}
