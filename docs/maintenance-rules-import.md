# Import sumber aturan pemeliharaan

Aturan interval harus memiliki sumber yang dapat ditelusuri dan cocok dengan spesifikasi kendaraan. Jangan mengimpor interval generik atau contoh tebakan. Ketika referensi untuk motor tidak tersedia, API seharusnya menyatakan jadwal belum dapat dihitung dengan andal.

Format file input JSON untuk importer API:

```json
{
  "rules": [
    {
      "componentCode": "engine-oil",
      "brand": "Merek sesuai sumber",
      "model": "Model persis sesuai manual",
      "productionYearFrom": 2024,
      "productionYearTo": 2026,
      "variant": "Varian persis atau null jika manual tidak membedakan varian",
      "intervalKm": 4000,
      "intervalMonths": 4,
      "sourceReference": "URL atau identitas dokumen manual pabrikan",
      "sourceVersion": "Edisi/tahun manual",
      "sourceNote": "Halaman atau bagian yang mendukung interval"
    }
  ]
}
```

Contoh di atas menjelaskan bentuk data saja dan **bukan rekomendasi interval aktual**. Jangan masukkan ke database sebagai aturan kecuali sudah diverifikasi dari manual pabrikan untuk kendaraan terkait.

Setiap impor harus divalidasi, ditinjau sumbernya, dan dapat diulang tanpa membuat duplikasi. Simpan versi sumber. Hindari memasukkan data pelanggan atau kredensial ke file impor.

## Aturan pemakaian berat (severe-use)

Jika manual pabrikan menyebut interval khusus untuk kondisi berat, impor sebagai aturan terpisah dengan field `usageCondition` berisi salah satu: `heavy_traffic` (macet), `flood` (banjir), `rough_road` (jalan rusak), `commercial` (ojek/kurir). Satu kondisi per aturan; jika manual mencakup beberapa kondisi, buat satu aturan untuk tiap kondisi dengan sumber yang sama. Aturan standar tidak memakai `usageCondition` (atau `null`). Motor dengan profil berat memakai aturan ini hanya bila tersedia; tidak ada faktor pengali yang dikarang.
