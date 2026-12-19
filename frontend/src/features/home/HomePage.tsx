import { useQuery } from '@tanstack/react-query';
import { Clock, MapPin, MessageCircle, Phone, UserRound } from 'lucide-react';
import { useState, type ReactNode } from 'react';
import { Link } from 'react-router-dom';
import { api, type Article, type Doctor } from '../../api';
import { useAuth } from '../../app/auth';
import { useBranches, useDoctors, useNames, useSpecialties } from '../../components/catalogue';
import { SpecialtyIcon } from '../../components/icons';
import { Empty, Load, Modal } from '../../components/ui';
import { tk, useLang } from '../../i18n';
import { telHref, whatsappHref } from '../auth/validation';

// Placeholder marketing content carried over from the prototype. It is labelled as demo content on the page.
const FIGURES = [['20', tk('Years of experience')], ['700+', tk('Patients')], ['120', tk('Certificates')], ['40+', tk('Specialist doctors')]];
const REVIEWS = [
  [tk('After months of knee pain, the orthopedics team gave me a clear plan and I am walking comfortably again.'), tk('Orthopedics')],
  [tk('Excellent service! Booking was smooth and the doctor explained my results very clearly.'), tk('Internal Medicine')],
  [tk('Exceptional care. The doctor listened to my concerns and the staff were kind and professional.'), tk('ENT')],
];

function Section({ id, title, lead, tinted, children }: { id: string; title: string; lead?: string; tinted?: boolean; children: ReactNode }) {
  return (
    <section id={id} className={`py-5 ${tinted ? 'bg-body-tertiary' : ''}`}>
      <div className="container">
        <header className="text-center mb-4"><h2>{title}</h2>{lead && <p className="text-body-secondary mb-0">{lead}</p>}</header>
        {children}
      </div>
    </section>
  );
}

function DemoTag() {
  const { t } = useLang();
  return <p className="text-center mb-3"><span className="badge text-bg-warning rounded-pill">{t('Demo content')}</span></p>;
}

function DoctorCard({ d, open }: { d: Doctor; open: boolean }) {
  const { t, pick, money, weekday } = useLang();
  const name = pick(d.nameEn, d.nameAr);
  return (
    <div className="card nabd-card h-100 text-center">
      <div className="card-body d-flex flex-column">
        <span className="nabd-icon mx-auto mb-2" style={{ width: '5rem', height: '5rem' }}><UserRound size={40} aria-hidden /></span>
        <h3 className="h5 mb-1">{name}</h3>
        <div>{pick(d.titleEn, d.titleAr)}</div>
        <p className="small text-body-secondary my-2">{pick(d.bioEn, d.bioAr)}</p>
        <div className="small mb-3">{t('{{n}} years of experience', { n: d.years })} · {money(d.fee)}<br />{d.weekdays.map(weekday).join(' · ')}</div>
        {open ? <Link className="btn btn-primary mt-auto" to={`/book?doctor=${d.id}`} aria-label={`${t('Book now')}: ${name}`}>{t('Book now')}</Link> : <span className="mt-auto text-body-secondary">{t('Unavailable')}</span>}
      </div>
    </div>
  );
}

function Articles() {
  const { t, pick, date } = useLang();
  const names = useNames();
  const q = useQuery({ queryKey: ['articles'], queryFn: api.articles });
  const [filter, setFilter] = useState<string | null | 'all'>('all');
  const [open, setOpen] = useState<Article | null>(null);
  const label = (key: string | null) => (key ? names.specialty(key) : t('Preventive care'));
  return (
    <Load q={q}>
      {(all) => {
        const list = filter === 'all' ? all : all.filter((a) => a.specialtyKey === filter);
        return (
          <>
            <div className="d-flex flex-wrap justify-content-center gap-2 mb-4">
              {['all' as const, ...new Set(all.map((a) => a.specialtyKey))].map((k) => (
                <button key={k ?? 'general'} type="button" aria-pressed={filter === k} className={`btn btn-sm ${filter === k ? 'btn-primary' : 'btn-outline-primary'}`} onClick={() => setFilter(k)}>{k === 'all' ? t('All') : label(k)}</button>
              ))}
            </div>
            {!list.length && <Empty>{t('No articles yet.')}</Empty>}
            <div className="row g-4">
              {list.slice(0, 6).map((a) => (
                <div key={a.id} className="col-md-4">
                  <button type="button" className="nabd-choice text-start" onClick={() => setOpen(a)}>
                    <span className="badge nabd-tint rounded-pill">{label(a.specialtyKey)}</span>
                    <strong className="d-block my-2">{pick(a.titleEn, a.titleAr)}</strong>
                    <small>{names.doctor(a.authorId)} · {date(a.createdAt)}</small>
                  </button>
                </div>
              ))}
            </div>
            {open && (
              <Modal title={pick(open.titleEn, open.titleAr)} onClose={() => setOpen(null)}>
                <p className="small text-body-secondary">{names.doctor(open.authorId)} · {date(open.createdAt)}</p>
                <p className="prewrap" dir="auto">{pick(open.bodyEn, open.bodyAr)}</p>
                <p className="small text-body-secondary mb-0">{t('General information only. It does not replace a visit to a doctor.')}</p>
              </Modal>
            )}
          </>
        );
      }}
    </Load>
  );
}

export function HomePage() {
  const { t, pick } = useLang();
  const { user } = useAuth();
  const specialties = useSpecialties();
  const doctors = useDoctors();
  const branches = useBranches();
  const active = new Set(specialties.data?.filter((s) => s.isActive && s.isBookable).map((s) => s.key));
  return (
    <>
      <section className="nabd-hero py-5 text-center">
        <div className="container py-5">
          <h1 className="display-4 fw-bold">{t('Your health is our priority')}</h1>
          <p className="lead">{t('Comprehensive medical care for every member of your family')}</p>
          <div className="d-flex flex-wrap justify-content-center gap-3 mt-4">
            <Link className="btn btn-lg btn-light" to="/book">{t('Book an appointment')}</Link>
            <Link className="btn btn-lg btn-outline-light" to="/triage">{t('Start AI triage')}</Link>
          </div>
          <p className="mt-4 mb-0">{t('In an emergency, call')} <a className="text-white fw-bold" href="tel:123">123</a></p>
        </div>
      </section>

      <Section id="about" title={t('About us')}>
        <p className="mx-auto text-center" style={{ maxWidth: '46rem' }}>{t('NABD brings experienced consultants, modern diagnostic equipment and a friendly team together so every patient receives clear, personal and safe care, from the first booking to the follow-up.')}</p>
        <DemoTag />
        <div className="row row-cols-2 row-cols-md-4 g-3 text-center">{FIGURES.map(([n, label]) => <div key={label} className="col"><div className="fs-2 fw-bold" dir="ltr">{n}</div>{t(label)}</div>)}</div>
      </Section>

      <Section id="services" tinted title={t('Our departments')} lead={t('From standard consultations to smart AI tools')}>
        <Load q={specialties}>
          {(list) => (
            <div className="row row-cols-1 row-cols-sm-2 row-cols-lg-3 g-4">
              {list.map((s) => {
                const body = <><span className="nabd-icon"><SpecialtyIcon name={s.icon} /></span><h3 className="h5 mt-3">{pick(s.nameEn, s.nameAr)}</h3><p className="mb-0">{pick(s.descriptionEn, s.descriptionAr)}</p></>;
                return <div key={s.key} className="col">{s.isActive ? <Link className="nabd-choice" to={s.isBookable ? `/book?specialty=${s.key}` : '/uploads'}>{body}</Link> : <div className="nabd-choice opacity-75">{body}<small>{t('Unavailable')}</small></div>}</div>;
              })}
            </div>
          )}
        </Load>
      </Section>

      <Section id="team" title={t('Meet our medical team')} lead={t('Experienced specialists dedicated to your best care')}>
        <Load q={doctors}>{(list) => <div className="row row-cols-1 row-cols-md-2 row-cols-lg-3 g-4">{list.map((d) => <div key={d.id} className="col"><DoctorCard d={d} open={d.isActive && active.has(d.specialtyKey)} /></div>)}</div>}</Load>
      </Section>

      <Section id="reviews" tinted title={t('What our patients say')}>
        <DemoTag />
        <div className="row g-4">{REVIEWS.map(([text, dept]) => <div key={dept} className="col-md-4"><figure className="card nabd-card h-100 mb-0"><div className="card-body"><blockquote className="mb-2">“{t(text)}”</blockquote><figcaption className="small text-body-secondary">{t(dept)}</figcaption></div></figure></div>)}</div>
      </Section>

      <Section id="blog" title={t('Medical blog')} lead={t('Articles and advice written by our doctors')}><Articles /></Section>

      <Section id="locations" tinted title={t('Branches and working hours')}>
        <p className="text-center"><Clock size={18} aria-hidden /> {t('Sat–Thu: 10 AM – 10 PM | Fri: Closed')}</p>
        <Load q={branches}>
          {(list) => (
            <div className="row row-cols-1 row-cols-md-2 g-4">
              {list.map((b) => (
                <div key={b.id} className="col">
                  <div className="card nabd-card h-100"><div className="card-body">
                    <h3 className="h5">{pick(b.nameEn, b.nameAr)}</h3>
                    <p className="mb-2">{pick(b.addressEn, b.addressAr)}<br /><span dir="ltr">{b.phone}</span></p>
                    {b.isActive ? (
                      <div className="d-flex flex-wrap gap-2">
                        <a className="btn btn-sm btn-outline-primary" href={telHref(b.phone)}><Phone size={15} aria-hidden /> {t('Call')}</a>
                        <a className="btn btn-sm btn-outline-primary" target="_blank" rel="noreferrer" href={whatsappHref(b.phone, t('Hello NABD Clinic, I would like to ask about an appointment.'))}><MessageCircle size={15} aria-hidden /> {t('WhatsApp')}</a>
                        <a className="btn btn-sm btn-outline-primary" target="_blank" rel="noreferrer" href={`https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(b.addressEn)}`}><MapPin size={15} aria-hidden /> {t('Map')}</a>
                      </div>
                    ) : <span className="text-body-secondary">{t('Unavailable')}</span>}
                  </div></div>
                </div>
              ))}
            </div>
          )}
        </Load>
      </Section>

      <footer className="py-4 text-white" style={{ background: '#333' }}>
        <div className="container text-center">
          <nav className="d-flex flex-wrap justify-content-center gap-3 mb-3" aria-label={t('Quick links')}>
            {([['about', t('About us')], ['services', t('Our departments')], ['team', t('Our doctors')], ['blog', t('Medical blog')], ['locations', t('Contact us')]]).map(([id, label]) => <a key={id} className="text-white" href={`#${id}`}>{label}</a>)}
          </nav>
          <p className="small mb-0">{t('NABD is a graduation project. Do not enter real medical data.')}</p>
        </div>
      </footer>
      {user?.role !== 'Doctor' && user?.role !== 'Admin' && <Link className="btn btn-primary nabd-fab" to="/triage"><MessageCircle size={18} aria-hidden /> {t('NABD AI')}</Link>}
    </>
  );
}
