import { useMutation } from '@tanstack/react-query';
import { api } from '../../api';
import { useBranches, useDoctors, useNames, useSpecialties } from '../../components/catalogue';
import { SpecialtyIcon } from '../../components/icons';
import { Card, ErrorNote, Load, PageTitle, Toggle } from '../../components/ui';
import { useLang } from '../../i18n';

export function DoctorsPage() {
  const { t, pick } = useLang();
  const names = useNames();
  const q = useDoctors();
  const set = useMutation({ mutationFn: (v: { id: string; on: boolean }) => api.setDoctorActive(v.id, v.on) });
  return (
    <>
      <PageTitle lead={t('Patients see inactive doctors as unavailable when booking.')}>{t('Doctors')}</PageTitle>
      <Card>
        <ErrorNote error={set.error} />
        <Load q={q}>
          {(list) => (
            <ul className="list-group list-group-flush">
              {list.map((d) => {
                const name = pick(d.nameEn, d.nameAr);
                return <li key={d.id} className="list-group-item bg-transparent px-0 d-flex justify-content-between align-items-center gap-2"><span><strong>{name}</strong><small className="d-block text-body-secondary">{names.specialty(d.specialtyKey)}</small></span><Toggle label={`${t('Active')}: ${name}`} checked={d.isActive} onChange={(on) => set.mutate({ id: d.id, on })} /></li>;
              })}
            </ul>
          )}
        </Load>
      </Card>
    </>
  );
}

export function ClinicPage() {
  const { t, pick } = useLang();
  const specialties = useSpecialties();
  const branches = useBranches();
  const setSpecialty = useMutation({ mutationFn: (v: { key: string; changes: { isActive?: boolean; aiEnabled?: boolean } }) => api.updateSpecialty(v.key, v.changes) });
  const setBranch = useMutation({ mutationFn: (v: { id: string; on: boolean }) => api.setBranchActive(v.id, v.on) });
  return (
    <>
      <PageTitle lead={t('Changes appear at once on the home, booking and triage pages.')}>{t('Specialties and branches')}</PageTitle>
      <div className="d-flex flex-column gap-4">
        <ErrorNote error={setSpecialty.error ?? setBranch.error} />
        <Card title={t('Specialties')}>
          <Load q={specialties}>
            {(list) => (
              <div className="scroll-x">
                <table className="table align-middle mb-0">
                  <thead><tr><th>{t('Specialty')}</th><th>{t('Active')}</th><th>{t('AI triage')}</th></tr></thead>
                  <tbody>
                    {list.map((s) => {
                      const name = pick(s.nameEn, s.nameAr);
                      return (
                        <tr key={s.key}>
                          <td><SpecialtyIcon name={s.icon} size={18} /> {name}</td>
                          <td><Toggle label={`${t('Active')}: ${name}`} checked={s.isActive} onChange={(isActive) => setSpecialty.mutate({ key: s.key, changes: { isActive } })} /></td>
                          <td>{s.isBookable ? <Toggle label={`${t('AI triage')}: ${name}`} checked={s.aiEnabled} onChange={(aiEnabled) => setSpecialty.mutate({ key: s.key, changes: { aiEnabled } })} /> : t('Uploads only')}</td>
                        </tr>
                      );
                    })}
                  </tbody>
                </table>
              </div>
            )}
          </Load>
        </Card>
        <Card title={t('Branches')}>
          <Load q={branches}>
            {(list) => <ul className="list-group list-group-flush">{list.map((b) => { const name = pick(b.nameEn, b.nameAr); return <li key={b.id} className="list-group-item bg-transparent px-0 d-flex justify-content-between"><span>{name}</span><Toggle label={`${t('Active')}: ${name}`} checked={b.isActive} onChange={(on) => setBranch.mutate({ id: b.id, on })} /></li>; })}</ul>}
          </Load>
        </Card>
      </div>
    </>
  );
}
