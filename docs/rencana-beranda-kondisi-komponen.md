# Rencana: Beranda dan kondisi komponen (2026-12-05)

Status: **disetujui 2026-12-05 ("lakukan sekarang") dan sudah dikerjakan.** Keputusan N1–N8 dipakai sesuai usulan. N5: bobot CVT dan Kopling ada di `docs/diagnostic-scoring.md`. N9: `component_health.dart` sudah tidak dipakai, tetapi filenya belum dihapus karena aturan proyek melarang menghapus file tanpa izin terpisah.

Hasil implementasi:
- API `GET /motorcycles/:id/components/status`, `GET /motorcycles/:id/components/:componentId/history`, `POST /diagnostics/sessions/:id/save` (`apps/api/src/diagnostic/component-status*.ts`).
- Migrasi `20261205090000_diagnostic_session_odometer`.
- `clutchType` di tabel spesifikasi model. Data kopling: kabel kopling `requires clutchType=cable`, minyak kopling `requires clutchType=hydraulic`.
- Flutter `lib/ui/component_screens.dart`: Ringkasan Komponen (Beranda), Semua Komponen, Detail Komponen, Riwayat Komponen. Tombol Simpan hasil di laporan inspeksi.

Acuan: permintaan pemilik proyek 2026-12-05, `README_Kebutuhan_Service_Motor.md`, dan tiga gambar referensi: Ringkasan Komponen, kartu Komponen Motor, dan Detail Komponen.

## 1. Hasil audit: yang sudah ada

| Bagian | Kondisi sekarang | Dipakai ulang? |
|---|---|---|
| Beranda (`motor_dashboard.dart` HomeScreen) | Kartu motor, daftar "Perlu Perhatian" (maks. 4 jadwal *jatuh tempo/terlewat*), kartu "Rekomendasi Hari Ini". Tanpa persentase dan tanpa ikon komponen. | Ya, bagian komponen diganti |
| Semua komponen (`ComponentsScreen`) | Daftar per grup (Mesin, CVT, Rem, ...) dengan chip status jadwal. Tanpa persentase. | Ya, tampilan diganti |
| Detail komponen (`MaintenanceDetailScreen`, judul "Detail Perawatan") | Rekomendasi, kebutuhan perawatan per tugas, tanda bahaya, riwayat servis, kartu AI Inspeksi, tombol "Catat servis". | Ya, ditata ulang |
| Daftar komponen per motor | Sudah mengikuti kategori (matic/bebek/kopling), model yang tercakup data, jenis pendingin, jenis rem, dan sistem bahan bakar. Contoh: CVT hanya untuk matic, rantai hanya untuk motor manual. | Ya, tetap |
| Jadwal servis (`schedule.service.ts`) | Status *belum waktunya / jatuh tempo / terlewat / perlu data* dari aturan bersumber dan catatan servis terakhir. Sudah menghitung "sisa interval" (`conditionPercent`, nama yang menyesatkan). | Ya |
| Odometer | `POST /motorcycles/:id/odometer` (tidak boleh turun) + `OdometerLog`. Jadwal dihitung ulang setiap kali dibuka. | Ya |
| Inspeksi AI (`/diagnostics`) | Sesi per komponen: 5 pertanyaan dasar, maks. 5 pertanyaan lanjutan LLM. Skor `scoring-v1` sudah disetujui 2026-12-01: skor gejala dari bobot jawaban, skor servis dari jadwal, lalu diambil nilai terendah. Batas 70/30. Hasil tersimpan (`DiagnosticResult`). | Ya |
| Riwayat | `MaintenanceRecord` + `MaintenanceItem` (servis/penggantian per komponen), `Inspection` (cek mandiri mingguan), `DiagnosticSession/Result` (inspeksi AI). Tidak ada yang dihapus. | Ya |
| `component_health.dart` | Logika gabungan kondisi (inspeksi + jadwal) yang belum terpakai di layar mana pun. | Dipindah ke backend, lalu file ini dihapus (perlu izin Anda) |

### Celah yang perlu ditutup

1. **Belum ada satu "status komponen" per motor.** Beranda, daftar, dan detail masing-masing menghitung sendiri dari jadwal.
2. **Inspeksi tidak menyimpan odometer saat diperiksa.** Jadi pemakaian sejak inspeksi belum bisa dihitung.
3. **Inspeksi AI hanya ada untuk 8 kelompok:** rem, oli mesin, aki, ban, rantai & gear, busi, filter udara, dan sistem pendingin. Belum ada untuk CVT/V-belt (matic) dan kopling (bebek/kopling).
4. **Pertanyaan lanjutan dan penjelasan LLM belum aktif.** `LLM_API_KEY` di `.env.mip.local` masih kosong. Inspeksi tetap jalan dengan 5 pertanyaan dasar dan skor tetap `scoring-v1`.
5. **Sisa interval** (berapa jauh menuju jadwal servis) sudah dihitung, tetapi namanya `conditionPercent`. Angka ini **bukan** kondisi komponen.
6. **Kabel kopling** tampil untuk semua motor kopling. README meminta motor kopling hidrolik tidak ditampilkan seolah memakai kabel.

## 2. Pemetaan README ke sistem

README sejalan dengan data yang sudah diimpor. Perbedaan dan tambahannya:

| README | Sistem sekarang | Usulan |
|---|---|---|
| 3 kategori `matic`, `manual_non_clutch`, `manual_clutch` | Sama persis | Tetap |
| Matic: oli gardan, CVT, V-belt, roller | Ada (dari data matic) | Tetap |
| Bebek: rantai/gear, kopling otomatis "jika relevan" | Ada `chain-gears` dan `clutch` (setel + kampas) | Tetap |
| Kopling: kampas kopling, kabel **atau** hidrolik | Ada `clutch-cable` dan `clutch-fluid`. Hidrolik sudah jadi catatan, tetapi kabel masih tampil untuk semua model. | Tambah fakta `clutchType` (kabel/hidrolik) ke tabel spesifikasi model. Kabel hanya untuk model berkabel. |
| "Jangan mengarang interval", status "Belum dapat dihitung" | Sudah | Tetap |
| Jangan tampilkan persentase tanpa dasar | Persentase baru muncul di hasil inspeksi | Lihat bagian 4 |

## 3. Alur pengguna

```
Tambah motor ──► isi odometer ──► kartu "Lengkapi kondisi awal"
                                   ├─ Catat servis terakhir per komponen (tanggal + km)
                                   └─ Mulai Inspeksi AI untuk komponen penting
                                      (tidak ada isian persen manual)

Beranda ──► "Perbarui odometer" ──► jadwal & kondisi dihitung ulang
   │
   ├─ Ringkasan Komponen: hanya yang butuh perhatian (maks. 5)
   │     └─ "Lihat Semua Komponen" ──► kartu semua komponen motor ini
   │
   └─ ketuk komponen ──► Detail Komponen
          ├─ Mulai Inspeksi AI ──► pertanyaan 1 per 1 ──► hasil ──► [Simpan hasil]
          │      └─ kondisi & status komponen diperbarui (km & tanggal inspeksi disimpan)
          ├─ Catat Penggantian / Catat Servis ──► interval baru mulai dihitung
          └─ Lihat Riwayat ──► servis + inspeksi komponen ini, terbaru di atas
```

## 4. Cara menghitung persentase secara bertanggung jawab

Ada **dua angka yang berbeda** dan keduanya ditampilkan terpisah.

### A. Sisa interval servis (bukan kondisi)

Angka ini hanya ada bila motor punya aturan bersumber untuk komponen itu **dan** sudah ada catatan servis terakhir.

`sisa interval = 100 − (km terpakai sejak servis ÷ batas atas interval) × 100`

Bila aturan punya batas bulan, hasil versi bulan juga dihitung dan yang dipakai adalah yang paling kecil. Rumus ini sudah ada di `evaluateRecurring`.

Contoh untuk oli 2.000–4.000 km: servis terakhir di 10.000 km dan odometer sekarang 12.400 km. Sisa interval = 100 − 2.400/4.000 × 100 = **40%**, artinya ±1.600 km lagi sebelum terlewat.

### B. Kondisi komponen

Kondisi hanya ada bila sudah pernah diinspeksi. Rumusnya memakai keputusan B yang sudah disetujui, yaitu nilai terendah:

`kondisi = min(skor gejala inspeksi terakhir, sisa interval saat ini)`

- **Skor gejala dibekukan pada saat inspeksi.** Skor ini tidak dikurangi sendiri karena kita tidak tahu seberapa cepat gejala memburuk, jadi menguranginya berarti mengarang.
- **Pemakaian setelah inspeksi berpengaruh lewat sisa interval saja.** Bila aturan ada, kondisi ikut turun setiap odometer diperbarui. Penyebabnya jelas: "sudah 2.400 km dari servis terakhir".
- **Inspeksi menjadi usang** bila setelahnya dicatat servis atau penggantian komponen itu. Kondisi lalu kembali ke sisa interval saja.
- **Tanpa aturan dan tanpa inspeksi:** tidak ada angka. Tampil *Belum diperiksa* atau *Data belum cukup*.
- **Komponen tanpa aturan tetapi sudah diinspeksi:** tampil skor inspeksi dengan keterangan "diperiksa 12 hari / 350 km lalu". Bila sudah lewat batas usia (keputusan N4), status menjadi *Perlu diperiksa ulang*. Angkanya tidak diturunkan.
- **Data tersimpan.** Setiap angka di layar menyebut dasarnya: inspeksi tanggal X di km Y, servis terakhir, dan sumber aturan.
- **Batas ucapan AI.** AI tidak pernah menyebut "ketebalan kampas menipis" atau "alur ban X mm" kecuali pengguna menuliskan angka ukurnya. Teks hasil memakai "Dari jawaban Anda: …".

### C. Status dan prioritas Beranda

| Urutan | Status | Kapan (hanya dari data nyata) | Warna |
|---|---|---|---|
| 1 | **Perlu Diganti** | kondisi < 30%, atau aturan keselamatan inspeksi (rem blong, ban benjol, overheat) | merah |
| 2 | **Terlambat Servis** | jadwal bersumber lewat batas atas | merah |
| 3 | **Perlu Diperiksa** | kondisi 30–69%, jadwal jatuh tempo, atau inspeksi usang (N4) | oranye |
| 4 | **Mendekati Jadwal** | jadwal bersumber belum jatuh tempo, sisa ≤ 20% dari batas bawah interval (N3) | biru |
| – | Baik / Belum diperiksa / Data belum cukup | tidak tampil di Beranda, hanya di Semua Komponen | hijau / abu |

Komponen tanpa aturan **tidak pernah** masuk "Mendekati Jadwal". Satu komponen bisa punya beberapa tugas, misalnya cek dan ganti. Komponen itu tampil sekali saja dengan status terberatnya.

## 5. Usulan UI/UX

Identitas tetap sama: biru dominan, latar off-white, kartu sudut membulat, ikon garis.

**Beranda**
1. Sapaan dan kartu motor dengan odometer, plus tombol cepat "Perbarui km".
2. **Ringkasan Komponen** (gambar 3): baris berisi ikon, nama, status berwarna, persen, dan cincin progres. Maksimal 5 baris, urut prioritas. Baris tanpa angka menampilkan status saja, tanpa cincin.
3. Bila tidak ada yang butuh perhatian, tampil satu kartu "Semua komponen aman · diperbarui di 12.400 km".
4. Tombol **Lihat Semua Komponen**.
5. "Rekomendasi Hari Ini" tetap ada, mengikuti komponen prioritas pertama.

**Semua Komponen** (gambar 2): grid 2 kolom. Setiap kartu berisi ikon, nama, persen besar, dan status. Bagian "Perlu perhatian" ada di atas, lalu "Lainnya" per grup. Kartu prioritas diberi garis berwarna.

**Detail Komponen** (gambar 1), dari atas ke bawah:
1. Ikon dalam lingkaran, nama, dan status.
2. Kartu kondisi:
   - Kondisi saat ini dengan bar. Bila belum ada inspeksi, tampil "Belum diperiksa".
   - Sisa interval, misalnya "± 1.600 km", hanya bila ada aturan dan catatan servis.
   - Estimasi waktu, hanya bila ada rata-rata km/hari dari riwayat odometer minimal 14 hari. Bila tidak ada, baris ini disembunyikan.
3. Kartu **AI Inspeksi**: status (Belum / Selesai, tanggal, km), temuan "Dari jawaban Anda", dan tombol **Mulai Inspeksi AI** atau **Periksa ulang**.
4. Rekomendasi.
5. Tombol utama **Catat Penggantian** atau **Catat Servis**, sesuai tugas terdekat.
6. Tombol kedua **Lihat Riwayat**.
7. Detail teknis (interval sumber dan tanda bahaya) dilipat di bagian bawah.

**Inspeksi AI**: satu pertanyaan per layar dengan bar kemajuan, seperti sekarang. Hasil diakhiri tombol **Simpan hasil**. Hasil yang tidak disimpan tidak mengubah kondisi.

## 6. Perubahan database dan API yang benar-benar perlu

Semua migrasi bersifat menambah. Tidak ada tabel atau data yang dihapus, dan database dibackup lebih dulu.

| Perubahan | Alasan |
|---|---|
| `DiagnosticSession.odometerValue Int?` | Menyimpan km saat inspeksi, untuk menghitung pemakaian sejak inspeksi |
| `DiagnosticSession.status` menerima nilai baru `saved` (kolom sudah ada, tanpa migrasi) | Hanya hasil yang disimpan pengguna yang memengaruhi kondisi |
| Tabel spesifikasi model: fakta `clutchType` (kabel/hidrolik), tanpa kolom baru | Kabel kopling hanya untuk model berkabel (README §8) |
| **API baru** `GET /motorcycles/:id/components/status` | Satu perhitungan untuk Beranda, Semua Komponen, dan Detail: status, prioritas, sisa interval, kondisi beserta dasarnya, dan inspeksi terakhir. Logika dipindah dari `component_health.dart` ke backend dan diuji. |
| `POST /diagnostics/sessions/:id/save` | Tombol Simpan hasil |
| `GET /motorcycles/:id/components/:componentId/history` | Riwayat gabungan servis dan inspeksi komponen itu, untuk Lihat Riwayat |
| Set pertanyaan inspeksi baru: **CVT & V-belt** (matic) dan **Kopling** (bebek/kopling), masing-masing 5 pertanyaan dengan bobot | Inspeksi harus spesifik komponen. Bobot diajukan untuk disetujui seperti tabel 2026-12-01. |

Yang **tidak** perlu dibuat: tabel kondisi baru (kondisi dihitung dari inspeksi + jadwal, jadi tidak ada angka basi yang tersimpan), modul AI baru, dan perubahan pada login, pencatatan servis, atau data motor.

## 7. Keputusan yang perlu Anda setujui

- **N1. Rumus kondisi.** `min(skor gejala inspeksi terakhir, sisa interval saat ini)`. Skor gejala tidak diturunkan sendiri. *Usulan: setuju.*
- **N2. Batas label.** Memakai batas 70/30 yang sudah disetujui: ≥70 Baik · 30–69 Perlu Diperiksa · <30 Perlu Diganti.
- **N3. "Mendekati jadwal".** Sisa ≤ 20% dari batas bawah interval. Contoh: oli 2.000 km berarti sisa ≤ 400 km atau ≤ 12 hari dari 2 bulan.
- **N4. Usia inspeksi untuk komponen tanpa aturan.** Setelah 30 hari atau 1.000 km, status menjadi "Perlu diperiksa ulang" tanpa mengubah angka.
- **N5. Pertanyaan baru** untuk CVT/V-belt dan Kopling. Saya susun draf beserta bobotnya untuk Anda setujui sebelum dipakai.
- **N6. Ban.** Tetap satu komponen "Ban". Memecahnya menjadi ban depan dan ban belakang seperti di gambar referensi berarti mengubah data komponen dan aturan. *Usulan: tetap satu dulu.*
- **N7. Kampas rem.** Untuk bebek/kopling, kampas rem depan dan belakang sudah terpisah. Inspeksi memakai set pertanyaan rem dengan kata "depan" atau "belakang".
- **N8. Simpan hasil.** Hasil inspeksi baru memengaruhi kondisi setelah pengguna menekan Simpan.
- **N9. Hapus `component_health.dart`** setelah logikanya pindah ke backend.

Catatan: pertanyaan lanjutan dan penjelasan LLM baru aktif setelah API key diisi. Semua hal di atas tetap berjalan tanpa itu.

## 8. Tahap setelah disetujui

1. Backup database, lalu migrasi tambahan (`odometerValue`).
2. Backend: endpoint status komponen, simpan inspeksi, riwayat komponen, dan `clutchType`. Uji unit untuk rumus, prioritas, dan inspeksi usang.
3. Draf pertanyaan CVT dan Kopling (N5). Pertanyaan baru dipakai hanya setelah Anda setujui.
4. Flutter: Beranda (Ringkasan Komponen), Semua Komponen (grid), Detail Komponen, Simpan hasil inspeksi, dan Lihat Riwayat.
5. Uji:
   - Odometer naik membuat kondisi dan prioritas berubah.
   - Inspeksi tersimpan beserta km.
   - Penggantian mengatur ulang interval.
   - Riwayat lama tetap ada.
   - Komponen satu kategori tidak muncul di kategori lain.
   - Ditambah `flutter analyze`, `flutter test`, uji API, dan smoke test.
