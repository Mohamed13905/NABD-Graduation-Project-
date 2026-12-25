import { FlaskConical, ScanLine } from 'lucide-react';
import { Tile } from '../../components/Tile';
import { useLang } from '../../i18n';

/** The two separate tools for scans and lab results. Shown in the AI hub and under Check Your Labs. */
export function LabTiles() {
  const { t } = useLang();
  return (
    <div className="tw-grid tw-gap-5 md:tw-grid-cols-2">
      <Tile to="/check-labs/radiology" tone={3} icon={<ScanLine size={52} strokeWidth={1.4} aria-hidden />} badges={['vision']} title={t('Radiology & Imaging Scans')} subtitle={t('Upload an X-ray, CT, MRI or ultrasound and send it to a doctor.')} />
      <Tile to="/check-labs/results" tone={1} icon={<FlaskConical size={52} strokeWidth={1.4} aria-hidden />} badges={['range']} title={t('Lab Tests & Results')} subtitle={t('Upload a report or type your values to see what is outside the range.')} />
    </div>
  );
}
