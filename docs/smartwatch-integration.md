# Integrasi Smartwatch (Huawei Watch Fit) — Panduan

Status: **rencana**. Belum ada kode integrasi. Di aplikasi, kartu "Kesehatan & perangkat" di Home
sudah menyediakan tempatnya (`WatchStatus` di `mobile/lib/features/home/application/home_summary.dart`)
dan selalu menampilkan "Belum terhubung".

Catatan penting: data Watch Fit **tidak** dibaca langsung dari jam. Jam menyinkronkan ke aplikasi
**Huawei Health** di HP, lalu aplikasi pihak ketiga hanya bisa mengambil data lewat jalur resmi
yang disediakan Huawei Health.

## Tiga jalur, dan apa yang didapat

| Jalur | Data | Syarat | Risiko |
|---|---|---|---|
| A. Huawei Health Kit | Detak jantung, langkah, tidur, workout, dll. (sesuai scope yang disetujui) | Akun Huawei Developer, persetujuan scope dari Huawei, HMS Core di HP | Persetujuan makan waktu; belum diuji dengan AGP 9 (lihat bawah) |
| B. Siaran detak jantung (BLE) | Hanya detak jantung real-time | Fitur "HR Data Broadcasts" aktif di jam | Jam berhenti terhubung ke Huawei Health selama siaran (jam yang hanya mendukung satu koneksi) |
| C. Health Connect (Android) | Belum diverifikasi | — | Belum ada sumber resmi bahwa Huawei Health menulis ke Health Connect. **Uji di HP Anda sebelum bergantung padanya.** |

Rekomendasi: **B dulu** (bisa diuji hari ini, tanpa persetujuan siapa pun) untuk fitur
detak jantung saat merekam, dan **ajukan A sekarang** supaya persetujuannya berjalan paralel.

## Arsitektur (sama untuk semua jalur)

Tambahkan satu antarmuka, lalu setiap jalur menjadi satu implementasi. UI tidak berubah.

```dart
// mobile/lib/core/wearable/wearable_repository.dart
abstract class WearableRepository {
  Stream<WatchStatus> watchStatus();
  Future<void> connect();
  Future<void> disconnect();
  Stream<int> heartRateStream();          // bpm, selama merekam
  Future<WearableSnapshot> readToday();    // langkah, tidur, HR istirahat
}
```

- `watchStatusProvider` (sekarang konstan `WatchDisconnected`) diganti agar membaca dari repository.
- Perekaman (Fase F) berlangganan `heartRateStream()` dan menyimpan bpm bersama titik GPS.
- Semua data kesehatan = data sensitif: minta persetujuan eksplisit, jangan kirim ke server
  tanpa izin pengguna, sediakan tombol putuskan dan hapus data.

## Jalur B — Siaran detak jantung (mulai di sini)

1. Di jam: buka **Pengaturan → Detak jantung → HR Data Broadcasts** (nama menu bisa berbeda per
   model/firmware). Sumber: [Heart rate broadcasts on your HUAWEI watch/band](https://consumer.huawei.com/en/support/content/en-us15827504/).
2. **Verifikasi dulu, jangan langsung coding:** pasang aplikasi nRF Connect di HP, scan, dan lihat
   apakah jam muncul dengan service **Heart Rate (0x180D)** dan characteristic **0x2A37**.
   Saya tidak menemukan sumber Huawei yang menyatakan bahwa siarannya memakai profil BLE standar,
   jadi langkah ini menentukan apakah jalur B layak.
3. Jika ya, tambahkan `flutter_blue_plus`, scan service `0x180D`, subscribe `0x2A37`, parse
   flag + nilai bpm (format 8/16-bit sesuai bit 0 flag).
4. Izin Android: `BLUETOOTH_SCAN`, `BLUETOOTH_CONNECT` (Android 12+), dan minta runtime permission.
5. Tangani: jam mati/di luar jangkauan, koneksi putus saat merekam (rekaman GPS tidak boleh
   berhenti), dan konflik dengan Huawei Health (jam lepas dari aplikasinya selama siaran).

Batasan: hanya detak jantung. Langkah dan tidur butuh jalur A.

## Jalur A — Huawei Health Kit

Sumber: [Health Kit — HUAWEI Developer](https://developer.huawei.com/consumer/en/hms/huaweihealth/),
[plugin huawei_health](https://pub.dev/documentation/huawei_health/latest/).

### Langkah administratif (mulai sekarang, ini yang paling lama)

1. Daftar **Huawei Developer** dan selesaikan verifikasi akun.
2. Buat project dan app di **AppGallery Connect**; isi package name `com.kinetrax.kinetrax`.
3. Buat **SHA-256 signing certificate fingerprint** dan daftarkan di AppGallery Connect
   (`keytool -list -v -keystore <keystore>`). Debug dan release punya fingerprint berbeda.
4. Aktifkan **Health Kit** untuk app tersebut.
5. Ajukan aplikasi scope (pilih hanya data yang benar-benar dipakai; materi: deskripsi app,
   alasan penggunaan data, kebijakan privasi). Huawei menyebut proses ±15 hari kerja, dan
   selama belum disetujui hanya ada **test scope dengan batas 100 pengguna**.
6. Pastikan scope disetujui untuk **App ID yang sama** dengan yang dipakai app. Salah ID
   menghasilkan error 403 "insufficient scopes".
7. Siapkan **kebijakan privasi** yang menyebut data kesehatan; Huawei dan Google Play memintanya.

### Integrasi teknis

1. Unduh `agconnect-services.json` dari AppGallery Connect → `mobile/android/app/`.
2. Tambahkan dependensi `huawei_health` dan `huawei_hmsavailability`.
3. Tambahkan plugin Gradle AGConnect dan repository Huawei Maven di Gradle.
4. Cek HMS Core di HP (`huawei_hmsavailability`); jika tidak ada, tampilkan ajakan pasang.
   Untuk HP non-Huawei, ini adalah titik gagal yang paling mungkin.
5. Alur izin: pengguna menyetujui akses Health Kit di aplikasi Huawei Health (bisa dicabut kapan
   saja di privacy center; aplikasi harus menangani saklar yang dimatikan).
6. Baca data lewat `huawei_health` (`DataController`/`ActivityRecordsController`), petakan ke
   `WearableSnapshot`, lalu pasang di `WearableRepository`.

### Peringatan kompatibilitas (penting)

Plugin `huawei_health` mencantumkan kompatibilitas **AGP 8.x / Gradle 8.x, minSdk 23, Java 17**.
Project ini sekarang memakai **AGP 9.1.1 dan Gradle 9.3.1** (dipaksa oleh versi Flutter yang
terpasang). Kombinasi ini belum saya uji dan bisa gagal build. Lakukan sebagai spike kecil di
branch terpisah sebelum membangun apa pun di atasnya. Plugin juga menarik layanan HMS ke app
yang sebaliknya murni Google/Android.

### REST (cloud) sebagai alternatif

Health Kit juga punya REST API: pengguna login Huawei ID, backend menukar authorization code
menjadi access/refresh token. Cocok bila ingin data dibaca di server (Laravel), tapi artinya
backend menyimpan token pengguna Huawei, jadi ini menambah beban keamanan dan privasi.
Untuk MVP, SDK di perangkat lebih sederhana.

## Urutan kerja yang disarankan

1. Sekarang: daftar Huawei Developer dan ajukan scope Health Kit (paralel, tidak memblokir apa pun).
2. Verifikasi siaran detak jantung dengan nRF Connect (30 menit).
3. Selesaikan Fase F (perekaman GPS multi-olahraga) dengan `WearableRepository` + implementasi palsu
   untuk tes saja (jangan tampil di build rilis).
4. Implementasi jalur B jika langkah 2 berhasil.
5. Spike jalur A di branch terpisah setelah scope disetujui.
6. Backend: tambah kolom detak jantung per titik/aktivitas dan tipe olahraga baru
   (lari, jalan, hiking, renang, latihan) di migrasi aktivitas.

## Yang belum diketahui

- Daftar scope/tipe data yang persis dibuka Huawei untuk Watch Fit: baca dokumentasi
  open data Huawei Health sebelum mengajukan scope.
- Apakah siaran HR Watch Fit Anda memakai profil BLE standar (langkah 2 jalur B).
- Apakah Huawei Health menulis ke Health Connect di perangkat Anda.
