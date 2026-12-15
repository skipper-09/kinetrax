# VELOX --- Product Requirements & AI Development Blueprint

> **Dokumen kerja:** spesifikasi MVP aplikasi GPS tracking dan route
> planning untuk bersepeda\
> **Versi:** 1.0\
> **Tanggal:** 15 Desember 2026\
> **Status:** Draft untuk implementasi dengan bantuan AI coding
> assistant

------------------------------------------------------------------------

## 1. Ringkasan Produk

VELOX adalah aplikasi mobile olahraga luar ruang yang terinspirasi oleh
kategori produk seperti Strava, Komoot, dan Ride with GPS. Fokus MVP
adalah:

1.  Merekam aktivitas bersepeda menggunakan GPS.
2.  Membuat rute secara otomatis berdasarkan jaringan jalan.
3.  Membuat rute secara manual melalui peta.
4.  Menyimpan, melihat, dan membagikan rute serta aktivitas.
5.  Menyinkronkan data ke backend ketika koneksi internet tersedia.

Produk **tidak boleh menyalin merek, aset, atau desain proprietary**
aplikasi lain. Gunakan identitas visual sendiri.

### 1.1 Sasaran MVP

MVP dianggap berhasil apabila pengguna dapat:

-   Membuat akun dan login.
-   Melihat peta dan posisi saat ini.
-   Membuat rute dengan mode rekomendasi dan manual.
-   Menyimpan rute dan membukanya kembali.
-   Merekam aktivitas meskipun layar mati, sejauh diizinkan OS.
-   Menjeda, melanjutkan, dan menyelesaikan rekaman.
-   Melihat ringkasan aktivitas dan peta track.
-   Menyinkronkan aktivitas yang tersimpan lokal ke server.

### 1.2 Di luar cakupan MVP

Tunda fitur berikut sampai fondasi tracking dan route planner stabil:

-   Social feed lengkap, follow, komentar, dan like.
-   Klub, event, challenge, dan leaderboard.
-   Navigasi turn-by-turn dengan instruksi suara.
-   Heatmap global berbasis data pengguna.
-   Analisis performa atlet tingkat lanjut.
-   Integrasi smartwatch dan sensor ANT+/Bluetooth.
-   Rekomendasi rute berbasis machine learning.

------------------------------------------------------------------------

## 2. Platform dan Teknologi

### 2.1 Stack yang disarankan

  -----------------------------------------------------------------------
  Lapisan                 Teknologi               Tanggung jawab
  ----------------------- ----------------------- -----------------------
  Mobile                  Flutter, Dart           UI, GPS, peta,
                                                  tracking, penyimpanan
                                                  lokal

  Peta mobile             MapLibre Flutter        Render peta dan
                                                  interaksi peta

  Data peta               OpenStreetMap           Data jalan dan geografi

  Backend                 Laravel 12, PHP 8.3     REST API, autentikasi,
                                                  bisnis aplikasi

  Database                MySQL 8                 User, route, activity,
                                                  GPS points

  Cache/queue             Redis                   Cache dan pekerjaan
                                                  asynchronous

  Routing                 GraphHopper self-hosted Menghitung jalur sepeda

  Elevation               DEM/SRTM atau layanan   Estimasi profil elevasi
                          elevation               

  File storage            S3-compatible/local     GPX dan ekspor
                          storage                 aktivitas

  API format              JSON REST API           Komunikasi
                                                  mobile-backend
  -----------------------------------------------------------------------

### 2.2 Prinsip pemilihan teknologi

-   Gunakan MySQL untuk MVP. Jangan menambah PostGIS kecuali ada
    kebutuhan spasial yang terbukti.
-   Gunakan GraphHopper sebagai routing engine yang terpisah dari
    Laravel.
-   Jangan menggunakan server tile publik OpenStreetMap standar untuk
    produksi atau trafik besar. Pilih penyedia tile yang mengizinkan
    penggunaan aplikasi, atau host tile sendiri.
-   Pastikan lisensi, atribusi, kapasitas, dan kebijakan penggunaan data
    peta dipatuhi.
-   Routing engine dan tile server adalah dua layanan berbeda.
    GraphHopper menghitung rute; MapLibre merender peta dari tile
    source.
-   Semua secret dan API key disimpan di konfigurasi server, bukan di
    source code publik.

------------------------------------------------------------------------

## 3. Peran Pengguna

### 3.1 Guest

-   Melihat landing/onboarding.
-   Registrasi dan login.
-   Belum dapat menyimpan aktivitas ke akun.

### 3.2 Registered User

-   Mengelola profil.
-   Membuat dan menyimpan rute.
-   Merekam aktivitas.
-   Melihat aktivitas dan rute milik sendiri.
-   Mengatur visibilitas aktivitas/rute.
-   Mengimpor dan mengekspor GPX pada tahap MVP jika waktu memungkinkan.

### 3.3 Admin

-   Melihat dan mengelola pengguna.
-   Menonaktifkan akun yang melanggar ketentuan.
-   Memantau status routing service dan sinkronisasi.
-   Mengelola konfigurasi aplikasi dasar.

------------------------------------------------------------------------

## 4. Navigasi dan Struktur Layar Mobile

Gunakan bottom navigation dengan lima menu:

1.  **Home** --- ringkasan dan aktivitas terbaru.
2.  **Explore** --- pencarian rute dan peta.
3.  **Record** --- mulai merekam aktivitas.
4.  **Community** --- placeholder untuk pengembangan berikutnya.
5.  **Profile** --- profil, statistik, dan pengaturan.

Untuk MVP, Community boleh berupa halaman sederhana atau disembunyikan
sampai fitur sosial siap. Tombol Record harus mudah dijangkau.

### 4.1 Home

Konten: - Sapaan dan avatar. - Ringkasan jarak minggu ini. - Total
durasi dan jumlah aktivitas. - Tombol cepat Record. - Rute
tersimpan/rekomendasi. - Daftar aktivitas terbaru milik pengguna.

State: - Loading skeleton. - Empty state untuk pengguna baru. - Error
dan retry. - Data tersedia.

### 4.2 Explore

Konten: - Peta interaktif. - Tombol lokasi saya. - Pencarian lokasi. -
Filter jenis aktivitas: Road, MTB, Gravel. - Filter jarak dan
kesulitan. - Daftar rute di area peta jika data tersedia.

Jangan mengklaim rute populer jika belum memiliki data penggunaan yang
cukup. Untuk MVP, labeli hasil sebagai rekomendasi berdasarkan routing
dan preferensi, bukan popularitas komunitas.

### 4.3 Route Planner

Dua mode utama:

#### A. Recommended Route

Input: - Titik mulai. - Titik akhir, atau pilihan loop/round trip. -
Target jarak untuk loop. - Profil: Road Bike, MTB, Gravel. - Preferensi:
hindari jalan besar/tol jika didukung data, pilih rute lebih datar atau
menantang jika didukung routing engine. - Jumlah alternatif.

Output: - Garis rute pada peta. - Jarak. - Estimasi durasi. - Elevation
gain jika data elevasi tersedia. - Ringkasan permukaan/jenis jalan hanya
jika data sumber mendukung. - Alternatif rute yang dapat dipilih.

Perilaku: - Pengguna memilih salah satu alternatif. - Pengguna dapat
mengedit waypoint lalu menghitung ulang. - Simpan rute dengan nama dan
deskripsi. - Tampilkan peringatan bahwa kondisi jalan dan akses dapat
berubah.

Catatan teknis: - GraphHopper harus dikonfigurasi dengan profile yang
sesuai untuk sepeda. Verifikasi profile yang benar-benar tersedia pada
versi dan konfigurasi yang dipasang. - Round-trip generator mungkin
membutuhkan algoritma atau layanan tambahan. Jangan mengasumsikan
endpoint GraphHopper standar otomatis menyediakan loop sesuai target
jarak. Implementasikan sebagai fase terpisah atau gunakan pendekatan
kandidat loop yang diuji. - Hindari jalan tol/terlarang melalui
konfigurasi routing dan validasi hasil. Jangan hanya mengandalkan filter
UI.

#### B. Manual Route

Pengguna dapat: - Tap peta untuk menambah waypoint. - Memilih titik awal
dan akhir. - Menambah, menghapus, dan mengurutkan waypoint. -
Memindahkan waypoint. - Undo dan redo. - Memilih mode mengikuti jalan
(snap/routing) atau garis lurus. - Menghitung ulang rute. - Melihat
jarak dan elevasi. - Menyimpan rute.

Definisi mode: - **Follow roads:** titik yang dibuat pengguna menjadi
waypoint; routing engine menghitung jalan di antaranya. - **Straight
line:** hubungkan titik langsung. Beri label jelas bahwa garis bukan
petunjuk jalan yang dapat dilalui. - Jangan menyebut tap-to-draw sebagai
"menggambar jalan manual" apabila sistem sebenarnya melakukan snapping
ke jalan.

### 4.4 Record / GPS Tracking

State machine:

`IDLE -> RECORDING -> PAUSED -> RECORDING -> COMPLETED`

Perilaku: - Tombol Start meminta izin lokasi yang diperlukan. -
Tampilkan status GPS dan akurasi. - Simpan titik GPS secara lokal selama
aktivitas. - Pause menghentikan akumulasi jarak dan durasi aktif. -
Resume melanjutkan sesi yang sama. - Finish menampilkan konfirmasi
sebelum menyelesaikan aktivitas. - Aktivitas selesai disimpan lokal
terlebih dahulu lalu masuk antrean sinkronisasi.

Data per titik: - latitude - longitude - altitude (nullable) - accuracy
(nullable) - speed (nullable) - heading (nullable) - recorded_at

Prinsip tracking: - Jangan mengandalkan koneksi internet untuk
merekam. - Jangan menghapus data lokal sebelum server mengonfirmasi
penyimpanan. - Tahan duplikasi saat retry dengan UUID/idempotency key. -
Simpan timestamp UTC. - Gunakan background location/foreground service
sesuai aturan Android dan iOS. - Tampilkan indikator bahwa tracking
aktif. - Tangani permission denied, lokasi mati, GPS tidak akurat,
aplikasi dihentikan OS, dan perangkat restart sesuai batas kemampuan
platform. - Uji dengan layar mati dan mode battery saver pada perangkat
nyata.

### 4.5 Activity Detail

Tampilkan: - Peta track. - Jarak. - Moving time dan elapsed time jika
dapat dihitung secara konsisten. - Average speed. - Maximum speed yang
sudah difilter. - Elevation gain jika data memadai. - Grafik kecepatan
dan elevasi jika tersedia. - Tanggal dan jenis aktivitas. - Catatan
pengguna. - Status sinkronisasi. - Visibilitas aktivitas.

### 4.6 Profile

Tampilkan: - Foto dan nama. - Bio singkat. - Total jarak. - Total
waktu. - Jumlah aktivitas. - Rute tersimpan. - Pengaturan unit
km/mile. - Pengaturan privasi. - Logout.

------------------------------------------------------------------------

## 5. Perhitungan GPS dan Kualitas Data

### 5.1 Jarak

Gunakan rumus geodesic seperti Haversine untuk jarak antar titik
berurutan. Total jarak adalah jumlah jarak segmen yang lolos validasi.

Jangan langsung menjumlahkan semua titik GPS mentah. Buat filter yang
mempertimbangkan: - Horizontal accuracy. - Timestamp dan interval. -
Lompatan posisi yang tidak masuk akal. - Kecepatan yang tidak wajar. -
Titik duplikat. - GPS drift saat pengguna diam.

Semua threshold harus configurable dan diuji di lapangan; jangan
mengunci angka tanpa pengujian perangkat.

### 5.2 Kecepatan

-   Gunakan speed dari GPS bila valid.
-   Bila menghitung dari jarak/waktu, abaikan segmen dengan waktu nol
    atau tidak valid.
-   Simpan raw data secara terpisah dari nilai hasil filter bila
    diperlukan.
-   Hindari menampilkan lonjakan sesaat sebagai max speed tanpa filter.

### 5.3 Elevasi

-   Altitude GPS ponsel dapat berisik.
-   Untuk MVP, elevation gain dapat dihitung dari data DEM/SRTM atau
    layanan elevation.
-   Terapkan smoothing dan threshold noise.
-   Tandai elevation sebagai estimasi.
-   Jangan menjanjikan akurasi elevasi setara perangkat barometrik.

### 5.4 Kalori

Kalori bukan metrik wajib MVP. Jika ditambahkan, sebut sebagai estimasi
dan gunakan data profil yang relevan. Jangan menampilkan angka presisi
palsu.

------------------------------------------------------------------------

## 6. Backend Laravel

### 6.1 Modul

-   Authentication
-   User/Profile
-   Route Management
-   Routing Proxy/Integration
-   Activity Recording
-   Activity Statistics
-   GPX Import/Export
-   Sync Management
-   Admin/Health Checks

### 6.2 Rancangan tabel awal

#### users

Gunakan tabel autentikasi Laravel standar, tambah field yang
diperlukan: - id - name - email - password - avatar_path nullable - bio
nullable - measurement_unit default `km` - created_at - updated_at

#### routes

-   id (UUID atau BIGINT; pilih satu konsisten)
-   user_id
-   name
-   description nullable
-   activity_type (`cycling`, `running`, `walking`, dll. sesuai
    dukungan)
-   routing_profile (`road_bike`, `mtb`, `gravel`)
-   route_type (`point_to_point`, `loop`, `manual`)
-   distance_meters
-   elevation_gain_meters nullable
-   estimated_duration_seconds nullable
-   encoded_polyline
-   start_latitude
-   start_longitude
-   end_latitude
-   end_longitude
-   visibility (`private`, `followers`, `public`)
-   created_at
-   updated_at

#### route_waypoints

-   id
-   route_id
-   sequence
-   latitude
-   longitude
-   name nullable
-   created_at
-   updated_at

#### activities

-   id (UUID direkomendasikan untuk sinkronisasi offline)
-   user_id
-   route_id nullable
-   name
-   activity_type
-   started_at
-   finished_at nullable
-   elapsed_seconds
-   moving_seconds nullable
-   distance_meters
-   elevation_gain_meters nullable
-   average_speed_mps nullable
-   max_speed_mps nullable
-   encoded_polyline nullable
-   status (`draft`, `completed`, `sync_pending`)
-   visibility
-   created_at
-   updated_at

#### activity_points

-   id
-   activity_id
-   sequence
-   latitude
-   longitude
-   altitude nullable
-   accuracy nullable
-   speed nullable
-   heading nullable
-   recorded_at
-   created_at

Index: - `routes(user_id, created_at)` -
`route_waypoints(route_id, sequence)` -
`activities(user_id, started_at)` -
`activity_points(activity_id, sequence)` - unique constraint untuk
`(activity_id, sequence)`

Pertimbangkan ukuran tabel activity_points. Untuk skala besar, lakukan
retensi, kompresi, partisi, atau penyimpanan track terkompresi setelah
kebutuhan operasional jelas. Jangan membuat satu row per detik tanpa
rencana pertumbuhan data.

### 6.3 API awal

Prefix: `/api/v1`

Auth: - `POST /auth/register` - `POST /auth/login` -
`POST /auth/logout` - `GET /me`

Routes: - `GET /routes` - `POST /routes` - `GET /routes/{route}` -
`PUT /routes/{route}` - `DELETE /routes/{route}` -
`POST /routes/recommend` - `POST /routes/{route}/export-gpx` -
`POST /routes/import-gpx`

Activities: - `GET /activities` - `POST /activities` -
`GET /activities/{activity}` -
`POST /activities/{activity}/points/batch` -
`POST /activities/{activity}/complete` - `DELETE /activities/{activity}`

Sync: - `POST /sync/activities` - Gunakan idempotency key atau UUID
aktivitas. - Batch upload titik dengan sequence yang konsisten. -
Response harus menyebut titik/aktivitas yang berhasil diterima.

API harus: - Memvalidasi koordinat latitude/longitude. - Memvalidasi
kepemilikan resource. - Menerapkan rate limiting. - Membatasi ukuran
batch dan payload. - Menggunakan pagination. - Menggunakan UTC pada
API. - Tidak menerima jarak/statistik dari client sebagai sumber
kebenaran tanpa validasi. Server dapat menghitung ulang atau menandainya
sebagai client-calculated.

------------------------------------------------------------------------

## 7. Integrasi Routing Engine

### 7.1 Alur Recommended Route

1.  Flutter mengirim koordinat awal/akhir, profile, dan preferensi ke
    Laravel.
2.  Laravel memvalidasi input.
3.  Laravel meneruskan permintaan ke GraphHopper.
4.  GraphHopper mengembalikan geometry, jarak, durasi, dan metadata yang
    tersedia.
5.  Laravel menormalisasi hasil.
6.  Flutter menggambar geometry di MapLibre.
7.  Pengguna menyimpan rute.

### 7.2 Alur Manual Route

1.  Pengguna menambahkan waypoint pada peta.
2.  Flutter mengirim daftar waypoint ke Laravel.
3.  Laravel meminta routing antar-waypoint ke GraphHopper.
4.  Sistem menggabungkan geometry segmen dengan urutan yang benar.
5.  Flutter menampilkan rute.
6.  Pengguna mengedit dan menghitung ulang.
7.  Rute disimpan setelah pengguna menekan Save.

### 7.3 Kontrak internal routing

Buat service abstraction di Laravel, misalnya
`RoutingProviderInterface`, agar GraphHopper dapat diganti tanpa
mengubah controller dan mobile API.

Response internal yang dinormalisasi: - `geometry` (encoded polyline
atau GeoJSON) - `distance_meters` - `duration_seconds` -
`elevation_gain_meters` nullable - `waypoints` - `warnings` - `provider`

Jangan mengekspos API key routing ke aplikasi Flutter.

------------------------------------------------------------------------

## 8. Penyimpanan Lokal dan Offline

Mobile harus mempunyai local database untuk: - Draft route. - Recorded
activity. - Activity points. - Sync queue. - Status upload.

Siklus sinkronisasi: 1. Aktivitas disimpan lokal. 2. Saat jaringan
tersedia, upload metadata. 3. Upload titik dalam batch. 4. Server
mengonfirmasi batch. 5. Tandai aktivitas synced hanya setelah semua data
diterima. 6. Retry dengan backoff. 7. Jangan membuat duplikasi saat
retry.

Jika pengguna logout, jangan otomatis menghapus aktivitas lokal yang
belum tersinkron tanpa konfirmasi.

------------------------------------------------------------------------

## 9. Privasi dan Keamanan

Lokasi adalah data sensitif. Terapkan sejak awal:

-   Aktivitas baru default private.
-   Pengguna dapat memilih public/private.
-   Jangan menampilkan titik rumah atau lokasi sensitif secara publik
    secara default.
-   Sediakan opsi privacy zone atau pemotongan titik awal/akhir sebagai
    pengembangan prioritas.
-   Gunakan HTTPS.
-   Gunakan autentikasi token yang aman.
-   Validasi kepemilikan semua route/activity.
-   Jangan menyimpan secret di repository.
-   Batasi akses file GPX.
-   Sediakan penghapusan aktivitas dan akun sesuai kebijakan retensi.
-   Minta permission lokasi dengan penjelasan yang jelas.
-   Ikuti kebijakan Google Play dan Apple untuk background location.

------------------------------------------------------------------------

## 10. UI/UX dan Design Direction

Arah visual: - Modern, sporty, bersih. - Peta menjadi fokus utama pada
Explore dan Record. - Kontras tinggi untuk angka metrik. - Tombol Record
mudah dijangkau. - Informasi penting tetap terbaca saat di luar
ruangan. - Gunakan komponen konsisten dan aksesibel. - Hindari menyalin
persis layout, ikon, atau aset brand lain.

Komponen utama: - Metric card. - Route summary card. - Activity card. -
Map controls. - GPS status indicator. - Bottom navigation. -
Empty/loading/error states. - Confirmation dialog untuk Finish/Delete.

Sediakan tema terang dan gelap bila waktu memungkinkan.

------------------------------------------------------------------------

## 11. Testing dan Acceptance Criteria

### 11.1 GPS Tracking

-   Start membuat aktivitas baru.
-   Pause menghentikan akumulasi moving time.
-   Resume melanjutkan aktivitas yang sama.
-   Finish menyelesaikan aktivitas.
-   Data tetap ada saat internet mati.
-   Data tetap ada setelah aplikasi dibuka ulang.
-   Tracking diuji ketika layar mati.
-   Permission denied ditangani dengan benar.
-   GPS accuracy buruk ditampilkan dan tidak menghasilkan jarak palsu
    yang besar.

### 11.2 Route Planner

-   Pengguna dapat memilih titik awal dan akhir.
-   Recommended route menghasilkan geometry yang dapat ditampilkan.
-   Manual route dapat menambah, menghapus, dan mengubah urutan
    waypoint.
-   Recalculate menghasilkan rute baru.
-   Jarak pada UI berasal dari response routing yang konsisten.
-   Save dan reopen mempertahankan geometry.
-   Kegagalan routing menampilkan pesan dan opsi retry.
-   Sistem tidak menampilkan jalan yang dilarang jika routing profile
    dikonfigurasi dengan benar.

### 11.3 Backend

-   User tidak dapat membaca/mengubah aktivitas milik user lain.
-   Retry upload tidak menggandakan titik.
-   Payload besar ditolak secara terkontrol.
-   Pagination bekerja.
-   API mengembalikan error format konsisten.
-   Queue failure dapat di-retry dan dipantau.

### 11.4 Perangkat

Uji minimal: - Android versi yang masih didukung. - Perangkat dengan GPS
baik dan sedang. - Layar mati. - Battery saver aktif. - Jaringan putus
saat tracking. - Aplikasi ditutup paksa dan dibuka kembali.

------------------------------------------------------------------------

## 12. Rencana Implementasi Bertahap

### Tahap 0 --- Project setup

-   Buat repository dan struktur folder.
-   Setup Flutter.
-   Setup Laravel 12 API.
-   Setup MySQL dan Redis.
-   Setup environment development.
-   Setup linting dan formatting.
-   Buat dokumentasi cara menjalankan.

### Tahap 1 --- Peta dan Route Planner

-   Tampilkan MapLibre.
-   Tampilkan lokasi pengguna.
-   Integrasikan GraphHopper.
-   Buat recommended route point-to-point.
-   Buat manual waypoint route.
-   Simpan dan tampilkan rute.

### Tahap 2 --- GPS Tracking

-   Permission handling.
-   Foreground/background tracking.
-   Local persistence.
-   Pause/resume/finish.
-   GPS filtering.
-   Activity detail.

### Tahap 3 --- Sinkronisasi

-   Auth.
-   Upload metadata dan point batches.
-   Retry dan idempotency.
-   Riwayat aktivitas dari server.

### Tahap 4 --- Penyempurnaan

-   GPX import/export.
-   Elevation profile.
-   Privacy controls.
-   Statistik mingguan.
-   Error monitoring dan performance testing.

### Tahap 5 --- Social features

-   Follow.
-   Feed.
-   Like/comment.
-   Clubs.
-   Events.
-   Leaderboard.
-   Heatmap setelah tersedia data dan kebijakan privasi yang matang.

### Catatan target satu hari

Dalam satu hari, target yang realistis adalah **prototype yang dapat
didemokan**, misalnya peta tampil, satu alur route planning berjalan,
dan tracking dasar diuji pada satu perangkat. Background GPS yang andal,
sinkronisasi tahan gangguan, kualitas routing, keamanan, dan pengujian
lintas perangkat memerlukan iterasi lanjutan. Jangan menyatakan MVP
production-ready hanya karena build berhasil.

------------------------------------------------------------------------

## 13. Struktur Repository yang Disarankan

``` text
velox/
├── mobile/
│   ├── lib/
│   │   ├── app/
│   │   ├── core/
│   │   │   ├── config/
│   │   │   ├── networking/
│   │   │   ├── storage/
│   │   │   ├── location/
│   │   │   └── map/
│   │   ├── features/
│   │   │   ├── auth/
│   │   │   ├── home/
│   │   │   ├── explore/
│   │   │   ├── route_planner/
│   │   │   ├── recording/
│   │   │   ├── activities/
│   │   │   └── profile/
│   │   └── main.dart
│   └── test/
├── backend/
│   ├── app/
│   ├── routes/
│   ├── database/
│   └── tests/
├── infrastructure/
│   ├── graphhopper/
│   ├── docker/
│   └── docs/
└── README.md
```

Pilih state management Flutter (misalnya Riverpod atau Bloc) dan gunakan
konsisten. Jangan mencampur banyak pola tanpa alasan.

------------------------------------------------------------------------

## 14. Instruksi Utama untuk AI Coding Assistant

Gunakan prompt berikut sebagai instruksi proyek:

> Kamu bertindak sebagai senior Flutter engineer, Laravel engineer, dan
> solution architect. Bangun aplikasi bernama VELOX berdasarkan dokumen
> spesifikasi ini.
>
> **Aturan kerja:**
>
> 1.  Baca seluruh spesifikasi sebelum menulis kode.
> 2.  Jangan membuat seluruh aplikasi dalam satu respons atau satu file
>     besar.
> 3.  Kerjakan secara bertahap dan pastikan setiap tahap dapat
>     dijalankan.
> 4.  Sebelum mengubah file, periksa struktur repository dan file yang
>     sudah ada.
> 5.  Jangan menimpa implementasi yang sudah bekerja tanpa alasan dan
>     penjelasan.
> 6.  Gunakan versi package yang kompatibel dan verifikasi API package
>     berdasarkan dokumentasi versi yang dipakai.
> 7.  Jangan mengarang method, endpoint, atau konfigurasi library.
> 8.  Pisahkan UI, domain/business logic, data layer, dan
>     infrastructure.
> 9.  Buat migration, model, validation, service, controller, API
>     resource, dan automated test untuk backend.
> 10. Buat unit/widget tests untuk logika penting di Flutter.
> 11. Tangani loading, empty, error, permission denied, offline, dan
>     retry.
> 12. Jangan menaruh secret atau API key di source code mobile.
> 13. Jangan menganggap GPS background berjalan hanya karena foreground
>     tracking berhasil. Uji pada perangkat nyata.
> 14. Jangan menghapus data lokal sebelum sinkronisasi server
>     terkonfirmasi.
> 15. Setelah setiap tahap, jalankan formatter, analyzer, test, dan
>     build yang relevan.
> 16. Laporkan file yang dibuat/diubah, perintah yang dijalankan, hasil
>     test, masalah tersisa, dan cara menjalankan.
> 17. Jika ada keputusan teknis yang belum ditentukan, jelaskan pilihan
>     dan dampaknya sebelum implementasi besar.
> 18. Prioritaskan aplikasi yang benar-benar berjalan daripada mockup
>     atau tombol palsu.
>
> **Urutan implementasi wajib:**
>
> -   Fase A: audit repository dan buat implementation plan.
> -   Fase B: setup Flutter dan Laravel API.
> -   Fase C: map screen dan lokasi pengguna.
> -   Fase D: route planning recommended dan manual.
> -   Fase E: penyimpanan route.
> -   Fase F: GPS tracking dan local persistence.
> -   Fase G: activity detail dan sinkronisasi.
> -   Fase H: testing, hardening, dan dokumentasi.
>
> Jangan lanjut ke fase berikutnya sebelum fase saat ini dapat
> dijalankan dan acceptance criteria-nya diperiksa. Jika ada dependensi
> eksternal yang belum tersedia, buat adapter/interface dan jelaskan
> cara konfigurasi; jangan berpura-pura integrasi sudah berhasil.

------------------------------------------------------------------------

## 15. Prompt Pertama untuk Memulai

Salin prompt ini ke AI coding assistant setelah menambahkan dokumen ini
ke konteks repository:

> Baca `VELOX_AI_BLUEPRINT.md` sampai selesai. Untuk langkah pertama,
> jangan langsung membuat semua fitur. Audit repository yang tersedia,
> identifikasi apakah Flutter dan Laravel sudah ada, periksa versi
> runtime dan package, lalu buat:
>
> 1.  Ringkasan kondisi repository.
> 2.  Arsitektur final yang sesuai dengan kondisi nyata.
> 3.  Daftar risiko dan dependency eksternal.
> 4.  Rencana implementasi per fase dan file yang akan dibuat.
> 5.  Acceptance criteria untuk fase pertama.
>
> Setelah menyampaikan rencana, mulai hanya Fase A dan Fase B jika saya
> menyetujuinya. Jangan menghapus atau mengganti kode yang sudah ada.

------------------------------------------------------------------------

## 16. Keputusan yang Masih Perlu Ditetapkan

Sebelum production, tetapkan:

-   Nama dan identitas brand final.
-   Android saja atau Android+iOS.
-   Apakah Laravel menggunakan project yang sudah ada atau repository
    baru.
-   Lokasi server GraphHopper dan wilayah data peta.
-   Penyedia tile map atau infrastruktur tile self-hosted.
-   Apakah route recommendation membutuhkan loop/round trip sejak MVP.
-   Kebijakan privasi dan visibilitas track.
-   Batas retensi raw GPS points.
-   Target jumlah pengguna dan aktivitas per hari.

------------------------------------------------------------------------

## 17. Definisi Selesai untuk MVP

MVP dinyatakan siap diuji oleh pengguna terbatas jika:

-   [ ] Pengguna dapat login.
-   [ ] Peta dapat ditampilkan dengan atribusi yang benar.
-   [ ] Lokasi pengguna dapat ditampilkan setelah izin diberikan.
-   [ ] Recommended route dapat dihitung dan ditampilkan.
-   [ ] Manual waypoint route dapat dibuat dan dihitung ulang.
-   [ ] Rute dapat disimpan dan dibuka kembali.
-   [ ] Aktivitas dapat direkam, pause, resume, dan finish.
-   [ ] Tracking tersimpan lokal ketika offline.
-   [ ] Aktivitas dapat disinkronkan tanpa duplikasi.
-   [ ] Detail aktivitas menampilkan track dan statistik dasar.
-   [ ] Akses data antar pengguna terlindungi.
-   [ ] Pengujian perangkat nyata dan dokumentasi setup tersedia.

**Prinsip akhir:** bangun fondasi peta, routing, GPS, dan penyimpanan
offline terlebih dahulu. Fitur sosial dan leaderboard menyusul setelah
data aktivitas dapat dipercaya.
