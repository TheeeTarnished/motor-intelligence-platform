# Keausan dari pola berkendara (keputusan A, 2026-12-11)

Persen "sisa interval servis" turun bukan hanya karena km dan waktu. Km yang ditempuh saat **macet**, di **tanjakan**, atau di **turunan** dihitung lebih berat, tetapi hanya untuk komponen yang memang lebih cepat aus pada kondisi itu. Kode ada di `apps/api/src/schedule/riding-wear.ts`, dan tesnya di `riding-wear.spec.ts`.

## Aturan

- **Km lancar** dihitung ×1 untuk semua komponen.
- **Km saat macet** mendapat bobot penuh. **Km saat padat** mendapat setengah bobot. Label macet/padat/lancar per perjalanan berasal dari `trafficLevel` (lihat bagian lalu lintas di README).
- **Meter tanjakan dan turunan** (kemiringan ≥ 5%) mendapat bobot penuh, hanya untuk komponen yang terkena.
- **Bobot terbesar tidak ditebak.** Nilainya adalah interval normal ÷ interval pemakaian berat dari sumber servis, yaitu `intervalKmMax / intervalKm`. Contoh kampas rem 10.000–15.000 km: satu km macet dihitung paling banyak ×1,5. Komponen tanpa rentang (misalnya 8.000–8.000) tidak mendapat tambahan.
- **Satu km tidak pernah dihitung lebih dari batas itu**, walaupun macet dan tanjakan terjadi bersamaan.
- **Profil pemakaian berat** (`heavy_traffic`) sudah memakai batas bawah interval, jadi tidak ditambah lagi agar tidak dihitung dua kali.
- **Hanya perjalanan GPS** yang punya data jalan, dan hanya yang terjadi setelah servis terakhir komponen itu. Km lain dihitung ×1.
- **Odometer tidak diubah.** Tambahan km hanya dipakai untuk menghitung jadwal komponen dan ditampilkan sebagai "Termasuk +X km keausan karena …".

## Komponen per kondisi

| Kondisi | Komponen (kode) | Alasan singkat |
| --- | --- | --- |
| Macet / stop-and-go | `brakes`, `front-brake-pad`, `rear-brake-pad` | Rem sering dipakai. Pada matic tidak ada engine brake. |
| | `clutch`, `cvt`, `v-belt`, `cvt-roller-slider`, `cvt-clutch-shoe` | Sering setengah kopling atau gas-rem, sehingga panas dan gesekan bertambah. |
| | `engine-oil` | Mesin panas di kecepatan rendah. Manual menyebut servis lebih sering untuk pemakaian berat. |
| Tanjakan | `clutch`, `cvt`, `v-belt`, `cvt-roller-slider`, `cvt-clutch-shoe`, `chain-gears`, `engine-oil` | Beban tarik berat. |
| Turunan | `brakes`, `front-brake-pad`, `rear-brake-pad` | Rem menahan laju terus-menerus. |
| Jalan lancar | semua ×1 | Ban paling aus di jalan cepat, tetapi itu sudah tercakup oleh km biasa. |

## Sumber

Tidak ada penelitian yang memberi angka pasti, misalnya "macet membuat kampas X% lebih cepat habis". Karena itu bobot dibatasi oleh rentang interval dari sumber servis yang sudah dipakai, yaitu `docs/sources/panduan-servis-motor-matic.md` dan `panduan-servis-motor-kopling.md`, yang berbunyi "pemakaian berat: ambil batas bawah". Daftar komponen per kondisi berasal dari:

- detikOto, kampas rem cepat habis karena jalan menurun: https://oto.detik.com/modifikasi-motor/d-4112344/kampas-rem-motor-cepat-habis-mungkin-ini-penyebabnya
- GridOto, kampas rem matic cepat habis karena tidak ada engine brake: https://www.gridoto.com/read/224282957/kebiasaan-sepele-pemilik-ini-bikin-kampas-rem-motor-matic-cepat-habis?page=all
- GridOto, kampas ganda dan V-belt cepat aus karena macet dan tanjakan: https://www.gridoto.com/amp/222811561/dua-hal-ini-bisa-bikin-kampas-ganda-motor-matic-cepat-habis?page=all
- SlashGear, kopling aus karena stop-and-go: https://www.slashgear.com/1945695/how-long-does-a-motorcycle-clutch-last
- Harley-Davidson, rantai dan gir aus karena beban berat dan akselerasi: https://www.harley-davidson.com/us/en/content/expert-advice/motorcycle-chain-sprocket-maintenance-tips.html
- Manual Indian/Polaris, oli dan kampas rem diservis lebih sering untuk pemakaian berat: https://publications.polaris.com/owner/owners-manuals/0000780395.xml/$/0000729383

## Peran AI

AI tidak mengubah persen. Pola berkendara 30 hari dikirim ke AI sebagai latar belakang (`riding` di `AiQuestionRequest`, prompt `claude-diagnostic-v3`), yang isinya:

- persen waktu lancar, padat, dan macet;
- jumlah berhenti sebentar per 10 km;
- km tanjakan dan turunan;
- km per hari;
- tambahan km untuk komponen yang diperiksa.

AI hanya memakainya untuk memilih pertanyaan lanjutan dan menjelaskan kemungkinan penyebab. Pola yang sama disimpan bersama hasil (`DiagnosticResult.ridingContextJson`) dan ditampilkan di layar hasil. Pola hanya dipakai bila ada minimal 3 perjalanan yang punya data jalan.
