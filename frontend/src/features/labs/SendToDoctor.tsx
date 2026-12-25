import { useMutation, useQueryClient } from '@tanstack/react-query';
import { useState } from 'react';
import { useSpecialties } from '../../components/catalogue';
import { Btn, ErrorNote } from '../../components/ui';
import { useLang } from '../../i18n';
import { recordsService } from '../../services/recordsService';

/** Sends the file to the doctors of one specialty, through the same upload as the patient's records. */
export function SendToDoctor({ file, kind, note }: { file: File; kind: 'lab' | 'radiology'; note?: string }) {
  const { t, pick } = useLang();
  const qc = useQueryClient();
  const specialties = useSpecialties().data?.filter((s) => s.isBookable && s.isActive) ?? [];
  const [key, setKey] = useState('');
  const send = useMutation({
    mutationFn: () => recordsService.upload(file, { kind, specialtyKey: key, note }),
    onSuccess: () => void qc.invalidateQueries({ queryKey: ['documents', 'mine'] }),
  });
  if (send.isSuccess) return <div role="status" className="tw-rounded-xl tw-bg-[#2FB67C]/15 tw-p-3 tw-text-sm">{t('Sent to the doctor for review')}. {t('The doctor’s comment will appear in your medical history.')}</div>;
  const label = t('Which specialty should review it?');
  return (
    <div className="tw-space-y-2">
      <select aria-label={label} value={key} onChange={(e) => setKey(e.target.value)} className="tw-w-full tw-rounded-xl tw-border tw-p-2.5 tw-text-sm"><option value="">{label}</option>{specialties.map((s) => <option key={s.key} value={s.key}>{pick(s.nameEn, s.nameAr)}</option>)}</select>
      <ErrorNote error={send.error} />
      <Btn k="g" cls="tw-w-full" disabled={!key || send.isPending} onClick={() => send.mutate()}>{t('Send to doctor')}</Btn>
    </div>
  );
}
