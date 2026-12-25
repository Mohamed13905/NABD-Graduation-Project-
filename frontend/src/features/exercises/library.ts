import { BicepsFlexed, Bone, Footprints, PersonStanding, UserRound, type LucideIcon } from 'lucide-react';
import { tk } from '../../i18n';

export type Area = 'knee' | 'shoulder' | 'lower_back' | 'neck' | 'posture';

export const AREAS: Record<Area, [string, LucideIcon]> = {
  knee: [tk('Knee'), Footprints],
  shoulder: [tk('Shoulder'), BicepsFlexed],
  lower_back: [tk('Lower back'), Bone],
  neck: [tk('Neck'), UserRound],
  posture: [tk('Posture'), PersonStanding],
};

export interface LibraryExercise {
  /** Matches the server's exercise key where the server has the same exercise. */
  key: string;
  area: Area;
  nameEn: string;
  nameAr: string;
  sets: number;
  reps: number;
  /** Seconds to hold each rep, for exercises that are held. */
  holdSec?: number;
  cuesEn: string[];
  cuesAr: string[];
}

// PLACEHOLDER: general exercises with common amounts. A therapist must approve them before real patients use them,
// and GET /physio/exercises can replace this list once it returns the area, amounts and cues.
export const LIBRARY: LibraryExercise[] = [
  { key: 'squat', area: 'knee', nameEn: 'Squat', nameAr: 'سكوات', sets: 3, reps: 10, cuesEn: ['Keep your back straight', 'Push your hips back as if sitting down'], cuesAr: ['حافظ على استقامة ظهرك', 'ادفع الحوض للخلف كأنك تجلس'] },
  { key: 'knee_extension', area: 'knee', nameEn: 'Knee extension', nameAr: 'فرد الركبة', sets: 3, reps: 12, holdSec: 3, cuesEn: ['Sit tall on a chair', 'Straighten the knee, then lower it slowly'], cuesAr: ['اجلس مستقيمًا على كرسي', 'افرد الركبة ثم أنزلها ببطء'] },
  { key: 'heel_slide', area: 'knee', nameEn: 'Heel slide', nameAr: 'انزلاق الكعب', sets: 2, reps: 10, cuesEn: ['Lie on your back', 'Slide your heel towards you without lifting it'], cuesAr: ['استلقِ على ظهرك', 'اسحب الكعب نحوك دون رفعه'] },
  { key: 'shoulder_raise', area: 'shoulder', nameEn: 'Shoulder raise', nameAr: 'رفع الكتف', sets: 3, reps: 10, cuesEn: ['Raise your arm to the side, up to shoulder level', 'Do not shrug your shoulder'], cuesAr: ['ارفع ذراعك جانبًا حتى مستوى الكتف', 'لا ترفع كتفك نحو أذنك'] },
  { key: 'wall_slide', area: 'shoulder', nameEn: 'Wall slide', nameAr: 'انزلاق الذراعين على الحائط', sets: 2, reps: 10, cuesEn: ['Stand with your back to the wall', 'Slide your arms up while they touch the wall'], cuesAr: ['قف وظهرك إلى الحائط', 'حرّك ذراعيك لأعلى مع ملامسة الحائط'] },
  { key: 'pelvic_tilt', area: 'lower_back', nameEn: 'Pelvic tilt', nameAr: 'إمالة الحوض', sets: 2, reps: 10, holdSec: 5, cuesEn: ['Lie down with your knees bent', 'Press your lower back into the floor'], cuesAr: ['استلقِ واثنِ ركبتيك', 'اضغط أسفل ظهرك نحو الأرض'] },
  { key: 'glute_bridge', area: 'lower_back', nameEn: 'Glute bridge', nameAr: 'رفع الحوض', sets: 3, reps: 10, holdSec: 3, cuesEn: ['Push through your heels', 'Keep shoulders, hips and knees in one line'], cuesAr: ['ادفع بكعبيك', 'اجعل الكتفين والحوض والركبتين على خط واحد'] },
  { key: 'cat_cow', area: 'lower_back', nameEn: 'Cat-cow stretch', nameAr: 'تمدد القطة والبقرة', sets: 2, reps: 8, cuesEn: ['Start on your hands and knees', 'Round your back, then arch it gently'], cuesAr: ['ابدأ على يديك وركبتيك', 'قوّس ظهرك لأعلى ثم لأسفل برفق'] },
  { key: 'neck_tilt', area: 'neck', nameEn: 'Neck tilt', nameAr: 'ميل الرقبة', sets: 2, reps: 5, holdSec: 10, cuesEn: ['Tilt your ear towards your shoulder', 'Keep both shoulders down'], cuesAr: ['أمِل أذنك نحو كتفك', 'أبقِ الكتفين منخفضين'] },
  { key: 'neck_rotation', area: 'neck', nameEn: 'Neck rotation', nameAr: 'دوران الرقبة', sets: 2, reps: 8, cuesEn: ['Turn your head slowly to one side', 'Stop before it hurts'], cuesAr: ['أدر رأسك ببطء إلى أحد الجانبين', 'توقف قبل الشعور بالألم'] },
  { key: 'chin_tuck', area: 'posture', nameEn: 'Chin tuck', nameAr: 'سحب الذقن للخلف', sets: 2, reps: 10, holdSec: 5, cuesEn: ['Look straight ahead', 'Pull your chin straight back'], cuesAr: ['انظر للأمام مباشرة', 'اسحب ذقنك للخلف في خط مستقيم'] },
  { key: 'shoulder_squeeze', area: 'posture', nameEn: 'Shoulder blade squeeze', nameAr: 'ضم لوحي الكتف', sets: 3, reps: 10, holdSec: 5, cuesEn: ['Sit or stand tall', 'Squeeze your shoulder blades together'], cuesAr: ['اجلس أو قف مستقيمًا', 'قرّب لوحي الكتف من بعضهما'] },
];
