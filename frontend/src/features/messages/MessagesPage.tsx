import { useQuery } from '@tanstack/react-query';
import { useEffect, useRef, useState } from 'react';
import { api, type Attachment, type MessageThread } from '../../api';
import { useAuth } from '../../app/auth';
import { AttachmentView } from '../../components/Attachment';
import { useNames } from '../../components/catalogue';
import { ChatComposer } from '../../components/ChatComposer';
import { Card, Empty, Load, PageTitle } from '../../components/ui';
import { useLang } from '../../i18n';

const idOf = (x: MessageThread) => `${x.patientId}|${x.doctorId}`;

function Thread({ thread, title }: { thread: MessageThread; title: string }) {
  const { t, date, time } = useLang();
  const { user } = useAuth();
  const end = useRef<HTMLDivElement>(null);
  useEffect(() => { void end.current?.scrollIntoView({ block: 'nearest' }); }, [thread.messages.length]);
  const send = async (text: string, attachment?: Attachment) => { await api.sendDirect({ patientId: thread.patientId, doctorId: thread.doctorId }, text, attachment); };
  return (
    <div className="nabd-chat" style={{ height: '65dvh' }}>
      <div className="border-bottom px-3 py-2 fw-bold">{title}</div>
      <div className="nabd-chat-log" aria-live="polite">
        {!thread.messages.length && <Empty>{t('No messages yet. Write the first one.')}</Empty>}
        {thread.messages.map((m) => (
          <div key={m.id} className={`bubble ${m.from === user?.role ? 'mine' : ''}`}>
            {m.attachment && <AttachmentView a={m.attachment} />}
            {m.text && <div className="prewrap" dir="auto">{m.text}</div>}
            <div className="small opacity-75">{date(m.at)} · {time(m.at)}</div>
          </div>
        ))}
        <div ref={end} />
      </div>
      <div className="border-top p-3">
        <ChatComposer placeholder={t('Write a message…')} onSend={send} />
        {user?.role === 'Patient' && <small className="d-block text-center text-body-secondary mt-2">{t('Not for emergencies. In an emergency, call 123.')}</small>}
      </div>
    </div>
  );
}

/** Patient and doctor messages. Used by both roles. */
export function MessagesPage({ bare }: { bare?: boolean }) {
  const { t, pick } = useLang();
  const { user } = useAuth();
  const names = useNames();
  const isDoctor = user?.role === 'Doctor';
  const threads = useQuery({ queryKey: ['threads'], queryFn: api.threads });
  const patients = useQuery({ queryKey: ['patients'], queryFn: api.patients, enabled: isDoctor });
  const [active, setActive] = useState('');
  const title = (x: MessageThread) => {
    if (!isDoctor) return names.doctor(x.doctorId);
    const p = patients.data?.find((y) => y.id === x.patientId);
    return p ? pick(p.nameEn, p.nameAr) : '';
  };
  return (
    <div className={bare ? '' : 'container py-4'}>
      <PageTitle>{isDoctor ? t('Patient messages') : t('Doctor messages')}</PageTitle>
      <Load q={threads}>
        {(list) => {
          const current = list.find((x) => idOf(x) === active) ?? list[0];
          if (!current) return <Card><Empty>{isDoctor ? t('No messages yet.') : t('Book an appointment to message a doctor.')}</Empty></Card>;
          return (
            <div className="row g-3">
              <div className="col-md-4">
                <div className="list-group">
                  {list.map((x) => (
                    <button key={idOf(x)} type="button" aria-pressed={x === current} className={`list-group-item list-group-item-action ${x === current ? 'nabd-tint' : ''}`} onClick={() => setActive(idOf(x))}>
                      <strong>{title(x)}</strong><span className="d-block small text-truncate" dir="auto">{x.messages.at(-1)?.text}</span>
                    </button>
                  ))}
                </div>
              </div>
              <div className="col-md-8"><Thread key={idOf(current)} thread={current} title={title(current)} /></div>
            </div>
          );
        }}
      </Load>
    </div>
  );
}
