MOTOR INTELLIGENCE PLATFORM

# Product Requirements Document (PRD)

Dokumen kebutuhan produk

Versi 1.0 | 25 November 2026

Disusun berdasarkan keputusan proyek yang telah dibahas. Detail yang belum disepakati ditandai sebagai usulan.

# Riwayat Dokumen

| Versi | Tanggal | Deskripsi |

| --- | --- | --- |

| 1.0 | 25 November 2026 | Penyusunan berdasarkan keputusan dan revisi terbaru. |



# 1. Ringkasan Produk

Motor Intelligence Platform adalah sistem informasi perawatan sepeda motor yang berfokus pada aplikasi mobile. Sistem membantu pemilik motor mengelola data kendaraan, odometer, komponen, riwayat perawatan, jadwal pemeliharaan, dan pengingat. Sistem juga menyediakan AI Diagnostic Assistant yang melakukan wawancara teks untuk mengumpulkan gejala dari pengguna, kemudian menggunakan Large Language Model (LLM) untuk menyusun analisis kemungkinan gejala dan rekomendasi tindakan. Aplikasi mobile menjadi produk utama. Web hanya menyediakan registrasi dan login, tanpa dashboard admin.

# 2. Tujuan Produk

- Membantu pengguna menyimpan informasi sepeda motor yang dimiliki.

- Mencatat odometer, riwayat pemeriksaan, perawatan, dan penggantian komponen.

- Mengingatkan jadwal pemeliharaan berdasarkan pedoman kendaraan yang sesuai.

- Menyediakan pemeriksaan awal berbasis percakapan untuk mengidentifikasi kemungkinan gejala masalah komponen.

- Menyimpan hasil pemeriksaan AI agar pengguna dapat meninjau riwayat rekomendasi.

# 3. Pengguna dan Peran

| Peran | Kebutuhan |

| --- | --- |

| Pemilik motor/pengguna | Membuat akun, mengelola motor, mencatat perawatan, menerima pengingat, dan menggunakan AI Diagnostic Assistant. |

| Administrator operasional | Tidak memiliki web dashboard dalam MVP; kebutuhan operasional ditangani melalui prosedur internal yang aman. |



# 4. Ruang Lingkup

## 4.1 Termasuk MVP

- Web Next.js sederhana untuk registrasi dan login menggunakan email dan kata sandi.

- Aplikasi mobile Flutter sebagai antarmuka utama.

- Autentikasi tanpa OTP dan tanpa verifikasi email berbasis OTP.

- Profil pengguna, manajemen motor, odometer, komponen, dan riwayat perawatan.

- Jadwal pemeliharaan berbasis aturan/interval dari pedoman kendaraan.

- Pengingat perawatan di dalam aplikasi; kanal tambahan belum ditetapkan.

- AI Diagnostic Assistant berbasis input manual dan percakapan teks.

- Delapan komponen: sistem rem, oli mesin, aki, ban, rantai dan gear, busi, filter udara, sistem pendingin.

- Pertanyaan dasar tetap dan pertanyaan lanjutan dinamis dari LLM.

- Penyimpanan sesi, pertanyaan, jawaban, dan hasil analisis.

## 4.2 Tidak Termasuk MVP

- Web dashboard admin, web pengelolaan motor, web laporan, dan web analitik.

- Analisis foto/computer vision.

- Model machine learning prediktif yang dilatih sendiri.

- Diagnosis mekanis yang memastikan kerusakan tanpa pemeriksaan fisik.

- OTP untuk registrasi atau login.

- Aplikasi native terpisah selain Flutter.

# 5. Platform dan Tanggung Jawab

| Kanal | Fungsi | Batasan |

| --- | --- | --- |

| Web (Next.js + TypeScript) | Registrasi dan login. | Tidak menyediakan fitur pengelolaan kendaraan atau dashboard. |

| Mobile (Flutter) | Seluruh fitur utama pengguna. | Fokus utama desain dan pengembangan. |

| Backend (NestJS) | REST API, autentikasi, logika bisnis, kontrol akses, sesi AI. | Tidak menyediakan dashboard web admin. |



# 6. Kebutuhan Fungsional

| ID | Kebutuhan |

| --- | --- |

| FR-01 | Pengguna dapat membuat akun melalui web dengan email dan kata sandi. |

| FR-02 | Pengguna dapat login melalui web dan mobile menggunakan akun yang sama; tidak ada OTP. |

| FR-03 | Sistem mengelola sesi autentikasi, refresh, dan logout secara aman. |

| FR-04 | Pengguna dapat melihat dan memperbarui profil. |

| FR-05 | Pengguna dapat menambah, melihat, mengubah, dan menghapus motor miliknya. |

| FR-06 | Pengguna dapat mencatat dan memperbarui odometer. |

| FR-07 | Pengguna dapat melihat dan mengelola komponen yang relevan dengan tipe motor. |

| FR-08 | Pengguna dapat mencatat pemeriksaan, perawatan, dan penggantian komponen. |

| FR-09 | Sistem menghitung jadwal pemeliharaan berdasarkan aturan yang sesuai dengan spesifikasi motor. |

| FR-10 | Sistem menampilkan pengingat jadwal pemeliharaan di aplikasi. |

| FR-11 | Pengguna dapat memulai sesi diagnosis dengan memilih motor dan komponen. |

| FR-12 | Sistem menampilkan pertanyaan dasar yang telah disusun untuk komponen terpilih. |

| FR-13 | LLM menghasilkan pertanyaan lanjutan berdasarkan jawaban; batas awal maksimal lima pertanyaan tambahan. |

| FR-14 | LLM menyusun kemungkinan gejala, bukti jawaban, prioritas, keterbatasan data, dan rekomendasi. |

| FR-15 | Sistem menampilkan peringatan keselamatan segera ketika jawaban menunjukkan kondisi berbahaya. |

| FR-16 | Pengguna dapat melihat riwayat sesi dan hasil analisis. |

| FR-17 | Hasil AI tidak otomatis mencatat penggantian; pengguna mencatat tindakan setelah benar-benar dilakukan. |



# 7. AI Diagnostic Assistant

## 7.1 Pendekatan

Fitur menggunakan pola Hybrid Interview. Pertanyaan dasar ditentukan sistem dan konsisten untuk setiap komponen. LLM menentukan pertanyaan lanjutan berdasarkan jawaban pengguna. LLM bertindak sebagai asisten pemeriksaan awal berbasis gejala, bukan mekanik yang memastikan diagnosis.

## 7.2 Delapan Komponen dan Fokus Pertanyaan

| Komponen | Fokus pertanyaan dasar |

| --- | --- |

| Sistem rem | Respons tuas, daya pengereman, suara, getaran, riwayat pemeriksaan/penggantian. |

| Oli mesin | Waktu dan kilometer penggantian, indikasi volume berkurang, karakter dan suara mesin. |

| Aki | Kesulitan starter, lampu redup, klakson lemah, panel indikator, usia aki. |

| Ban | Kondisi permukaan, tekanan, kebocoran, kestabilan, riwayat pemeriksaan. |

| Rantai dan gear | Kekenduran, suara, gerakan tersendat, kondisi gigi gear, pelumasan. |

| Busi | Kesulitan starter, mesin mati saat langsam, tarikan, tersendat, riwayat busi. |

| Filter udara | Riwayat pembersihan, paparan debu, tarikan, konsumsi bahan bakar, pemeriksaan. |

| Sistem pendingin | Indikator suhu, panas berlebih, kebocoran, volume coolant, riwayat pemeriksaan. |



Rancangan awal terdiri dari lima pertanyaan dasar per komponen, total 40 pertanyaan. Pertanyaan harus difilter berdasarkan spesifikasi motor. Pemeriksaan rantai/gear hanya untuk motor yang relevan; pertanyaan coolant hanya untuk motor dengan pendingin cairan.

## 7.3 Aturan Wawancara

- Pertanyaan dasar disajikan secara konsisten dan satu per satu.

- LLM memilih pertanyaan tambahan untuk memperjelas gejala atau melengkapi informasi.

- Batas awal pertanyaan tambahan adalah lima; angka ini dievaluasi melalui pengujian.

- Pertanyaan yang sama tidak boleh diulang.

- Jawaban dapat berupa pilihan terstruktur atau keterangan bebas.

- LLM boleh menyatakan data belum cukup dan tidak boleh memaksakan kesimpulan.

- Indikasi bahaya harus memicu peringatan segera, tanpa menunggu wawancara selesai.

- Bahasa harus sederhana dan tidak menggiring pengguna ke diagnosis tertentu.

## 7.4 Keluaran Analisis

| Elemen | Deskripsi |

| --- | --- |

| Kemungkinan gejala | Satu atau lebih kemungkinan berdasarkan jawaban. |

| Bukti pendukung | Jawaban yang menjadi dasar setiap kemungkinan. |

| Prioritas | Tingkat urgensi tindakan, bukan kepastian kerusakan. |

| Rekomendasi | Pemeriksaan lanjutan, tindakan perawatan, atau konsultasi mekanik. |

| Kecukupan data | Penanda apakah informasi memadai untuk analisis awal. |

| Peringatan keselamatan | Instruksi jika ditemukan gejala berisiko. |

| Keterbatasan | Penjelasan bahwa analisis berdasarkan laporan pengguna, bukan pemeriksaan fisik. |



# 8. Kebutuhan Nonfungsional

| Kategori | Kebutuhan |

| --- | --- |

| Keamanan | Password di-hash; API key dan secret hanya di server. |

| Privasi | Pengguna hanya dapat mengakses data miliknya; backend memeriksa kepemilikan resource. |

| Keandalan AI | Keluaran LLM divalidasi dengan schema; kegagalan provider tidak merusak sesi. |

| Kegunaan | Bahasa Indonesia sederhana, antarmuka mobile mudah dipahami. |

| Responsivitas | Loading, error, dan retry tersedia untuk proses API/LLM. |

| Audit | Simpan waktu, input, jawaban, hasil, provider/model, dan versi prompt yang relevan. |

| Keselamatan | LLM tidak boleh menyatakan diagnosis pasti atau menggantikan mekanik. |



# 9. Aturan Bisnis

- Data motor dan riwayat terikat pada pemilik akun.

- Jadwal pemeliharaan dihitung oleh rule engine terpisah dari LLM.

- Interval harus mengikuti pedoman sesuai merek, model, tahun, dan varian; jangan menerapkan satu angka untuk semua motor.

- LLM hanya memberi analisis berdasarkan data dan konteks teknis yang tersedia.

- Hasil diagnosis tidak otomatis menjadi catatan penggantian.

- Untuk rem, ban, dan gejala keselamatan, sistem mengutamakan peringatan dan pemeriksaan langsung.

# 10. Keputusan Terbuka dan Asumsi

| Topik | Status |

| --- | --- |

| Provider/model LLM | Belum ditetapkan. |

| Sumber manual pabrikan | Perlu dikurasi dan ditautkan ke model/varian motor. |

| Jumlah pertanyaan dasar | Lima per komponen sebagai rancangan awal. |

| Pertanyaan lanjutan | Maksimal lima sebagai batas awal. |

| Lupa kata sandi | Tautan pemulihan email merupakan rekomendasi, belum dirinci final. |

| Pengingat | Fitur disepakati; kanal dan jadwal rinci perlu ditetapkan. |

| Admin internal | Tidak ada web dashboard; prosedur operasional perlu dirancang terpisah. |



# 11. Kriteria Penerimaan

- Akun yang dibuat melalui web dapat digunakan untuk login mobile.

- Tidak terdapat alur OTP.

- Pengguna dapat mengelola motor, odometer, dan riwayat perawatan.

- Jadwal dihitung dari aturan yang memiliki sumber sesuai kendaraan.

- Delapan kategori komponen difilter sesuai kompatibilitas motor.

- Sesi diagnosis menjalankan pertanyaan dasar dan pertanyaan dinamis.

- Keluaran LLM terstruktur dan lolos validasi backend.

- Peringatan keselamatan muncul untuk gejala berbahaya.

- Riwayat wawancara dan hasil dapat dibuka kembali.

- Hasil AI tidak otomatis mencatat penggantian komponen.

# 12. Tahapan Implementasi

1. Finalisasi data kendaraan dan sumber pedoman pemeliharaan.

1. Finalisasi UX mobile dan web autentikasi.

1. Bangun database, autentikasi, dan backend API.

1. Bangun fitur motor, odometer, komponen, riwayat, jadwal, dan pengingat.

1. Bangun pertanyaan dasar dan diagnostic flow delapan komponen.

1. Integrasikan LLM untuk pertanyaan lanjutan dan analisis.

1. Uji keselamatan, kualitas rekomendasi, keamanan, dan pengalaman pengguna.

1. Rilis MVP dan evaluasi.

# 13. Risiko dan Mitigasi

| Risiko | Mitigasi |

| --- | --- |

| LLM salah menyimpulkan | Tampilkan kemungkinan, bukti, keterbatasan, dan anjuran pemeriksaan; validasi keluaran. |

| Data tidak lengkap | Minta klarifikasi atau nyatakan data belum cukup. |

| Pertanyaan tidak cocok dengan motor | Filter berdasarkan spesifikasi kendaraan. |

| Pengguna menganggap diagnosis pasti | Labeli sebagai pemeriksaan awal dan tampilkan disclaimer. |

| Provider tidak tersedia | Timeout, retry terbatas, dan pertahankan sesi. |
