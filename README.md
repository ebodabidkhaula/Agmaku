# Agamaku — Aplikasi Ibadah Harian

Agamaku adalah aplikasi Flutter untuk melihat jadwal salat, kalender Hijriah, dan jadwal Ramadan berdasarkan tanggal dan kota pilihan.

## Jalankan aplikasi

```bash
git clone https://github.com/ebodabidkhaula/Agmaku.git
cd Agmaku
flutter pub get
flutter run
```

Tanpa API key, aplikasi menggunakan API publik myQuran untuk daftar kota dan jadwal salat. Kalender menggunakan MABIMS. Sambungan internet diperlukan.

## Mode API key (untuk kebutuhan tugas kuliah)

Agamaku juga mendukung API Indonesia dengan header `x-api-key`. Mode ini aktif otomatis jika key diberikan saat menjalankan aplikasi.

1. Buat akun di [Dashboard API Indonesia](https://dashboard.apiindonesia.id/register) dan verifikasi email.
2. Buat API key di menu API Keys.
3. Ganti placeholder berikut dengan key milik Anda di terminal lokal:

```bash
flutter run --dart-define=API_INDONESIA_KEY=KEY_ANDA
```

Untuk APK:

```bash
flutter build apk --release --dart-define=API_INDONESIA_KEY=KEY_ANDA
```

Tanpa key, gunakan `flutter build apk --release`. Sumber jadwal aktif ditampilkan pada Beranda dan Puasa. Aplikasi tidak otomatis berpindah ke layanan lain ketika key salah agar kegagalan autentikasi terlihat.

**Keamanan:** jangan commit key ke GitHub. Key yang dimasukkan dengan dart-define tetap dapat diekstrak dari APK. Untuk produksi, simpan key pada backend/proxy. API Indonesia merupakan layanan pihak ketiga yang menggunakan saldo kredit; cek harga, kuota, dan tahun data dalam dashboard.

## Fitur dan endpoint

| Fitur | API dan endpoint |
| --- | --- |
| Kota, mode publik | GET `https://api.myquran.com/v2/sholat/kota/semua` |
| Salat bulanan, mode publik | GET `https://api.myquran.com/v2/sholat/jadwal/{id}/{year}/{month}` |
| Kota, mode key | GET `https://use.apiindonesia.id/api/v1/sholat/list-kota` |
| Salat bulanan, mode key | GET `https://use.apiindonesia.id/api/v1/sholat/monthly?kabupaten_id={id}&tahun={year}&bulan={month}` |
| Konversi tanggal pilihan | GET `https://api.mabims.dev/api/v1/convert?date=YYYY-MM-DD&calendar=gregorian&retro=true` |
| Hijriah saat ini | GET `https://api.mabims.dev/api/v1/today?tz=Asia/Jakarta` |
| Kalender Hijriah bulanan | GET `https://api.mabims.dev/api/v1/month?year={year}&month={month}&calendar=hijri&retro=true` |

Jadwal Ramadan menggabungkan tanggal bulan ke-9 dari MABIMS dan waktu imsak, Subuh serta Magrib dari API salat, sesuai kota serta tanggal Masehi tiap hari, termasuk jika melintasi dua bulan Masehi. Jadwal yang tidak tersedia tidak diisi dengan jam buatan.

Pemilih tanggal Masehi mencakup 1945–2100; pilihan tahun Hijriah adalah 1365–1523 H agar berada dalam cakupan kalender MABIMS. Tanggal historis dan mendatang dapat berupa perhitungan, bukan keputusan resmi; ikuti pengumuman Kementerian Agama untuk awal Ramadan dan Syawal. Ketersediaan jadwal salat bergantung pada tahun yang dilayani penyedia API, bukan seluruh rentang kalender.

## Pengujian

```bash
flutter analyze
flutter test
```

Tes memakai HTTP MockClient untuk memeriksa parser, parameter tanggal, header key, cache, dan kegagalan API, tanpa menggunakan kredit API nyata. Izin INTERNET sudah tersedia pada manifest Android utama.

## Dokumentasi sumber

- [myQuran v2](https://api.myquran.com/v2/doc)
- [API Indonesia — Jadwal salat](https://docs.apiindonesia.id/products/sholat)
- [API Indonesia — Autentikasi](https://docs.apiindonesia.id/authentication)
- [MABIMS — Kalender bulanan](https://mabims.dev/endpoints/month-year)
- [MABIMS — Quickstart](https://mabims.dev/en/quickstart/)
