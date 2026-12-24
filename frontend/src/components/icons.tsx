import { Activity, Baby, Bone, Brain, Droplets, Dumbbell, Ear, Eye, Flower2, HandHeart, Heart, HeartPulse, Pill, ScanLine, Slice, Smile, Sparkles, Stethoscope, type LucideIcon } from 'lucide-react';

const ICONS: Record<string, LucideIcon> = { Activity, Baby, Bone, Brain, Droplets, Dumbbell, Ear, Eye, Flower2, HandHeart, Heart, HeartPulse, Pill, ScanLine, Slice, Smile, Sparkles, Stethoscope };

/** The icons an admin can choose for a specialty. */
export const ICON_NAMES = Object.keys(ICONS);

/** A specialty added by an admin with an unknown icon name still gets a sensible icon. */
export function SpecialtyIcon({ name, size = 26, strokeWidth = 1.5 }: { name: string; size?: number; strokeWidth?: number }) {
  const Icon = ICONS[name] ?? HeartPulse;
  return <Icon size={size} strokeWidth={strokeWidth} aria-hidden />;
}
