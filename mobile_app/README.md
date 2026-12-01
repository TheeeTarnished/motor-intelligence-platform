# Motor Intelligence Mobile (Flutter)

Aplikasi Android/iOS untuk pemilik sepeda motor. Aplikasi ini mengonsumsi backend REST API Next.js pada project parent dan tidak terhubung langsung ke PostgreSQL.

## Prasyarat

- Flutter stable dan Dart SDK dari Flutter.
- Android Studio/Android SDK untuk menjalankan Android emulator/build Android.
- Untuk iOS build, gunakan macOS dan Xcode.

## Setup

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

Project root Flutter adalah folder `mobile_app/`, tempat `pubspec.yaml` berada. Jalankan perintah `flutter` dari folder ini, atau gunakan opsi `--directory mobile_app` jika versi Flutter CLI yang digunakan mendukungnya.

## API lokal

Konfigurasikan base URL tanpa secret:

- Android emulator: biasanya `http://10.0.2.2:3000/api/v1` untuk Next.js yang berjalan di host.
- Perangkat Android fisik: gunakan alamat LAN host yang dapat dijangkau perangkat.
- Production: gunakan URL HTTPS.

Belum ada fitur owner MVP/API integration di scaffold ini; gunakan secure storage untuk token saat autentikasi server benar-benar diterapkan.
