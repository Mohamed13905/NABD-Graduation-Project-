import type { Lang } from '../api/types';

export type Modality = 'xray' | 'ct' | 'mri' | 'ultrasound';

export interface ScanFinding { area: string; detail: string; flag: 'normal' | 'attention' | 'unclear' }

/** A structured reading of one scan, in the language that was asked for. */
export interface ScanReport { findings: ScanFinding[]; summary: string; nextStep: string }

/** One value read from a lab report. The app marks it normal or not from the range, never the AI. */
export interface LabReading { name: string; value: number; unit: string; low?: number; high?: number }

export interface AnalysisProvider {
  scan(file: File, modality: Modality, lang: Lang): Promise<ScanReport>;
  lab(file: File, lang: Lang): Promise<LabReading[]>;
}

// PLACEHOLDER: no radiology or lab-reading endpoint exists yet. Until one is connected both calls return null,
// and the screens say that nothing was analysed. They never invent a result.
let provider: Partial<AnalysisProvider> = {};

/** Connects the scan and lab endpoints, one or both. */
export const connectAnalysis = (p: Partial<AnalysisProvider>) => { provider = p; };

export const analysisService = {
  scan: async (file: File, modality: Modality, lang: Lang): Promise<ScanReport | null> => (provider.scan ? provider.scan(file, modality, lang) : null),
  lab: async (file: File, lang: Lang): Promise<LabReading[] | null> => (provider.lab ? provider.lab(file, lang) : null),
};
