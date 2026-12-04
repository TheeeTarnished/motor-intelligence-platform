# Tinjauan data aturan servis matic (v1, 2026-12-04)

Dikonversi dari `docs/sources/panduan-servis-motor-matic.md` ke `docs/data/matic-maintenance-v1.json`. **Belum diimpor.** Nilai interval disalin apa adanya dari sumber.

## Aturan (28)

| Tugas | Interval km | Interval waktu | Jenis |
|---|---|---|---|
| Ganti oli mesin | 2.000–4.000 km | 2–3 bln | Berjadwal |
| Cek busi | 4.000 km | – | Berjadwal |
| Cek kampas rem | 2.000–4.000 km | 2–3 bln | Berjadwal |
| Cek & setel kabel gas & rem | 2.000–4.000 km | 2–3 bln | Berjadwal |
| Servis servis pertama (kpb 1) | di 1.000 km | – | Sekali |
| Ganti oli gardan | 8.000–10.000 km | – | Berjadwal |
| Servis cvt | 8.000 km | – | Berjadwal |
| Ganti busi | 8.000–12.000 km | – | Berjadwal |
| Bersihkan throttle body & injektor | 8.000–10.000 km | – | Berjadwal |
| Bersihkan filter udara | 4.000–8.000 km | – | Catatan (tanpa jadwal) |
| Cek & setel celah klep | 8.000–12.000 km | – | Berjadwal |
| Ganti filter udara | 12.000–16.000 km | – | Berjadwal |
| Ganti kampas rem | 10.000–15.000 km | – | Berjadwal |
| Bersihkan saringan oli (kasa) | 12.000 km | – | Catatan (tanpa jadwal) |
| Ganti ban | 15.000–25.000 km | – | Berjadwal |
| Ganti v-belt | 20.000–25.000 km | – | Berjadwal |
| Ganti roller & slider | 20.000–25.000 km | – | Berjadwal |
| Ganti minyak rem | 20.000–24.000 km | 24 bln | Berjadwal |
| Ganti air radiator (coolant) (pendingin cair) | 20.000–24.000 km | 24 bln | Berjadwal |
| Ganti aki | – | 24–36 bln | Berjadwal |
| Ganti oli shock depan | 20.000–30.000 km | – | Berjadwal |
| Ganti kampas kopling ganda | 25.000–30.000 km | – | Berjadwal |
| Ganti per cvt & per kopling | 25.000–30.000 km | – | Berjadwal |
| Ganti bearing roda | 20.000–30.000 km | – | Berjadwal |
| Ganti mangkok kopling & pulley | – | – | Saat ada gejala |
| Ganti bearing komstir | – | – | Saat ada gejala |
| Ganti seal-seal (gardan, shock, kruk as) | – | – | Saat ada gejala |
| Ganti filter & pompa bensin | – | – | Saat ada gejala |

## Model yang dicakup (20)

| Merek | Model di aplikasi | Nama di sumber | Pendingin |
|---|---|---|---|
| Honda | Beat | BeAT | Udara |
| Honda | BeAT Street | BeAT Street | Udara |
| Honda | Scoopy | Scoopy | Udara |
| Honda | Genio | Genio | Udara |
| Honda | Vario 125 | Vario 125 | Cair |
| Honda | Vario 160 | Vario 160 | Cair |
| Honda | Stylo 160 | Stylo 160 | Cair |
| Honda | PCX 160 | PCX 160 | Cair |
| Honda | ADV 160 | ADV 160 | Cair |
| Yamaha | Nmax | NMAX 155 (termasuk NMAX Turbo) | Cair |
| Yamaha | Aerox 155 | Aerox 155 | Cair |
| Yamaha | Lexi LX 155 | Lexi LX 155 | Cair |
| Yamaha | Fazzio | Fazzio | Udara |
| Yamaha | Grand Filano | Grand Filano | Udara |
| Yamaha | Gear 125 | Gear 125 | Udara |
| Yamaha | Mio M3 | Mio M3 | Udara |
| Suzuki | Address FI | Address | Udara |
| Suzuki | Nex II | Nex II | Udara |
| Suzuki | Nex Crossover | Nex Crossover | Udara |
| Suzuki | Burgman Street 125EX | Burgman Street 125EX | Udara |

Tidak dicakup (jadwal "belum dapat dihitung"): Yamaha Xmax Connected (XMAX 250, di luar 110–160cc), Mio Z, Fino 125, Soul GT, Kawasaki J125/J300.

## Cek mandiri mingguan (dari Tingkat 0)

- **Tekanan ban**: Ikuti stiker di bodi motor (umumnya depan +-29 psi, belakang +-33 psi).
- **Fungsi rem**: Tuas rem tidak terlalu dalam, pengereman pakem.
- **Lampu dan klakson**: Lampu depan, lampu rem, sein, klakson menyala.
- **Level oli mesin**: Cek dengan stik oli (dipstick).
- **Kebocoran**: Rembesan oli di bawah mesin atau gardan.

## Hal yang saya putuskan saat konversi (mohon dicek)

- Interval tunggal di sumber ("tiap 4.000 km", "±8.000 km", "sekitar 12.000 km") disimpan dengan batas bawah = batas atas.
- "Tiap servis" (cek kampas rem, setel kabel) memakai interval ganti oli mesin, 2.000–4.000 km / 2–3 bulan (keputusan G).
- Bersihkan filter udara dan saringan oli: catatan tanpa jadwal karena tergantung tipe (keputusan F). Busi iridium tidak dijadwalkan.
- "Oli gardan tiap 2–3 kali ganti oli mesin" memakai angka km dari sumber (8.000–10.000 km).
- Bearing roda dijadwalkan 20.000–30.000 km (sumber: "atau saat bunyi").
- 8 komponen lama tetap memakai nama dan kodenya (mis. "Sistem rem") supaya riwayat dan AI Diagnostic tidak rusak; 17 komponen baru ditambahkan.
- Empat model baru masuk katalog: BeAT Street, Genio, Fazzio, Grand Filano (keputusan E).
