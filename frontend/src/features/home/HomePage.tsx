import { useQuery } from '@tanstack/react-query';
import { Atom, BookOpen, Camera, Heart, HeartPulse, IdCard, Star, Stethoscope, UserRound } from 'lucide-react';
import { useState, type ReactNode } from 'react';
import { Link, Outlet, useNavigate } from 'react-router-dom';
import { api, type Doctor } from '../../api';
import { useAuth } from '../../app/auth';
import { useBook } from '../../app/useBook';
import { useBranches, useDoctors, useSpecialties } from '../../components/catalogue';
import { FIGURES, gradient, ratingOf, REVIEWS, STRENGTHS } from '../../components/demoContent';
import { SpecialtyIcon } from '../../components/icons';
import { Btn, btn, Load, Unavailable } from '../../components/ui';
import { useLang } from '../../i18n';
import { Articles } from './Articles';
import { Branches } from './Branches';
import { Footer, scrollToId } from './Footer';

const FIGURE_ICONS = [Atom, Heart, BookOpen, IdCard];

const Section = ({ id, alt, children }: { id: string; alt?: boolean; children: ReactNode }) => <section id={id} className={`tw-py-20 ${alt ? 'tw-bg-[#F8FAFC]' : 'tw-bg-white'}`}><div className="tw-mx-auto tw-max-w-6xl tw-px-5">{children}</div></section>;

const Heading = ({ title, lead }: { title: string; lead: string }) => (
  <div className="tw-mb-12 tw-text-center"><h2 className="tw-text-3xl tw-font-semibold tw-text-[#444444] md:tw-text-4xl">{title}</h2><div className="tw-mx-auto tw-mt-4 tw-h-1 tw-w-12 tw-rounded-full tw-bg-[#0B8FAC]" /><p className="tw-mx-auto tw-mt-4 tw-max-w-2xl tw-font-light tw-text-slate-500">{lead}</p></div>
);

const Stars = ({ size }: { size: number }) => <>{[0, 1, 2, 3, 4].map((k) => <Star key={k} size={size} fill="currentColor" aria-hidden />)}</>;

function DoctorCard({ d, index, open }: { d: Doctor; index: number; open: boolean }) {
  const { t, pick, money, weekdays } = useLang();
  const book = useBook();
  const name = pick(d.nameEn, d.nameAr);
  const rating = ratingOf(d.id);
  return (
    <div className={`tw-group tw-overflow-hidden tw-rounded-2xl tw-border tw-border-transparent tw-bg-white tw-shadow-md tw-transition-all tw-duration-300 hover:-tw-translate-y-1 hover:tw-border-[#7BC1B7] hover:tw-shadow-[0_8px_25px_rgba(123,193,183,0.35)] ${open ? '' : 'tw-opacity-75'}`}>
      <div className={`tw-flex tw-h-52 tw-items-center tw-justify-center tw-bg-gradient-to-br tw-text-white/80 ${gradient(index)}`}><UserRound size={88} strokeWidth={1.5} aria-hidden /></div>
      <div className="tw-space-y-1 tw-p-5 tw-text-center">
        <div className="tw-text-lg tw-font-medium tw-text-[#444444]">{name}</div>
        <div className="tw-font-medium tw-text-[#0B8FAC]">{pick(d.titleEn, d.titleAr)}</div>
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
        <div className="tw-relative tw-flex tw-h-96 tw-items-center tw-justify-center tw-overflow-hidden tw-rounded-2xl tw-bg-gradient-to-br tw-from-[#7BC1B7] tw-to-[#0B8FAC] tw-text-white/80"><Stethoscope size={120} strokeWidth={1.2} aria-hidden /></div>
        <div>
          <h2 className="tw-text-3xl tw-font-semibold tw-text-[#444444]">{t('About Us')}</h2>
          <div className="tw-mt-3 tw-h-0.5 tw-w-14 tw-bg-[#0B8FAC]" />
          <p className="tw-mt-5 tw-font-light tw-leading-8 tw-text-slate-500">{t('NABD brings experienced consultants, modern diagnostic equipment and a friendly team together so every patient receives clear, personal and safe care, from the first booking to the follow-up.')}</p>
          <div className="tw-mt-6 tw-space-y-5">
            {STRENGTHS.map(([label, n]) => <div key={label}><div className="tw-flex tw-justify-between tw-text-sm"><span className="tw-font-medium">{t(label)}</span><span className="tw-text-xs">{n}%</span></div><div className="tw-mt-1 tw-h-1.5 tw-rounded-full tw-bg-[#DDDDDD]"><div className="tw-h-1.5 tw-rounded-full tw-bg-[#0B8FAC]" style={{ width: `${n}%` }} /></div></div>)}
          </div>
        </div>
      </div>
      <div className="tw-mt-14 tw-grid tw-grid-cols-2 tw-gap-6 tw-border-t tw-pt-10 tw-text-center md:tw-grid-cols-4">
        {FIGURES.map(([n, label], i) => { const Icon = FIGURE_ICONS[i]; return <div key={label} className="tw-space-y-2 tw-text-[#0B8FAC]"><div className="tw-flex tw-justify-center"><Icon size={36} strokeWidth={1.3} aria-hidden /></div><div className="tw-text-3xl tw-font-medium tw-text-[#444444]">{n}</div><div className="tw-text-sm tw-text-slate-500">{t(label)}</div></div>; })}
      </div>
    </Section>
  );
}

/** Departments, with the doctors of the chosen one listed underneath. */
function Departments({ doctors }: { doctors: ReactNode }) {
  const { t } = useLang();
  return <Section id="services" alt><Heading title={t('Our Departments')} lead={t('Six specialized departments, from standard consultations to smart AI tools')} />{doctors}</Section>;
}

export function HomePage() {
  const { t, pick } = useLang();
  const { user } = useAuth();
  const navigate = useNavigate();
  const book = useBook();
  const specialties = useSpecialties();
  const doctors = useDoctors();
  const branches = useBranches();
  const physio = useQuery({ queryKey: ['physio-access'], queryFn: api.hasPhysioAccess, enabled: user?.role === 'Patient' });
  const [filter, setFilter] = useState<string | null>(null);
  const chosen = specialties.data?.find((s) => s.key === filter);
  const isOpen = (d: Doctor) => d.isActive && !!specialties.data?.some((s) => s.key === d.specialtyKey && s.isActive && s.isBookable);
  const cards = (key?: string) => <Load q={doctors}>{(list) => <div className="tw-grid tw-gap-6 md:tw-grid-cols-3">{list.map((d, i) => (!key || d.specialtyKey === key) && <DoctorCard key={d.id} d={d} index={i} open={isOpen(d)} />)}</div>}</Load>;
  return (
    <div>
      <section className="tw-relative tw-overflow-hidden tw-bg-gradient-to-br tw-from-[#333333] tw-via-[#097a93] tw-to-[#0B8FAC] tw-py-28 tw-text-center tw-text-white">
        <div className="tw-absolute -tw-end-10 -tw-top-10 tw-text-white/10"><HeartPulse size={360} strokeWidth={1} aria-hidden /></div>
        <div className="tw-relative tw-mx-auto tw-max-w-3xl tw-px-5">
          <h1 className="tw-text-4xl tw-font-semibold md:tw-text-6xl">{t('Your health is our priority')}</h1>
          <p className="tw-mt-4 tw-text-lg tw-font-light tw-text-white/85">{t('Comprehensive medical care for every member of your family')}</p>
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
              <div className="tw-grid tw-gap-6 sm:tw-grid-cols-2 lg:tw-grid-cols-3">
                {list.map((s) => (
                  <button key={s.key} type="button" disabled={!s.isActive} onClick={() => { if (!s.isBookable) return void navigate('/uploads'); setFilter(s.key); scrollToId('flt'); }} className="tw-group tw-rounded-2xl tw-border tw-border-transparent tw-bg-white tw-p-6 tw-text-center tw-shadow-md tw-transition-all tw-duration-300 hover:-tw-translate-y-1 hover:tw-border-[#7BC1B7] hover:tw-shadow-[0_8px_25px_rgba(123,193,183,0.35)] disabled:tw-opacity-60">
                    <div className="tw-mx-auto tw-mb-4 tw-flex tw-h-16 tw-w-16 tw-items-center tw-justify-center tw-rounded-full tw-bg-[#D2EBE7] tw-text-[#0B8FAC] tw-transition group-hover:tw-bg-[#0B8FAC] group-hover:tw-text-white"><SpecialtyIcon name={s.icon} size={28} strokeWidth={1.6} /></div>
                    <div className="tw-font-medium tw-text-[#444444]">{pick(s.nameEn, s.nameAr)}</div>
                    <p className="tw-mt-2 tw-text-sm tw-font-light tw-leading-6 tw-text-slate-500">{pick(s.descriptionEn, s.descriptionAr)}</p>
                    <div className="tw-mt-2 tw-text-sm tw-text-[#0B8FAC]">{!s.isActive ? <Unavailable /> : s.isBookable ? t('Book a doctor') : t('Open smart tool')}</div>
                  </button>
                ))}
              </div>
              {chosen && (
                <div id="flt" className="tw-mt-14">
                  <div className="tw-mb-6 tw-flex tw-items-center tw-justify-between"><h3 className="tw-text-xl tw-font-medium">{t('Doctors in {{name}}', { name: pick(chosen.nameEn, chosen.nameAr) })}</h3><button type="button" className="tw-text-sm tw-text-[#0B8FAC]" onClick={() => setFilter(null)}>{t('Clear filter')}</button></div>
                  {cards(chosen.key)}
                  {chosen.key === 'physical_therapy' && physio.data && (
                    <div className="tw-mt-6 tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-3 tw-rounded-2xl tw-bg-[#D2EBE7] tw-p-5 tw-text-[#444444]">
                      <div><div className="tw-font-medium">{t('AI camera exercise assistant')}</div><div className="tw-text-sm">{t('Perform your prescribed exercises with real-time form correction.')}</div></div>
                      <Link className={btn()} to="/physio"><Camera size={16} aria-hidden />{t('Open assistant')}</Link>
                    </div>
                  )}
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
            <div key={name} className="tw-rounded-2xl tw-border tw-border-transparent tw-bg-white tw-p-6 tw-shadow-md tw-transition-all tw-duration-300 hover:-tw-translate-y-1 hover:tw-border-[#7BC1B7] hover:tw-shadow-[0_8px_25px_rgba(123,193,183,0.35)]">
              <div className="tw-flex tw-gap-1 tw-text-[#F2A93B]"><Stars size={18} /></div>
              <p className="tw-mt-4 tw-text-sm tw-font-light tw-leading-7 tw-text-slate-500">“{t(text)}”</p><div className="tw-my-4 tw-border-t" />
              <div className="tw-font-medium tw-text-[#444444]">{t(name)}</div><div className="tw-text-sm tw-text-[#0B8FAC]">{t(dept)}</div>
            </div>
          ))}
        </div>
        <div className="tw-mt-8 tw-rounded-2xl tw-bg-white tw-p-8 tw-text-center tw-shadow-md"><div className="tw-flex tw-items-center tw-justify-center tw-gap-2 tw-text-2xl tw-font-medium tw-text-[#444444]">4.9/5 <span className="tw-flex tw-text-[#F2A93B]"><Stars size={22} /></span></div><div className="tw-mt-2 tw-text-sm tw-text-slate-500">{t('Based on 500+ patient reviews')}</div></div>
      </Section>
      <Section id="blog"><Heading title={t('Medical Blog')} lead={t('Articles and advice written by our doctors')} /><Articles /></Section>
      <Section id="locations" alt><Heading title={t('Locations & Working Hours')} lead={t('Visit any of our four branches')} /><Load q={branches}>{(list) => <Branches list={list} />}</Load></Section>
      <Footer />
      {user?.role !== 'Doctor' && user?.role !== 'Admin' && <Link to="/triage" className="tw-fixed tw-bottom-4 tw-left-4 tw-z-30 tw-flex tw-items-center tw-gap-2 tw-rounded-full tw-bg-[#0B8FAC] tw-px-4 tw-py-2.5 tw-text-white tw-shadow-lg tw-transition hover:tw-bg-[#097a93]"><HeartPulse size={20} aria-hidden />NABD AI</Link>}
      <Outlet />
    </div>
  );
}
