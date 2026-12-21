import { Facebook, Instagram, Linkedin, Twitter, X } from 'lucide-react';
import { BrandIcon, useBrandName } from '../../components/BrandMark';
import { useState } from 'react';
import { useSpecialties } from '../../components/catalogue';
import { Btn, Overlay } from '../../components/ui';
import { useLang } from '../../i18n';

// Both languages are shown together, as in the original.
const LEGAL = {
  privacy: [
    'We use the information you provide to manage appointments, patient records, prescriptions and communications with NABD Medical Center. We limit access to authorized clinic personnel.',
    'نستخدم البيانات التي تقدمها لإدارة المواعيد والسجلات الطبية والروشتات والتواصل مع مركز نبض الطبي، ويقتصر الوصول عليها على الموظفين المصرح لهم.',
    'Do not use the demo platform for real medical emergencies. Contact emergency services when urgent care is needed.',
    'لا تستخدم النسخة التجريبية لحالات الطوارئ الطبية. تواصل مع خدمات الطوارئ عند الحاجة إلى رعاية عاجلة.',
  ],
  terms: [
    'NABD provides appointment-management and informational tools. AI triage and generated content are not a diagnosis and do not replace a licensed clinician.',
    'يوفر نبض أدوات لإدارة المواعيد ومعلومات صحية. لا يُعد الفرز أو المحتوى الناتج عن الذكاء الاصطناعي تشخيصًا ولا يغني عن الطبيب المختص.',
    'Users must provide accurate information, protect their account credentials and use the platform lawfully. Appointments and services remain subject to clinic availability.',
    'يلتزم المستخدم بتقديم معلومات صحيحة والحفاظ على بيانات الدخول واستخدام المنصة بشكل قانوني. تخضع المواعيد والخدمات لتوافر العيادة.',
  ],
};

export const scrollToId = (id: string) => setTimeout(() => document.getElementById(id)?.scrollIntoView({ behavior: 'smooth' }), 60);

const SOCIAL = { Linkedin, Instagram, Twitter, Facebook };

export function Footer() {
  const { t, pick } = useLang();
  const brand = useBrandName();
  const specialties = useSpecialties().data ?? [];
  const [legal, setLegal] = useState<keyof typeof LEGAL | null>(null);
  const links: [string, string][] = [['about', t('About us')], ['services', t('Departments')], ['team', t('Our doctors')], ['locations', t('Contact us')]];
  const title = legal === 'privacy' ? t('Privacy Policy') : t('Terms of Service');
  return (
    <footer className="tw-bg-[#333333] tw-text-white">
      <div className="tw-mx-auto tw-grid tw-max-w-6xl tw-gap-10 tw-px-5 tw-py-16 md:tw-grid-cols-3">
        <div>
          <div className="tw-flex tw-items-center tw-gap-3 tw-text-xl tw-font-medium"><span className="tw-flex tw-h-11 tw-w-11 tw-items-center tw-justify-center tw-rounded-full tw-bg-brand"><BrandIcon size={brand.own ? 44 : 22} /></span>{brand.name}</div>
          <p className="tw-mt-4 tw-text-sm tw-leading-7 tw-text-white/70">{t('Exceptional healthcare for our community with compassion, expertise and modern technology.')}</p>
          <div className="tw-mt-5 tw-flex tw-gap-3">{Object.entries(SOCIAL).map(([name, Icon]) => <a key={name} href="#" onClick={(e) => e.preventDefault()} aria-label={`NABD ${name}`} className="tw-flex tw-h-11 tw-w-11 tw-items-center tw-justify-center tw-rounded-full tw-bg-white/10 tw-transition hover:tw-bg-brand"><Icon size={18} aria-hidden /></a>)}</div>
        </div>
        <div><div className="tw-mb-4 tw-font-medium">{t('Quick Links')}</div><div className="tw-space-y-3 tw-text-sm tw-text-white/70">{links.map(([id, label]) => <button key={id} type="button" onClick={() => scrollToId(id)} className="tw-block hover:tw-text-white">{label}</button>)}</div></div>
        <div><div className="tw-mb-4 tw-font-medium">{t('Departments')}</div><div className="tw-space-y-3 tw-text-sm tw-text-white/70">{specialties.map((s) => <div key={s.key}>{pick(s.nameEn, s.nameAr)}</div>)}</div></div>
      </div>
      <div className="tw-border-t tw-border-white/10">
        <div className="tw-mx-auto tw-flex tw-max-w-6xl tw-flex-wrap tw-items-center tw-justify-between tw-gap-2 tw-px-5 tw-py-5 tw-text-xs tw-text-white/60">
          <span>© 2026 {brand.name}. {t('All rights reserved.')}</span>
          <span className="tw-flex tw-gap-4">
            <button type="button" onClick={() => setLegal('privacy')} className="hover:tw-text-white">{t('Privacy policy')}</button>
            <button type="button" onClick={() => setLegal('terms')} className="hover:tw-text-white">{t('Terms of service')}</button>
            <span className="tw-rounded-full tw-bg-white/10 tw-px-3 tw-py-0.5">Powered by NABD</span>
          </span>
        </div>
      </div>
      {legal && (
        <Overlay label={title} onClose={() => setLegal(null)}>
          <section className="tw-max-h-[85vh] tw-w-full tw-max-w-2xl tw-space-y-4 tw-overflow-y-auto tw-rounded-2xl tw-bg-white tw-p-6 tw-text-[#444444] tw-shadow-2xl">
            <div className="tw-flex tw-items-center tw-justify-between"><h2 className="tw-text-xl tw-font-medium">{title}</h2><button type="button" aria-label={t('Close')} onClick={() => setLegal(null)}><X size={18} /></button></div>
            <div className="tw-space-y-3 tw-text-sm tw-leading-7">{LEGAL[legal].map((p) => <p key={p}>{p}</p>)}</div>
            <Btn cls="tw-w-full" onClick={() => setLegal(null)}>{t('Close')}</Btn>
          </section>
        </Overlay>
      )}
    </footer>
  );
}
