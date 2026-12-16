# Agamaku — Aplikasi Ibadah Harian

Agamaku adalah aplikasi Flutter untuk membantu pengguna melihat jadwal salat, kalender Hijriah, serta jadwal imsak dan berbuka puasa.

## Fitur

- Jadwal salat harian: Imsak, Subuh, Terbit, Dhuha, Zuhur, Asar, Magrib, dan Isya.
- Pilihan kota/kabupaten Indonesia dari API.
- Kalender Hijriah dengan pilihan bulan dan tahun Hijriah, nama hari, detail tanggal Masehi, dan detail tanggal Hijriah.
- Pemilihan tanggal tertentu untuk melihat jadwal salat pada tanggal, bulan, dan tahun yang dipilih.
- Jadwal Ramadan berdasarkan tahun Hijriah pilihan, lengkap dengan nama hari, tanggal Masehi, waktu imsak, dan berbuka.
- Catatan bahwa penetapan awal Ramadan/Idulfitri tetap mengikuti pengumuman resmi Kementerian Agama.

## Teknologi dan API

- Flutter + Dart
- API Indonesia untuk daftar kota dan jadwal salat. Endpoint API ini membutuhkan header `x-api-key`.
- MABIMS Calendar API untuk tanggal dan kalender Hijriah (endpoint kalender publik tidak membutuhkan API key).

## Persiapan

1. Pasang Flutter SDK dan Android Studio/VS Code.
2. Clone repository ini.
3. Jika folder platform Android/iOS belum tersedia, jalankan satu kali dari root project:
   ```bash
   flutter create . --platforms=android,ios
   ```
4. Pastikan izin internet tersedia pada `android/app/src/main/AndroidManifest.xml`:
   ```xml
   <uses-permission android:name="android.permission.INTERNET"/>
   ```
   Letakkan di dalam elemen `<manifest>`, sebelum elemen `<application>`.
5. Jalankan:
   ```bash
   flutter pub get
   ```

## Mengatur API key

1. Daftar melalui [Dashboard API Indonesia](https://dashboard.apiindonesia.id/register), lalu verifikasi email.
2. Buka menu **API Keys** dan salin key yang dibuat (formatnya diawali `aip_live_`; key hanya ditampilkan sekali).
3. Jalankan aplikasi dengan key melalui compile-time define:

   **Windows PowerShell**
   ```powershell
   flutter run --dart-define=API_INDONESIA_KEY=aip_live_GANTI_DENGAN_KEY_ANDA
   ```

   **macOS / Linux**
   ```bash
   flutter run --dart-define=API_INDONESIA_KEY=aip_live_GANTI_DENGAN_KEY_ANDA
   ```

Untuk build APK:
```bash
flutter build apk --release --dart-define=API_INDONESIA_KEY=aip_live_GANTI_DENGAN_KEY_ANDA
```

Jangan mengganti placeholder dengan key sungguhan di file source dan jangan commit key ke GitHub. Key yang ditanam ke aplikasi mobile tetap dapat diekstrak dari binary; untuk aplikasi produksi, letakkan key di backend/proxy dan batasi kuota serta aksesnya.

**Catatan biaya:** API Indonesia adalah layanan pihak ketiga independen, bukan API pemerintah. Akun baru memperoleh bonus kredit satu kali setelah email diverifikasi; tidak ada kuota gratis bulanan. Pemanggilan endpoint data menggunakan saldo kredit, jadi periksa harga dan sisa saldo di dashboard sebelum pengujian intensif. Aplikasi menyimpan sementara daftar kota dan jadwal bulanan di memori agar pemanggilan berulang selama aplikasi berjalan tidak menghabiskan kredit yang sama.

## Endpoint yang digunakan

- `GET https://use.apiindonesia.id/api/v1/sholat/list-kota`
- `GET https://use.apiindonesia.id/api/v1/sholat/monthly?kabupaten_id={id}&tahun={year}&bulan={month}` — jadwal satu bulan sesuai tanggal pilihan.
- `GET https://api.mabims.dev/api/v1/today?tz=Asia/Jakarta` — menentukan tahun Hijriah saat ini.
- `GET https://api.mabims.dev/api/v1/month?year={hijriYear}&month={hijriMonth}&calendar=hijri` — kalender Hijriah sesuai bulan dan tahun pilihan; respons mencakup tanggal Masehi, tanggal Hijriah, serta nama hari.

## Catatan kalender

Kalender MABIMS menyediakan pilihan bulan dan tahun Hijriah. Untuk tahun yang berada di luar tabel publik, API dapat memakai hasil perhitungan Neo MABIMS (ditandai sebagai data hasil perhitungan pada sumber API). Jadwal salat untuk tanggal yang dipilih diambil dari bulan/tahun Masehi terkait. Jadwal puasa mengambil tanggal Ramadan dari kalender Hijriah pilihan, lalu mencocokkannya dengan jadwal imsak dan Magrib dari API Indonesia. Untuk keputusan ibadah, terutama awal Ramadan dan Syawal, ikuti pengumuman resmi Kementerian Agama.

## Sumber dokumentasi

- [API Indonesia — Jadwal salat](https://docs.apiindonesia.id/products/sholat)
- [API Indonesia — Autentikasi API key](https://docs.apiindonesia.id/authentication)
- [MABIMS Calendar API — Quickstart](https://mabims.dev/en/quickstart)
- [Kemenag RI — Akses API jadwal salat](https://sihat.kemenag.go.id/pengembang)
