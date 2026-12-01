export type DiagnosticComponent = 'brakes' | 'engine-oil' | 'battery' | 'tyres' | 'chain-gears' | 'spark-plug' | 'air-filter' | 'cooling';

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
];

export function identifyDiagnosticComponent(component: { code: string; name: string; category: string }): DiagnosticComponent | null {
  const text = `${component.code} ${component.name} ${component.category}`.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '');
  if (/brake|rem/.test(text)) return 'brakes';
  if (/engine.?oil|oil|oli/.test(text)) return 'engine-oil';
  if (/battery|aki|accu/.test(text)) return 'battery';
  if (/tyre|tire|ban/.test(text)) return 'tyres';
  if (/chain|gear|rantai/.test(text)) return 'chain-gears';
  if (/spark.?plug|busi/.test(text)) return 'spark-plug';
  if (/air.?filter|filter.?udara/.test(text)) return 'air-filter';
  if (/cooling|coolant|pendingin/.test(text)) return 'cooling';
  return null;
}

export function isComponentCompatible(key: DiagnosticComponent, motorcycle: { driveType?: string | null; coolingType?: string | null }): boolean {
  if (key === 'chain-gears') {
    const drive = motorcycle.driveType?.toLowerCase() || '';
    return /chain|rantai/.test(drive) && !/cvt|belt|sabuk/.test(drive);
  }
  if (key === 'cooling') {
    const cooling = motorcycle.coolingType?.toLowerCase() || '';
    return /liquid|water|cairan|radiator/.test(cooling);
  }
  return true;
}
