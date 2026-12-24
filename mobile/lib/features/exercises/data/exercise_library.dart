import '../../../core/contracts/json.dart';
import '../../../core/l10n/generated/app_localizations.dart';

enum BodyArea {
  knee,
  shoulder,
  lowerBack,
  neck,
  posture;

  String label(L10n l10n) => switch (this) {
    knee => l10n.areaKnee,
    shoulder => l10n.areaShoulder,
    lowerBack => l10n.areaLowerBack,
    neck => l10n.areaNeck,
    posture => l10n.areaPosture,
  };
}

class LibraryExercise {
  const LibraryExercise(this.key, this.area, this.name, {required this.sets, required this.reps, this.holdSeconds, required this.cues});

  /// Matches the server's exercise key where the server has the same exercise.
  final String key;
  final BodyArea area;
  final LocalizedText name;
  final int sets;
  final int reps;

  /// For exercises where each rep is held.
  final int? holdSeconds;
  final List<LocalizedText> cues;

  /// A rough guess: three seconds to move, the hold, and half a minute of rest between sets.
  int get minutes => ((sets * reps * (3 + (holdSeconds ?? 0)) + (sets - 1) * 30) / 60).ceil();
}

// PLACEHOLDER: general exercises with common amounts, the same list as on the website. A therapist must approve them before
// real patients use them, and GET /physio/exercises can replace this list once it returns the area, amounts and cues.
const exerciseLibrary = [
  LibraryExercise(
    'squat',
    BodyArea.knee,
    LocalizedText(en: 'Squat', ar: 'سكوات'),
    sets: 3,
    reps: 10,
    cues: [
      LocalizedText(en: 'Keep your back straight', ar: 'حافظ على استقامة ظهرك'),
      LocalizedText(en: 'Push your hips back as if sitting down', ar: 'ادفع الحوض للخلف كأنك تجلس'),
    ],
  ),
  LibraryExercise(
    'knee_extension',
    BodyArea.knee,
    LocalizedText(en: 'Knee extension', ar: 'فرد الركبة'),
    sets: 3,
    reps: 12,
    holdSeconds: 3,
    cues: [
      LocalizedText(en: 'Sit tall on a chair', ar: 'اجلس مستقيمًا على كرسي'),
      LocalizedText(en: 'Straighten the knee, then lower it slowly', ar: 'افرد الركبة ثم أنزلها ببطء'),
    ],
  ),
  LibraryExercise(
    'heel_slide',
    BodyArea.knee,
    LocalizedText(en: 'Heel slide', ar: 'انزلاق الكعب'),
    sets: 2,
    reps: 10,
    cues: [
      LocalizedText(en: 'Lie on your back', ar: 'استلقِ على ظهرك'),
      LocalizedText(en: 'Slide your heel towards you without lifting it', ar: 'اسحب الكعب نحوك دون رفعه'),
    ],
  ),
  LibraryExercise(
    'shoulder_raise',
    BodyArea.shoulder,
    LocalizedText(en: 'Shoulder raise', ar: 'رفع الكتف'),
    sets: 3,
    reps: 10,
    cues: [
      LocalizedText(en: 'Raise your arm to the side, up to shoulder level', ar: 'ارفع ذراعك جانبًا حتى مستوى الكتف'),
      LocalizedText(en: 'Do not shrug your shoulder', ar: 'لا ترفع كتفك نحو أذنك'),
    ],
  ),
  LibraryExercise(
    'wall_slide',
    BodyArea.shoulder,
    LocalizedText(en: 'Wall slide', ar: 'انزلاق الذراعين على الحائط'),
    sets: 2,
    reps: 10,
    cues: [
      LocalizedText(en: 'Stand with your back to the wall', ar: 'قف وظهرك إلى الحائط'),
      LocalizedText(en: 'Slide your arms up while they touch the wall', ar: 'حرّك ذراعيك لأعلى مع ملامسة الحائط'),
    ],
  ),
  LibraryExercise(
    'pelvic_tilt',
    BodyArea.lowerBack,
    LocalizedText(en: 'Pelvic tilt', ar: 'إمالة الحوض'),
    sets: 2,
    reps: 10,
    holdSeconds: 5,
    cues: [
      LocalizedText(en: 'Lie down with your knees bent', ar: 'استلقِ واثنِ ركبتيك'),
      LocalizedText(en: 'Press your lower back into the floor', ar: 'اضغط أسفل ظهرك نحو الأرض'),
    ],
  ),
  LibraryExercise(
    'glute_bridge',
    BodyArea.lowerBack,
    LocalizedText(en: 'Glute bridge', ar: 'رفع الحوض'),
    sets: 3,
    reps: 10,
    holdSeconds: 3,
    cues: [
      LocalizedText(en: 'Push through your heels', ar: 'ادفع بكعبيك'),
      LocalizedText(en: 'Keep shoulders, hips and knees in one line', ar: 'اجعل الكتفين والحوض والركبتين على خط واحد'),
    ],
  ),
  LibraryExercise(
    'cat_cow',
    BodyArea.lowerBack,
    LocalizedText(en: 'Cat-cow stretch', ar: 'تمدد القطة والبقرة'),
    sets: 2,
    reps: 8,
    cues: [
      LocalizedText(en: 'Start on your hands and knees', ar: 'ابدأ على يديك وركبتيك'),
      LocalizedText(en: 'Round your back, then arch it gently', ar: 'قوّس ظهرك لأعلى ثم لأسفل برفق'),
    ],
  ),
  LibraryExercise(
    'neck_tilt',
    BodyArea.neck,
    LocalizedText(en: 'Neck tilt', ar: 'ميل الرقبة'),
    sets: 2,
    reps: 5,
    holdSeconds: 10,
    cues: [
      LocalizedText(en: 'Tilt your ear towards your shoulder', ar: 'أمِل أذنك نحو كتفك'),
      LocalizedText(en: 'Keep both shoulders down', ar: 'أبقِ الكتفين منخفضين'),
    ],
  ),
  LibraryExercise(
    'neck_rotation',
    BodyArea.neck,
    LocalizedText(en: 'Neck rotation', ar: 'دوران الرقبة'),
    sets: 2,
    reps: 8,
    cues: [
      LocalizedText(en: 'Turn your head slowly to one side', ar: 'أدر رأسك ببطء إلى أحد الجانبين'),
      LocalizedText(en: 'Stop before it hurts', ar: 'توقف قبل الشعور بالألم'),
    ],
  ),
  LibraryExercise(
    'chin_tuck',
    BodyArea.posture,
    LocalizedText(en: 'Chin tuck', ar: 'سحب الذقن للخلف'),
    sets: 2,
    reps: 10,
    holdSeconds: 5,
    cues: [
      LocalizedText(en: 'Look straight ahead', ar: 'انظر للأمام مباشرة'),
      LocalizedText(en: 'Pull your chin straight back', ar: 'اسحب ذقنك للخلف في خط مستقيم'),
    ],
  ),
  LibraryExercise(
    'shoulder_squeeze',
    BodyArea.posture,
    LocalizedText(en: 'Shoulder blade squeeze', ar: 'ضم لوحي الكتف'),
    sets: 3,
    reps: 10,
    holdSeconds: 5,
    cues: [
      LocalizedText(en: 'Sit or stand tall', ar: 'اجلس أو قف مستقيمًا'),
      LocalizedText(en: 'Squeeze your shoulder blades together', ar: 'قرّب لوحي الكتف من بعضهما'),
    ],
  ),
];
