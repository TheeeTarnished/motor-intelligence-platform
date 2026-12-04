import { isComponentCompatible } from '../diagnostic/basic-questions';

export interface WeeklyChecklistItem {
  code: string;
  label: string;
  guidance: string;
  /** Component catalog code used to link the saved InspectionItem; null when the catalog has no such component. */
  componentCode: string | null;
}

/** Fixed routine visual check. No AI, no intervals; it only records what the owner observed. */
const ITEMS: WeeklyChecklistItem[] = [
  { code: 'tires', label: 'Ban', guidance: 'Periksa tekanan angin, retak, benjol, dan benda yang tertancap.', componentCode: 'tires' },
  { code: 'lights', label: 'Lampu', guidance: 'Pastikan lampu utama, lampu belakang, lampu rem, dan sein menyala.', componentCode: null },
  { code: 'brakes', label: 'Rem', guidance: 'Tekan tuas/pedal rem depan dan belakang; pastikan pengereman terasa normal.', componentCode: 'brakes' },
  { code: 'chain', label: 'Rantai', guidance: 'Periksa kekencangan dan pelumasan rantai. Kelonggaran umumnya sekitar 2-3 cm.', componentCode: 'chain-gears' },
  { code: 'clutch', label: 'Main bebas tuas kopling', guidance: 'Umumnya sekitar 10-20 mm di ujung tuas. Tuas terlalu keras atau terlalu longgar perlu disetel.', componentCode: 'clutch-cable' },
  { code: 'engine-oil', label: 'Oli mesin', guidance: 'Periksa level oli pada kaca intip atau tongkat ukur.', componentCode: 'engine-oil' },
  { code: 'cooling', label: 'Level coolant', guidance: 'Level di antara garis UPPER dan LOWER pada tabung cadangan.', componentCode: 'cooling-system' },
];

const MANUAL_CATEGORIES = ['manual_non_clutch', 'manual_clutch'];

export const WEEKLY_CHECKLIST_KIND = 'weekly_checklist';
export const WEEKLY_CHECKLIST_PERIOD_DAYS = 7;
export const WEEKLY_REMINDER_TITLE = 'Saatnya checklist mingguan motor';
export const CHECKLIST_RESULTS = ['ok', 'needs_attention'] as const;

/**
 * Owner self-checks from the category sources (Tingkat 0): chain for chain-driven/manual motorcycles,
 * clutch lever free play only with a hand clutch, coolant level only with liquid cooling.
 */
export function weeklyChecklistFor(motorcycle: { driveType?: string | null; category?: string | null; coolingType?: string | null }): WeeklyChecklistItem[] {
  return ITEMS.filter((item) => {
    if (item.code === 'chain') return MANUAL_CATEGORIES.includes(motorcycle.category ?? '') || isComponentCompatible('chain-gears', motorcycle);
    if (item.code === 'clutch') return motorcycle.category === 'manual_clutch';
    if (item.code === 'cooling') return isComponentCompatible('cooling', motorcycle);
    return true;
  });
}
