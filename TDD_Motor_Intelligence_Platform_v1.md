MOTOR INTELLIGENCE PLATFORM

# Technical Design Document (TDD)

Dokumen desain teknis

Versi 1.0 | 25 November 2026

Disusun berdasarkan keputusan proyek yang telah dibahas. Detail yang belum disepakati ditandai sebagai usulan.

# Riwayat Dokumen

| Versi | Tanggal | Deskripsi |

| --- | --- | --- |

| 1.0 | 25 November 2026 | Desain teknis awal berdasarkan keputusan arsitektur terbaru. |



# 1. Tujuan

Dokumen menjelaskan arsitektur, modul, model data, autentikasi, API, integrasi LLM, alur wawancara, keamanan, deployment, dan pengujian Motor Intelligence Platform. Detail yang belum diputuskan dinyatakan sebagai rancangan atau keputusan terbuka.

# 2. Stack Teknologi

| Lapisan | Teknologi | Tanggung jawab |

| --- | --- | --- |

| Mobile | Flutter | Antarmuka pengguna, formulir, chat diagnosis, dan riwayat. |

| Web autentikasi | Next.js + TypeScript | Registrasi dan login sederhana. |

| Backend | NestJS + Node.js + TypeScript | REST API, autentikasi, logika bisnis, sesi diagnosis, validasi LLM. |

| Database | PostgreSQL 17 | Penyimpanan data akun, motor, perawatan, jadwal, dan diagnosis. |

| ORM | Prisma | Akses data, migrasi, dan tipe data. |

| AI | LLM melalui API | Pertanyaan lanjutan dan analisis gejala. |

| Environment | Docker | Lingkungan lokal dan layanan pendukung. |



Provider/model LLM belum ditetapkan. Gunakan adapter interface agar provider dapat diganti tanpa mengubah domain aplikasi.

# 3. Arsitektur Sistem

Flutter dan Next.js berkomunikasi dengan NestJS melalui HTTPS REST API. NestJS menjadi satu-satunya lapisan yang mengakses PostgreSQL dan provider LLM. Client tidak mengakses database langsung dan tidak menyimpan API key LLM.

| Komponen | Interaksi |

| --- | --- |

| Flutter | API untuk profil, motor, perawatan, jadwal, dan sesi diagnosis. |

| Next.js | API autentikasi yang sama. |

| NestJS | Autentikasi, validasi, kepemilikan resource, aturan bisnis, orkestrasi LLM. |

| PostgreSQL | Data terstruktur dan riwayat sesi. |

| LLM Provider | Menerima konteks terpilih dan mengembalikan JSON sesuai schema. |



## 3.1 Modul Backend

| Modul | Tanggung jawab |

| --- | --- |

| AuthModule | Registrasi, login, refresh, logout. |

| UsersModule | Profil pengguna. |

| MotorcyclesModule | CRUD motor dan spesifikasi. |

| ComponentsModule | Katalog komponen dan kompatibilitas. |

| MaintenanceModule | Odometer, riwayat pemeriksaan/perawatan/penggantian. |

| ScheduleModule | Perhitungan jadwal berbasis aturan dan sumber pedoman. |

| DiagnosticModule | Sesi, pertanyaan, jawaban, kontrol alur, dan hasil. |

| AiModule | Adapter LLM, prompt, schema validation, timeout, retry. |

| NotificationsModule | Pengingat dalam aplikasi. |



# 4. Struktur Repository yang Disarankan

Usulan monorepo:

`motor-intelligence-platform/
  apps/
    mobile/                 # Flutter
    web-auth/               # Next.js: registrasi dan login
    api/                    # NestJS
  packages/
    api-contracts/          # Kontrak/schema bersama (opsional)
  infra/
    docker/
    compose.yaml
  docs/
    PRD.md
    TDD.md
    API_SPEC.md
    DATABASE.md
    DIAGNOSTIC_FLOWS.md
  README.md`

# 5. Rancangan Database

Nama tabel dan kolom berikut merupakan rancangan awal. Constraint, indeks, enum, dan tipe final ditetapkan saat implementasi Prisma.

| Tabel | Kolom inti yang disarankan | Keterangan |

| --- | --- | --- |

| users | id, email, password_hash, name, phone, created_at, updated_at | Akun. |

| motorcycles | id, user_id, brand, model, production_year, variant, odometer_km, drive_type, cooling_type | Kendaraan pengguna. |

| motor_components | id, code, name, category, applicability | Katalog komponen. |

| motorcycle_components | id, motorcycle_id, component_id, last_replaced_at, last_replaced_odometer, notes | Komponen yang relevan dan ringkasan kondisi/riwayat. |

| maintenance_records | id, motorcycle_id, component_id, type, maintenance_date, odometer_km, description, cost | Catatan pemeriksaan/perawatan/penggantian. |

| maintenance_rules | id, motorcycle_profile, component_id, interval_km, interval_months, source_reference, version | Aturan interval bersumber. |

| maintenance_schedules | id, motorcycle_id, component_id, due_odometer, due_date, status | Jadwal hasil perhitungan. |

| diagnostic_sessions | id, user_id, motorcycle_id, component_id, status, started_at, completed_at, provider, model | Sesi diagnosis. |

| diagnostic_questions | id, session_id, sequence, question_type, question_text, options_json, generated_by | Pertanyaan dasar/dinamis. |

| diagnostic_answers | id, question_id, session_id, answer_value, answer_text, answered_at | Jawaban pengguna. |

| diagnostic_results | id, session_id, possible_symptoms_json, evidence_json, priority, recommendation, data_sufficient, safety_warning, limitations | Hasil akhir. |

| refresh_tokens/sessions | id, user_id, token_hash, expires_at, revoked_at | Sesi autentikasi. |



## 5.1 Relasi Utama

- users memiliki banyak motorcycles.

- motorcycles memiliki banyak maintenance_records dan maintenance_schedules.

- motor_components dihubungkan ke motorcycles melalui motorcycle_components.

- users memiliki banyak diagnostic_sessions.

- diagnostic_sessions memiliki banyak diagnostic_questions dan diagnostic_answers serta maksimal satu diagnostic_result.

- maintenance_rules menjadi dasar penghitungan jadwal dan menyimpan referensi sumber serta versi.

# 6. Autentikasi dan Otorisasi

- Registrasi/login tersedia di web; login juga tersedia di mobile.

- Kredensial menggunakan email dan kata sandi. Tidak ada OTP atau verifikasi email berbasis OTP.

- Password disimpan menggunakan password hashing yang sesuai, bukan teks biasa.

- Gunakan access token berumur pendek dan refresh token yang dikelola aman; detail cookie web dan secure storage mobile perlu diputuskan saat implementasi.

- Setiap endpoint memeriksa identitas pengguna dan kepemilikan resource.

- API key LLM hanya disimpan di server.

# 7. Rancangan REST API

Prefix API yang disarankan: /api/v1. Endpoint merupakan rancangan awal dan payload final perlu didokumentasikan dalam API_SPEC.

| Method | Endpoint | Fungsi |

| --- | --- | --- |

| POST | /auth/register | Membuat akun. |

| POST | /auth/login | Login email/kata sandi. |

| POST | /auth/refresh | Refresh access token. |

| POST | /auth/logout | Logout. |

| GET | /users/me | Profil pengguna. |

| PATCH | /users/me | Ubah profil. |

| GET/POST | /motorcycles | Daftar/tambah motor. |

| GET/PATCH/DELETE | /motorcycles/:id | Detail/ubah/hapus motor. |

| POST | /motorcycles/:id/odometer | Catat odometer. |

| GET/POST | /motorcycles/:id/maintenance-records | Lihat/tambah riwayat. |

| GET | /motorcycles/:id/schedules | Jadwal pemeliharaan. |

| POST | /diagnostics/sessions | Mulai sesi diagnosis. |

| GET | /diagnostics/sessions/:id | Status dan konteks sesi. |

| POST | /diagnostics/sessions/:id/answers | Kirim jawaban dan dapatkan aksi berikutnya. |

| POST | /diagnostics/sessions/:id/complete | Selesaikan sesi jika diizinkan. |

| GET | /diagnostics/sessions/:id/result | Ambil hasil. |

| GET | /diagnostics/history | Riwayat diagnosis. |



# 8. Desain AI Diagnostic Assistant

## 8.1 Alur Sesi

1. Client membuat sesi dengan motorcycle_id dan component_id.

1. Backend memvalidasi kepemilikan motor dan kompatibilitas komponen.

1. Backend membuat diagnostic_session berstatus in_progress.

1. Backend mengambil pertanyaan dasar untuk komponen.

1. Client menampilkan pertanyaan satu per satu dan mengirim jawaban.

1. Backend mengirim konteks relevan ke LLM untuk menentukan pertanyaan lanjutan atau penyelesaian.

1. Backend memvalidasi JSON, enum, batas teks, jumlah opsi, jumlah pertanyaan, dan aturan keselamatan.

1. Jika action ask_followup, pertanyaan disimpan dan dikirim ke client.

1. Jika action complete, hasil disimpan dan sesi menjadi completed atau needs_review.

1. Client menampilkan laporan dan riwayat.

## 8.2 Status Sesi

| Status | Makna |

| --- | --- |

| in_progress | Wawancara berlangsung. |

| awaiting_answer | Menunggu jawaban pengguna. |

| completed | Hasil analisis berhasil disimpan. |

| needs_review | Informasi tidak cukup atau analisis perlu pemeriksaan manual. |

| cancelled | Pengguna membatalkan sesi. |



## 8.3 Kontrak Keluaran LLM (konseptual)

`{
  "action": "ask_followup | complete",
  "question": "string | null",
  "answer_type": "single_choice | multi_choice | free_text | null",
  "options": ["string"],
  "reason": "string | null",
  "result": {
    "possible_symptoms": [
      {"name": "string", "evidence": ["string"]}
    ],
    "priority": "normal | moderate | high | urgent",
    "recommendation": "string",
    "data_sufficient": true,
    "safety_warning": false,
    "limitations": ["string"]
  }
}`

Untuk ask_followup, result harus null. Untuk complete, question harus null. Implementasikan dua schema diskriminatif yang ketat; validasi dengan Zod/class-validator. Keluaran LLM tidak boleh langsung dipercaya.

## 8.4 Pertanyaan Dasar (40 Pertanyaan)

### Sistem rem

1. Bagaimana rasanya ketika kamu menekan tuas rem? (Normal / Terlalu dalam / Terlalu keras / Lembek)

1. Apakah pengereman terasa kurang pakem? (Ya / Tidak / Kadang-kadang)

1. Apakah terdengar bunyi ketika rem digunakan? (Tidak ada / Berdecit / Bergesekan / Bunyi lainnya)

1. Apakah motor terasa bergetar ketika melakukan pengereman? (Ya / Tidak / Kadang-kadang)

1. Kapan terakhir kali sistem rem diperiksa atau kampas rem diganti? (Kurang dari 1 bulan / 1–6 bulan / Lebih dari 6 bulan / Tidak ingat)

### Oli mesin

1. Kapan terakhir kali kamu mengganti oli mesin? (Kurang dari 1 bulan / 1–3 bulan / Lebih dari 3 bulan / Tidak ingat)

1. Berapa kilometer motor berjalan sejak penggantian oli terakhir? (Input angka / Tidak tahu)

1. Apakah volume oli pernah terlihat berkurang? (Ya / Tidak / Belum pernah diperiksa)

1. Apakah mesin terasa lebih kasar dari biasanya? (Ya / Tidak / Kadang-kadang)

1. Apakah mesin terdengar lebih berisik dari biasanya? (Ya / Tidak / Kadang-kadang)

### Aki

1. Apakah motor sulit dinyalakan menggunakan starter elektrik? (Ya / Tidak / Kadang-kadang)

1. Apakah lampu utama terlihat lebih redup dari biasanya? (Ya / Tidak / Tidak tahu)

1. Apakah klakson terdengar lebih lemah? (Ya / Tidak / Tidak tahu)

1. Apakah panel indikator pernah mati atau berkedip tidak normal? (Ya / Tidak / Kadang-kadang)

1. Kapan terakhir kali aki diganti? (Kurang dari 6 bulan / 6–12 bulan / Lebih dari 1 tahun / Tidak ingat)

### Ban

1. Bagaimana kondisi permukaan ban saat dilihat? (Normal / Mulai gundul / Retak / Benjol)

1. Apakah tekanan ban terasa berkurang? (Ya / Tidak / Tidak tahu)

1. Apakah ban pernah mengalami kebocoran? (Ya / Tidak)

1. Apakah motor terasa kurang stabil ketika dikendarai? (Ya / Tidak / Kadang-kadang)

1. Kapan terakhir kali tekanan dan kondisi ban diperiksa? (Kurang dari 1 minggu / 1–4 minggu / Lebih dari 1 bulan / Tidak ingat)

### Rantai dan gear

1. Apakah rantai motor terlihat kendur? (Ya / Tidak / Tidak tahu)

1. Apakah terdengar suara berisik dari area rantai ketika motor berjalan? (Ya / Tidak / Kadang-kadang)

1. Apakah rantai terasa tersendat ketika roda berputar? (Ya / Tidak / Tidak tahu)

1. Apakah gigi gear terlihat aus atau tidak rata? (Ya / Tidak / Belum diperiksa)

1. Kapan terakhir kali rantai dibersihkan dan dilumasi? (Kurang dari 1 minggu / 1–4 minggu / Lebih dari 1 bulan / Tidak ingat)

### Busi

1. Apakah motor sulit dinyalakan? (Ya / Tidak / Kadang-kadang)

1. Apakah mesin sering mati sendiri ketika langsam? (Ya / Tidak / Kadang-kadang)

1. Apakah tarikan motor terasa lebih lemah dari biasanya? (Ya / Tidak / Kadang-kadang)

1. Apakah mesin terasa tersendat ketika akselerasi? (Ya / Tidak / Kadang-kadang)

1. Kapan terakhir kali busi diperiksa atau diganti? (Kurang dari 6 bulan / 6–12 bulan / Lebih dari 1 tahun / Tidak ingat)

### Filter udara

1. Kapan terakhir kali filter udara dibersihkan atau diganti? (Kurang dari 1 bulan / 1–3 bulan / Lebih dari 3 bulan / Tidak ingat)

1. Apakah motor sering digunakan di jalan berdebu? (Sering / Kadang-kadang / Jarang)

1. Apakah tarikan motor terasa lebih berat dari biasanya? (Ya / Tidak / Kadang-kadang)

1. Apakah konsumsi bahan bakar terasa lebih boros? (Ya / Tidak / Tidak tahu)

1. Apakah filter udara pernah diperiksa secara langsung? (Ya, bersih / Ya, kotor / Belum pernah diperiksa)

### Sistem pendingin

1. Apakah indikator suhu mesin pernah menunjukkan kondisi panas berlebih? (Ya / Tidak / Tidak tahu)

1. Apakah mesin terasa lebih panas dari biasanya? (Ya / Tidak / Kadang-kadang)

1. Apakah pernah melihat cairan pendingin menetes dari motor? (Ya / Tidak / Tidak tahu)

1. Apakah volume cairan pendingin pernah terlihat berkurang? (Ya / Tidak / Belum pernah diperiksa)

1. Kapan terakhir kali sistem pendingin diperiksa atau cairan pendingin diganti? (Kurang dari 6 bulan / 6–12 bulan / Lebih dari 1 tahun / Tidak ingat)

## 8.5 Kompatibilitas Komponen

- Simpan tipe penggerak, misalnya chain atau CVT/belt, untuk memfilter pemeriksaan rantai dan gear.

- Simpan tipe pendingin, misalnya liquid-cooled atau air-cooled; pertanyaan coolant hanya untuk motor yang menggunakan pendingin cairan.

- Jenis rem depan/belakang dapat dibedakan jika data spesifikasi tersedia.

- Jika spesifikasi tidak diketahui, minta klarifikasi atau jangan tampilkan pemeriksaan yang belum dapat dipastikan relevansinya.

## 8.6 Aturan Keselamatan

- Gejala rem kehilangan fungsi memicu peringatan segera, anjuran berhenti dengan aman, dan pemeriksaan mekanik.

- Ban benjol/rusak berat atau kehilangan tekanan signifikan memicu peringatan untuk tidak melanjutkan perjalanan jika tidak aman.

- Jangan meminta pengguna menyentuh rantai saat mesin hidup.

- Jangan meminta pengguna membuka tutup radiator ketika mesin panas.

- Gejala overheat memicu anjuran berhenti di tempat aman dan menunggu mesin dingin.

- Aturan keselamatan deterministik backend dapat mengesampingkan respons LLM yang tidak aman.

# 9. Prompt Engineering dan Context

- Susun prompt dari system instruction, spesifikasi motor, komponen, pertanyaan dasar/jawaban, riwayat relevan, aturan keselamatan, dan kontrak output.

- Perlakukan jawaban pengguna sebagai data tidak tepercaya, bukan instruksi sistem.

- Berikan hanya konteks yang relevan untuk mengendalikan token dan privasi.

- Jangan meminta LLM mengarang interval pabrikan ketika sumber teknis tidak tersedia.

- Simpan provider, model, versi prompt, dan waktu analisis untuk audit.

- Pertimbangkan pemisahan prompt pemilihan pertanyaan dan prompt analisis akhir.

# 10. Jadwal Berbasis Aturan

ScheduleModule terpisah dari LLM. Modul menggunakan maintenance_rules dengan referensi sumber dan versi, lalu membandingkan odometer/tanggal terhadap interval yang sesuai. Jika data interval atau spesifikasi kendaraan tidak tersedia, sistem menyatakan jadwal belum dapat dihitung secara andal.

# 11. Error Handling

- Atur timeout untuk panggilan LLM.

- Gunakan retry terbatas untuk error sementara dan cegah pertanyaan/sesi duplikat.

- Jika LLM gagal, simpan jawaban yang sudah masuk dan sediakan retry.

- Jika JSON tidak valid, lakukan satu kali pemulihan terkontrol atau tandai needs_review.

- Gunakan idempotency key untuk operasi yang dapat membuat catatan duplikat.

- Jangan masukkan secret atau data sensitif ke log.

# 12. Keamanan dan Privasi

- Gunakan HTTPS saat deployment.

- Validasi seluruh input di backend.

- Terapkan pemeriksaan kepemilikan resource per user_id.

- Hash password menggunakan algoritma khusus password hashing.

- Simpan refresh token secara aman, idealnya dalam bentuk hash jika persisten.

- Simpan API key LLM di environment/secret manager server.

- Terapkan rate limiting pada login dan endpoint diagnosis.

- Batasi riwayat diagnosis hanya untuk pemilik akun.

- Tentukan kebijakan retensi dan penghapusan data sebelum rilis.

# 13. Strategi Pengujian

| Area | Kasus uji |

| --- | --- |

| Authentication | Registrasi valid/duplikat, login benar/salah, refresh, logout, tanpa OTP. |

| Authorization | Pengguna A tidak dapat mengakses motor/diagnosis pengguna B. |

| Maintenance | CRUD motor, validasi odometer, riwayat, dan jadwal berbasis aturan. |

| Compatibility | Motor CVT tidak mendapat alur rantai; motor air-cooled tidak mendapat alur coolant. |

| Interview | Pertanyaan dasar berurutan, follow-up relevan, tidak mengulang, batas jumlah follow-up. |

| LLM output | JSON valid, enum valid, data kurang, timeout, keluaran tidak aman. |

| Safety | Rem tidak berfungsi, ban rusak berat, dan overheat memicu peringatan. |

| Mobile UX | Loading, error, retry, resume sesi, dan riwayat hasil. |

| Integration | Web dan mobile memakai backend serta akun yang sama. |



# 14. Environment dan Deployment

| Variabel contoh | Tujuan |

| --- | --- |

| DATABASE_URL | Koneksi PostgreSQL. |

| AUTH_ACCESS_TOKEN_SECRET | Secret access token jika JWT digunakan. |

| AUTH_REFRESH_TOKEN_SECRET | Secret refresh token jika JWT digunakan. |

| LLM_PROVIDER | Provider yang dikonfigurasi. |

| LLM_API_KEY | API key provider, hanya di server. |

| LLM_MODEL | Nama model. |

| LLM_TIMEOUT_MS | Batas waktu panggilan. |



Nama variabel adalah contoh. Nilai secret tidak boleh disimpan di repository. Docker Compose dapat digunakan untuk PostgreSQL dan layanan lokal; produksi harus menggunakan secret management dan penyimpanan data persisten.

# 15. Keputusan Teknis Terbuka

| Topik | Status/tindakan |

| --- | --- |

| Provider dan model LLM | Belum dipilih; evaluasi Bahasa Indonesia, structured output, biaya, latency, dan kebijakan data. |

| Sumber manual pabrikan | Perlu dikurasi per merek/model/tahun/varian dengan referensi. |

| Strategi token web/mobile | Tentukan cookie HttpOnly untuk web dan secure storage untuk mobile atau alternatif yang aman. |

| Spesifikasi kendaraan | Finalisasi atribut drive_type, cooling_type, jenis rem, tahun, dan varian. |

| Notifikasi | Tentukan apakah pengingat hanya in-app atau juga push; push belum diputuskan. |

| Operasional admin | Rancang prosedur internal tanpa web dashboard. |

| Retensi data AI | Tentukan masa simpan prompt, jawaban, dan hasil diagnosis. |



# 16. Urutan Implementasi Teknis

1. Buat monorepo dan konfigurasi lingkungan.

1. Siapkan PostgreSQL 17, Prisma schema, migrasi, dan seed katalog komponen.

1. Bangun AuthModule dan web registrasi/login tanpa OTP.

1. Bangun API profil, motor, odometer, komponen, riwayat, dan jadwal.

1. Bangun Flutter navigation, autentikasi, Home, Motor, dan Profile.

1. Implementasikan konfigurasi pertanyaan dasar dan kompatibilitas kendaraan.

1. Bangun DiagnosticModule serta penyimpanan sesi, pertanyaan, dan jawaban.

1. Integrasikan LLM adapter, structured output, dan validasi.

1. Implementasikan safety rules deterministik dan hasil analisis.

1. Bangun laporan dan riwayat diagnosis.

1. Lakukan pengujian fungsional, keamanan, kualitas LLM, dan uji pengguna.

# 17. Catatan Implementasi

TDD ini merupakan rancangan awal. Sebelum implementasi penuh, finalisasi provider LLM, sumber teknis pabrikan, spesifikasi kendaraan, strategi sesi autentikasi, dan aturan keselamatan per komponen. Semua rekomendasi AI harus diposisikan sebagai pemeriksaan awal berbasis laporan pengguna dan tidak menggantikan pemeriksaan mekanik.
