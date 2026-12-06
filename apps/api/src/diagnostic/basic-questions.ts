export type DiagnosticComponent =
  'brakes' | 'engine-oil' | 'battery' | 'tyres' | 'chain-gears' | 'spark-plug' | 'air-filter' | 'cooling' | 'cvt' | 'clutch';

export interface BasicQuestionDefinition {
  component: DiagnosticComponent;
  sequence: number;
  questionText: string;
  options: string[];
  questionType: 'single_choice' | 'free_text';
}

const yn = ['Ya', 'Tidak', 'Kadang-kadang'];

export const BASIC_QUESTIONS: BasicQuestionDefinition[] = [
  { component: 'brakes', sequence: 1, questionText: 'Bagaimana rasanya ketika kamu menekan tuas rem?', options: ['Normal', 'Terlalu dalam', 'Terlalu keras', 'Lembek'], questionType: 'single_choice' },
  { component: 'brakes', sequence: 2, questionText: 'Apakah pengereman terasa kurang pakem?', options: ['Ya', 'Tidak', 'Kadang-kadang'], questionType: 'single_choice' },
  { component: 'brakes', sequence: 3, questionText: 'Apakah terdengar bunyi ketika rem digunakan?', options: ['Tidak ada', 'Berdecit', 'Bergesekan', 'Bunyi lainnya'], questionType: 'single_choice' },
  { component: 'brakes', sequence: 4, questionText: 'Apakah motor terasa bergetar ketika melakukan pengereman?', options: yn, questionType: 'single_choice' },
  { component: 'brakes', sequence: 5, questionText: 'Kapan terakhir kali sistem rem diperiksa atau kampas rem diganti?', options: ['Kurang dari 1 bulan', '1–6 bulan', 'Lebih dari 6 bulan', 'Tidak ingat'], questionType: 'single_choice' },
  { component: 'engine-oil', sequence: 1, questionText: 'Kapan terakhir kali kamu mengganti oli mesin?', options: ['Kurang dari 1 bulan', '1–3 bulan', 'Lebih dari 3 bulan', 'Tidak ingat'], questionType: 'single_choice' },
  { component: 'engine-oil', sequence: 2, questionText: 'Berapa kilometer motor berjalan sejak penggantian oli terakhir?', options: ['Input angka', 'Tidak tahu'], questionType: 'free_text' },
  { component: 'engine-oil', sequence: 3, questionText: 'Apakah volume oli pernah terlihat berkurang?', options: ['Ya', 'Tidak', 'Belum pernah diperiksa'], questionType: 'single_choice' },
  { component: 'engine-oil', sequence: 4, questionText: 'Apakah mesin terasa lebih kasar dari biasanya?', options: yn, questionType: 'single_choice' },
  { component: 'engine-oil', sequence: 5, questionText: 'Apakah mesin terdengar lebih berisik dari biasanya?', options: yn, questionType: 'single_choice' },
  { component: 'battery', sequence: 1, questionText: 'Apakah motor sulit dinyalakan menggunakan starter elektrik?', options: yn, questionType: 'single_choice' },
  { component: 'battery', sequence: 2, questionText: 'Apakah lampu utama terlihat lebih redup dari biasanya?', options: ['Ya', 'Tidak', 'Tidak tahu'], questionType: 'single_choice' },
  { component: 'battery', sequence: 3, questionText: 'Apakah klakson terdengar lebih lemah?', options: ['Ya', 'Tidak', 'Tidak tahu'], questionType: 'single_choice' },
  { component: 'battery', sequence: 4, questionText: 'Apakah panel indikator pernah mati atau berkedip tidak normal?', options: yn, questionType: 'single_choice' },
  { component: 'battery', sequence: 5, questionText: 'Kapan terakhir kali aki diganti?', options: ['Kurang dari 6 bulan', '6–12 bulan', 'Lebih dari 1 tahun', 'Tidak ingat'], questionType: 'single_choice' },
  { component: 'tyres', sequence: 1, questionText: 'Bagaimana kondisi permukaan ban saat dilihat?', options: ['Normal', 'Mulai gundul', 'Retak', 'Benjol'], questionType: 'single_choice' },
  { component: 'tyres', sequence: 2, questionText: 'Apakah tekanan ban terasa berkurang?', options: ['Ya', 'Tidak', 'Tidak tahu'], questionType: 'single_choice' },
  { component: 'tyres', sequence: 3, questionText: 'Apakah ban pernah mengalami kebocoran?', options: ['Ya', 'Tidak'], questionType: 'single_choice' },
  { component: 'tyres', sequence: 4, questionText: 'Apakah motor terasa kurang stabil ketika dikendarai?', options: yn, questionType: 'single_choice' },
  { component: 'tyres', sequence: 5, questionText: 'Kapan terakhir kali tekanan dan kondisi ban diperiksa?', options: ['Kurang dari 1 minggu', '1–4 minggu', 'Lebih dari 1 bulan', 'Tidak ingat'], questionType: 'single_choice' },
  { component: 'chain-gears', sequence: 1, questionText: 'Apakah rantai motor terlihat kendur?', options: ['Ya', 'Tidak', 'Tidak tahu'], questionType: 'single_choice' },
  { component: 'chain-gears', sequence: 2, questionText: 'Apakah terdengar suara berisik dari area rantai ketika motor berjalan?', options: yn, questionType: 'single_choice' },
  { component: 'chain-gears', sequence: 3, questionText: 'Apakah rantai terasa tersendat ketika roda berputar?', options: ['Ya', 'Tidak', 'Tidak tahu'], questionType: 'single_choice' },
  { component: 'chain-gears', sequence: 4, questionText: 'Apakah gigi gear terlihat aus atau tidak rata?', options: ['Ya', 'Tidak', 'Belum diperiksa'], questionType: 'single_choice' },
  { component: 'chain-gears', sequence: 5, questionText: 'Kapan terakhir kali rantai dibersihkan dan dilumasi?', options: ['Kurang dari 1 minggu', '1–4 minggu', 'Lebih dari 1 bulan', 'Tidak ingat'], questionType: 'single_choice' },
  { component: 'spark-plug', sequence: 1, questionText: 'Apakah motor sulit dinyalakan?', options: yn, questionType: 'single_choice' },
  { component: 'spark-plug', sequence: 2, questionText: 'Apakah mesin sering mati sendiri ketika langsam?', options: yn, questionType: 'single_choice' },
  { component: 'spark-plug', sequence: 3, questionText: 'Apakah tarikan motor terasa lebih lemah dari biasanya?', options: yn, questionType: 'single_choice' },
  { component: 'spark-plug', sequence: 4, questionText: 'Apakah mesin terasa tersendat ketika akselerasi?', options: yn, questionType: 'single_choice' },
  { component: 'spark-plug', sequence: 5, questionText: 'Kapan terakhir kali busi diperiksa atau diganti?', options: ['Kurang dari 6 bulan', '6–12 bulan', 'Lebih dari 1 tahun', 'Tidak ingat'], questionType: 'single_choice' },
  { component: 'air-filter', sequence: 1, questionText: 'Kapan terakhir kali filter udara dibersihkan atau diganti?', options: ['Kurang dari 1 bulan', '1–3 bulan', 'Lebih dari 3 bulan', 'Tidak ingat'], questionType: 'single_choice' },
  { component: 'air-filter', sequence: 2, questionText: 'Apakah motor sering digunakan di jalan berdebu?', options: ['Sering', 'Kadang-kadang', 'Jarang'], questionType: 'single_choice' },
  { component: 'air-filter', sequence: 3, questionText: 'Apakah tarikan motor terasa lebih berat dari biasanya?', options: yn, questionType: 'single_choice' },
  { component: 'air-filter', sequence: 4, questionText: 'Apakah konsumsi bahan bakar terasa lebih boros?', options: ['Ya', 'Tidak', 'Tidak tahu'], questionType: 'single_choice' },
  { component: 'air-filter', sequence: 5, questionText: 'Apakah filter udara pernah diperiksa secara langsung?', options: ['Ya, bersih', 'Ya, kotor', 'Belum pernah diperiksa'], questionType: 'single_choice' },
  { component: 'cooling', sequence: 1, questionText: 'Apakah indikator suhu mesin pernah menunjukkan kondisi panas berlebih?', options: ['Ya', 'Tidak', 'Tidak tahu'], questionType: 'single_choice' },
  { component: 'cooling', sequence: 2, questionText: 'Apakah mesin terasa lebih panas dari biasanya?', options: yn, questionType: 'single_choice' },
  { component: 'cooling', sequence: 3, questionText: 'Apakah pernah melihat cairan pendingin menetes dari motor?', options: ['Ya', 'Tidak', 'Tidak tahu'], questionType: 'single_choice' },
  { component: 'cooling', sequence: 4, questionText: 'Apakah volume cairan pendingin pernah terlihat berkurang?', options: ['Ya', 'Tidak', 'Belum pernah diperiksa'], questionType: 'single_choice' },
  { component: 'cooling', sequence: 5, questionText: 'Kapan terakhir kali sistem pendingin diperiksa atau cairan pendingin diganti?', options: ['Kurang dari 6 bulan', '6–12 bulan', 'Lebih dari 1 tahun', 'Tidak ingat'], questionType: 'single_choice' },
  // CVT & V-belt (matic only). Symptoms from workshop articles listed in docs/diagnostic-scoring.md.
  { component: 'cvt', sequence: 1, questionText: 'Apakah motor bergetar saat mulai berjalan dari posisi diam (terasa sampai setang atau bodi)?', options: yn, questionType: 'single_choice' },
  { component: 'cvt', sequence: 2, questionText: 'Apakah motor terasa selip saat digas, yaitu putaran mesin naik tetapi laju motor tidak ikut bertambah?', options: yn, questionType: 'single_choice' },
  { component: 'cvt', sequence: 3, questionText: 'Apakah terdengar bunyi dari area CVT (bagian kiri bawah motor)?', options: ['Tidak ada', 'Kretek atau pletak', 'Mendengung', 'Bunyi lainnya'], questionType: 'single_choice' },
  { component: 'cvt', sequence: 4, questionText: 'Apakah tarikan di kecepatan menengah ke atas terasa tertahan atau kecepatan maksimal turun?', options: yn, questionType: 'single_choice' },
  { component: 'cvt', sequence: 5, questionText: 'Kapan terakhir kali CVT dibersihkan atau diservis?', options: ['Kurang dari 6 bulan', '6–12 bulan', 'Lebih dari 1 tahun', 'Tidak ingat'], questionType: 'single_choice' },
  // Kopling (bebek and kopling). Question 4 differs per category, see clutchLeverQuestion.
  { component: 'clutch', sequence: 1, questionText: 'Apakah putaran mesin naik tetapi motor lambat melaju, terutama saat gigi tinggi?', options: yn, questionType: 'single_choice' },
  { component: 'clutch', sequence: 2, questionText: 'Apakah motor terasa selip saat menanjak atau membawa beban?', options: yn, questionType: 'single_choice' },
  { component: 'clutch', sequence: 3, questionText: 'Apakah gigi susah masuk, terasa keras, atau motor menyentak saat oper gigi?', options: yn, questionType: 'single_choice' },
  { component: 'clutch', sequence: 4, questionText: 'Apakah tercium bau gosong dari area mesin setelah berkendara di jalan macet atau menanjak?', options: ['Ya', 'Tidak', 'Tidak tahu'], questionType: 'single_choice' },
  { component: 'clutch', sequence: 5, questionText: 'Kapan terakhir kali kopling disetel atau diperiksa di bengkel?', options: ['Kurang dari 6 bulan', '6–12 bulan', 'Lebih dari 1 tahun', 'Tidak ingat'], questionType: 'single_choice' },
];

/** On a hand-clutch motorcycle question 4 asks about the clutch lever instead (cable wear shows there first). */
export const CLUTCH_LEVER_QUESTION: BasicQuestionDefinition = {
  component: 'clutch', sequence: 4, questionText: 'Bagaimana rasanya ketika tuas kopling ditarik?',
  options: ['Normal', 'Berat atau keras', 'Seret atau tersendat', 'Terlalu longgar'], questionType: 'single_choice',
};

/**
 * Exact component code -> question set. Matching by code only: a name match would send "oli gardan" to the
 * engine-oil questions or "minyak rem" to the brake-pad questions.
 */
const QUESTION_SET_BY_CODE: Record<string, DiagnosticComponent> = {
  brakes: 'brakes',
  'front-brake-pad': 'brakes',
  'rear-brake-pad': 'brakes',
  'engine-oil': 'engine-oil',
  battery: 'battery',
  tires: 'tyres',
  'chain-gears': 'chain-gears',
  'spark-plug': 'spark-plug',
  'air-filter': 'air-filter',
  'cooling-system': 'cooling',
  cvt: 'cvt',
  'v-belt': 'cvt',
  'cvt-roller-slider': 'cvt',
  'cvt-clutch-shoe': 'cvt',
  clutch: 'clutch',
  'clutch-cable': 'clutch',
  'clutch-housing': 'clutch',
};

const BRAKE_WORDING: Record<string, { lever: string; brake: string; pad: string }> = {
  'front-brake-pad': { lever: 'tuas rem depan', brake: 'rem depan', pad: 'kampas rem depan' },
  'rear-brake-pad': { lever: 'pedal rem belakang', brake: 'rem belakang', pad: 'kampas rem belakang' },
};

/** The basic questions for one component of one motorcycle, worded for that component. */
export function questionsFor(key: DiagnosticComponent, componentCode: string, category?: string | null): BasicQuestionDefinition[] {
  const base = BASIC_QUESTIONS.filter((question) => question.component === key);
  if (key === 'clutch' && category === 'manual_clutch') {
    return base.map((question) => (question.sequence === CLUTCH_LEVER_QUESTION.sequence ? CLUTCH_LEVER_QUESTION : question));
  }
  const wording = key === 'brakes' ? BRAKE_WORDING[componentCode] : undefined;
  if (!wording) return base;
  return base.map((question) => ({
    ...question,
    questionText: question.questionText
      .replace('tuas rem', wording.lever)
      .replace('kampas rem diganti', `${wording.pad} diganti`)
      .replace('sistem rem diperiksa', `${wording.brake} diperiksa`)
      .replace('Apakah pengereman terasa', `Apakah ${wording.brake} terasa`)
      .replace('ketika rem digunakan', `ketika ${wording.brake} digunakan`)
      .replace('melakukan pengereman', `memakai ${wording.brake}`),
  }));
}

export function identifyDiagnosticComponent(component: { code: string }): DiagnosticComponent | null {
  return QUESTION_SET_BY_CODE[component.code.trim().toLowerCase()] ?? null;
}

const MANUAL_CATEGORIES = ['manual_non_clutch', 'manual_clutch'];
const CATEGORIES = ['matic', ...MANUAL_CATEGORIES];

export function isComponentCompatible(
  key: DiagnosticComponent,
  motorcycle: { category?: string | null; driveType?: string | null; coolingType?: string | null },
): boolean {
  // Older records may hold a category outside the three current ones (e.g. 'manual'); the drive type decides then.
  const category = motorcycle.category && CATEGORIES.includes(motorcycle.category) ? motorcycle.category : null;
  const drive = motorcycle.driveType?.toLowerCase() || '';
  const beltDrive = /cvt|belt|sabuk/.test(drive);
  if (key === 'chain-gears') {
    if (category) return MANUAL_CATEGORIES.includes(category);
    return /chain|rantai/.test(drive) && !beltDrive;
  }
  if (key === 'cvt') return category ? category === 'matic' : beltDrive;
  if (key === 'clutch') return category ? MANUAL_CATEGORIES.includes(category) : /chain|rantai/.test(drive) && !beltDrive;
  if (key === 'cooling') {
    const cooling = motorcycle.coolingType?.toLowerCase() || '';
    return /liquid|water|cairan|radiator/.test(cooling);
  }
  return true;
}
