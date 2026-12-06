# Sistem bahan bakar dan jenis rem per model dan tahun (2026-12-04)

Dipakai oleh `apps/api/src/motorcycles/model-specs.ts`. Nilai yang ada di tabel ini **dikunci**: API menerapkannya setiap kali motor disimpan, dan form aplikasi menampilkannya tanpa pilihan ("Sesuai data pabrikan"). Kolom bertanda **pilih** dibiarkan untuk pengguna, dengan alasan yang tampil di bawah pilihannya.

Aturan:
- Tahun peralihan (mis. karburator ke injeksi) dibiarkan **pilih**, karena di tahun itu stok model lama masih dijual dan didaftarkan.
- Rem yang tergantung tipe (CBS/ABS, velg jari-jari/racing, versi cakram/tromol pada bebek lama) dibiarkan **pilih**.
- Bila data tidak cukup pasti, dibiarkan **pilih**, bukan ditebak.
- Model di luar tabel tetap memakai perilaku lama (sistem bahan bakar dari data servis bila disebut).

Keyakinan: **T** = berita peluncuran/brosur resmi, **S** = satu sumber atau sumber tidak resmi (bengkel, katalog suku cadang), **P** = pengetahuan umum (mohon koreksi bila Anda punya data pasti).

## Matic

| Model | Bahan bakar | Rem depan | Rem belakang | Keyakinan | Catatan |
|---|---|---|---|---|---|
| Honda Beat | karburator s.d. 2011, **pilih** 2012, injeksi 2013+ | cakram | tromol | T | BeAT injeksi diluncurkan 11 Oktober 2012 |
| Honda BeAT Street | injeksi | cakram | tromol | P | |
| Honda Genio | injeksi | cakram | tromol | P | |
| Honda Vario 125 | injeksi | cakram | tromol | P | |
| Honda Vario 160 | injeksi | cakram | **pilih** | T | CBS tromol, ABS cakram |
| Honda Scoopy | karburator s.d. 2012, **pilih** 2013, injeksi 2014+ | cakram | tromol | T | Scoopy injeksi diluncurkan 6 Februari 2013 |
| Honda PCX 160 | injeksi | cakram | cakram | S | CBS, ABS dan RoadSync sama-sama cakram belakang |
| Honda ADV 160 | injeksi | cakram | cakram | T | Brosur AHM: wavy disc depan dan belakang |
| Honda Stylo 160 | injeksi | cakram | **pilih** | T | CBS tromol, ABS cakram |
| Yamaha Mio M3 | injeksi | cakram | tromol | P | |
| Yamaha Lexi LX 155 | injeksi | cakram | tromol | T | |
| Yamaha Nmax | injeksi | cakram | cakram | S | |
| Yamaha Aerox 155 | injeksi | cakram | tromol s.d. 2024, **pilih** 2025, cakram 2026+ | T | Aerox Alpha (Desember 2024) semua tipe cakram belakang |
| Yamaha Gear 125, Fazzio, Grand Filano | injeksi | cakram | tromol | P | |
| Suzuki Address FI, Nex II, Nex Crossover, Burgman Street 125EX | injeksi | cakram | tromol | P | |

## Bebek (tanpa kopling)

| Model | Bahan bakar | Rem depan | Rem belakang | Keyakinan | Catatan |
|---|---|---|---|---|---|
| Honda Supra X 125 | injeksi | **pilih** | tromol | S | Versi karburator ada di "Supra X (karburator)" |
| Honda Revo X | injeksi | cakram | tromol | P | |
| Honda Revo Fit, Revo (lama) | karburator s.d. 2013, **pilih** 2014, injeksi 2015+ | **pilih** | tromol | T | Revo injeksi diluncurkan 9 Januari 2014 |
| Honda Blade | karburator s.d. 2013, **pilih** 2014, injeksi 2015+ | **pilih** | tromol | T | Blade 125 FI diluncurkan 28 Maret 2014 |
| Honda Super Cub C125 | injeksi | cakram | tromol | S | Versi Indonesia tanpa ABS |
| Honda CT125 | injeksi | cakram | cakram | S | |
| Honda Supra, Supra Fit, Supra X (karburator), Kharisma, Grand, Astrea | karburator | **pilih** | tromol | P | Ada versi rem depan cakram dan tromol |
| Yamaha Jupiter Z1 | injeksi | cakram | tromol | S | |
| Yamaha Vega Force | injeksi | cakram | tromol | T | Satu tipe |
| Yamaha Jupiter Z, Vega R, Vega ZR, Crypton | karburator | **pilih** | tromol | P | |
| Suzuki Shogun 110 | karburator | **pilih** | tromol | P | |
| Suzuki Shogun 125 | karburator s.d. 2007, lalu **pilih** | **pilih** | tromol | S | Shogun 125 FI hadir 2008, versi karburator masih ada |
| Suzuki Smash | karburator s.d. 2016, **pilih** 2017, injeksi 2018+ | **pilih** | tromol | S | Smash 115 FI 2017 |
| Kawasaki Kaze, Blitz | karburator | **pilih** | tromol | P | |

## Kopling

| Model | Bahan bakar | Rem depan | Rem belakang | Keyakinan | Catatan |
|---|---|---|---|---|---|
| Honda CB150R, CB150X, CRF150L, CBR250RR, Supra GTR 150, Sonic 150R | injeksi | cakram | cakram | P | |
| Honda CBR150R | karburator s.d. 2010, **pilih** 2011, injeksi 2012+ | cakram | cakram | S | Injeksi masuk Indonesia 30 Juni 2011 |
| Honda Verza 150 | injeksi | cakram | tromol | P | |
| Honda Tiger | karburator | cakram | **pilih** | S | Velg jari-jari tromol, velg racing cakram |
| Honda MegaPro | karburator s.d. 2013, **pilih** 2014, injeksi 2015+ | cakram | tromol s.d. 2009, **pilih** 2010-2014, cakram 2015+ | T | New MegaPro 2010 cakram belakang (velg racing); MegaPro FI 27 Januari 2014, satu tipe |
| Honda GL Pro, GL Max | karburator | **pilih** | tromol | P | |
| Yamaha YZF-R15, MT-15, XSR 155, WR155R, YZF-R25, MT-25, MX King 150 | injeksi | cakram | cakram | P | |
| Yamaha V-Ixion | injeksi | cakram | tromol s.d. 2012, **pilih** 2013, cakram 2014+ | P | Vixion Lightning 2013 |
| Yamaha Vixion (lama) | injeksi | cakram | tromol | P | |
| Yamaha Scorpio Z | karburator | cakram | tromol | S | |
| Yamaha Byson | karburator s.d. 2014, **pilih** 2015, injeksi 2016+ | cakram | tromol | S | Byson FI 2015 |
| Yamaha Jupiter MX 135 | karburator | cakram | **pilih** | P | Data rem belakang per tipe belum pasti |
| Suzuki Satria F150, GSX-R150, GSX-S150 | injeksi | cakram | cakram | P | |
| Suzuki Thunder 125 | karburator | cakram | tromol | P | |
| Suzuki Satria F150 (karburator) | karburator | cakram | cakram | P | |
| Kawasaki Ninja 250 | karburator s.d. 2011, **pilih** 2012, injeksi 2013+ | cakram | cakram | S | Ninja 250 FI 2012 |
| Kawasaki KLX 150 | karburator s.d. 2025, lalu **pilih** | cakram | cakram | T | KLX150S/SM 2025 masih karburator |
| Kawasaki KLX 230 | injeksi | cakram | cakram | P | |
| Kawasaki W175 | karburator s.d. 2023, lalu **pilih** | cakram | tromol s.d. 2023, lalu **pilih** | T | W175L injeksi sejak 2024, versi karburator tetap dijual |
| Kawasaki Ninja 250 (karburator), D-Tracker 150 | karburator | cakram | cakram | P | |

## Sumber (diakses 2026-12-04)

- BeAT: [detikOto, Honda Luncurkan BeAT Injeksi](https://oto.detik.com/motor/d-2060018/honda-luncurkan-beat-injeksi-harga-mulai-rp-12-1-juta), [GridOto, sejarah BeAT](https://otomotifnet.gridoto.com/read/231906920/honda-beat-sudah-gonta-ganti-jenis-mesin-mulai-karburator-sampai-esp-apa-bedanya)
- Scoopy: [detikOto, Scoopy injeksi](https://oto.detik.com/motor/d-2162957/honda-optimistis-scoopy-injeksi-terjual-15-000-unit-bulan), [detikOto, Honda Hentikan Scoopy Model Lama](https://oto.detik.com/motor/d-2163177/honda-hentikan-scoopy-model-lama)
- Vario 160: [detikOto, perbedaan ABS dan CBS](https://oto.detik.com/motor/d-6561751/6-perbedaan-honda-vario-160-abs-dan-cbs-ternyata-bukan-cuma-rem)
- Stylo 160: [GridOto, dua varian Stylo 160](https://www.gridoto.com/read/224012127/dua-varian-honda-stylo-160-beda-rp-2-jutaan-mau-pilih-mana?page=all)
- PCX 160: [detikOto, beda 3 varian PCX 160](https://oto.detik.com/motor/d-7675473/ini-beda-3-varian-honda-pcx-160-terbaru-abs-cbs-dan-roadsync)
- ADV 160: [Brosur AHM](https://ik.imagekit.io/zlt25mb52fx/ahmcdn/uploads/download/fa-e-brosur-adv-1080x1920px-tr-low-11092025-031146.pdf), [GridOto, kaki-kaki ADV 160](https://www.gridoto.com/read/223373533/kupas-detail-kaki-kaki-honda-adv-160-lihat-bedanya-dengan-adv-150?page=all)
- Lexi LX 155: [detikOto, rem belakang Lexi 155 tromol](https://oto.detik.com/motor/d-7198420/kenapa-rem-belakang-yamaha-lexi-155-masih-tromol)
- Aerox: [detikOto, Aerox terbaru cakram belakang](https://oto.detik.com/motor/d-7699928/makin-safety-yamaha-aerox-terbaru-kini-dapat-rem-cakram-belakang), [detikOto, Aerox belum cakram belakang](https://oto.detik.com/motor/d-5238587/kenapa-yamaha-aerox-belum-pasang-rem-cakram-belakang)
- Nmax: [GridOto, harga cakram Nmax](https://www.gridoto.com/read/223501119/rp-300-ribu-masih-kembali-segini-harga-cakram-rem-yamaha-nmax)
- Revo, Blade: [detikOto, Revo injeksi resmi meluncur](https://oto.detik.com/motor/d-2462806/honda-revo-injeksi-resmi-meluncur), [detikOto, Honda Tuntaskan Misi Injeksi](https://oto.detik.com/motor/d-2540065/honda-tuntaskan-misi-injeksi)
- Super Cub C125: [Carmudi](https://www.carmudi.co.id/journal/honda-super-cub-c125-motor-legendaris-yang-tinggalkan-kesan-klasik/)
- CT125: [oto.com spesifikasi CT125](https://www.oto.com/motor-baru/honda/ct125/spesifikasi)
- Vega Force: [detikOto, spesifikasi Vega Force](https://oto.detik.com/motor/d-3010818/ini-spesifikasi-yamaha-vega-force)
- Jupiter Z1: [Autofun, spesifikasi Jupiter Z1](https://www.autofun.co.id/motor/yamaha/jupiter-z1/yamaha-jupiter-z1-standard/spesifikasi)
- Shogun, Smash: [GridOto, 7 tipe Shogun](https://www.gridoto.com/read/224224639/nostalgia-banget-inilah-7-tipe-suzuki-shogun-yang-pernah-ada-di-indonesia?page=all), [GridOto, perjalanan Smash](https://www.gridoto.com/read/224258929/versi-2005-paling-ikonik-inilah-perjalanan-suzuki-suzuki-smash-di-indonesia-dari-masa-ke-masa?page=all)
- CBR150R: [Autofun, CBR150R injeksi Thailand](https://www.autofun.co.id/berita-motor/honda-cbr150r-injeksi-versi-thailand-20112014-motornya-orang-kaya-lama-61008)
- Ninja 250: [detikOto, Ninja 250 vs CBR250R](https://oto.detik.com/motor/d-2022753/kawasaki-ninja-250-vs-honda-cbr250r)
- MegaPro: [detikOto, Honda Luncurkan MegaPro Injeksi](https://oto.detik.com/motor/d-2479329/honda-luncurkan-megapro-injeksi), [detikOto, MegaPro injeksi 1 tipe](https://oto.detik.com/motor/d-2479856/megapro-injeksi-punya-1-tipe-ini-alasan-honda), [detikOto, disk brake belakang New MegaPro](https://oto.detik.com/advertorial-news-box/d-1456145/dahsyatnya-disk-brake-belakang-new-megapro)
- Tiger: [detikOto, rem Tiger Revo](https://oto.detik.com/andriyanto/d-3161971/mengganti-rem-honda-tiger-revo-pakai-rem-cakram)
- Byson: [Autofun, Byson](https://www.autofun.co.id/berita-motor/sudah-terlupakan-padahal-yamaha-byson-punya-5-hal-menarik-buat-dibeli-29156)
- Scorpio Z: [GridOto, Scorpio Z disk brake belakang](https://otomotifnet.gridoto.com/read/231099979/yamaha-siapkan-scorpio-z-dengan-disk-brake-belakang)
- KLX 150: [detikOto, KLX150S/SM masih karburator](https://oto.detik.com/motor/d-7351705/kawasaki-rilis-klx150s-dan-klx150sm-terbaru-masih-pakai-karburator), [Tirto, KLX 150 2025](https://tirto.id/harga-motor-klx-150-terbaru-2025-dan-ketahui-spesifikasinya-g8Yz)
- W175: [detikOto, W175 injeksi](https://oto.detik.com/motor/d-6316858/kawasaki-w175-baru-meluncur-ada-indikator-bensin-mesinnya-sudah-injeksi), [Oto.com, W175 belum diperbarui](https://www.oto.com/berita-motor/karena-alasan-ini-kawasaki-indonesia-belum-mau-memperbarui-w175)
