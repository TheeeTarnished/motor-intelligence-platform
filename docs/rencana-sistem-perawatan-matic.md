# Rencana Sistem Perawatan per Kategori Motor — Fokus Motor Matic

> Status: **usulan, menunggu persetujuan**. Belum ada kode, skema, atau data yang diubah.
> Disusun 2026-12-04 dari audit repository (`prisma/schema.prisma`, `apps/api/src/`, `mobile_app/lib/`) dan data `README.md` "Panduan Servis Motor Matic di Indonesia" dari pemilik proyek.

---

## 1. Kondisi implementasi saat ini (hasil audit)

### 1.1 Kendaraan dan kategori
| Bagian | Kondisi sekarang | Catatan |
|---|---|---|
| `Motorcycle.category` | Tersimpan: `matic`, `manual_non_clutch`, `manual_clutch` | Sudah ada di DB dan form Flutter. |
| `Motorcycle.driveType` | Diturunkan di Flutter: matic → `belt`, lainnya → `chain` | Hanya dipakai untuk menyaring rantai. |
| `Motorcycle.coolingType` | **Selalu kosong** (form tidak menanyakan) | Akibatnya item "sistem pendingin" tidak pernah relevan, padahal Vario/PCX/NMAX berpendingin cair. |
| Katalog model (`motor_catalog.dart`) | Daftar merek → kategori → model, **tanpa** data mesin/pendingin | Beberapa model di data Anda belum ada (Genio, BeAT Street, Fazzio, Grand Filano); beberapa model di katalog tidak ada di data (Mio Z, Soul GT, Kawasaki J125/J300). |

### 1.2 Komponen
- Tabel `Component` hanya berisi **8 komponen** (rem, oli mesin, aki, ban, rantai/gear, busi, filter udara, sistem pendingin). Komponen ini dipakai juga oleh AI Diagnostic.
- Kolom `Component.applicability` (JSON `driveTypes`/`coolingTypes`) **sudah ada tapi belum diisi**.
- Data matic Anda memuat ±30 item. Yang belum ada sebagai komponen antara lain oli gardan, CVT (servis CVT, V-belt, roller & slider, kampas kopling ganda, per CVT, mangkok/pulley), throttle body/injektor, celah klep, kabel gas/rem, minyak rem, coolant (terpisah dari "sistem pendingin"), oli shock, bearing roda, bearing komstir, seal, filter/pompa bensin, saringan oli.

### 1.3 Aturan servis dan jadwal
| Bagian | Kondisi sekarang | Masalah untuk data matic |
|---|---|---|
| `MaintenanceRule` | Satu aturan = satu komponen + **merek + model + rentang tahun wajib** + satu nilai `intervalKm`/`intervalDays`/`intervalMonths` + sumber/versi + `usageCondition` | Data Anda bersifat **per kategori (matic 110–160cc)**, bukan per model/tahun → tidak bisa masuk tanpa memalsukan merek/model/tahun. |
| Interval | Satu angka | Data Anda berupa **rentang** (mis. 2.000–4.000 km, ±2–3 bulan). |
| Jenis tindakan | Tidak ada | Data membedakan **cek / bersihkan / setel / ganti** untuk komponen yang sama (busi: cek 4.000 km, ganti 8.000–12.000 km). |
| Item berbasis gejala | Tidak didukung | Tingkat 5 ("saat ada gejala") tidak punya interval. |
| Servis sekali (KPB 1 di 1.000 km) | Tidak didukung | Butuh aturan "sekali saja". |
| Mesin jadwal (`ScheduleService`) | Jatuh tempo = servis terakhir komponen itu + interval; status `overdue`/`upcoming`/`unknown`; status `due` belum dipakai (ambang belum diputuskan) | Bisa dipakai ulang; perlu cakupan kategori, rentang, dan tindakan. |
| Importer (`npm run import:rules`) | Validasi zod, wajib sumber + versi, idempoten | Bisa dipakai ulang setelah skemanya diperluas. |
| Data aturan di DB | **Kosong** | Belum ada data yang diimpor. |

### 1.4 Pencatatan servis
- `MaintenanceRecord` + `MaintenanceItem` (komponen + teks `action`). Form Flutter memilih satu komponen dari katalog dan jenis "Perawatan/Pemeriksaan/Penggantian".
- Riwayat sudah memengaruhi jadwal (servis terakhir per komponen), tapi **belum membedakan tindakan**: "cek busi" ikut menggeser jadwal "ganti busi".

### 1.5 UI Flutter sekarang
- Beranda: skor motor `/100` (rata-rata persentase komponen) dan ringkasan komponen dengan persentase.
- Motor Saya: kartu motor, grid komponen dengan persentase, menu kelola.
- Detail komponen: bar kondisi %, sisa umur, kartu AI Inspeksi.
- **Belum ada halaman Jadwal Servis tersendiri** (jadwal menumpuk di halaman Riwayat Perawatan).
- Skor `/100` adalah usulan yang **belum pernah Anda putuskan**, dan bertentangan dengan arahan baru "hindari indikator kondisi tanpa dasar perhitungan".

---

## 2. Analisis data servis motor matic

### 2.1 Isi data yang bisa langsung dipakai
| Jenis data | Contoh | Cara pakai |
|---|---|---|
| Interval km + waktu | Ganti oli mesin 2.000–4.000 km (±2–3 bulan) | Aturan berjadwal. |
| Interval km saja | Servis CVT ±8.000 km | Aturan berjadwal (km). |
| Interval waktu saja | Ganti aki ±2–3 tahun | Aturan berjadwal (waktu). |
| "Tiap servis" | Cek kampas rem, setel kabel gas/rem | Ditempelkan ke kunjungan servis (lihat keputusan D). |
| Sekali | KPB 1 di 1.000 km pertama | Aturan sekali. |
| Berbasis gejala | Bearing roda, seal, komstir, fuel pump | Daftar "cek saat ada gejala", **tanpa** jadwal. |
| Tanda harus segera | "Oli hitam pekat, mesin kasar" | Ditampilkan di detail perawatan (bukan dipakai menghitung). |
| Syarat pendingin | Coolant hanya untuk pendingin cair | `coolingType` per model dari tabel model. |
| Cek mandiri (Tingkat 0) | Tekanan ban, rem, lampu, level oli, kebocoran | Sudah cocok dengan checklist mingguan; tinggal disamakan isinya. |
| Pemakaian berat | "Ambil batas bawah interval" | Cocok dengan profil pemakaian yang sudah ada. |

### 2.2 Data yang tidak lengkap atau ambigu (perlu keputusan Anda)
1. **Status sumber.** Dokumen menyebut dirinya rangkuman buku pedoman Honda/Yamaha **ditambah praktik umum bengkel**, dan meminta pengguna mengecek buku servis masing-masing. Ini sumber sekunder, bukan manual resmi per model.
2. **Rentang interval** (2.000–4.000 km, ±8.000 km, ±2–3 bulan). Satu angka harus dipilih, atau rentangnya disimpan utuh.
3. **"±" dan "umumnya"** (kampas rem "umumnya 10.000–15.000 km", "sangat bergantung gaya berkendara").
4. **Tergantung tipe komponen**: filter udara kering vs viscous (viscous tidak boleh dibersihkan); busi standar vs iridium (±20.000 km); saringan oli "hanya tipe tertentu". Data tidak menyebut tipe per model.
5. **km dan waktu sekaligus** (oli mesin, minyak rem, coolant): apakah "mana yang lebih dulu"? (praktik umum: ya).
6. **"Tiap 2–3 kali ganti oli"** untuk oli gardan, dan 8.000–10.000 km: dua cara menyatakan interval yang sama.
7. **Cakupan model**: data menyebut matic 110–160cc, tapi tabel model juga memuat XMAX 250 (250cc), Vespa, dan TVS. Katalog aplikasi memuat model yang tidak ada di data (Mio Z, Soul GT, Fino 125, Kawasaki J125/J300).
8. **Tahun dan varian tidak disebut.** Aturan akan berlaku untuk semua tahun model.
9. **Data pasar AISI** tidak dipakai untuk menghitung jadwal; cukup sebagai latar (opsional di README/laporan).

---

## 3. Struktur data yang dibutuhkan (tambahan, tanpa database terpisah)

Prinsip: satu tabel aturan untuk **tiga kategori**, dibedakan oleh **cakupan**. Semua perubahan **aditif** (kolom baru boleh kosong), data dan riwayat lama tetap utuh.

### 3.1 `MaintenanceRule` (diperluas)
| Kolom baru | Isi | Alasan |
|---|---|---|
| `vehicleCategory` | `matic` / `manual_non_clutch` / `manual_clutch` (**wajib** untuk aturan baru) | Aturan matic tidak mungkin terpakai di motor kopling. |
| `coolingType` | `liquid` / `air` / kosong | Coolant hanya untuk pendingin cair. |
| `brand`, `model`, `productionYearFrom/To`, `variant` | Dijadikan **opsional** (kosong = berlaku untuk seluruh kategori) | Data Anda per kategori. Aturan per model tetap bisa ditambahkan nanti dan **lebih spesifik selalu menang**. |
| `task` | `inspect` / `clean` / `adjust` / `replace` / `service` | Membedakan "cek busi" dan "ganti busi". |
| `intervalKmMin` + `intervalKmMax` (dan `intervalMonthsMin/Max`) | Rentang dari sumber, disimpan apa adanya | Tidak mengubah nilai sumber (lihat keputusan B). |
| `schedule` | `recurring` / `once` / `symptom` | KPB 1 dan item Tingkat 5. |
| `signsText` | "Tanda harus segera" dari sumber | Ditampilkan, tidak dihitung. |
| `sourceReference`, `sourceVersion`, `sourceNote` | Sudah ada | Mis. "Panduan Servis Motor Matic di Indonesia", versi "2026-12-04", catatan "Tingkat 1, baris Ganti oli mesin". |

Urutan pencocokan aturan untuk satu motor: **kategori wajib cocok** → pendingin (bila diisi) → merek → model → tahun → varian. Bila ada aturan per model untuk tugas yang sama, aturan kategori diabaikan untuk tugas itu.

### 3.2 `Component` (diperluas datanya, bukan strukturnya)
- Tambah komponen matic yang belum ada (oli gardan, CVT, V-belt, roller & slider, kampas kopling ganda, per CVT, throttle body, celah klep, kabel gas/rem, minyak rem, coolant, oli shock, bearing roda, bearing komstir, seal, filter/pompa bensin, saringan oli).
- Isi `applicability` dengan kategori dan pendingin, mis. V-belt → `{"categories":["matic"]}`, rantai → `{"categories":["manual_non_clutch","manual_clutch"]}`, coolant → `{"coolingTypes":["liquid"]}`.
- Tambah kolom `description` (sudah ada) untuk "fungsi komponen" dan `group` (Mesin, CVT & transmisi, Rem, Kelistrikan, Roda & suspensi, Pendingin) untuk pengelompokan di UI.
- 8 komponen lama **tetap**, termasuk kodenya, supaya riwayat dan AI Diagnostic tidak rusak.

### 3.3 Katalog model
- Tambahkan data per model: `coolingType` dan `engineCc` sesuai tabel model di sumber (mis. Vario 125 → cair, BeAT → udara).
- Saat motor dibuat atau diubah, `coolingType` terisi otomatis dari katalog (pengguna tidak ditanya).
- Tambah model yang ada di data tapi belum ada di katalog (Genio, BeAT Street, Fazzio, Grand Filano) — perlu persetujuan.

### 3.4 Pencatatan servis
- `MaintenanceItem` menyimpan `componentId` + `task` (cek/bersihkan/ganti) dari daftar tugas, bukan teks bebas.
- Hanya tugas yang cocok yang menggeser jadwalnya: "cek busi" menggeser jadwal **cek** busi; "ganti busi" menggeser **cek dan ganti** busi.

### 3.5 Format impor (dari README ke JSON)
README dikonversi menjadi file JSON terstruktur (satu baris = satu aturan), lalu **ditinjau Anda dulu** sebelum diimpor. Contoh satu baris:
```json
{
  "vehicleCategory": "matic",
  "componentCode": "engine-oil",
  "task": "replace",
  "schedule": "recurring",
  "intervalKmMin": 2000, "intervalKmMax": 4000,
  "intervalMonthsMin": 2, "intervalMonthsMax": 3,
  "signsText": "Oli hitam pekat, suara mesin kasar, mesin cepat panas",
  "sourceReference": "Panduan Servis Motor Matic di Indonesia",
  "sourceVersion": "2026-12-04",
  "sourceNote": "Tingkat 1 — Ganti oli mesin; Honda menyarankan 4.000 km, pemakaian berat 2.000–3.000 km"
}
```
Pembaruan data = impor versi baru: aturan lama **dinonaktifkan, tidak dihapus**, sehingga riwayat dan jadwal lama tetap bisa ditelusuri.

---

## 4. Cara perhitungan jadwal (usulan)

Untuk setiap tugas berjadwal yang berlaku bagi motor:
1. Cari servis terakhir untuk tugas itu (atau tugas yang lebih tinggi, mis. "ganti" menggantikan "cek").
2. Bila tidak ada catatan, status **"Perlu data servis terakhir"** — sistem tidak menebak tanggal awal. Pengecualian: motor baru dengan odometer < 1.000 km memakai KPB 1.
3. Dengan rentang dari sumber:
   - **Jatuh tempo** ketika melewati **batas bawah** (mis. 2.000 km sejak ganti oli).
   - **Terlewat** ketika melewati **batas atas** (mis. 4.000 km), atau batas waktu, mana yang lebih dulu.
   - Profil pemakaian berat: batas bawah dipakai sebagai batas terlewat ("ambil batas bawah interval", sesuai sumber).
4. Urutan tampilan: Terlewat → Jatuh tempo → Berikutnya (sisa km/waktu paling sedikit lebih dulu) → Perlu data → Cek saat ada gejala.
5. Dasar perhitungan selalu ditampilkan: "Terakhir: 12.000 km (3 Mei) · Interval sumber: 2.000–4.000 km · Sumber: Panduan Servis Motor Matic".

Dengan cara ini status "jatuh tempo" yang selama ini belum punya ambang menjadi **berdasar data sumber**, bukan angka karangan.

Motor manual dan kopling: selama belum ada aturan berkategori itu, halaman jadwal menampilkan "Jadwal servis untuk motor kopling belum dapat dihitung karena data perawatannya belum tersedia", dan **tidak memakai aturan matic**.

---

## 5. Rancangan UI/UX menu motor matic

Arah: tetap biru-putih, kartu membulat, font Plus Jakarta Sans. Lebih sedikit kartu, lebih jelas "apa yang harus dilakukan".

### 5.1 Alur navigasi
```
Beranda ─┬─ Kartu motor ─► Detail Motor
         └─ "Perlu tindakan" ─► Jadwal Servis
Detail Motor ─┬─ Jadwal Servis ─► Detail Perawatan ─► Catat Servis
              ├─ Komponen ─────► Detail Perawatan
              ├─ Riwayat Servis
              └─ Catat Servis (tombol utama)
```

### 5.2 Detail Motor
```
┌───────────────────────────────────────┐
│ Honda Vario 125            [Ubah]      │  kartu biru
│ 2023 · Matic · Pendingin cair          │  chip kategori & pendingin
│ Odometer 18.350 km   [Perbarui km]     │
└───────────────────────────────────────┘
 Ringkasan perawatan
 ● 1 terlewat   ● 2 jatuh tempo   ○ 5 berikutnya
 ┌ Terlewat: Ganti oli mesin — lewat 600 km ┐
 └ [Lihat jadwal servis]                     ┘
 [ Catat servis ]  (tombol utama)
 Komponen · Riwayat servis · Checklist mingguan · Biaya · Bagikan
```
- **Dihapus**: skor `/100` dan persentase rata-rata (tanpa dasar perhitungan).
- Diganti hitungan status yang dasarnya jelas (terlewat / jatuh tempo / berikutnya).

### 5.3 Jadwal Servis (halaman baru)
- Bagian: **Terlewat** (merah) · **Jatuh tempo** (oranye) · **Berikutnya** (netral) · **Perlu data servis terakhir** (abu-abu, dengan tombol "Catat servis terakhir") · **Cek saat ada gejala** (daftar lipat).
- Tiap baris: nama tugas ("Ganti oli gardan"), status, sisa/lewat km atau waktu, dan satu baris dasar perhitungan.
- Empty state non-matic: pesan "belum dapat dihitung", tanpa daftar palsu.

### 5.4 Komponen
- Dikelompokkan: Mesin · CVT & transmisi · Rem · Kelistrikan · Roda & suspensi · Pendingin (hanya muncul untuk pendingin cair).
- Tiap baris: nama, penjelasan satu kalimat, status tugas terdekat, servis terakhir, jadwal berikutnya (bila bisa dihitung).
- **Tanpa** persentase kesehatan; diganti status dan sisa km.

### 5.5 Detail Perawatan (per komponen)
- Nama + fungsi singkat.
- Daftar tugas dari sumber: "Cek tiap 4.000 km", "Ganti tiap 8.000–12.000 km".
- Status tiap tugas + dasar perhitungan.
- "Tanda harus segera" dari sumber.
- Riwayat servis komponen ini.
- Rekomendasi tindakan dari aturan (mis. "Ganti oli mesin sekarang: sudah lewat batas atas sumber").
- Sumber dan versi data.
- Tombol **Catat servis** (komponen dan tugas sudah terisi).
- Kartu AI Inspeksi tetap ada sebagai pemeriksaan awal terpisah.

### 5.6 Catat Servis
- Pilih tanggal dan odometer.
- Centang tugas yang dikerjakan, dikelompokkan seperti halaman Komponen (bisa banyak sekaligus: "Ganti oli mesin + Ganti oli gardan + Servis CVT").
- Biaya, bengkel, catatan, foto (sudah ada).
- Setelah disimpan, muncul ringkasan "Jadwal berikutnya: Ganti oli mesin di 22.350 km".

### 5.7 State
- Loading: skeleton per bagian.
- Error: pesan singkat + "Coba lagi".
- Empty: penjelasan jujur ("Belum ada catatan servis", "Data jadwal untuk kategori ini belum tersedia").

---

## 6. Potensi risiko
| Risiko | Dampak | Mitigasi |
|---|---|---|
| Sumber sekunder dianggap resmi | Pengguna menganggap jadwal pasti | Label sumber + saran "cek buku servis" di setiap jadwal. |
| Salah tafsir rentang interval | Jadwal terlalu cepat/lambat | Rentang disimpan utuh, aturan tafsir disetujui Anda (keputusan B). |
| Tipe filter udara/busi tidak diketahui | Tugas "bersihkan filter" salah untuk filter viscous | Tugas yang bergantung tipe ditandai "sesuai tipe komponen motor Anda" atau ditunda (keputusan F). |
| Perubahan skema `MaintenanceRule` | Aturan lama (per model) tidak cocok lagi | Kolom baru opsional; aturan lama tetap valid dan lebih spesifik. Saat ini tabel aturan masih kosong, jadi risikonya kecil. |
| Menghapus skor `/100` dan persentase | Tampilan Beranda berubah | Diganti status berbasis data; persentase diagnosis tetap ada di hasil pemeriksaan AI. |
| Komponen baru vs AI Diagnostic | Diagnosis hanya punya pertanyaan untuk 8 komponen | Komponen baru tidak masuk menu diagnosis sampai ada daftar pertanyaannya. |
| Catatan servis lama tanpa `task` | Tidak bisa dipetakan ke tugas | Dianggap "servis umum komponen" dan hanya dipakai bila jelas (penggantian → ganti). |
| Model di luar data (Mio Z, J125, XMAX 250) | Aturan generik dipakai pada motor yang tidak dicakup sumber | Keputusan D. |
| Perubahan yang belum di-commit masih banyak | Konflik dengan pekerjaan baru | Commit perubahan 2 Desember lebih dulu sebelum mulai. |

---

## 7. Urutan implementasi (setelah disetujui)
1. **Keputusan** A–G di bawah + commit perubahan yang tertunda.
2. **Konversi data**: README → JSON aturan + daftar komponen + data model (pendingin/cc). Anda meninjau JSON-nya.
3. **Skema (aditif)**: kolom baru `MaintenanceRule`, data komponen baru, `MaintenanceItem.task`. Backup DB sebelum migrasi.
4. **Backend**: importer diperluas; mesin jadwal mendukung kategori, rentang, tugas, sekali, gejala; endpoint jadwal mengelompokkan status; komponen difilter per kategori/pendingin.
5. **Impor data matic** (setelah JSON disetujui).
6. **Flutter**: katalog model + pendingin otomatis; Detail Motor baru; halaman Jadwal Servis; Komponen berkelompok; Detail Perawatan; Catat Servis multi-tugas; hapus skor/persentase tanpa dasar.
7. **Pengujian**: pemilihan kategori, komponen matic vs manual, kecocokan aturan, perhitungan jatuh tempo/terlewat, jadwal berubah setelah servis dicatat, aturan matic tidak muncul di motor kopling, loading/error/empty state.

---

## 8. Keputusan yang dibutuhkan
- **A. Sumber.** Terima README ini sebagai sumber resmi aplikasi untuk kategori matic, dengan label "rangkuman buku pedoman Honda/Yamaha + praktik bengkel"? *(Saran: ya, dengan label jelas.)*
- **B. Rentang interval.** Simpan rentang apa adanya; batas bawah = jatuh tempo, batas atas = terlewat; profil pemakaian berat memakai batas bawah sebagai terlewat? *(Saran: ya.)*
- **C. Skor & persentase.** Hapus skor motor `/100` dan persentase komponen di Beranda/Motor Saya, ganti dengan status berbasis jadwal? Persentase diagnosis AI tetap di hasil pemeriksaan. *(Saran: ya.)*
- **D. Model di luar data.** Aturan matic hanya berlaku untuk model yang tercantum di data (Honda BeAT…ADV, Yamaha NMAX…Mio M3, Suzuki Address/Nex/Burgman), sedangkan model lain menampilkan "belum dapat dihitung"? Bagaimana dengan XMAX 250 (di luar 110–160cc)? *(Saran: hanya model yang tercantum; XMAX 250 ditandai belum dapat dihitung.)*
- **E. Katalog.** Tambahkan Genio, BeAT Street, Fazzio, Grand Filano ke pilihan model? Apakah Vespa dan TVS perlu ditambahkan sebagai merek? *(Saran: tambahkan empat model Honda/Yamaha; Vespa/TVS menunggu.)*
- **F. Tugas yang bergantung tipe** (filter udara kering/viscous, busi standar/iridium, saringan oli "tipe tertentu"): tampilkan sebagai catatan saja tanpa jadwal, atau tanyakan tipe ke pengguna saat menambah motor? *(Saran: catatan saja dulu.)*
- **G. "Tiap servis"** (cek kampas rem, setel kabel): ikut setiap kali ganti oli mesin? *(Saran: ya, sesuai "Pola Praktis Servis" di sumber.)*
