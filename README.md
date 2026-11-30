# SIPAPIN

<p align="center">
  <img src="assets/images/sipapin_splash_desktop.png" alt="SIPAPIN — Kursus IT dan Arena Game" width="100%">
</p>

<p align="center">
  <strong>Belajar Sistem Informasi lewat kursus interaktif dan game edukasi.</strong><br>
  Aplikasi Flutter untuk mahasiswa dan pengelola materi.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-cross--platform-02569B?logo=flutter&logoColor=white" alt="Flutter">
  <img src="https://img.shields.io/badge/Backend-Supabase-3FCF8E?logo=supabase&logoColor=white" alt="Supabase">
  <img src="https://img.shields.io/badge/Platforms-Android%20%7C%20Windows-555555" alt="Android and Windows">
</p>

**SIPAPIN (Si Paling Pintar)** menggabungkan ruang belajar, materi Sistem Informasi, dan arena latihan berbasis game. Project ini dibuat dengan Flutter dan Supabase, serta mendukung Android dan Windows.

[Fitur](#fitur) · [Unduh & instal](#unduh--instal) · [Mulai mengembangkan](#mulai-mengembangkan) · [Log aplikasi](#log-aplikasi)

## Fitur

- **Ruang Belajar** — materi kursus, video, refleksi, pengaturan fokus, dan peta pembelajaran.
- **Arena Game** — Programming Lab, Database Detective, UI/UX Design, System Analyst, Cybersecurity, dan Data Analytics.
- **Progres siswa** — progres dan XP disimpan di Supabase; hadiah penyelesaian pertama tidak diberikan berulang.
- **Dashboard admin** — kelola siswa, kursus, materi, misi, publikasi, dan laporan progres.
- **Lintas platform** — antarmuka menyesuaikan layar ponsel, tablet, dan desktop.

<details>
  <summary>Detail arena dan pengelolaan konten</summary>

- Programming Lab menyediakan misi bertahap dengan blok, kondisi, dan pengulangan. Program diperiksa di server dengan batas eksekusi; [panduan gameplay](docs/programming_lab_walkthrough.md) menjelaskan lima misi kurikulum.
- Database Detective menjalankan subset `SELECT` pada dataset simulasi, bukan database aplikasi.
- Admin dapat menyimpan kursus, materi, dan tantangan sebagai draft sebelum menerbitkannya. Pratinjau siswa tidak mengubah progres.

</details>

## Unduh & instal

APK Android untuk pengujian tersedia pada **[GitHub Release v1.0.0](https://github.com/arjunsujarwo/SIPAPIN-Mobile-Apk-Flutter/releases/tag/v1.0.0-android-testing.1)**. Paket instalasi Windows belum diterbitkan. Untuk Windows, atau jika ingin membangun APK sendiri, ikuti langkah build dari source di bawah.

### Android

1. [Unduh APK SIPAPIN v1.0.0 (testing)](https://github.com/arjunsujarwo/SIPAPIN-Mobile-Apk-Flutter/releases/download/v1.0.0-android-testing.1/app-release.apk) ke perangkat Android.
2. Buka APK. Jika diminta, izinkan instalasi aplikasi dari sumber tersebut.
3. Setelah instalasi, buka **SIPAPIN**.

Untuk membuat APK sendiri, lihat [Build Android](#build-android).

### Windows

Arsip Windows belum tersedia di Releases. Untuk menjalankan aplikasi, buat build lokal mengikuti [Build Windows](#build-windows). Jika arsip Windows diterbitkan nanti, ekstrak seluruh isinya dan jalankan `si_learning.exe` tanpa memisahkannya dari file pendamping.

Untuk membuat build Windows sendiri, lihat [Build Windows](#build-windows).

> **Catatan APK:** APK di atas adalah **pre-release untuk pengujian**, ditandatangani dengan Android Debug certificate dan memakai application ID contoh `com.example.si_learning`. APK ini bukan build produksi atau Play Store. Jangan gunakan signing key debug untuk rilis publik; jangan membagikan keystore maupun password signing.

## Mulai mengembangkan

### Yang dibutuhkan

- Flutter SDK yang kompatibel dengan versi Dart pada `pubspec.yaml`
- Android Studio/Android SDK untuk menjalankan atau membangun aplikasi Android
- Visual Studio dengan workload **Desktop development with C++** untuk build Windows
- Node.js dan npm untuk pengujian database arena
- Project Supabase untuk autentikasi dan data aplikasi

### Siapkan project

```sh
git clone https://github.com/arjunsujarwo/SIPAPIN-Mobile-Apk-Flutter.git
cd SIPAPIN-Mobile-Apk-Flutter
flutter pub get
npm ci
```

### Konfigurasi Supabase

Aplikasi membaca konfigurasi melalui `--dart-define`. Gunakan URL project dan **publishable key** Supabase milik lingkungan pengembangan Anda:

```sh
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

Jangan masukkan `service_role` key, password, atau kredensial pribadi ke aplikasi maupun repository. Publishable key memang digunakan oleh aplikasi client; lindungi data menggunakan Row Level Security dan kebijakan backend.

### Siapkan backend

Tautkan Supabase CLI ke project pengembangan, lalu terapkan migrasi:

```sh
npx supabase login
npx supabase link --project-ref YOUR_PROJECT_REF
npx supabase db push
npx supabase functions deploy manage-courses
```

Migrasi di `supabase/migrations` menyiapkan konfigurasi Ruang Belajar, arena game, progres, dan pemeriksaan hasil di server. Terapkan migrasi sebelum memakai fitur yang bergantung padanya. Perintah deploy di atas mencakup Edge Function `manage-courses`.

### Build Android

```sh
flutter build apk --release --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

APK dibuat di `build/app/outputs/flutter-apk/app-release.apk`. Untuk instalasi lewat perangkat yang terhubung dengan ADB:

```sh
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

### Build Windows

```sh
flutter build windows --release --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

Hasil build berada di `build/windows/x64/runner/Release`. Distribusikan seluruh isi folder tersebut bersama-sama, bukan file `.exe` saja.

### Uji dan analisis

```sh
flutter analyze
flutter test
npm run test:arena
```

`npm run test:arena` menguji migrasi dan RPC PostgreSQL menggunakan PGlite lokal, tanpa Docker dan tanpa mengubah project Supabase produksi.

### Struktur project

| Lokasi | Isi |
| --- | --- |
| `lib/core` | Konfigurasi dan komponen inti aplikasi |
| `lib/features` | Fitur aplikasi yang dikelompokkan berdasarkan domain |
| `assets` | Font dan aset visual |
| `supabase/migrations` | Skema, kebijakan akses, dan RPC |
| `supabase/functions` | Edge Functions |
| `supabase/tests` | Pengujian database dan arena |
| `docs` | Panduan penggunaan fitur |

## Log aplikasi

### v1.0.0 — versi project saat ini

- Menyatukan Ruang Belajar, dashboard admin, dan enam kategori Arena Game.
- Menambahkan progres dan XP berbasis server serta pengelolaan konten.
- Mendukung build untuk Android dan Windows.
- Menyediakan APK Android testing melalui GitHub Releases.

## Berkontribusi

Pull request dan laporan masalah sangat diterima. Sertakan langkah reproduksi untuk bug dan hasil `flutter analyze`, `flutter test`, atau `npm run test:arena` yang relevan.
