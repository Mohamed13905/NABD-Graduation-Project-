import { Card } from '../../components/ui';
import { useLang } from '../../i18n';

const ENGINES = ['MediaPipe Pose Landmarker', 'OpenCV', 'MoveNet', 'YOLO'];

/** Movement tracking is planned, not built. Every engine is listed as not connected. */
export function Engines() {
  const { t } = useLang();
  return (
    <Card cls="tw-space-y-1 tw-text-sm">
      <div className="tw-font-medium">{t('Tracking engines')}</div>
      {ENGINES.map((n) => <div key={n} className="tw-flex tw-justify-between tw-border-t tw-py-1.5"><span dir="ltr">{n}</span><span className="tw-text-slate-500">{t('Not connected')}</span></div>)}
    </Card>
  );
}
