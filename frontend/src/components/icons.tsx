import { Bone, Dumbbell, Ear, HeartPulse, ScanLine, Sparkles, Stethoscope, type LucideIcon } from 'lucide-react';

const ICONS: Record<string, LucideIcon> = { Bone, Dumbbell, Ear, ScanLine, Sparkles, Stethoscope };

/** A specialty added by an admin with an unknown icon name still gets a sensible icon. */
export function SpecialtyIcon({ name, size = 26 }: { name: string; size?: number }) {
  const Icon = ICONS[name] ?? HeartPulse;
  return <Icon size={size} aria-hidden />;
}
