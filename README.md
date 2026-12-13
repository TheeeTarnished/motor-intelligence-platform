# Motor Intelligence Platform

Sistem pencatatan dan pemantauan perawatan sepeda motor dengan Flutter sebagai aplikasi utama, web Next.js untuk registrasi/login, API NestJS, PostgreSQL 17, Prisma, dan integrasi LLM yang dirancang melalui adapter backend.

> **Dokumen acuan:** `PRD_Motor_Intelligence_Platform_v1.md` dan `TDD_Motor_Intelligence_Platform_v1.md`. README ini menerangkan implementasi dan keterbatasan aktual. Provider LLM, sumber manual pabrikan, dan retensi data AI masih menjadi keputusan terbuka di TDD; README tidak mengklaimnya telah diputuskan.
>
> **Keselamatan:** keluaran AI adalah pemeriksaan awal berdasar laporan pengguna, bukan diagnosis mekanik atau jaminan keselamatan. Pengguna perlu memeriksakan kondisi kendaraan kepada mekanik.

## Daftar isi

- [Arsitektur](#arsitektur)
- [Struktur repository](#struktur-repository)
- [Fitur produk](#fitur-produk)
- [Model data](#model-data)
- [Persyaratan lokal](#persyaratan-lokal)
- [Setup dan menjalankan aplikasi](#setup-dan-menjalankan-aplikasi)
- [Menjalankan Flutter](#menjalankan-flutter)
- [Import sumber aturan perawatan](#import-sumber-aturan-perawatan)
- [API](#api)
- [Pengujian](#pengujian)
- [Status dan keputusan terbuka](#status-dan-keputusan-terbuka)
- [Cara membaca source code](#cara-membaca-source-code)
- [Catatan perubahan terbaru](#catatan-perubahan-terbaru)

## Arsitektur

```text
Flutter owner app ────────┐
                          ├── HTTPS/REST JSON ──> NestJS API ──> Prisma ──> PostgreSQL 17
Next.js auth website ─────┘                              │
                                                        └──> LLM adapter (server only)
```

- **Flutter** adalah klien utama untuk profil, kendaraan, odometer, perawatan, jadwal/pengingat, dan pemeriksaan awal.
- **Next.js** hanya menyediakan halaman registrasi dan login; tidak ada dashboard admin atau pengelolaan kendaraan dalam target MVP.
- **NestJS** adalah satu-satunya API dan satu-satunya aplikasi yang mengakses PostgreSQL atau provider LLM.
- **Prisma** mengelola model database dan migrasi.
- Aplikasi Flutter/web tidak boleh mengakses PostgreSQL secara langsung. API key LLM hanya boleh berada di environment/secret backend.
- Modul AI menggunakan provider interface. Bila provider belum dikonfigurasi, sistem harus menampilkan bahwa layanan AI belum tersedia; jangan mengganti integrasi nyata dengan hasil diagnosis dummy.

## Struktur repository

```text
.
├── apps/
│   ├── api/                         # NestJS REST API (port 3001)
│   │   └── src/                     # Modul auth, users, motorcycles, dst.
│   └── web-auth/                    # Next.js registrasi/login saja (port 3000)
├── mobile_app/                      # Flutter owner app
│   ├── lib/                          # Flutter source dan lapisan API/UI
│   ├── assets/images/motorcycles/    # Foto carousel auth (katalog AHM, tugas kuliah)
│   ├── tool/                         # Skrip regenerasi placeholder gambar
│   └── test/                         # Widget/unit tests Flutter
├── prisma/
│   ├── schema.prisma                # Skema database bersama
│   ├── migrations/                  # Migrasi skema; tidak menghapus data lama
│   └── seed.js                      # Seed katalog komponen saja, tanpa interval tebakan
├── scripts/
│   ├── setup-local.ps1              # Setup lokal PowerShell dengan secret acak lokal
│   ├── backup.ps1                   # Backup PostgreSQL Compose
│   └── restore.ps1                  # Restore database (cek isi skrip sebelum gunakan)
├── docs/
│   └── maintenance-rules-import.md  # Bentuk data import sumber aturan
├── docker-compose.yml               # PostgreSQL, API, dan web-auth
├── .env.example                     # Template konfigurasi tanpa secret nyata
├── PRD_Motor_Intelligence_Platform_v1.md
├── TDD_Motor_Intelligence_Platform_v1.md
└── README.md
```

`src/` di root berisi implementasi Next.js/Prisma lama dari baseline sebelumnya. Aplikasi runtime target diletakkan di `apps/api`, `apps/web-auth`, dan `mobile_app`. Kode legacy root belum dihapus sebagai bagian dari transisi agar perubahan ini tidak menghapus implementasi atau aset tanpa verifikasi pemakaian. Jangan gunakan handler `src/backend/api/v1/` sebagai API resmi untuk client baru; kontrak yang dituju dilayani NestJS.

## Fitur produk

### Autentikasi

- Daftar memakai nama, email, dan password. Daftar dan masuk sama-sama selesai setelah pengguna mengetik **kode 6 angka yang dikirim ke emailnya** (berlaku 10 menit, maksimal 5 kali salah, maksimal 5 kode per jam, bisa kirim ulang). Tanpa kode tidak ada token, sehingga email asal-asalan tidak bisa dipakai masuk. Kode pertama yang benar mengisi `User.emailVerifiedAt`.
- Login dengan nomor HP + OTP **tidak** dibuat (dibatalkan pemilik proyek, 2026-12-06).
- **Lupa kata sandi** memakai kode 6 angka lewat email (bukan link, agar mudah dipakai di aplikasi): berlaku 30 menit, sekali pakai, disimpan sebagai HMAC, maksimal 3 per jam, dan jawabannya selalu netral ("Jika email terdaftar, kode ... sudah dikirim"). Setelah reset, semua refresh token dicabut dan `User.sessionsRevokedAt` membuat access token lama langsung ditolak.
- Email dikirim lewat SMTP (`SMTP_*` di `.env`, misalnya Gmail App Password atau Resend). Jika `SMTP_HOST` kosong di development, kode ditulis ke log API (`docker logs motor-intelligence-platform-api-1`); di production tanpa SMTP permintaan kode ditolak.
- Halaman Flutter: login, register, `VerifyCodeScreen` (`/verify-code`), dan `ForgotPasswordScreen` (`/forgot-password`) di `mobile_app/lib/ui/auth/`. Web Next.js punya halaman `/login`, `/register` (langkah kode 6 angka di halaman yang sama) dan `/forgot-password`.
- **Akun Demo** masuk lewat `POST /auth/demo` tanpa kode ke akun bersama `demo@motorintelligence.com`. Endpoint ini aktif di luar production dan mati di production kecuali `AUTH_DEMO_ENABLED=true`. Akun demo tidak bisa masuk dengan password dan tidak pernah dikirimi email.
- Login web/mobile menggunakan database akun yang sama.
- Backend menerbitkan access token berumur pendek (15 menit) dan refresh token yang dirotasi, tersimpan dalam bentuk hash; logout mencabut refresh token.
- Web meneruskan token melalui cookie `HttpOnly`, `SameSite=Lax` dan `Secure` di production.
- Flutter menyimpan token menggunakan secure storage.
- Backend memvalidasi identitas dan kepemilikan resource pada endpoint privat.

Detail durasi refresh ditetapkan pada implementasi awal, dapat dikonfigurasi/direvisi, dan harus diselaraskan dengan keputusan keamanan sebelum production.

### Kendaraan dan pemeliharaan

- CRUD motor per akun, termasuk merek, kategori (matic/manual tanpa atau dengan kopling tangan), model, tahun, varian, dan odometer.
- Form Flutter memakai pilihan merek, kategori, dan model bertingkat. Katalog model di `mobile_app/lib/data/motor_catalog.dart` adalah data awal sementara yang perlu diperbarui dengan daftar resmi/terverifikasi.
- Kategori disimpan di database. Tipe penggerak diturunkan dari kategori untuk kompatibilitas komponen (matic → belt/CVT, manual → chain); form tidak meminta tipe pendingin dan nilai pendingin yang belum diketahui tidak diasumsikan.
- Pencatatan odometer dengan pencegahan nilai yang menurun (kecuali mengoreksi km dari GPS, lihat Rekam perjalanan GPS).
- **Rekam perjalanan GPS (tahap 1):** pasang titik rumah + radius di peta; keluar lingkaran langsung mulai merekam tanpa konfirmasi, masuk lagi langsung selesai lalu muncul "Tadi pakai motor apa?" (motor terakhir sudah terpilih, ada "Bukan motor saya"). Km yang dipilih ditambahkan ke odometer motor itu sehingga jadwal servis ikut ter-update; yang belum dijawab tersimpan sebagai "belum dipilih". Tombol Mulai/Selesai manual tetap ada. Riwayat per motor dan hapus perjalanan.
- Katalog delapan komponen dan hubungan komponen dengan motor.
- Riwayat inspection, maintenance, dan penggantian melalui tindakan maintenance.
- Jadwal dihitung oleh modul rule-based, **bukan oleh LLM**.
- Aturan jadwal harus membawa sumber dan versi yang dapat ditelusuri serta cocok dengan kendaraan.
- Jika aturan kendaraan tidak tersedia, sistem tidak boleh mengarang tanggal atau interval.
- Pengingat MVP berupa daftar in-app untuk jadwal yang benar-benar due/overdue; tidak ada push reminder atau ambang “segera jatuh tempo” yang dibuat tanpa persetujuan.

### AI Diagnostic Assistant

- Wawancara teks Hybrid Interview: pertanyaan dasar dari sistem, lanjutan dari LLM, satu pertanyaan setiap langkah.
- Delapan komponen: rem, oli mesin, aki, ban, rantai/gear, busi, filter udara, sistem pendingin.
- Konteks komponen difilter menurut kompatibilitas motor. Jangan tampilkan alur rantai bila tipe penggerak tidak relevan, atau pertanyaan coolant pada motor air-cooled.
- Backend mengelola sesi, validasi output terstruktur, batas maksimal lima follow-up, pencegahan pengulangan, timeout/retry, penyimpanan audit, serta safety rule deterministik.
- Hasil harus menunjukkan kemungkinan gejala, bukti jawaban, prioritas, rekomendasi, kecukupan data, peringatan keselamatan, dan keterbatasan.
- Hasil AI **tidak** otomatis membuat catatan penggantian komponen.
- Provider/model LLM belum dipilih. Sampai provider dikonfigurasi dan diuji, sesi AI yang memerlukan LLM tidak boleh menampilkan seolah-olah mempunyai analisis AI nyata. Peringatan keselamatan deterministik tetap bukan diagnosis.

## Model data

`prisma/schema.prisma` memuat kelompok model berikut:

- **User, RefreshToken, EmailCode** — akun (password hash, `emailVerifiedAt`, `sessionsRevokedAt`), refresh token hash/expiry/revocation, serta kode email sekali pakai (HMAC, tujuan `sign_in`/`reset_password`, kedaluwarsa, jumlah percobaan).
- **Motorcycle, MotorcycleComponent, Component** — kendaraan dan kompatibilitas komponen.
- **OdometerLog** — catatan odometer (`source`: `manual` dari speedometer, `trip` dari perjalanan GPS).
- **Trip** — ringkasan perjalanan GPS (km, durasi, waktu istirahat, lalu lintas dan tanjakan/turunan dari HP, kecepatan rata-rata dari waktu bergerak/maks, tanda kecepatan tidak wajar, `journeyId` untuk bagian satu perjalanan, status `unassigned`/`assigned`/`not_mine`). Rute detail tidak pernah dikirim ke server.
- **MaintenanceRule** — interval, profil kendaraan yang berlaku, referensi sumber dan versi.
- **MaintenanceRecord, MaintenanceItem, Inspection, InspectionItem** — riwayat perawatan dan pemeriksaan.
- **MaintenanceSchedule, Notification** — status jadwal dan pemberitahuan in-app.
- **DiagnosticSession, DiagnosticQuestion, DiagnosticAnswer, DiagnosticResult** — wawancara, jawaban, dan hasil.
- **AuditLog** — catatan aksi untuk audit.

Migrasi `prisma/migrations/20261125090000_align_prd_tdd/` mengubah skema secara aditif dari baseline: password hash dipertahankan melalui rename kolom, kolom/model baru ditambahkan, dan tabel diagnosis/sesi dibuat. Tetap ambil backup database sebelum migrasi dan tinjau migrasi terhadap lingkungan target. Jangan menjalankan reset database untuk mengatasi error migrasi.

Seed `prisma/seed.js` hanya mengisi katalog nama delapan komponen. Seed **tidak** menyediakan data interval perawatan. Nilai interval harus berasal dari manual/referensi yang dikurasi.

## Persyaratan lokal

- Node.js 22 LTS direkomendasikan untuk runtime Docker; Node.js kompatibel dengan package workspaces untuk development.
- npm.
- Flutter stable dan Android SDK/emulator untuk aplikasi Android.
- Docker Desktop/Engine dengan Linux containers untuk PostgreSQL/API/web.
- PowerShell untuk helper `scripts/setup-local.ps1`.

## Setup dan menjalankan aplikasi

### Cara cepat (Windows PowerShell)

Dari root repository, jalankan:

```powershell
.\scripts\setup-local.ps1
```

Script akan membuat `.env.mip.local` berisi kredensial development acak **tanpa mencetak nilainya**, meng-install dependency, menjalankan PostgreSQL, generate Prisma Client, menjalankan migrasi, seed komponen, lalu build dan menjalankan API serta web-auth melalui Docker Compose. `.env.mip.local` masuk ignore Git.

Prasyarat untuk cara ini: Docker Desktop sudah aktif dan Linux container engine siap digunakan. Untuk melewati build aplikasi pada setup pertama:

```powershell
.\scripts\setup-local.ps1 -SkipDockerBuild
```

Lalu, ketika dependency dan source sudah siap:

```powershell
docker compose --env-file .env.mip.local up -d --build api web-auth
```

Alamat lokal:

- Web autentikasi: <http://localhost:3000>
- API health: <http://localhost:3001/api/v1/health>
- PostgreSQL host: `localhost:5434` (di dalam Docker network: `postgres:5432`)

### Setup manual

1. Salin `.env.example` menjadi `.env.mip.local`, lalu ganti seluruh password/secret placeholder dengan nilai acak lokal. Jangan commit file ini dan jangan membagikan secret.
2. Pastikan `DATABASE_URL` menggunakan host `localhost:5434` untuk command Prisma di host.
3. Pastikan `DATABASE_URL_DOCKER` menggunakan host `postgres:5432` untuk API di dalam Compose.
4. Install workspace dependency:

   ```bash
   npm install
   ```

5. Jalankan database. Compose mensyaratkan environment file; nama default `.env` dapat diset tanpa menaruh kredensial di `.env` yang sudah ada:

   ```bash
   docker compose --env-file .env.mip.local up -d postgres
   ```

6. Generate Prisma Client, migrasikan dan isi katalog komponen:

   ```bash
   # PowerShell: baca env untuk proses Prisma dari .env.mip.local sebelum menjalankan command.
   npm run prisma:generate
   npm run prisma:migrate
   npm run prisma:seed
   ```

7. Jalankan API dan web di terminal terpisah:

   ```bash
   npm run dev:api
   npm run dev:web
   ```

8. Untuk menjalankan keduanya di Docker setelah image dibuat:

   ```bash
   docker compose --env-file .env.mip.local up -d --build api web-auth
   ```

> **Catatan environment Prisma di Windows:** Prisma CLI secara default mencari `.env`; jika repository memiliki `.env` legacy, pastikan `DATABASE_URL` untuk database pengembangan yang benar telah dimasukkan ke proses shell atau salin konfigurasi ke file env lokal yang dibaca Prisma. Jangan menimpa/menghapus file env yang telah ada. Setup script menyediakan `DATABASE_URL` untuk proses Prisma dari `.env.mip.local`.

Menghentikan service tanpa menghapus data:

```powershell
docker compose --env-file .env.mip.local down
```

Jangan gunakan `down -v` kecuali memang ingin menghapus volume PostgreSQL lokal. Untuk backup, `scripts/backup.ps1` memakai nama database/user bawaan Compose; tinjau dan sesuaikan skrip bila mengganti nama tersebut. Restore dapat menimpa data dan harus dijalankan hanya setelah memastikan target.

## Menjalankan Flutter

#### Menjalankan aplikasi Flutter di Windows Desktop (cara termudah)

Untuk pengembangan login/register di aplikasi Windows, tidak perlu menjalankan Android Emulator. Pastikan Docker Desktop aktif, lalu buka PowerShell dari root repository:

```powershell
docker compose --env-file .env.mip.local up -d postgres api
cd mobile_app
flutter pub get
flutter run -d windows
```

Aplikasi desktop otomatis memakai `http://localhost:3001/api/v1`. API harus hidup terlebih dahulu; jika belum ada `.env.mip.local`, siapkan dengan `./scripts/setup-local.ps1`. Dari halaman masuk, pilih **Daftar Akun Baru** untuk membuka halaman pendaftaran atau **Masuk Cepat (Akun Demo)** untuk masuk dengan akun demo. Akun demo `demo@motorintelligence.com` masuk lewat `POST /auth/demo` tanpa kode email (dibuat otomatis bila belum ada); endpoint ini mati di production kecuali `AUTH_DEMO_ENABLED=true`. Akun biasa masuk dengan email + password lalu kode 6 angka dari email; selama SMTP belum diatur, kodenya ada di log API. Data akun dan kendaraan demo tersimpan di database development lokal. Gambar carousel di `mobile_app/assets/images/motorcycles/` (`motorcycle_01-04.png`: PCX160, Vario 125, Scoopy, Genio) adalah foto katalog resmi **milik PT Astra Honda Motor** dari astra-honda.com, PNG transparan 1200x900, dipakai hanya untuk keperluan tugas kuliah (repo privat, bukan aplikasi publik); jangan dipakai komersial atau dipublikasikan tanpa izin pemiliknya. Skrip `mobile_app/tool/generate_placeholder_motorcycles.ps1` akan menimpa gambar ini dengan placeholder bila dijalankan.ps1` atau ganti dengan foto resmi yang sudah berlisensi.

#### Menjalankan aplikasi di Android Emulator

Jalankan backend dan database seperti di atas, pastikan emulator hidup, lalu jalankan:

```powershell
cd mobile_app
flutter pub get
flutter run -d emulator-5554
```

Secara otomatis Flutter memakai `10.0.2.2` untuk Android Emulator dan `localhost` untuk Windows Desktop/web. Jika emulator memiliki ID berbeda, lihat dengan `flutter devices` dan ganti ID setelah `-d`.

#### Menjalankan ke perangkat Android fisik

Pastikan ponsel dan komputer berada di jaringan lokal yang sama, API port `3001` dapat dijangkau dari ponsel, lalu ganti alamat host dengan IPv4 LAN komputer:

```powershell
cd mobile_app
flutter run --dart-define=API_BASE_URL=http://<IP-LAN-KOMPUTER>:3001/api/v1
```

Jangan gunakan `localhost` atau `10.0.2.2` untuk perangkat fisik. Untuk deployment gunakan HTTPS.

Sebelum menjalankan, pemeriksaan opsional:

```powershell
cd mobile_app
flutter analyze
flutter test
```

Jika log emulator menampilkan `FlutterSecureStorage ... Could not decrypt key` dan sesi login lokal bermasalah, hapus data lokal aplikasi lalu login kembali:

```powershell
adb shell pm clear com.motorintelligence.motor_intelligence_mobile
```

Ini menghapus token/sesi lokal pada emulator, bukan akun atau data kendaraan di database backend. Hentikan proses `flutter run` dengan `q` atau `Ctrl+C`. `API_BASE_URL` dapat diubah saat menjalankan/build aplikasi; jangan menyimpan API key LLM di `--dart-define`, Flutter, atau browser.

## Import sumber aturan perawatan

Format impor dijelaskan di `docs/maintenance-rules-import.md`. Aturan wajib memiliki referensi dan versi sumber. Perintah yang disediakan oleh API (bila telah tersedia) ditujukan untuk data JSON yang telah dikurasi:

```bash
npm run import:rules --workspace apps/api -- path/to/verified-maintenance-rules.json
```

Contoh format di dokumen adalah **skema ilustratif, bukan interval yang direkomendasikan**. Jangan mengimpor sebelum memverifikasi manual sesuai merek, model, tahun, dan varian. Jika aturan tidak cocok atau sumbernya tidak lengkap, jadwal harus ditandai belum dapat dihitung secara andal.

## API

Base URL lokal: `http://localhost:3001/api/v1`.

| Method | Path | Kegunaan |
|---|---|---|
| `POST` | `/auth/register` | Buat akun lalu kirim kode masuk ke email; balikan `{codeRequired, challengeId, email, expiresIn}`. |
| `POST` | `/auth/login` | Cek password lalu kirim kode masuk ke email; balikan sama seperti register, tanpa token. |
| `POST` | `/auth/verify-code` | `{challengeId, code}` → session tokens. |
| `POST` | `/auth/resend-code` | `{challengeId}` → kode dan `challengeId` baru. |
| `POST` | `/auth/forgot-password` | `{email}` → kirim kode reset; jawaban selalu netral. |
| `POST` | `/auth/reset-password` | `{email, code, password}` → ganti password dan keluarkan semua sesi. |
| `POST` | `/auth/demo` | Masuk ke akun demo tanpa kode (mati di production kecuali `AUTH_DEMO_ENABLED=true`). |
| `POST` | `/auth/refresh` | Rotasi access/refresh token. |
| `POST` | `/auth/logout` | Mencabut refresh token. |
| `GET`, `PATCH` | `/users/me` | Profil pengguna. |
| `DELETE` | `/users/me` | Hapus akun permanen; body `{ password }`. Akun demo ditolak (`403 DEMO_ACCOUNT`), kata sandi salah `403 INVALID_PASSWORD`. |
| `PUT`, `GET`, `DELETE` | `/users/me/avatar` | Unggah (multipart, field `photo`), ambil bytes, atau hapus foto profil. |
| `GET`, `POST` | `/motorcycles` | Daftar dan tambah kendaraan. |
| `GET`, `PATCH`, `DELETE` | `/motorcycles/:id` | Detail, ubah, hapus kendaraan. |
| `POST` | `/motorcycles/:id/odometer` | Catat odometer. |
| `DELETE` | `/diagnostics/sessions/:id` | Hapus satu pemeriksaan AI (disimpan atau tidak) beserta jawaban dan hasilnya. |
| `GET` | `/trips?motorcycleId=&status=` | Riwayat perjalanan GPS (per motor / belum dipilih / bukan motor saya). |
| `POST` | `/trips` | Simpan ringkasan perjalanan (idempoten per `clientTripId`; boleh langsung membawa `motorcycleId` atau `notMine`; `restSeconds` = waktu istirahat, `journeyId` = bagian dari perjalanan yang sama). |
| `POST` | `/trips/:id/assign` | "Tadi pakai motor apa?": `{ motorcycleId }` menambah km ke odometer, `{ motorcycleId: null }` = bukan motor saya. |
| `GET` | `/trips/pattern?motorcycleId=` | Pola berkendara 30 hari satu motor: waktu macet/padat/lancar, tanjakan/turunan, dan `suggestHeavyTraffic` (saran profil "Sering macet"). |
| `DELETE` | `/trips/:id` | Hapus perjalanan; km dikurangi lagi hanya jika odometer belum berubah sejak perjalanan itu. |
| `GET`, `POST` | `/motorcycles/:id/maintenance-records` | Riwayat dan catatan perawatan/penggantian. |
| `GET`, `POST` | `/motorcycles/:id/inspections` | Riwayat pemeriksaan. |
| `GET` | `/motorcycles/:id/schedules` | Jadwal berbasis aturan yang bersumber, dengan sumber/versi/catatan, kondisi %, sisa km/hari. |
| `GET` | `/motorcycles/:id/maintenance-costs` | Total biaya per bulan/tahun/jenis dan rata-rata per bulan dari riwayat sendiri. |
| `GET`, `POST` | `/motorcycles/:id/weekly-checklist` | Template checklist rutin (tanpa AI) dan simpan hasilnya sebagai Inspection. |
| `GET`, `POST` | `/motorcycles/:id/share-links` | Daftar/buat tautan baca-saja riwayat servis (7/30/90 hari). |
| `DELETE` | `/motorcycles/:id/share-links/:linkId` | Cabut tautan. |
| `GET` | `/public/service-history/:token` | Riwayat servis publik baca-saja (tanpa login). |
| `GET` | `/public/service-history/:token/pdf` | PDF riwayat servis dari tautan publik. |
| `GET` | `/motorcycles/:id/service-history/pdf` | PDF riwayat servis untuk pemilik. |
| `GET`, `POST` | `/motorcycles/:id/maintenance-records/:recordId/photos` | Daftar/unggah foto bukti servis (multipart, field `photo`). |
| `GET`, `DELETE` | `/motorcycles/:id/maintenance-records/:recordId/photos/:photoId` | Ambil bytes foto / hapus foto (pemilik saja). |
| `GET` | `/components` | Katalog komponen. |
| `GET` | `/notifications` | Pengingat in-app pengguna. |
| `PATCH` | `/notifications/:id/read` | Tandai notifikasi sudah dibaca. |
| `POST` | `/diagnostics/sessions` | Buat sesi wawancara. |
| `GET` | `/diagnostics/sessions/:id` | Baca status dan pertanyaan sesi. |
| `POST` | `/diagnostics/sessions/:id/answers` | Simpan jawaban dan maju ke pertanyaan berikutnya/LLM. |
| `GET` | `/diagnostics/sessions/:id/result` | Ambil hasil yang telah tersedia. |
| `POST` | `/diagnostics/sessions/:id/save` | Simpan hasil inspeksi; hanya hasil tersimpan yang dipakai untuk kondisi komponen. |
| `GET` | `/motorcycles/:id/components/status` | Status tiap komponen motor: prioritas Beranda, sisa interval, kondisi beserta dasarnya, inspeksi terakhir, estimasi. |
| `GET` | `/motorcycles/:id/components/:componentId/history` | Riwayat servis dan inspeksi AI tersimpan untuk satu komponen. |
| `GET` | `/diagnostics/history` | Riwayat sesi diagnosis. |
| `GET` | `/health` | Pemeriksaan API/database. |

Payload rinci dan kode status perlu mengikuti implementasi controller/DTO aktual di `apps/api/src/`. API memakai respons JSON konsisten dan autentikasi bearer token untuk endpoint privat. Periksa sumber sebelum integrasi karena versi TDD menyebut endpoint sebagai rancangan awal dan meminta kontrak final didokumentasikan.

## Pengujian

Perintah workspace:

```bash
npm run build:api
npm run test:api
npm run build:web
npm run test:web
```

Flutter:

```bash
cd mobile_app
flutter analyze
flutter test
```

Pengujian penerimaan yang perlu dipastikan sebelum rilis:

- Registrasi dan login hanya memberi token setelah kode email benar; kode salah/kedaluwarsa/dipakai ulang ditolak; lupa kata sandi netral dan mencabut semua sesi; refresh rotation; logout; Akun Demo.
- User A ditolak saat membaca/mengubah/menghapus motor, notifikasi, atau diagnosis milik user B.
- Odometer tidak menurun; pencatatan maintenance/inspection terhubung ke komponen yang benar.
- Jadwal hanya dihitung dari aturan dengan sumber/version dan profil kendaraan yang cocok.
- Motor CVT tidak mendapat pertanyaan rantai; air-cooled tidak mendapat pertanyaan coolant.
- Basic interview satu-per-satu; follow-up tidak berulang dan maksimal lima.
- Output provider divalidasi; timeout/error tidak menghilangkan jawaban yang sudah tersimpan.
- Rem kehilangan fungsi, ban benjol/rusak berat, dan overheat memicu safety warning.
- Web dan Flutter memakai akun/backend sama; Flutter menampilkan loading, error, retry, dan riwayat.

Jangan menyebut fitur selesai hanya karena endpoint/halaman tersedia; jalankan dan laporkan test relevan.

## Status dan keputusan terbuka

Dokumen spesifikasi menetapkan detail tertentu sebagai belum diputuskan. Keputusan dari percakapan untuk pekerjaan ini:

- **Strategi token:** disetujui access token berumur singkat, refresh token rotation + hash, cookie HttpOnly untuk web, secure storage untuk Flutter.
- **Sumber jadwal:** sediakan mekanisme import; data aturan nyata akan berasal dari dataset/manual yang diverifikasi, bukan data dummy.
- **Pengingat:** in-app saat status due/overdue saja; tidak menambahkan ambang atau push notification tanpa keputusan.
- **Provider/model LLM:** ditunda. Adapter boleh disiapkan, tetapi live AI tidak dapat dianggap siap hingga provider, model, API key lokal, serta pengujian diputuskan.
- **Retensi sesi/jawaban/hasil AI:** ditunda. Ini blocker kebijakan sebelum rilis; jangan mengarang masa simpan atau melakukan penghapusan otomatis.
- **Sumber manual pabrikan:** katalog sumber sebenarnya tetap perlu disediakan dan ditinjau.

README ini mendokumentasikan target dan kontrak. Untuk status implementasi nyata dan hasil pengujian, verifikasi isi `apps/api/`, `apps/web-auth/`, `mobile_app/`, hasil build/test, dan migration pada environment. Komponen runtime yang provider AI-nya belum dipilih tidak boleh mengembalikan analisis sintetis seolah-olah hasil LLM.

## Cara membaca source code

1. Mulai dari controller di `apps/api/src/*/*.controller.ts` untuk melihat route dan guard.
2. Lihat DTO pada modul sama untuk batas validasi input.
3. Lihat service untuk aturan bisnis dan query Prisma; tiap resource privat harus menggunakan user ID dari JWT tervalidasi.
4. Lihat `prisma/schema.prisma` untuk model dan relasi serta migration untuk perubahan skema.
5. Untuk UI Flutter, cari halaman/fitur di `mobile_app/lib/`, data layer, repository/provider, lalu API client. UI hanya berkomunikasi dengan NestJS.
6. Untuk auth web, lihat `apps/web-auth/src/app/` dan route proxy `src/app/api/auth/*`; jangan menambahkan dashboard kendaraan/admin ke web.
7. AI: adapter/provider berada di backend. Jawaban pengguna adalah data tak tepercaya; keselamatan dan schema validasi harus tetap dipaksakan server.
8. Bandingkan semua perubahan dengan PRD/TDD. Bila kebutuhan bertentangan atau belum diputuskan, hentikan bagian tersebut dan minta keputusan produk.

## Catatan perubahan terbaru

Setiap perubahan fitur atau konfigurasi proyek harus disertai pembaruan README ini pada perubahan yang sama. Perubahan form kendaraan menambahkan kategori motor dan pilihan merek/model, menghapus input tipe penggerak serta pendingin, dan menyimpan kategori melalui migrasi Prisma `20261127090000_add_motorcycle_category`. Katalog pilihan motor masih sementara dan dipusatkan di `mobile_app/lib/data/motor_catalog.dart`. Login/register Flutter kini mendukung Windows Desktop tanpa emulator; endpoint API default dipilih sesuai platform, dan layar login menyediakan tombol akun demo untuk memudahkan uji coba lokal.

Redesign halaman autentikasi Flutter (sesuai gambar referensi): halaman login dan register dipisah menjadi `mobile_app/lib/ui/auth/login_screen.dart` dan `register_screen.dart` dengan design system di `auth_theme.dart` serta komponen reusable di `ui/auth/widgets/` (header, logo, text field, password field, tombol, footer syarat, checkbox persetujuan, carousel). Carousel memakai aset `assets/images/motorcycles/motorcycle_01..04.png` (masih placeholder, terdaftar di `pubspec.yaml`), auto-advance 4 detik, mendukung geser manual, dan membatalkan timer saat dispose. Register tetap satu langkah tanpa OTP/verifikasi email; tombol "Buat Akun" terkunci sampai checkbox Syarat & Ketentuan dicentang. Route baru `/register` ditambahkan di `main.dart`, `AuthScreen` lama dihapus, dan redirect router memperlakukan `/login` serta `/register` sebagai halaman publik. Perubahan ini murni UI: kontrak API, alur token, autentikasi backend, dan database tidak diubah. Tautan "Masuk Cepat (Akun Demo)" dipertahankan sebagai link kecil sekunder pada halaman login.

Perbaikan jadwal (2026-12-01): `GET /motorcycles/:id/schedules` kini menghitung dan menyimpan (`upsert`) baris `MaintenanceSchedule` untuk setiap aturan bersumber yang cocok, bukan hanya membacanya. Titik jatuh tempo = catatan perawatan/penggantian terakhir yang memuat item dengan `componentId` komponen aturan + interval aturan (km dari odometer catatan; hari/bulan dari tanggal catatan, mana yang lebih dulu). Tanpa catatan servis komponen itu, tidak ada titik awal sehingga `dueOdometer`/`dueDate` kosong dan status `unknown`; sistem tidak mengasumsikan tanggal atau odometer awal. Aturan tanpa komponen tidak dipakai. Status `due` (ambang "segera jatuh tempo") tetap tidak dipakai sampai ambang diputuskan; status yang muncul `overdue`, `upcoming`, atau `unknown`. Catatan: form perawatan Flutter belum mengirim `componentId` (komponen masih teks bebas), sehingga catatan dari aplikasi belum menjadi titik awal jadwal.

Fitur pembeda backend (2026-12-01), migrasi aditif `20261201090000_differentiator_features` (kolom baru ber-default/nullable, satu tabel baru, tanpa menghapus data):

- **Sumber jadwal terlihat:** setiap jadwal membawa `source.reference`, `source.version`, `source.note`. Tanpa aturan bersumber, respons berisi `reliable: false` dan pesan "Belum ada data bersumber".
- **Profil pemakaian** `Motorcycle.usageProfile`: `normal`, `heavy_traffic` (macet), `flood` (banjir), `rough_road` (jalan rusak), `commercial`. Profil hanya mengubah jadwal jika ada aturan severe-use bersumber dengan `MaintenanceRule.usageCondition` yang sama (diimpor lewat field `usageCondition`); jika tidak ada, aturan standar dipakai apa adanya. Tidak ada faktor pengali. Respons jadwal memuat `usageProfileApplied`.
- **Kondisi komponen:** `conditionPercent = 100 − max(km terpakai/interval km, hari terpakai/interval hari) × 100`, plus `remainingKm`/`remainingDays`. Ambang warna (70/30), skor motor, status `due`, dan estimasi tanggal dari laju odometer **belum** dibuat karena ambangnya belum diputuskan.
- **Biaya:** total per bulan/tahun/jenis; `estimate.averagePerMonth` = total ÷ jumlah bulan sejak catatan berbiaya pertama, hanya dari riwayat sendiri (mata uang IDR).
- **Checklist mingguan tanpa AI:** ban, lampu, rem, rantai (hanya motor berantai), oli; disimpan sebagai `Inspection` dengan `kind = weekly_checklist`. Pengingat in-app dibuat saat `GET /notifications` bila checklist belum dilakukan 7 hari (satu pengingat per periode).
- **Tautan riwayat servis:** token acak hanya ditampilkan sekali (yang disimpan hash-nya), berlaku 7/30/90 hari (default 30), bisa dicabut. Data publik tanpa pemilik, plat, catatan bebas, dan biaya.
- **Ekspor PDF:** dibuat di backend dengan `pdfkit`; isi PDF pemilik dan PDF dari tautan sama (tanpa data pribadi).
- **Foto bukti servis** (migrasi aditif `20261201100000_service_proof_photos`): disimpan di PostgreSQL (`ServiceProofPhoto.data`, ikut backup database), maksimal 5 MB per foto, hanya JPG/PNG/WebP yang dideteksi dari isi file (bukan dari MIME kiriman klien), maksimal 5 foto per catatan servis, hanya pemilik yang dapat mengunggah/melihat/menghapus. Foto tidak ditampilkan di tautan publik maupun PDF.
- Notifikasi jadwal: siklus servis baru (catatan baru) kini boleh memicu notifikasi overdue lagi.

Tampilan Flutter fitur pembeda (2026-12-01), mengikuti gambar referensi (latar putih, aksen biru tua, kartu membulat, bottom nav Beranda/Motor/Profil) di `mobile_app/lib/ui/motor_dashboard.dart`:

- **Beranda** (`/home`): sapaan, lonceng notifikasi dengan jumlah belum dibaca, kartu Kondisi Motor (jumlah komponen lewat jadwal / belum jatuh tempo / belum ada riwayat), Ringkasan Komponen dengan kondisi % dari backend, kartu Rekomendasi Hari Ini (komponen lewat jadwal, lalu checklist mingguan). Skor /100 dan warna berbasis ambang **tidak** ditampilkan karena ambangnya belum diputuskan; warna hanya mengikuti status jatuh tempo bersumber (merah lewat jadwal, hijau belum jatuh tempo, abu-abu belum ada riwayat).
- **Motor** (`/motorcycles`, `/motorcycles/:id`): kartu biru motor (tahun, km, profil pemakaian, tombol Ubah), grid komponen, menu odometer, riwayat & foto, checklist mingguan, biaya, bagikan riwayat. Tanpa aturan bersumber tampil "Belum ada data bersumber".
- **Detail Komponen** (`/motorcycles/:id/components/:ruleId`): bar kondisi, sisa km/hari, jatuh tempo, servis terakhir, sumber + versi + catatan halaman, keterangan aturan pemakaian berat, tombol Catat Penggantian (membuka form dengan komponen terpilih) dan Lihat Riwayat. Estimasi penggantian dari laju odometer dan kartu AI belum aktif (menunggu keputusan minimal data dan provider LLM).
- **Checklist mingguan**, **Biaya perawatan**, **Bagikan riwayat servis** (tautan 7/30/90 hari + cabut + unduh PDF lewat dialog simpan), **Foto bukti servis** (pilih file JPG/PNG/WebP, maks 5 MB dan 5 foto, lihat & hapus).
- Form motor punya pilihan **Profil pemakaian**. Form perawatan kini memilih komponen dari katalog API dan mengirim `componentId`, sehingga catatan dari aplikasi menjadi dasar jadwal.
- Biaya `Decimal` dari API (dikirim sebagai string) kini terbaca di Flutter.
- Dependensi baru: `file_picker` (pilih foto, simpan PDF).

AI Diagnostic dengan putusan dan persentase (2026-12-01), migrasi aditif `20261201110000_diagnostic_scoring`:

- **Persentase kondisi part dihitung backend, bukan LLM** (`apps/api/src/diagnostic/scoring.ts`, bobot di `docs/diagnostic-scoring.md`): setiap pilihan jawaban berbobot 0–3, "tidak tahu" tidak dihitung; skor gejala digabung dengan kondisi % dari jadwal bersumber (catatan servis terakhir) memakai **nilai terendah**. Pertanyaan "kapan terakhir servis" diabaikan bila ada catatan servis komponen itu.
- **Putusan**: ≥70% Masih bagus · 30–69% Masih bisa dipakai, layak diganti · <30% Harus diganti/diperiksa. Aturan keselamatan (rem blong, ban benjol, overheat) selalu memaksa "Harus diganti / diperiksa segera".
- **LLM (Claude)** hanya membuat pertanyaan lanjutan (maks 5, tiap pilihan wajib berbobot 0–3, divalidasi dan disimpan di `DiagnosticQuestion.scoringJson`) dan menulis ringkasan/penjelasan. Aktif bila `LLM_PROVIDER=anthropic` dan `LLM_API_KEY` diisi di `.env.mip.local`; model default `claude-opus-5-5` (ubah lewat `LLM_MODEL`, mis. `claude-haiku-5-5`), timeout disarankan `LLM_TIMEOUT_MS=30000`. Untuk model yang mendukung, permintaan memakai fallback sisi server bila ada penolakan.
- **Tanpa LLM atau bila LLM gagal**, wawancara tetap selesai dengan hasil deterministik; jawaban tidak hilang. Hasil selalu berlabel pemeriksaan awal, bukan diagnosis mekanik.
- Jawaban pilihan ganda kini harus salah satu opsi pertanyaan. Hasil (`DiagnosticResult`) menyimpan `symptomPercent`, `servicePercent`, `conditionPercent`, `verdict`, `summary`, `scoringVersion`, `aiExplanation`. Layar hasil Flutter menampilkan persentase, putusan, dan rinciannya.
- Belum diuji dengan API key nyata (belum ada key); jalur tanpa LLM diuji langsung ke API.

Penyelarasan UI dengan gambar referensi (2026-12-01):

- Beranda: tombol menu (lembar aksi: pemeriksaan AI, riwayat, notifikasi, tambah motor), sapaan, kartu **Kondisi Motor** dengan skor `/100`, label (BAIK / PERLU PERHATIAN / PERLU TINDAKAN), waktu terakhir diperbarui, dan foto motor; Ringkasan Komponen dengan cincin persentase; kartu Rekomendasi Hari Ini.
- Motor Saya: kartu biru motor + tombol Ubah, grid 2 kolom semua komponen yang berlaku (rantai hanya motor berantai, pendingin hanya bila pendingin cair diketahui), tombol Lihat Semua Komponen.
- Detail Komponen: ikon, status, bar kondisi, sisa umur, estimasi penggantian, kartu **AI Inspeksi** (ringkasan, temuan, rekomendasi dari hasil pemeriksaan tersimpan, plus tombol Periksa sekarang/ulang), Catat Penggantian, Lihat Riwayat. Rute kini `/motorcycles/:id/components/:componentId`.
- Persentase komponen (dulu `mobile_app/lib/data/component_health.dart`, kini dihitung backend di `GET /motorcycles/:id/components/status`; file lama dihapus 2026-12-13) memakai sumber terbaru yang nyata: hasil pemeriksaan terakhir (jawaban + catatan servis) bila lebih baru dari servis terakhir, jika tidak kondisi dari jadwal bersumber; tanpa keduanya tampil "Belum dinilai". Status memakai batas 70/30 yang sama dengan putusan diagnosis: Baik / Perlu Diperiksa / Perlu Diganti.
- **Skor motor = rata-rata persentase komponen yang sudah dinilai** (tanpa aturan batas atas). Rumus ini usulan awal dan mudah diubah.

Gambar motor per model (2026-12-02): kartu Kondisi Motor di Beranda dan kartu biru motor di Motor Saya menampilkan foto sesuai pilihan akhir pengguna (merek > kategori > model), misalnya Honda > Matic > Vario 125. Foto ada di `mobile_app/assets/images/models/` (43 PNG transparan 800×600, nama file = slug "merek_model") dan dipetakan di `mobile_app/lib/data/motor_images.dart`. Bila model tidak punya foto (mis. Supra Fit, ZX-25R, Mio Z), dipakai foto model lain dari merek dan kategori yang sama, lalu kategori yang sama dari merek lain, terakhir gambar bawaan. Sumber: katalog resmi astra-honda.com, yamaha-motor.co.id, suzuki.co.id, kawasaki-motor.co.id; **gambar milik masing-masing pabrikan, dipakai hanya untuk tugas kuliah (repo privat)**. Menambah model baru di `motor_catalog.dart` perlu menambah file gambar dan nama slug-nya di `motor_images.dart`.

Font aplikasi Flutter (2026-12-02): seluruh aplikasi memakai **Plus Jakarta Sans** (karya Tokotype, Indonesia; lisensi SIL Open Font License 1.1, berkas lisensi di `mobile_app/assets/fonts/OFL.txt`), dibundel sebagai aset (Regular/Medium/SemiBold/Bold/ExtraBold) sehingga tidak perlu internet. Diatur lewat `fontFamily: 'PlusJakartaSans'` di tema `MaterialApp` (`mobile_app/lib/main.dart`). Menu ☰ di Beranda kini membuka panel samping dari kiri (`Drawer`).

Foto profil (2026-12-02), migrasi aditif `20261202090000_user_avatar`: tabel `UserAvatar` terpisah dari `User` (respons user/login tidak pernah membawa bytes gambar; `/users/me` hanya mengembalikan `avatarUpdatedAt`). Validasi sama dengan foto bukti servis: JPG/PNG/WebP dideteksi dari isi file, maksimal 5 MB, hanya pemilik akun. Di Flutter, di halaman Profil: bila belum ada foto, ketuk foto langsung membuka pemilih gambar; bila sudah ada, muncul menu Lihat / Ganti / Hapus foto profil. Setelah memilih foto (baru atau ganti), muncul layar **Sesuaikan foto** (`mobile_app/lib/ui/avatar_crop_screen.dart`): bingkai lingkaran dengan grid, foto bisa digeser dan diperbesar (cubit/scroll), tombol Batal/Selesai; hasilnya PNG persegi 512×512 yang diunggah (tanpa library tambahan). Foto juga tampil di panel menu samping. Ketentuan format/ukuran tidak ditampilkan di layar; foto yang tidak sesuai memunculkan pesan singkat di bawah.

Sistem perawatan per kategori motor (2026-12-04, rancangan: `docs/rencana-sistem-perawatan-matic.md`, keputusan A–G disetujui):

- **Aturan per kategori**: `MaintenanceRule` kini punya `vehicleCategory` (matic / manual_non_clutch / manual_clutch), `coolingType`, `task` (cek/bersihkan/setel/ganti/servis), rentang interval apa adanya (`intervalKm`..`intervalKmMax`, `intervalMonths`..`intervalMonthsMax`), `scheduleKind` (recurring/once/symptom/conditional), `atKm`, dan `signsText`. Model yang dicakup sebuah sumber disimpan di `MaintenanceSourceModel` (termasuk jenis pendingin yang otomatis diisi ke motor). Migrasi aditif `20261204090000_category_maintenance_rules`. Aturan matic **tidak pernah** dipakai untuk motor gigi biasa/kopling; kategori tanpa data menampilkan "jadwal belum dapat dihitung".
- **Perhitungan**: jatuh tempo = batas bawah interval sumber, terlewat = batas atas (mana yang lebih dulu: km atau bulan); profil pemakaian berat memakai batas bawah sebagai terlewat. Tanpa catatan servis tugas itu, status "perlu data servis terakhir" (tidak menebak). Catatan "ganti" juga memperbarui tugas cek/setel komponen yang sama.
- **Data matic**: sumber disimpan utuh di `docs/sources/panduan-servis-motor-matic.md`, hasil konversi di `docs/data/matic-maintenance-v1.json` (28 aturan, 25 komponen, 20 model) dan tabel tinjauannya. Impor: `npm run import:rules --workspace apps/api -- ../../docs/data/matic-maintenance-v1.json` (versi baru menonaktifkan versi lama, tidak menghapus).
- **Flutter**: Beranda dan Detail Motor menampilkan jumlah terlewat/jatuh tempo/sesuai jadwal/perlu data (skor `/100` dan persentase komponen dihapus); halaman baru **Jadwal Servis**, **Komponen** (berkelompok), **Detail Perawatan** (fungsi, interval sumber, status, tanda, riwayat, rekomendasi), dan **Catat Servis** (centang beberapa tugas, odometer otomatis diperbarui). Katalog bertambah BeAT Street, Genio, Fazzio, Grand Filano.

Pada tombol utama (`AuthPrimaryButton`), medali panah diposisikan di tepi kanan tombol: `FilledButton` me-layout isi tombol dengan constraint longgar (`Align` `widthFactor: 1.0`), sehingga `Stack` isi tombol dibuat `StackFit.expand` agar `Positioned(right:)` dihitung dari tepi tombol, bukan dari tepi teks label; label tetap di tengah lewat `Center` dan sumbu vertikal panah dijaga `alignment: Alignment.center`. Posisi ini dikunci oleh assertion regresi pada test "login screen renders the redesigned sign-in UI" di `mobile_app/test/widget_test.dart` (jarak panah dari tepi kanan < 40px dan sejajar tengah tombol), sehingga `flutter test` harus tetap lulus penuh setelah perubahan tombol.

Rombak autentikasi email + kode (2026-12-06, branch `feature/email-verification-auth`): migrasi aditif `20261206100000_email_codes` (kolom `User.emailVerifiedAt`, `User.sessionsRevokedAt`, tabel `EmailCode`; backup sebelum migrasi di `backups/motor-intelligence-20261206-101708-pre-email-codes.dump`). Daftar dan masuk kini butuh kode 6 angka dari email, lupa kata sandi memakai kode reset 30 menit yang mencabut semua sesi, JWT ditolak bila dibuat sebelum reset atau akun nonaktif, endpoint auth yang mengirim/mengecek kode dibatasi 10 permintaan/menit per IP, dan Akun Demo pindah ke `POST /auth/demo`. Dependensi baru: `nodemailer` 10 (SMTP). Login nomor HP + OTP dibatalkan. Akun yang sudah ada tetap bisa masuk dengan password lamanya ditambah kode dari email.

Rekam perjalanan GPS tahap 1 (2026-12-06, branch `feature/gps-trip-tracking`, dibuat dari `feature/email-verification-auth`):
- **Database:** migrasi aditif `20261206110000_gps_trips` (tabel `Trip`, kolom `Motorcycle.tripMetersCarry`, `OdometerLog.source`; backup sebelum migrasi di `backups/motor-intelligence-20261206-104423-pre-trips.dump`).
- **API (`apps/api/src/trips`):** server hanya menerima ringkasan; durasi dan kecepatan rata-rata dihitung ulang dari waktu mulai/selesai. Rata-rata > 110 km/j ditandai "tidak wajar" (selain tanda dari HP). Km bulat ditambahkan ke odometer, sisa meter (`tripMetersCarry`) dibawa ke perjalanan berikutnya supaya perjalanan pendek tetap terhitung. Satu perjalanan hanya bisa dihitung sekali. Bacaan speedometer manual boleh lebih kecil dari odometer untuk mengoreksi km GPS sejak bacaan manual terakhir, tetapi tidak di bawah catatan servis/pemeriksaan.
- **Flutter (`mobile_app/lib/trip`, `lib/ui/trip_screens.dart`):** peta OpenStreetMap (`flutter_map`, tanpa API key) untuk titik rumah + radius 100–2000 m; GPS lewat `geolocator` dengan foreground service Android bernotifikasi "Sedang merekam perjalanan" (saat menunggu: "Rekam perjalanan otomatis aktif"). Filter: bacaan dengan akurasi > 50 m dibuang, lompatan > 200 km/j dibuang, gerakan di bawah akurasi dianggap diam; kecepatan > 150 km/j selama ≥ 30 detik menandai perjalanan. Perjalanan otomatis < 300 m (manual < 50 m) dianggap gangguan GPS. Titik rumah, rute, rekaman berjalan, dan antrean unggah (saat offline) disimpan di HP per akun (`path_provider`), bukan di server. "Mode simulasi (uji)" di layar Titik rumah memutar rute contoh keluar-masuk lingkaran (sekitar 3,6 km, termasuk satu lompatan GPS yang dibuang) supaya bisa dites di Windows.
- **Batasan tahap 1:** jarak di dalam lingkaran rumah tidak ikut terhitung (pakai radius kecil); jika aplikasi ditutup paksa (swipe), pemantauan berhenti sampai aplikasi dibuka lagi; izin lokasi "saat aplikasi dipakai" cukup selama notifikasi perjalanan tampil, "Selalu" lebih andal. Pola berkendara untuk AI diagnosis belum dibuat (tahap berikutnya).
- **Dependensi baru Flutter:** `geolocator`, `flutter_map`, `latlong2`, `path_provider`. Izin baru: lokasi (presisi + latar belakang), foreground service lokasi, notifikasi (Android); `NSLocation*UsageDescription` + background mode lokasi (iOS).

Mode istirahat saat berhenti lama (2026-12-07, branch `feature/gps-trip-tracking`):
- **Berhenti 5 menit** (tidak bergeser lebih dari 30 m) → mode istirahat: chip GPS dimatikan, HP memakai lokasi jaringan hemat baterai (sekali semenit) ditambah sensor gerak (Activity Recognition Android / Core Motion iOS). Notifikasi berganti "Istirahat, rekaman dijeda" dan Beranda menampilkan status istirahat. Rekaman lanjut sendiri saat sensor bilang naik kendaraan atau lokasi bergeser lebih dari 50 m + akurasinya.
- **Waktu istirahat tidak dihitung** ke durasi berkendara maupun kecepatan rata-rata (`Trip.restSeconds`; server menghitung rata-rata dari waktu bergerak dan menolak istirahat ≥ durasi). Riwayat dan detail menampilkan "istirahat X mnt".
- **Berhenti lebih dari 30 menit** memecah perjalanan menjadi beberapa bagian (`Trip.journeyId` sama). Bagian yang selesai langsung diunggah, tetapi "Tadi pakai motor apa?" hanya muncul sekali saat sampai rumah (atau tekan Selesai), dengan total km dan jumlah bagian; jawabannya berlaku untuk semua bagian. Tekan Selesai saat istirahat = perjalanan selesai di tempat berhenti.
- **Jalan kaki tidak dihitung:** selama sensor bilang berjalan kaki, bacaan lokasi tidak menambah jarak dan tidak membangunkan rekaman dari istirahat.
- **Hemat baterai:** GPS presisi hanya saat bergerak, kepadatan titik mengikuti jarak tempuh (tiap 10 m), dan saat baterai di bawah 20% akurasi diturunkan (tiap 20 m, interval 10 detik). Level baterai dicek saat mulai dan tiap 5 menit.
- **Database:** migrasi aditif `20261207090000_trip_rest_segments` (kolom `Trip.restSeconds` default 0, `Trip.journeyId`; backup sebelum migrasi di `backups/motor-intelligence-20261207-122815-pre-trip-rest.dump`). Rute contoh di Mode simulasi kini punya berhenti 6 menit supaya mode istirahat bisa dites di Windows (sensor gerak tidak ada di desktop/simulasi; di sana istirahat dideteksi dari lokasi saja).
- **Dependensi dan izin baru:** `flutter_activity_recognition`, `battery_plus`; izin `ACTIVITY_RECOGNITION` (Android) dan `NSMotionUsageDescription` (iOS). Izin sensor gerak diminta saat menyalakan rekam otomatis atau menekan Mulai perjalanan; jika ditolak, mode istirahat tetap jalan dengan lokasi saja.

Lalu lintas dan tanjakan/turunan dari perjalanan (2026-12-11, branch `feature/trip-traffic-terrain`, pilihan A 2026-12-10):
- **Dihitung di HP dari rute** (`analyzeRoad` di `mobile_app/lib/trip/trip_engine.dart`); server hanya menerima angkanya, rute tetap di HP.
- **Tersendat** = jalan di bawah 15 km/j, termasuk berhenti sebentar 10 detik sampai 2 menit (lampu merah); jumlah berhenti sebentar dicatat. **Singgah** = diam di satu titik lebih dari 2 menit (warung, pinggir jalan): bukan macet dan tidak dihitung waktu berkendara. Lebih dari 5 menit = mode istirahat, lebih dari 30 menit = perjalanan dipecah (sudah ada).
- **Label per perjalanan** (dihitung server dari waktu berkendara = durasi − istirahat − singgah): **Macet** jika tersendat ≥ 40% atau rata-rata < 15 km/j, **Padat** 20–40%, **Lancar** < 20%. Rata-rata kecepatan kini juga tidak menghitung waktu singgah.
- **Tanjakan/turunan** dari ketinggian GPS yang dihaluskan (rata-rata 100 m kiri-kanan, dibaca tiap 50 m): km jalan dengan kemiringan ≥ 5% naik/turun dan total naik/turun (m). Butuh ketinggian di ≥ 70% titik dan rute ≥ 500 m; ketinggian dengan galat > 25 m dibuang. Batasan: ketinggian GPS meleset sekitar ±10 m, jadi bukit besar terbaca, gundukan kecil tidak.
- **Pola berkendara 30 hari** di halaman motor: persen waktu lancar/padat/macet dan total tanjakan/turunan. Jika minimal 10 perjalanan berdata dan ≥ 50% waktu berkendara ada di perjalanan Macet, sementara profil masih Normal, muncul saran "Pakai jadwal pemakaian berat" (satu tekan mengubah profil ke "Sering macet"; jadwal memakai batas bawah interval sesuai manual pabrikan). Profil tidak pernah berubah sendiri. Banjir, jalan rusak, dan komersial tetap dipilih manual.
- **Tanjakan/turunan dan macet kini ikut menghitung keausan.** Lihat bagian "Keausan dari pola berkendara" di bawah.
- **Database:** migrasi aditif `20261211090000_trip_road_conditions` (7 kolom nullable di `Trip`: `slowSeconds`, `stopCount`, `stopoverSeconds`, `climbMeters`, `descentMeters`, `uphillMeters`, `downhillMeters`; backup sebelum migrasi `backups/motor-intelligence-20261211-025343-pre-trip-road.dump`). Perjalanan lama tetap null dan tampil "belum ada data".
- Rute contoh Mode simulasi kini punya tanjakan 6% (54 m) dan lampu merah 45 detik. Angka batas masih perkiraan dan perlu dicek saat tes di jalan.

Keausan dari pola berkendara dan AI diagnosis (2026-12-11, branch `feature/trip-traffic-terrain`, pilihan A). Rincian dan sumber ada di `docs/data/keausan-pola-berkendara.md`.

**Cara km dihitung**
- **Bobot per kondisi:** sisa interval servis tidak hanya turun karena km dan waktu. Km saat **macet** (padat setengahnya), **tanjakan**, dan **turunan** dihitung lebih berat, hanya untuk komponen yang memang lebih cepat aus pada kondisi itu:
  - macet: rem, kopling/CVT/V-belt, oli;
  - tanjakan: kopling/CVT/V-belt, rantai-gir, oli;
  - turunan: rem.
- **Batas bobot:** bobot terbesar = interval normal ÷ interval pemakaian berat dari sumber servis, misalnya kampas rem 15.000/10.000 = ×1,5. Komponen tanpa rentang interval tidak ditambah. Satu km tidak pernah dihitung lebih dari batas itu.
- **Profil "Sering macet":** profil ini sudah memakai batas bawah interval, jadi tidak ditambah lagi.
- **Data yang dipakai:** hanya perjalanan GPS yang punya data jalan, setelah servis terakhir komponen itu.
- **Odometer tidak diubah:** jadwal hanya memakai odometer + tambahan km (`ridingWear` di tiap jadwal: `extraKm`, `maxFactor`, `reasons`).

**Tampilan di HP**
- **Detail komponen:** menampilkan "Termasuk +X km keausan karena macet dan turunan ...".

**Pola berkendara di AI diagnosis**
- **Isi pola:** pola 30 hari dikirim ke AI sebagai latar belakang (prompt `claude-diagnostic-v3`), berupa angka saja tanpa lokasi. Isinya persen lancar/padat/macet, berhenti sebentar per 10 km, km tanjakan/turunan, km per hari, dan tambahan km komponen itu.
- **Batas peran AI:** AI memakainya untuk memilih pertanyaan lanjutan dan menjelaskan, bukan sebagai bukti kerusakan. **AI tidak mengubah persen.**
- **Disimpan di hasil:** pola yang sama disimpan di hasil (`DiagnosticResult.ridingContextJson`) dan tampil di layar hasil sebagai "Pola berkendara 30 hari", minimal 3 perjalanan berdata. Bagian ini tetap berjalan walau AI belum aktif.

**Database:** migrasi aditif `20261211100000_diagnostic_riding_context` (1 kolom JSONB nullable). Backup sebelum migrasi: `backups/motor-intelligence-20261211-032047-pre-diagnostic-riding.dump`.

Mode gelap dan terang (2026-12-11, branch `feature/dark-mode`, aplikasi Flutter saja):
- **Pilihan di Profil → Tampilan:** Sistem (ikuti pengaturan HP, bawaan), Terang, atau Gelap. Pilihan disimpan di HP ini (`appearance.json` di folder data aplikasi), berlaku untuk semua akun, dan tidak menyentuh server.
- **Warna:** didefinisikan di `mobile_app/lib/ui/app_theme.dart` (`AppColors`, set terang dan gelap). Layar membaca warna lewat `context.palette`, jadi langsung berganti saat mode diubah. Tema gelap: latar navy gelap, kartu navy, judul hampir putih, aksen biru lebih terang, status hijau/oranye/merah sedikit lebih terang.
- **Login, Daftar, Verifikasi kode, Lupa kata sandi** tetap memakai desain terang yang sudah disetujui (`_keepLight` di `main.dart`).
- **Tes:** `test/theme_mode_test.dart` (simpan dan muat pilihan, kontras warna, ganti mode lewat Profil) dan grup "dark mode" di `test/dashboard_screens_test.dart` (Beranda, Detail motor, Jadwal servis, Semua komponen, dan Detail komponen tanpa panel putih).

Kebijakan lama simpan data (keputusan 2026-12-07, opsi A):
- **Pemeriksaan AI yang tidak disimpan** (belum ditekan "Simpan hasil") dihapus otomatis 6 bulan setelah dimulai, beserta pertanyaan, jawaban, dan hasilnya. Pembersihan jalan saat API menyala dan sekali sehari (`apps/api/src/diagnostic/retention.ts`).
- **Pemeriksaan AI yang disimpan** tetap ada karena dipakai untuk kondisi dan riwayat komponen, sampai pengguna menghapusnya sendiri (tombol hapus di Riwayat diagnosis, `DELETE /diagnostics/sessions/:id`) atau motornya dihapus.
- **Rute GPS di HP** dihapus otomatis 30 hari setelah perjalanan, dicek setiap kali aplikasi memuat data perjalanan. Ringkasan perjalanan di server tetap disimpan sampai dihapus manual. Titik rumah tetap di HP sampai diubah.

Redesign web auth Next.js (2026-12-13, branch `feature/web-auth-redesign`, sesuai mockup yang disetujui): tampilan web kini sama dengan halaman auth Flutter (navy `#102B55`, latar `#F7F9FC`, aksen hijau `#25875B`, font Plus Jakarta Sans yang dibundel lokal di `apps/web-auth/src/app/fonts/` dengan lisensi OFL, logo perisai hijau). Panel kiri berisi logo, judul "Jaga Motor Anda", deskripsi, dan carousel 4 foto Honda yang sama dengan Flutter (`apps/web-auth/src/assets/motorcycles/`, salinan `mobile_app/assets/images/motorcycles/`): ganti otomatis tiap 4 detik, transisi halus, titik indikator, tombol kiri/kanan, bisa digeser dan dipakai dengan panah keyboard, berhenti saat disentuh/difokus, dan tidak berjalan otomatis bila pengguna memilih kurangi animasi. Di HP panel pindah ke atas; carousel hanya tampil di halaman masuk. Halaman: Masuk (email, kata sandi dengan tombol lihat, Lupa kata sandi?, Masuk, Daftar Akun Baru, link kecil Masuk Cepat (Akun Demo)), Daftar (nama lengkap, email, kata sandi + indikator kekuatan, konfirmasi kata sandi yang dicek di browser, centang Syarat & Ketentuan wajib), Cek Email (6 kotak kode, kirim ulang setelah 60 detik), dan Lupa Kata Sandi (email → kode + kata sandi baru → kembali masuk). Teks Syarat & Ketentuan dan Kebijakan Privasi belum berupa tautan karena halamannya belum ada. Komponen: `src/components/auth-shell.tsx`, `motorcycle-carousel.tsx`, `fields.tsx`, `auth-form.tsx`, `forgot-password-form.tsx`. Route proxy baru (API NestJS tidak berubah): `POST /api/auth/demo` dan `verify-code` memakai helper `forwardSession` (token hanya di cookie HttpOnly), `POST /api/auth/resend-code` memakai `forwardCodeChallenge`, `POST /api/auth/forgot-password` dan `reset-password` memakai `forwardMessage` (tanpa sesi, tanpa cookie). Tes vitest web-auth 16 (4 baru untuk route tersebut).

Hapus akun (2026-12-14, branch `feature/delete-account`, tanpa migrasi): `DELETE /users/me` meminta kata sandi lagi lalu menghapus baris `User`; relasi skema yang sudah `onDelete: Cascade` ikut menghapus motor, odometer, riwayat servis + foto bukti, inspeksi, jadwal, notifikasi, sesi diagnosis, perjalanan, foto profil, kode email, dan refresh token, sedangkan `AuditLog.actorId` menjadi null. Access token lama langsung ditolak karena `JwtStrategy` mencari user di setiap request. Akun demo tidak bisa dihapus. Web: setelah "Login berhasil" ada link kecil **Hapus akun** yang membuka form kata sandi + centang "Saya paham data akan hilang permanen" (`apps/web-auth/src/components/delete-account.tsx`, route `POST /api/auth/delete-account` memakai cookie access, atau refresh bila access sudah habis, lalu menghapus kedua cookie). Flutter: tombol merah **Hapus Akun** di bawah Keluar pada halaman Profil (`mobile_app/lib/ui/delete_account.dart`); setelah berhasil token di secure storage dan data perjalanan GPS milik user itu di HP dihapus, lalu kembali ke halaman Masuk. Tes: Jest API 3 baru (`users.service.spec.ts`), vitest web 4 baru, Flutter 1 baru (`test/delete_account_test.dart`).

Estimasi penggantian dan pembersihan (2026-12-13):

- **Estimasi "± N hari lagi"** di Detail Komponen dihitung backend (`apps/api/src/diagnostic/component-status.ts`) dari sisa km aturan bersumber ÷ rata-rata km/hari riwayat odometer. Rata-rata baru dihitung bila ada **minimal 2 catatan odometer yang berjarak minimal 7 hari** (`MIN_ESTIMATE_SPAN_DAYS`, sebelumnya 14) dan odometer naik. Bila belum, API mengirim `estimateMissing` dan Flutter menampilkan "Belum cukup data" beserta syaratnya. Batas bulan interval servis tetap dipakai bila lebih dulu.
- File Flutter lama `mobile_app/lib/data/component_health.dart` dihapus setelah dicek tidak diimpor di mana pun; logikanya sudah di backend.
