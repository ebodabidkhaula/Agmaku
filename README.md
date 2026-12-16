# Agamaku — Aplikasi Ibadah Harian

Agamaku adalah aplikasi Flutter untuk melihat jadwal salat, kalender Hijriah, dan jadwal Ramadan berdasarkan tanggal dan kota pilihan.

## Pengaturan sekali di VS Code

1. Buka folder proyek yang berisi `pubspec.yaml` dan jalankan `flutter pub get`.
2. Buat key melalui menu **API Keys** di [Dashboard API Indonesia](https://dashboard.apiindonesia.id/).
3. Buat file `.env.agamaku` di sebelah `pubspec.yaml`. Isi satu baris berikut dan masukkan key pribadi setelah tanda `=` untuk menggantikan contoh.

```dotenv
API_INDONESIA_KEY=GANTI_DENGAN_KEY_ANDA
```

4. Simpan file, pilih perangkat Android, lalu pilih **Run and Debug → Agamaku (API Indonesia)** dan tekan **F5**. Hentikan sesi dan jalankan ulang setelah mengganti key. Hot reload tidak memuat ulang konfigurasi ini.

Daftar kota dan jadwal salat serta waktu Ramadan memerlukan API Indonesia dengan header `x-api-key`. Kalender MABIMS dapat diakses tanpa key. File konfigurasi lokal diperlukan saat menjalankan konfigurasi F5 ini. Jika tidak ada, Flutter berhenti sebelum aplikasi dibuka.

## Menjalankan dari terminal dan membuat APK

```bash
flutter run --dart-define-from-file=.env.agamaku
flutter build apk --release --dart-define-from-file=.env.agamaku
```

Perintah `flutter run` biasa tidak membaca file ini. Pola `.env.*` sudah diabaikan Git. Jangan mengunggah file key, memasukkannya ke aset aplikasi, atau membagikan APK berisi key pribadi. Untuk distribusi publik, simpan key di backend dan panggil backend dari aplikasi. Periksa kuota dan saldo di dashboard API Indonesia.

## Rentang tanggal

Beranda, Kalender, dan Puasa membatasi tanggal sampai 31 Desember tahun depan menurut tahun perangkat. Contohnya, selama 2026 tanggal terakhir adalah 31 Desember 2027. Saat dibuka pada 2027, aplikasi memperbolehkan tanggal hingga 31 Desember 2028. Tanggal Masehi dimulai dari 1 Januari 1945 dan pemilih tahun Hijriah dimulai dari 1365 H.

MABIMS mengonversi batas Masehi ke bulan dan tahun Hijriah. Jika bulan terakhir melewati tahun baru, hanya tanggal yang masuk rentang ditampilkan. Jika Ramadan belum dimulai pada tanggal batas, pemilih Puasa berhenti pada tahun Hijriah sebelumnya.

Gunakan ikon kalender di Puasa untuk memilih tahun Hijriah yang lebih lama, atau panah kiri untuk mundur satu tahun. Jika waktu tahun-tahun sebelumnya tidak lengkap di API Indonesia, aplikasi mencari jadwal bulanan EQuran untuk wilayah, tahun dan bulan yang sama. Ketersediaan arsip berbeda untuk setiap kota. Tidak ada jam buatan untuk mengisi data yang kosong.

## Jadwal puasa

Buka **Puasa**, pilih **2025 · 1446 H**, **2026 · 1447 H** atau **2027 · 1448 H**, lalu pilih kota. Kalender Hijriah untuk tahun lain tetap tersedia melalui ikon kalender. Pada 2025, 2026, dan 2027, tab Puasa mula-mula mengikuti tahun Masehi perangkat.

1. MABIMS memberikan tanggal Ramadan. Aplikasi meminta setiap bulan Masehi yang dilalui Ramadan menggunakan API Indonesia dan key yang sama seperti di Beranda.
2. Jika ada tanggal yang belum lengkap pada 2026 dan 2027, aplikasi mencari provinsi dan kabupaten/kota yang cocok di EQuran, lalu meminta jadwal Imsakiyah. Key API Indonesia tidak dikirim ke EQuran. Kesalahan autentikasi atau kuota tetap ditampilkan.
3. Endpoint Imsakiyah tidak menyediakan parameter tahun. Aplikasi hanya memakai data yang cocok dengan lokasi dan tanggal Masehi lengkap. Hari yang memakai data tambahan diberi keterangan sumber. Jika penyedia hanya menawarkan satu jadwal Kota Jakarta, jadwal itu dapat digunakan untuk lima kota administrasi Jakarta.
4. Waktu yang belum tersedia ditandai `--:--`. Jadwal 2027 masih perkiraan hingga ada penetapan resmi.

## Fitur dan endpoint

| Fitur | API dan endpoint |
| --- | --- |
| Kota | GET `https://use.apiindonesia.id/api/v1/sholat/list-kota` |
| Salat bulanan | GET `https://use.apiindonesia.id/api/v1/sholat/monthly?kabupaten_id={id}&tahun={year}&bulan={month}` |
| Arsip salat | GET `https://equran.id/api/v2/shalat?provinsi={provinsi}&kabkota={kota}&tahun={tahun}&bulan={bulan}` |
| Provinsi imsakiyah | GET `https://equran.id/api/v2/imsakiyah/provinsi` |
| Kabupaten/kota imsakiyah | GET `https://equran.id/api/v2/imsakiyah/kabkota?provinsi={provinsi}` |
| Imsakiyah tambahan | GET `https://equran.id/api/v2/imsakiyah?provinsi={provinsi}&kabkota={kota}` |
| Konversi tanggal pilihan | GET `https://api.mabims.dev/api/v1/convert?date=YYYY-MM-DD&calendar=gregorian&retro=true` |
| Hijriah saat ini | GET `https://api.mabims.dev/api/v1/today?tz=Asia/Jakarta` |
| Kalender Hijriah bulanan | GET `https://api.mabims.dev/api/v1/month?year={year}&month={month}&calendar=hijri&retro=true` |

Jadwal Ramadan menggabungkan tanggal bulan ke-9 dari MABIMS dan waktu imsak, Subuh serta Magrib dari API salat, sesuai kota serta tanggal Masehi tiap hari, termasuk jika melintasi dua bulan Masehi. Jadwal yang tidak tersedia tidak diisi dengan jam buatan.

Tanggal historis dan mendatang dapat berupa perhitungan, bukan keputusan resmi; ikuti pengumuman Kementerian Agama untuk awal Ramadan dan Syawal. Ketersediaan jadwal salat bergantung pada tahun yang dilayani penyedia API, bukan seluruh rentang kalender.

## Pengujian

```bash
flutter analyze
flutter test
flutter test test/ramadan_test.dart
flutter test test/date_limits_test.dart
```

Tes memakai HTTP MockClient untuk memeriksa parser, parameter tanggal, header key, cache, dan kegagalan API, tanpa menggunakan kredit API nyata. Izin INTERNET sudah tersedia pada manifest Android utama.

## Dokumentasi sumber

- [EQuran — Jadwal salat](https://equran.id/apidev/shalat)
- [EQuran — Imsakiyah Ramadan](https://equran.id/apidev/imsakiyah)
- [API Indonesia — Jadwal salat](https://docs.apiindonesia.id/products/sholat)
- [API Indonesia — Autentikasi](https://docs.apiindonesia.id/authentication)
- [MABIMS — Kalender bulanan](https://mabims.dev/endpoints/month-year)
- [MABIMS — Quickstart](https://mabims.dev/en/quickstart/)
