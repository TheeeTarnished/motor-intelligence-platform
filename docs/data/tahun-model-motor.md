# Tahun jual model motor (2026-12-04)

Dipakai oleh `mobile_app/lib/data/motor_catalog.dart` (`modelYears`). Pilihan tahun produksi di form motor dibatasi ke tahun-tahun ini.

Aturan:
- **Dari** = tahun pertama model dijual di Indonesia.
- **Sampai** = tahun terakhir produksi (kosong = masih dijual). Aplikasi menerima satu tahun setelahnya karena stok sisa biasanya baru terjual dan terdaftar tahun berikutnya.
- Model yang masih dijual boleh sampai tahun berjalan + 1 (model year baru biasanya keluar akhir tahun).
- Bila sumber berbeda pendapat, dipakai tahun paling awal yang disebut (lebih longgar), supaya motor asli tidak ditolak.

Keyakinan: **T** = tanggal peluncuran dikonfirmasi berita/situs resmi, **S** = sumber berbeda atau hanya satu sumber, **P** = perkiraan dari pengetahuan umum (perlu dicek bila Anda punya data lebih pasti).

| Merek | Model | Dari | Sampai | Keyakinan | Catatan |
|---|---|---|---|---|---|
| Honda | Beat | 2008 | – | T | Dijual sejak 6 Juni 2008 |
| Honda | BeAT Street | 2016 | – | S | BeAT Street eSP 2016; generasi baru 2020 |
| Honda | Genio | 2019 | – | P | |
| Honda | Vario 125 | 2012 | – | P | |
| Honda | Vario 160 | 2022 | – | P | |
| Honda | Scoopy | 2010 | – | P | |
| Honda | PCX 160 | 2021 | – | P | |
| Honda | ADV 160 | 2022 | – | P | |
| Honda | Stylo 160 | 2024 | – | P | |
| Yamaha | Mio M3 | 2014 | – | T | Desember 2014 (Yamaha global) |
| Yamaha | Lexi LX 155 | 2024 | – | T | 12 Januari 2024 |
| Yamaha | Nmax | 2015 | – | P | |
| Yamaha | Aerox 155 | 2016 | – | S | Diperkenalkan IMOS Nov 2016, dijual awal 2017 |
| Yamaha | Gear 125 | 2020 | – | P | |
| Yamaha | Fazzio | 2022 | – | S | "Hadir sejak awal tahun lalu" (berita Jan 2023) |
| Yamaha | Grand Filano | 2023 | – | T | 17 Januari 2023 |
| Suzuki | Address FI | 2014 | – | T | |
| Suzuki | Nex II | 2018 | – | T | IIMS April 2018, dijual Mei 2018 |
| Suzuki | Nex Crossover | 2020 | – | T | 19 November 2020 |
| Suzuki | Burgman Street 125EX | 2023 | – | T | IMOS 25 Oktober 2023 |
| Honda | Supra X 125 | 2005 | – | S | PGM-FI 2005 (sebagian sumber 2006) |
| Honda | Revo X | 2017 | – | T | Oktober 2017 |
| Honda | Revo Fit | 2010 | – | S | Varian keluarga Revo generasi 2 (110 cc, 2010) |
| Honda | Super Cub C125 | 2018 | – | P | |
| Honda | CT125 | 2020 | – | T | 19 Agustus 2020 |
| Honda | Supra | 1997 | 2001 | T | Astrea Supra generasi pertama |
| Honda | Supra Fit | 2003 | 2010 | S | Dihentikan Jan 2009, Fit X sampai ±2010 |
| Honda | Supra X (karburator) | 2001 | 2013 | S | Supra X 2001; Supra X 125 karburator |
| Honda | Kharisma | 2002 | 2006 | S | 2002/2003; Karisma X sampai ±2006 |
| Honda | Grand | 1991 | 2002 | S | Astrea Grand |
| Honda | Astrea | 1980 | 2002 | P | Keluarga Astrea (Star, Prima, Legenda) |
| Honda | Blade | 2008 | 2018 | T | Produksi berhenti akhir 2018 |
| Honda | Revo (lama) | 2007 | 2016 | S | Revo 2007, Absolute Revo 2009 |
| Yamaha | Jupiter Z1 | 2012 | – | P | |
| Yamaha | Vega Force | 2015 | – | S | Penerus Vega RR |
| Yamaha | Jupiter Z | 2003 | 2013 | S | Jupiter 2000, Z 2003, generasi 3 2009 |
| Yamaha | Vega R | 2003 | 2010 | S | Berhenti 2009 |
| Yamaha | Vega ZR | 2010 | 2015 | T | Ganti nama Vega RR 2013 |
| Yamaha | Crypton | 1997 | 1999 | T | |
| Suzuki | Shogun 110 | 1996 | 2004 | S | |
| Suzuki | Shogun 125 | 2004 | 2016 | S | Produksi berhenti 2014, penjualan 2016 |
| Suzuki | Smash | 2002 | 2018 | S | 2002/2003; Smash 115 FI terakhir 2017 |
| Kawasaki | Kaze | 1995 | 2005 | T | Maret 1995 |
| Kawasaki | Blitz | 1997 | 2010 | P | Masih diproduksi 2009 |
| Honda | CB150R | 2012 | – | P | |
| Honda | CBR150R | 2002 | – | S | CBU Thailand via importir umum sejak 2002 |
| Honda | Verza 150 | 2013 | – | P | |
| Honda | CB150X | 2021 | – | P | |
| Honda | CRF150L | 2017 | – | P | |
| Honda | CBR250RR | 2016 | – | P | |
| Honda | Supra GTR 150 | 2016 | – | P | |
| Honda | Tiger | 1993 | 2014 | S | Berhenti 2013/2014 |
| Honda | MegaPro | 1999 | 2018 | S | Berhenti 2014 atau ±2018 |
| Honda | GL Pro | 1985 | 1999 | S | |
| Honda | GL Max | 1985 | 2003 | P | |
| Honda | Sonic 150R | 2015 | – | P | |
| Yamaha | YZF-R15 | 2014 | – | P | |
| Yamaha | MT-15 | 2019 | – | T | |
| Yamaha | V-Ixion | 2007 | – | P | |
| Yamaha | XSR 155 | 2019 | – | P | |
| Yamaha | WR155R | 2019 | – | T | Desember 2019 |
| Yamaha | YZF-R25 | 2014 | – | P | |
| Yamaha | MT-25 | 2015 | – | P | |
| Yamaha | MX King 150 | 2015 | – | T | 12 Maret 2015 |
| Yamaha | Scorpio Z | 2005 | 2015 | S | Berhenti 2014/2015 |
| Yamaha | Byson | 2010 | 2019 | S | Byson FI masih dijual pertengahan 2018 |
| Yamaha | Vixion (lama) | 2007 | 2012 | P | |
| Yamaha | Jupiter MX 135 | 2005 | 2015 | P | |
| Suzuki | Satria F150 | 2016 | – | P | Versi injeksi |
| Suzuki | GSX-R150 | 2017 | – | P | |
| Suzuki | GSX-S150 | 2017 | – | P | |
| Suzuki | Thunder 125 | 2004 | 2015 | S | |
| Suzuki | Satria F150 (karburator) | 2004 | 2016 | P | |
| Kawasaki | Ninja 250 | 2008 | – | P | Ninja 250R 2008 |
| Kawasaki | KLX 150 | 2009 | – | P | |
| Kawasaki | KLX 230 | 2019 | – | P | |
| Kawasaki | W175 | 2017 | – | P | |
| Kawasaki | Ninja 250 (karburator) | 2008 | 2013 | P | |
| Kawasaki | D-Tracker 150 | 2009 | 2023 | S | Digantikan KLX150SM (model 2024) |

Sumber utama: berita peluncuran di detikOto, GridOto/Otomotifnet, Kumparan, Autofun, Oto.com, Liputan6, CNN Indonesia, Moladin, dan situs global Yamaha Motor (diakses 2026-12-04).
