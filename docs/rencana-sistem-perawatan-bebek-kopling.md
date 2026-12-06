# Rencana: data perawatan motor bebek dan motor kopling (2026-12-04)

Status: **disetujui 2026-12-04 ("setuju").**

Sumber disimpan apa adanya:
- `docs/sources/panduan-servis-motor-bebek.md` → kategori `manual_non_clutch` (Sepeda Motor Manual Tanpa Kopling Tangan)
- `docs/sources/panduan-servis-motor-kopling.md` → kategori `manual_clutch` (Sepeda Motor Manual Dengan Kopling Tangan)

Draf data: `docs/data/bebek-maintenance-v1.json` (28 aturan, 24 model) dan `docs/data/kopling-maintenance-v1.json` (34 aturan, 35 model).

## 1. Yang dipakai ulang dari sistem matic

Semua aturan yang sudah disetujui untuk matic berlaku sama:
- Rentang interval disalin apa adanya: batas bawah = jatuh tempo, batas atas = terlewat. Profil pemakaian berat (macet, banjir, jalan rusak, komersial) memakai batas bawah sebagai terlewat (B).
- Item "tiap servis" mengikuti interval ganti oli mesin (G).
- Tugas yang bergantung tipe komponen yang tidak diketahui jadi catatan tanpa jadwal (F), misalnya bersihkan filter udara tipe kering, filter oli kertas, minyak kopling hidrolik.
- KPB 1 di 1.000 km, cek mandiri, tanda harus segera, gejala tingkat 5, pendingin cair/udara, cakupan per model.
- Data matic tidak dipakai untuk kategori lain, dan sebaliknya. Setiap kategori punya file dan versi sumbernya sendiri.

## 2. Perbedaan yang mengikuti sumber (bukan pilihan saya)

| Hal | Matic | Bebek | Kopling |
|---|---|---|---|
| Ganti oli | 2.000–4.000 km / 2–3 bln | 2.000–4.000 km (sumber tanpa batas bulan) | 2.000–4.000 km (tanpa batas bulan) |
| Rantai | – | Lumasi & setel 500–1.000 km, gear set 15.000–25.000 km | Sama |
| Kopling | CVT | Setel 4.000–8.000 km, kampas 20.000–30.000 km | Kabel kopling tiap servis, ganti kabel 15.000–25.000 km, kampas 20.000–40.000 km |
| Celah klep | 8.000–12.000 km | 8.000–12.000 km | 8.000–16.000 km |
| Ban | 15.000–25.000 km | 15.000–25.000 km | 10.000–25.000 km |
| Bearing roda | Berjadwal 20.000–30.000 km | Saat ada gejala | Saat ada gejala |
| Radiator | Coolant saja | Tidak ada (semua pendingin udara) | Cek radiator 8.000 km + coolant 2 thn, khusus pendingin cair |

## 3. Keputusan yang perlu Anda setujui

**H. Injeksi atau karburator.** Sumber memberi jadwal berbeda: throttle body (injeksi) 8.000–10.000 km, karburator 4.000–8.000 km. Sumber bebek menyebut model yang masih dijual sudah injeksi, tetapi sumber kopling tidak menyebut per model.
*Usulan:* tambah pilihan "Sistem bahan bakar" di form motor. Terisi otomatis bila sumber menyebutnya (bebek baru = injeksi, model berlabel karburator = karburator). Bila kosong, kedua tugas tampil sebagai catatan, tidak dijadwalkan.

**I. Jenis rem.** Sumber bebek memberi jadwal kampas depan khusus cakram, kampas belakang khusus tromol, dan minyak rem khusus cakram. Kopling: kampas depan khusus cakram. Backend sudah punya kolom rem depan/belakang, tetapi form Flutter belum menanyakannya.
*Usulan:* tambah pilihan rem depan dan rem belakang (cakram/tromol) di form motor. Bila kosong, tugas itu tampil sebagai catatan "isi jenis rem agar bisa dijadwalkan".

**J. Motor 2 tak dikecualikan** (RX-King, Ninja 150 R/RR). Jadwal sumber untuk mesin 4 tak (celah klep, throttle body, oli JASO MA).

**K. Model bekas ikut tercakup.** Sumber menyebutnya "masih sangat banyak di jalan", jadi saya masukkan ke katalog dan cakupan. Untuk motor kopling bekas, sumber tidak menyebut jenis pendinginnya, jadi saya kosongkan. Coolant baru dijadwalkan setelah pengguna memilih jenis pendingin.

**L. Bebek berkopling manual** (Supra GTR 150, MX King 150, Satria F150) masuk kategori kopling, sesuai catatan di kedua sumber.

## 4. Daftar motor di katalog aplikasi

Model yang tidak ada di data dihapus dari pilihan, sesuai permintaan Anda. Motor yang sudah tersimpan dengan model tersebut tidak ikut terhapus, hanya tampil "belum tercakup data perawatan".

| Kategori | Dihapus | Ditambah |
|---|---|---|
| Matic | Yamaha Mio Z, Fino 125, Soul GT, Xmax Connected; Kawasaki J125, J300 | – |
| Bebek | Kawasaki Barako 175 | Honda Revo Fit, Super Cub C125, CT125, Supra, Supra X (karburator), Kharisma, Grand, Astrea, Blade, Revo (lama); Yamaha Jupiter Z, Vega R, Vega ZR, Crypton; Suzuki Shogun 110, Shogun 125, Smash (menggantikan "Smash Fi"); Kawasaki Kaze, Blitz |
| Kopling | Suzuki V-Strom 250SX; Kawasaki Ninja 150 RR, ZX-25R, Vulcan S, Versys-X 250 | Honda Supra GTR 150, Tiger, MegaPro, GL Pro, GL Max, Sonic 150R; Yamaha MT-25, MX King 150, Scorpio Z, Byson, Vixion (lama), Jupiter MX 135; Suzuki Satria F150 (karburator); Kawasaki KLX 230, Ninja 250 (karburator), D-Tracker 150 |

Model baru tanpa foto katalog memakai foto pengganti dari merek dan kategori yang sama. Foto bisa ditambah nanti.

## 5. Perubahan kode setelah disetujui

1. **Migrasi tambahan** (tanpa menghapus apa pun, backup database dulu): `Motorcycle.fuelSystem`, `MaintenanceSourceModel.fuelSystem`, `MaintenanceRule.requires` (syarat jenis rem/bahan bakar).
2. **Importer:** menerima `requires` dan `fuelSystem`. Sekaligus memperbaiki bug yang saya temukan: komponen yang dibuat oleh data matic (misalnya throttle body, celah klep, aki) tercatat hanya untuk matic, sehingga tidak akan muncul di bebek/kopling. Importer akan menambahkan kategori baru ke komponen itu.
3. **Jadwal:** aturan yang syaratnya tidak terpenuhi dilewati. Aturan yang syaratnya belum diisi pengguna tampil sebagai catatan dengan ajakan mengisi data motor.
4. **Cek mandiri mingguan:** item per kategori dari sumber (main bebas kopling, kekencangan rantai, coolant untuk pendingin cair).
5. **Flutter:** katalog sesuai tabel di atas; form motor mendapat pilihan sistem bahan bakar dan rem depan/belakang; detail motor menampilkannya.
6. **Uji:** unit test aturan baru, impor dengan backup, smoke test langsung (bebek, kopling, matic tetap sama), `flutter analyze` dan `flutter test`.

## 6. Fitur GPS (tahap berikutnya)

Konsep GPS tracking yang Anda bahas di chat proyek (pin rumah dengan radius, perjalanan otomatis, odometer bertambah sendiri, mode istirahat, rekonsiliasi bulanan) belum masuk rencana ini. Fitur itu besar, hanya berjalan di Android, dan perlu diuji di HP. Aplikasi sejauh ini dijalankan di Windows, yang tidak punya GPS latar belakang. Usulan saya: selesaikan data bebek dan kopling dulu, lalu saya tulis rencana GPS terpisah untuk Anda setujui.
