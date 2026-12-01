/** Per-motorcycle usage profile. Only sourced severe-use rules (MaintenanceRule.usageCondition) act on it. */
export const USAGE_PROFILES = ['normal', 'heavy_traffic', 'flood', 'rough_road', 'commercial'] as const;
export type UsageProfile = (typeof USAGE_PROFILES)[number];

/** Conditions a severe-use rule may declare; 'normal' rules are stored with usageCondition = null. */
export const SEVERE_USAGE_CONDITIONS = USAGE_PROFILES.filter((profile) => profile !== 'normal');

export const USAGE_PROFILE_LABELS: Record<UsageProfile, string> = {
  normal: 'Normal',
  heavy_traffic: 'Sering macet',
  flood: 'Sering melewati banjir',
  rough_road: 'Jalan rusak',
  commercial: 'Komersial (ojek/kurir)',
};
