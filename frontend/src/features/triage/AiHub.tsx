import { useMutation } from '@tanstack/react-query';
import { Dumbbell, History, Phone } from 'lucide-react';
import { useRef, useState } from 'react';
import type { Conversation } from '../../api';
import { useAuth } from '../../app/auth';
import { hasRagChat, useSpecialties } from '../../components/catalogue';
import { SpecialtyIcon } from '../../components/icons';
import { Tile, TileSection } from '../../components/Tile';
import { ErrorNote, Load, Unavailable } from '../../components/ui';
import { useLang } from '../../i18n';
import { aiChatService } from '../../services/aiChatService';
import { LabTiles } from '../labs/LabTiles';

/** Start page of NABD AI: specialty chats, the exercise workspace, and scans and lab results. */
export function AiHub({ onStart, onHistory, historyOpen }: { onStart: (c: Conversation) => void; onHistory: () => void; historyOpen: boolean }) {
  const { t, lang, pick } = useLang();
  const { user } = useAuth();
  const list = useSpecialties();
  const [consent, setConsent] = useState(false);
  const [asked, setAsked] = useState(false);
  const box = useRef<HTMLInputElement>(null);
  const start = useMutation({ mutationFn: (key: string) => aiChatService.start(key, lang), onSuccess: onStart });
  const open = (key: string) => {
    if (consent) return start.mutate(key);
    setAsked(true);
    box.current?.focus();
  };
  const first = user ? pick(user.nameEn, user.nameAr).split(' ')[0] : '';
  const previous = t('Previous chats');
  return (
    <div className="tw-mx-auto tw-max-w-6xl tw-space-y-12 tw-p-4 md:tw-p-8">
      <div className="tw-space-y-4">
        <a href="tel:123" className="tw-flex tw-items-center tw-justify-center tw-gap-2 tw-rounded-2xl tw-bg-[#E0575B] tw-px-3 tw-py-2 tw-text-xs tw-text-white"><Phone size={14} aria-hidden />{t('Emergency? Call 123 now. This assistant does not diagnose.')}</a>
        <div className="tw-flex tw-flex-wrap tw-items-center tw-justify-between tw-gap-3">
          <div className="tw-bg-gradient-to-r tw-from-brand tw-to-brand2 tw-bg-clip-text tw-text-4xl tw-font-medium tw-leading-normal tw-text-transparent">{t('Hello, {{name}}', { name: first })}</div>
          <button type="button" aria-expanded={historyOpen} onClick={onHistory} title={previous} className="tw-inline-flex tw-items-center tw-gap-2 tw-rounded-full tw-border tw-bg-white tw-px-5 tw-py-2.5 tw-text-sm tw-text-[#444444] hover:tw-bg-brand-soft"><History size={18} aria-hidden />{previous}</button>
        </div>
      </div>

      <TileSection title={t('Ask About Your Condition')} lead={t('Choose a specialty to start your triage conversation')}>
        <div className={`tw-rounded-2xl tw-border tw-p-4 tw-text-sm ${asked && !consent ? 'tw-border-[#E0575B] tw-bg-[#E0575B]/10' : 'tw-bg-white'}`}>
          <label className="tw-flex tw-cursor-pointer tw-items-start tw-gap-3"><input ref={box} type="checkbox" checked={consent} onChange={(e) => setConsent(e.target.checked)} className="tw-mt-0.5 tw-h-5 tw-w-5 tw-shrink-0 tw-accent-brand" />{t('I agree that an AI service processes my messages, and that a doctor reviews them.')}</label>
          {asked && !consent && <div role="alert" className="tw-mt-2 tw-text-[#E0575B]">{t('Tick this box first, then choose your specialty.')}</div>}
        </div>
        <ErrorNote error={start.error} />
        <Load q={list}>
          {(items) => (
            <div className="tw-grid tw-gap-5 sm:tw-grid-cols-2 xl:tw-grid-cols-4">
              {items.filter(hasRagChat).map((s, i) => (
                <Tile
                  key={s.key} tone={i} badges={['rag']} title={pick(s.nameEn, s.nameAr)} subtitle={pick(s.descriptionEn, s.descriptionAr)} note={!s.isActive && <Unavailable />}
                  icon={<SpecialtyIcon name={s.icon} size={52} strokeWidth={1.4} />} disabled={!s.isActive || start.isPending} onClick={() => open(s.key)}
                />
              ))}
            </div>
          )}
        </Load>
        <p className="tw-text-xs tw-text-slate-500">{t('The specialty stays the same for the whole conversation.')}</p>
      </TileSection>

      <TileSection title={t('Camera Exercise Workspace')} lead={t('Exercise in front of your camera. This is a workspace, not a chat.')}>
        <Tile wide to="/exercises" tone={4} badges={['camera']} icon={<Dumbbell size={52} strokeWidth={1.4} aria-hidden />} title={t('Physiotherapy')} subtitle={t('Choose your exercises, see yourself live, and follow the timer and rep counter.')} />
      </TileSection>

      <TileSection title={t('Scan & Lab Analysis')} lead={t('Two separate tools: one for scans, one for lab results.')}><LabTiles /></TileSection>
    </div>
  );
}
