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
  { code: 'chain', label: 'Rantai', guidance: 'Periksa kekencangan dan pelumasan rantai.', componentCode: 'chain-gears' },
  { code: 'engine-oil', label: 'Oli mesin', guidance: 'Periksa level oli pada kaca intip atau tongkat ukur.', componentCode: 'engine-oil' },
];

export const WEEKLY_CHECKLIST_KIND = 'weekly_checklist';
export const WEEKLY_CHECKLIST_PERIOD_DAYS = 7;
export const WEEKLY_REMINDER_TITLE = 'Saatnya checklist mingguan motor';
export const CHECKLIST_RESULTS = ['ok', 'needs_attention'] as const;

/** Chain check only for chain-driven (manual) motorcycles. */
export function weeklyChecklistFor(motorcycle: { driveType?: string | null }): WeeklyChecklistItem[] {
  return ITEMS.filter((item) => item.code !== 'chain' || isComponentCompatible('chain-gears', motorcycle));
}
