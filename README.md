# FindIT Campus

Platform *Lost and Found* berbasis mobile untuk civitas akademika Universitas Negeri Surabaya (UNESA). Mahasiswa, dosen, dan staf dapat melaporkan serta mencari barang hilang atau ditemukan di lingkungan kampus secara cepat, terstruktur, dan real-time.

> Proyek mata kuliah Pemrograman Aplikasi Bergerak, Program Studi Sistem Informasi, Fakultas Teknik, UNESA (2026).

---

## Unduh Aplikasi (Android APK)

- **Direct Download APK (v1.0.0):** [Unduh FindIT Campus (`FindIT-Campus-v1.0.0.apk`)](https://github.com/MariaElvarettaCempaka/FindIT-Campus/releases/latest/download/FindIT-Campus-v1.0.0.apk)
- **Halaman Rilis:** [GitHub Releases](https://github.com/MariaElvarettaCempaka/FindIT-Campus/releases/latest)

> Catatan: Pastikan *Install from Unknown Sources* diaktifkan di perangkat Android (minimal Android 10).

---

## Latar Belakang

Informasi barang hilang di kampus biasanya disebar lewat grup obrolan seperti WhatsApp sehingga pesan cepat tertimbun dan sulit dilacak. FindIT Campus mengumpulkan semua laporan di satu tempat dalam bentuk terstruktur: multi-foto bukti, deskripsi, kategori, titik lokasi kampus/GPS, dan tanggal kejadian.

## Fitur

- [x] F01 Registrasi akun & onboarding
- [x] F02 Login, lupa kata sandi, & mode tamu (Guest Mode)
- [x] F03 Posting barang hilang & ditemukan (multi-foto hingga 5 foto, maks. 5 MB/foto, PNG/JPG/JPEG)
- [x] F04 Daftar barang hilang (`Beranda`) dengan carousel `Laporan Kamu` yang dapat digeser
- [x] F05 Daftar barang ditemukan (`Ditemukan`) dengan filter titik simpan (Pos Satpam / Penemu / Layanan Kampus)
- [x] F06 Pencarian live Firestore & riwayat pencarian tersimpan di akun pengguna (`users/{uid}`)
- [x] F07 Filter lokasi kampus kontekstual & deteksi GPS real-time (Ketintang, Lidah Wetan, & area sekitar)
- [x] F08 Detail barang dengan galeri foto swipe, zoom, & tombol hubungi pelapor via WhatsApp
- [x] F09 Notifikasi real-time (Command Palette) & pengingat laporan aktif
- [x] F10 Riwayat laporan, edit/hapus laporan, & ubah status (Selesai / Sudah Dikembalikan)
- [x] F11 Profil pengguna, ubah kata sandi, & ketentuan layanan kampus

## Teknologi

| Bagian | Teknologi |
|---|---|
| Aplikasi mobile | Flutter (Dart), Android 10 ke atas |
| Desain & Tipografi | Neo-Brutalist (60-30-10 Warm Alabaster), SF Pro / Inter |
| Autentikasi | Firebase Authentication |
| Database | Cloud Firestore |
| Penyimpanan foto | Cloudinary (kompresi otomatis, maks. 5 MB/foto) |
| Lokasi | Geolocator & Nominatim Geocoding |
| Komunikasi | WhatsApp Deep Link (`url_launcher`) |

## Tampilan

Desain antarmuka ada di folder [`docs/design`](docs/design).

## Cara Menjalankan

1. Pasang [Flutter](https://docs.flutter.dev/get-started/install) dan Android Studio.
2. Clone repo:
   ```bash
   git clone https://github.com/MariaElvarettaCempaka/FindIT-Campus.git
   cd FindIT-Campus
   flutter pub get
   ```
3. Hubungkan ke Firebase milik tim (taruh `google-services.json` di `android/app/`).
4. Jalankan di emulator atau HP Android:
   ```bash
   flutter run
   ```
5. Build APK release:
   ```bash
   flutter build apk --release
   ```

## Struktur Folder

```text
FindIT-Campus/
├── lib/                      kode aplikasi Flutter
│   ├── main.dart
│   ├── core/                 tema, warna, dimensi Neo-Brutalist, tipografi, transisi, lokasi
│   ├── models/               model data (user, report)
│   ├── services/             auth, laporan, cloudinary, lokasi, notifikasi, WhatsApp
│   ├── widgets/              kartu laporan, status chip, bottom nav, command palette
│   └── screens/
│       ├── auth/             splash, onboarding, login, register, lupa sandi
│       ├── home/             beranda, carousel laporan kamu, feed kampus
│       ├── search/           pencarian live & riwayat Firestore
│       ├── found/            daftar barang ditemukan & filter titik simpan
│       ├── post/             form buat laporan (multi-foto)
│       ├── detail/           detail barang hilang & ditemukan, galeri foto, WhatsApp
│       └── profile/          profil, edit profil, riwayat laporan, keamanan
├── android/                  konfigurasi Android (minimal Android 10)
├── assets/                   gambar, font, dan ikon aplikasi
├── test/                     unit & widget tests (`flutter test`)
├── docs/                     proposal, desain UI, requirements, & rancangan database
├── pubspec.yaml              dependensi Flutter
└── README.md
```

## Alur Kerja Tim

- `main`: versi stabil. `develop`: gabungan pekerjaan.
- Setiap fitur dikerjakan di branch `feature/nama-fitur`, lalu digabung lewat Pull Request.
- Pesan commit memakai awalan: `feat:`, `fix:`, `docs:`.

## Tim

| Nama | NIM |
|---|---|
| Ayu Artha Wulan Ndari | 24051214022 |
| Faiq Rayyis Malano | 24051214025 |
| Maria Elvaretta Cempaka Ayu | 24051214033 |
| Farrel Farica Firjaturazza | 24051214034 |

Dosen pengampu: I Gusti Lanang Putra Eka Prismana, S.Kom., M.Kom.

## Lisensi

MIT

Proyek ini dibuat untuk kebutuhan akademik pada Mata Kuliah Pemrograman Aplikasi Bergerak, Program Studi Sistem Informasi, Universitas Negeri Surabaya.

© 2026 Kelompok 2, SI 2024A
