import { Atom, BookOpen, FlaskConical, Heart, HeartPulse, IdCard, ScanLine, Star, Stethoscope, UserRound } from 'lucide-react';
import { useState, type ReactNode } from 'react';
import { Link, Outlet, useNavigate } from 'react-router-dom';
import type { Doctor } from '../../api';
import { useAuth } from '../../app/auth';
import { useBook } from '../../app/useBook';
import { useBranches, useDoctors, useSpecialties } from '../../components/catalogue';
import { FIGURES, gradient, ratingOf, REVIEWS, STRENGTHS } from '../../components/demoContent';
import { SpecialtyIcon } from '../../components/icons';
import { Btn, btn, Load, Unavailable } from '../../components/ui';
import { useLang } from '../../i18n';
import { Branches } from './Branches';
import { Footer, scrollToId } from './Footer';

const FIGURE_ICONS = [Atom, Heart, BookOpen, IdCard];

const Section = ({ id, alt, children }: { id: string; alt?: boolean; children: ReactNode }) => <section id={id} className={`tw-py-20 ${alt ? 'tw-bg-[#F8FAFC]' : 'tw-bg-white'}`}><div className="tw-mx-auto tw-max-w-6xl tw-px-5">{children}</div></section>;

const Heading = ({ title, lead }: { title: string; lead: string }) => (
  <div className="tw-mb-12 tw-text-center"><h2 className="tw-text-3xl tw-font-medium tw-text-[#444444] md:tw-text-4xl">{title}</h2><div className="tw-mx-auto tw-mt-4 tw-h-1 tw-w-12 tw-rounded-full tw-bg-brand" /><p className="tw-mx-auto tw-mt-4 tw-max-w-2xl tw-text-slate-500">{lead}</p></div>
);

const Stars = ({ size }: { size: number }) => <>{[0, 1, 2, 3, 4].map((k) => <Star key={k} size={size} fill="currentColor" aria-hidden />)}</>;

function DoctorCard({ d, index, open }: { d: Doctor; index: number; open: boolean }) {
  const { t, pick, money, weekdays } = useLang();
  const book = useBook();
  const name = pick(d.nameEn, d.nameAr);
  const rating = ratingOf(d.id);
  return (
    <div className={`tw-group tw-overflow-hidden tw-rounded-2xl tw-border tw-border-transparent tw-bg-white tw-shadow-md tw-transition-all tw-duration-300 hover:-tw-translate-y-1 hover:tw-border-brand2 hover:tw-shadow-[0_8px_25px_rgba(123,193,183,0.35)] ${open ? '' : 'tw-opacity-75'}`}>
      <div className={`tw-flex tw-h-52 tw-items-center tw-justify-center tw-bg-gradient-to-br tw-text-white/80 ${gradient(index)}`}><UserRound size={88} strokeWidth={1.5} aria-hidden /></div>
      <div className="tw-space-y-1 tw-p-5 tw-text-center">
        <div className="tw-text-lg tw-font-medium tw-text-[#444444]">{name}</div>
        <div className="tw-font-medium tw-text-brand">{pick(d.titleEn, d.titleAr)}</div>
        <div className="tw-text-sm tw-text-slate-500">{t('Experience {{n}} years', { n: d.years })}</div>
        <div className="tw-flex tw-items-center tw-justify-center tw-gap-3 tw-pt-1 tw-text-xs tw-text-slate-500">
          {rating && <span className="tw-flex tw-items-center tw-gap-1 tw-text-[#F2A93B]"><Star size={13} fill="currentColor" aria-hidden />{rating}</span>}
          <span>{money(d.fee)}</span><span>{weekdays(d.weekdays)}</span>
        </div>
        <Btn cls="tw-mt-3 tw-w-full" disabled={!open} onClick={() => book(`?doctor=${d.id}`)}>{open ? t('Book with {{name}}', { name }) : t('Unavailable')}</Btn>
      </div>
    </div>
  );
}

function About() {
  const { t } = useLang();
  return (
    <Section id="about">
      <div className="tw-grid tw-items-center tw-gap-12 md:tw-grid-cols-2">
        <div className="tw-relative tw-flex tw-h-96 tw-items-center tw-justify-center tw-overflow-hidden tw-rounded-2xl tw-bg-gradient-to-br tw-from-brand2 tw-to-brand tw-text-white/80"><Stethoscope size={120} strokeWidth={1.2} aria-hidden /></div>
        <div>
          <h2 className="tw-text-3xl tw-font-medium tw-text-[#444444]">{t('About Us')}</h2>
          <div className="tw-mt-3 tw-h-0.5 tw-w-14 tw-bg-brand" />
          <p className="tw-mt-5 tw-leading-8 tw-text-slate-500">{t('NABD brings experienced consultants, modern diagnostic equipment and a friendly team together so every patient receives clear, personal and safe care, from the first booking to the follow-up.')}</p>
          <div className="tw-mt-6 tw-space-y-5">
            {STRENGTHS.map(([label, n]) => <div key={label}><div className="tw-flex tw-justify-between tw-text-sm"><span className="tw-font-medium">{t(label)}</span><span className="tw-text-xs">{n}%</span></div><div className="tw-mt-1 tw-h-1.5 tw-rounded-full tw-bg-[#DDDDDD]"><div className="tw-h-1.5 tw-rounded-full tw-bg-brand" style={{ width: `${n}%` }} /></div></div>)}
          </div>
        </div>
      </div>
      <div className="tw-mt-14 tw-grid tw-grid-cols-2 tw-gap-6 tw-border-t tw-pt-10 tw-text-center md:tw-grid-cols-4">
        {FIGURES.map(([n, label], i) => { const Icon = FIGURE_ICONS[i]; return <div key={label} className="tw-space-y-2 tw-text-brand"><div className="tw-flex tw-justify-center"><Icon size={36} strokeWidth={1.3} aria-hidden /></div><div className="tw-text-3xl tw-font-medium tw-text-[#444444]">{n}</div><div className="tw-text-sm tw-text-slate-500">{t(label)}</div></div>; })}
      </div>
    </Section>
  );
}

/** The only departments on the home page, in this order: key, icon, English name, Arabic name. A sixth box joins labs and radiology. */
const HOME_SPECIALTIES = [
  ['dermatology', 'Sparkles', 'Dermatology', 'الجلدية'],
  ['orthopedics', 'Bone', 'Orthopedics', 'العظام'],
  ['physical_therapy', 'Activity', 'Physiotherapy', 'العلاج الطبيعي'],
  ['ent', 'Ear', 'ENT', 'الأنف والأذن والحنجرة'],
  ['internal_medicine', 'Stethoscope', 'Internal Medicine', 'باطنة عامة'],
] as const;

const BOX = 'tw-group tw-flex tw-aspect-square tw-flex-col tw-items-center tw-justify-center tw-gap-1.5 tw-rounded-3xl tw-border tw-border-transparent tw-bg-white tw-p-2 tw-text-center tw-shadow-md tw-transition-all tw-duration-300 hover:-tw-translate-y-1 hover:tw-border-brand2 hover:tw-shadow-[0_8px_25px_rgba(123,193,183,0.35)] active:tw-scale-[0.98] disabled:tw-pointer-events-none disabled:tw-opacity-60 sm:tw-gap-3 sm:tw-p-6';
const BOX_ICON = 'tw-flex tw-h-11 tw-w-11 tw-items-center tw-justify-center tw-rounded-2xl tw-bg-brand-soft tw-text-brand tw-transition group-hover:tw-bg-brand group-hover:tw-text-white sm:tw-h-20 sm:tw-w-20 [&_svg]:tw-h-6 [&_svg]:tw-w-6 sm:[&_svg]:tw-h-9 sm:[&_svg]:tw-w-9';
const BOX_NAME = 'tw-text-sm tw-font-medium tw-leading-snug tw-text-[#444444] sm:tw-text-xl';
const BOX_ACTION = 'tw-text-xs tw-text-brand sm:tw-text-sm';

/** Departments, with the doctors of the chosen one listed underneath. */
function Departments({ doctors }: { doctors: ReactNode }) {
  const { t } = useLang();
  return <Section id="services" alt><Heading title={t('Our Departments')} lead={t('Specialized departments, from standard consultations to smart AI tools')} />{doctors}</Section>;
}

export function HomePage() {
  const { t, pick } = useLang();
  const { user } = useAuth();
  const navigate = useNavigate();
  const book = useBook();
  const specialties = useSpecialties();
  const doctors = useDoctors();
  const branches = useBranches();
  const [filter, setFilter] = useState<string | null>(null);
  const chosen = specialties.data?.find((s) => s.key === filter);
  const isOpen = (d: Doctor) => d.isActive && !!specialties.data?.some((s) => s.key === d.specialtyKey && s.isActive && s.isBookable);
  const cards = (key?: string) => <Load q={doctors}>{(list) => <div className="tw-grid tw-gap-6 md:tw-grid-cols-3">{list.map((d, i) => (!key || d.specialtyKey === key) && <DoctorCard key={d.id} d={d} index={i} open={isOpen(d)} />)}</div>}</Load>;
  return (
    <div>
      <section className="tw-relative tw-overflow-hidden tw-bg-gradient-to-br tw-from-[#333333] tw-via-brand-deep tw-to-brand tw-py-28 tw-text-center tw-text-white">
        <div className="tw-absolute -tw-end-10 -tw-top-10 tw-text-white/10"><HeartPulse size={360} strokeWidth={1} aria-hidden /></div>
        <div className="tw-relative tw-mx-auto tw-max-w-3xl tw-px-5">
          <h1 className="tw-text-4xl tw-font-medium md:tw-text-6xl">{t('Your health is our priority')}</h1>
          <p className="tw-mt-4 tw-text-lg tw-text-white/85">{t('Comprehensive medical care for every member of your family')}</p>
          <div className="tw-mt-8 tw-flex tw-flex-wrap tw-justify-center tw-gap-3">
            <Btn cls="!tw-px-8 !tw-py-3" onClick={() => book()}>{t('Book Appointment')}</Btn>
            <Link className={btn('ow', '!tw-px-8 !tw-py-3')} to="/triage">{t('Start AI Triage')}</Link>
          </div>
        </div>
      </section>
      <About />
      <Departments doctors={
        <Load q={specialties}>
          {(list) => (
            <>
              <div className="tw-mx-auto tw-grid tw-max-w-4xl tw-grid-cols-2 tw-gap-4 sm:tw-gap-6 md:tw-grid-cols-3">
                {HOME_SPECIALTIES.map(([key, icon, en, ar]) => {
                  const isOpen = list.some((s) => s.key === key && s.isActive && s.isBookable);
                  return (
                    <button key={key} type="button" disabled={!isOpen} onClick={() => { setFilter(key); scrollToId('flt'); }} className={BOX}>
                      <span className={BOX_ICON}><SpecialtyIcon name={icon} strokeWidth={1.6} /></span>
                      <span className={BOX_NAME}>{pick(en, ar)}</span>
                      <span className={BOX_ACTION}>{isOpen ? t('Book a doctor') : <Unavailable />}</span>
                    </button>
                  );
                })}
                <button type="button" onClick={() => navigate('/check-labs')} className={BOX}>
                  <span className="tw-flex tw-gap-2 sm:tw-gap-3"><span className={BOX_ICON}><FlaskConical strokeWidth={1.6} aria-hidden /></span><span className={BOX_ICON}><ScanLine strokeWidth={1.6} aria-hidden /></span></span>
                  <span className={BOX_NAME}>{pick('Lab Tests & Radiology', 'التحاليل والأشعة')}</span>
                  <span className={BOX_ACTION}>{t('Open smart tool')}</span>
                </button>
              </div>
              {chosen && (
                <div id="flt" className="tw-mt-14">
                  <div className="tw-mb-6 tw-flex tw-items-center tw-justify-between"><h3 className="tw-text-xl tw-font-medium">{t('Doctors in {{name}}', { name: pick(chosen.nameEn, chosen.nameAr) })}</h3><button type="button" className="tw-text-sm tw-text-brand" onClick={() => setFilter(null)}>{t('Clear filter')}</button></div>
                  {cards(chosen.key)}
                </div>
              )}
            </>
          )}
        </Load>
      } />
      <Section id="team"><Heading title={t('Meet Our Medical Team')} lead={t('Experienced specialists dedicated to your best care')} />{cards()}</Section>
      <Section id="reviews" alt>
        <Heading title={t('What Our Patients Say')} lead={t('Hear from our satisfied patients')} />
        <div className="tw-grid tw-gap-6 md:tw-grid-cols-3">
          {REVIEWS.map(([text, name, dept]) => (
            <div key={name} className="tw-rounded-2xl tw-border tw-border-transparent tw-bg-white tw-p-6 tw-shadow-md tw-transition-all tw-duration-300 hover:-tw-translate-y-1 hover:tw-border-brand2 hover:tw-shadow-[0_8px_25px_rgba(123,193,183,0.35)]">
              <div className="tw-flex tw-gap-1 tw-text-[#F2A93B]"><Stars size={18} /></div>
              <p className="tw-mt-4 tw-text-sm tw-leading-7 tw-text-slate-500">“{t(text)}”</p><div className="tw-my-4 tw-border-t" />
              <div className="tw-font-medium tw-text-[#444444]">{t(name)}</div><div className="tw-text-sm tw-text-brand">{t(dept)}</div>
            </div>
          ))}
        </div>
        <div className="tw-mt-8 tw-rounded-2xl tw-bg-white tw-p-8 tw-text-center tw-shadow-md"><div className="tw-flex tw-items-center tw-justify-center tw-gap-2 tw-text-2xl tw-font-medium tw-text-[#444444]">4.9/5 <span className="tw-flex tw-text-[#F2A93B]"><Stars size={22} /></span></div><div className="tw-mt-2 tw-text-sm tw-text-slate-500">{t('Based on 500+ patient reviews')}</div></div>
      </Section>
      <Section id="locations"><Heading title={t('Locations & Working Hours')} lead={t('Visit any of our branches')} /><Load q={branches}>{(list) => <Branches list={list} />}</Load></Section>
      <Footer />
      {user?.role !== 'Doctor' && user?.role !== 'Admin' && <Link to="/triage" className="tw-fixed tw-bottom-4 tw-left-4 tw-z-30 tw-flex tw-items-center tw-gap-2 tw-rounded-full tw-bg-brand tw-px-4 tw-py-2.5 tw-text-white tw-shadow-lg tw-transition hover:tw-bg-brand-deep"><HeartPulse size={20} aria-hidden />NABD AI</Link>}
      <Outlet />
    </div>
  );
}
