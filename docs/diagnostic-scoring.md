# Bobot skor pemeriksaan awal

> Status: **disetujui pemilik proyek 2026-12-01** ("lanjutkan" atas usulan: provider Claude, nilai terendah, batas 70/30, tabel bobot di bawah). Dipakai oleh `apps/api/src/diagnostic/scoring.ts` (`scoring-v1`). Ubah tabel ini dan kode bersamaan.
> Hasil pemeriksaan adalah **pemeriksaan awal berdasar jawaban pengguna, bukan diagnosis mekanik**.

## Cara hitung yang diusulkan

- Setiap pilihan jawaban punya bobot gejala: **0 = normal**, **1 = ringan**, **2 = sedang**, **3 = berat**.
- Jawaban bertanda **–** (misalnya "Tidak tahu", "Tidak ingat", "Belum diperiksa") **tidak dihitung**. Jawaban itu menurunkan tanda "kecukupan data".
- **Skor gejala** = 100 − (jumlah bobot ÷ (3 × jumlah jawaban yang dihitung)) × 100.
- **Skor servis** = kondisi % dari jadwal bersumber (catatan servis terakhir + interval manual). Jika tidak ada, tidak dipakai.
- **Persentase akhir** = keputusan B (usulan: nilai terendah dari skor gejala dan skor servis).
- **Putusan** = keputusan C (usulan: ≥70 Masih bagus · 30–69 Masih bisa dipakai, layak diganti · <30 Harus diganti/diperiksa).
- Aturan keselamatan yang sudah ada (rem blong, ban benjol/kempis, overheat) **selalu** memaksa putusan "Harus diperiksa segera".
- Pertanyaan "kapan terakhir..." diabaikan jika ada catatan servis komponen itu (catatan servis lebih dipercaya).
- Pertanyaan lanjutan dari LLM: LLM wajib memberi bobot 0–3 pada setiap pilihan jawaban. Backend memvalidasi dan menyimpannya.

## Tabel bobot (usulan)

Format: `Pilihan = bobot`

### Sistem rem
1. Rasa tuas rem: Normal = 0 · Terlalu dalam = 2 · Terlalu keras = 2 · Lembek = 3
2. Pengereman kurang pakem: Tidak = 0 · Kadang-kadang = 2 · Ya = 3
3. Bunyi saat rem: Tidak ada = 0 · Berdecit = 1 · Bergesekan = 3 · Bunyi lainnya = 1
4. Bergetar saat rem: Tidak = 0 · Kadang-kadang = 1 · Ya = 2
5. Terakhir diperiksa/kampas diganti: < 1 bulan = 0 · 1–6 bulan = 1 · > 6 bulan = 2 · Tidak ingat = –

### Oli mesin
1. Terakhir ganti oli: < 1 bulan = 0 · 1–3 bulan = 1 · > 3 bulan = 2 · Tidak ingat = –
2. Km sejak ganti oli: angka bebas → tidak diberi bobot langsung (dibandingkan dengan interval manual jika ada) · Tidak tahu = –
3. Volume oli berkurang: Tidak = 0 · Ya = 3 · Belum pernah diperiksa = –
4. Mesin lebih kasar: Tidak = 0 · Kadang-kadang = 1 · Ya = 2
5. Mesin lebih berisik: Tidak = 0 · Kadang-kadang = 1 · Ya = 2

### Aki
1. Sulit starter elektrik: Tidak = 0 · Kadang-kadang = 2 · Ya = 3
2. Lampu utama redup: Tidak = 0 · Ya = 2 · Tidak tahu = –
3. Klakson lemah: Tidak = 0 · Ya = 2 · Tidak tahu = –
4. Panel indikator mati/berkedip: Tidak = 0 · Kadang-kadang = 1 · Ya = 2
5. Terakhir ganti aki: < 6 bulan = 0 · 6–12 bulan = 0 · > 1 tahun = 1 · Tidak ingat = –

### Ban
1. Permukaan ban: Normal = 0 · Mulai gundul = 2 · Retak = 3 · Benjol = 3 (juga memicu aturan keselamatan)
2. Tekanan terasa berkurang: Tidak = 0 · Ya = 2 · Tidak tahu = –
3. Pernah bocor: Tidak = 0 · Ya = 1
4. Kurang stabil: Tidak = 0 · Kadang-kadang = 1 · Ya = 3
5. Terakhir diperiksa: < 1 minggu = 0 · 1–4 minggu = 0 · > 1 bulan = 1 · Tidak ingat = –

### Rantai dan gear
1. Rantai kendur: Tidak = 0 · Ya = 2 · Tidak tahu = –
2. Berisik di area rantai: Tidak = 0 · Kadang-kadang = 1 · Ya = 2
3. Rantai tersendat: Tidak = 0 · Ya = 3 · Tidak tahu = –
4. Gigi gear aus/tidak rata: Tidak = 0 · Ya = 3 · Belum diperiksa = –
5. Terakhir dibersihkan/dilumasi: < 1 minggu = 0 · 1–4 minggu = 1 · > 1 bulan = 2 · Tidak ingat = –

### Busi
1. Sulit dinyalakan: Tidak = 0 · Kadang-kadang = 1 · Ya = 2
2. Mati sendiri saat langsam: Tidak = 0 · Kadang-kadang = 1 · Ya = 2
3. Tarikan lebih lemah: Tidak = 0 · Kadang-kadang = 1 · Ya = 2
4. Tersendat saat akselerasi: Tidak = 0 · Kadang-kadang = 1 · Ya = 2
5. Terakhir diperiksa/diganti: < 6 bulan = 0 · 6–12 bulan = 1 · > 1 tahun = 2 · Tidak ingat = –

### Filter udara
1. Terakhir dibersihkan/diganti: < 1 bulan = 0 · 1–3 bulan = 1 · > 3 bulan = 2 · Tidak ingat = –
2. Sering di jalan berdebu: Jarang = 0 · Kadang-kadang = 1 · Sering = 2
3. Tarikan lebih berat: Tidak = 0 · Kadang-kadang = 1 · Ya = 2
4. Lebih boros: Tidak = 0 · Ya = 2 · Tidak tahu = –
5. Pernah diperiksa langsung: Ya, bersih = 0 · Ya, kotor = 3 · Belum pernah diperiksa = –

### Sistem pendingin
1. Indikator suhu panas berlebih: Tidak = 0 · Ya = 3 (juga memicu aturan keselamatan) · Tidak tahu = –
2. Mesin lebih panas: Tidak = 0 · Kadang-kadang = 1 · Ya = 2
3. Cairan pendingin menetes: Tidak = 0 · Ya = 3 · Tidak tahu = –
4. Volume cairan berkurang: Tidak = 0 · Ya = 2 · Belum pernah diperiksa = –
5. Terakhir diperiksa/diganti: < 6 bulan = 0 · 6–12 bulan = 1 · > 1 tahun = 2 · Tidak ingat = –

## Keputusan

- A. Provider LLM: Claude (Anthropic). Model default `claude-opus-5-5`, bisa diganti lewat `LLM_MODEL` (misalnya `claude-haiku-5-5` yang lebih murah).
- B. Penggabungan: nilai terendah dari skor gejala dan skor servis.
- C. Batas putusan: ≥70 Masih bagus · 30–69 Masih bisa dipakai, layak diganti · <30 Harus diganti/diperiksa.
- Kecukupan data: minimal 3 jawaban yang dinilai, atau ada skor servis bersumber.
- Masih terbuka: kebijakan retensi data sesi/jawaban/hasil diagnosis.
