import { tk } from '../i18n';

// DEMO CONTENT from the original design. These figures, ratings and reviews are invented: replace them before real use.
export const FIGURES: [string, string][] = [
  ['20', tk('Years of experience')], ['700+', tk('Happy patients')],
  ['120', tk('Accredited certificates')], ['40+', tk('Specialist doctors')],
];
export const STRENGTHS: [string, number][] = [
  [tk('Experienced doctors'), 80], [tk('Modern equipment'), 65], [tk('Friendly medical staff'), 85],
];
export const REVIEWS: [string, string, string][] = [
  [tk('After months of knee pain, the orthopedics team gave me a clear plan and I am walking comfortably again.'), tk('Khaled Al-Salmani'), tk('Orthopedics')],
  [tk('Excellent service! Booking was smooth and the doctor explained my results very clearly.'), tk('Sara Al-Harbi'), tk('Internal Medicine')],
  [tk('Exceptional care. The doctor listened to my concerns and the staff were kind and professional.'), tk('Maryam Abdullah'), tk('ENT')],
];
const RATINGS: Record<string, number> = { d1: 4.9, d2: 4.8, d3: 4.9, d4: 4.7, d5: 4.8, d6: 4.9 };
export const ratingOf = (doctorId: string): number | undefined => RATINGS[doctorId];

const GRADIENTS = ['tw-from-[#0B8FAC] tw-to-[#333333]', 'tw-from-[#7BC1B7] tw-to-[#0B8FAC]', 'tw-from-[#444444] tw-to-[#0B8FAC]', 'tw-from-[#097a93] tw-to-[#7BC1B7]', 'tw-from-[#0B8FAC] tw-to-[#444444]', 'tw-from-[#7BC1B7] tw-to-[#444444]'];
/** Background colours for the picture areas, by position in the list. */
export const gradient = (i: number) => GRADIENTS[Math.max(i, 0) % GRADIENTS.length];
