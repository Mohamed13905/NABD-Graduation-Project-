/**
 * Deterministic red-flag rules, checked before any AI reply.
 * They over-trigger on purpose: "no chest pain" still raises an alert.
 * DRAFT LIST: needs clinician sign-off before use with real patients.
 */

/** Removes diacritics and tatweel, and unifies letters people type interchangeably. */
export function normalizeArabic(text: string): string {
  return text
    .normalize('NFKC')
    .replace(/[\u064B-\u065F\u0670\u0640]/g, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/ؤ/g, 'و')
    .replace(/ئ/g, 'ي')
    .replace(/\s+/g, ' ')
    .toLowerCase();
}

const EN: RegExp[] = [
  /chest (pain|pressure|tightness)|(pain|pressure|tightness) in (my |the )?chest/,
  /(can.?t|cannot|can not|difficulty|trouble|hard to|struggling to) breath|short(ness)? of breath|chok(ing|ed)/,
  /\bstroke\b|fac(e|ial) (is )?droop|slurred speech|sudden (weakness|numbness)|(arm|leg|side) (is |went )?(numb|weak|paraly[sz]ed)/,
  /unconscious|passed out|faint(ed|ing)|unresponsive|seizure|convulsion/,
  /(severe|heavy|uncontrolled|won.?t stop) bleeding|bleeding (heavily|a lot|won.?t stop)|(vomit|cough|throw)(ing|ed)?( up)? blood/,
  /suicid|kill myself|end my life|hurt myself|overdose|poison(ed|ing)/,
  /anaphyla|(throat|tongue|face) (is )?swell|swollen (throat|tongue|face)/,
  /worst headache|sudden severe headache/,
];

const AR_SOURCE: string[] = [
  '(الم|وجع|ضغط|ضيق|كتمه|نغزه)( شديد| قوي)? (ب|في |ف |علي )?(ال)?صدر',
  'صدري (بي|ب)?(وجع|ولم|الم)|(بيوجعني|واجعني|يولمني|بيولمني) (في )?صدري|(مش|لا) (قادر|قادره|عارف|عارفه|استطيع) (اخد|اخذ) نفسي',
  'ضيق (في |ب)?(ال)?(تنفس|نفس)|صعوبه (في |ب)?(ال)?(تنفس|نفس)|(مش|لا|غير) (قادر|قادره|عارف|عارفه|استطيع|اقدر)( علي)? (ال)?(اتنفس|تنفس)|اختناق|بتخنق',
  'جلطه|سكته|شلل|تنميل مفاجي|ضعف مفاجي|اعوجاج (في )?(ال)?(وجه|فم)|ثقل (في )?(ال)?(كلام|لسان)',
  'اغم(اء|ي)|فقد(ان|ت)? (ال)?وعي|تشنج|نوبه صرع',
  'نزيف|(ترجيع|قيء|تقيو|بيرجع|برجع|كحه|سعال) (ب)?دم',
  'انتحار|انتحر|اقتل نفسي|انهي حياتي|ااذي نفسي|جرعه زايده|تسمم',
  'تورم (في )?(ال)?(وجه|لسان|حلق|زور)',
  'اسوا صداع|صداع مفاجي شديد',
];
// Patterns go through the same normalisation as the patient's text, so they cannot drift apart.
const AR = AR_SOURCE.map((s) => new RegExp(normalizeArabic(s)));

export function isRedFlag(text: string): boolean {
  const value = normalizeArabic(text);
  return EN.some((r) => r.test(value)) || AR.some((r) => r.test(value));
}
