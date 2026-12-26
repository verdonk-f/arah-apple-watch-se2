# Arah — navigasi Apple Watch SE (generasi ke-2)

**Build GitHub Actions hanya untuk simulator.** Target watchOS 10 atau lebih baru, 40 dan 44 mm. Jangan gunakan prototipe untuk memandu perjalanan sebelum GPS, rute dan getaran diuji di perangkat fisik.

Ini port mandiri dari konsep navigasi [just-era/amazfit-balance2-nav](https://github.com/just-era/amazfit-balance2-nav/tree/5c781eb834c514af40e1912cd4f0c31758f98cc9) ([MIT](../LICENSE)). Apple Watch tidak dapat menjalankan APK, Zepp OS, atau perangkat lunak Huawei. Arah tidak memerlukan aplikasi Android atau server lokal. Tidak ada layanan pihak ketiga yang perlu dikonfigurasi.

## Alur yang dirancang

1. Tekan **Demo** untuk mencoba contoh tanpa GPS atau internet. **Lanjut** menyimulasikan perpindahan ke simpang berikutnya hingga tiba. Jalan pada peta demo fiktif.
2. Untuk rute nyata, masukkan nama tujuan dan kota, tekan **Cari**, pilih **Jalan kaki** atau **Mobil** dengan mengetuk tombol moda, lalu pilih hasil. Berikan izin lokasi saat aplikasi digunakan. Jam perlu koneksi melalui iPhone yang dipasangkan, Wi-Fi, atau seluler.
3. Biarkan aplikasi aktif. Halaman pertama menampilkan jarak ke belokan berikutnya dan instruksi dari Apple. Bahasa instruksi mengikuti layanan dan bahasa perangkat. Getaran dirancang pada ambang 150 dan 45 meter, saat keluar rute dan saat tiba. Jika keluar rute, tekan **Rute ulang** saat aman berhenti.
4. Geser ke kiri untuk melihat sketsa 500 meter berpusat pada titik hijau (posisi GPS), utara di atas. Pilih **Peta jalan** untuk peta Apple atau **Garis rute** untuk kembali. Geser kembali lalu tekan **Berhenti** untuk menghentikan GPS dan menghapus sesi.

## Batasan dibanding aplikasi asal

- Panduan berjalan di dalam Arah, bukan peluncur Apple Maps. MapKit memakai layanan Apple Maps untuk pencarian, perhitungan rute, instruksi dan peta dasar. Ketersediaan bergantung wilayah. Pencarian, posisi awal dan tujuan diproses layanan Apple. Arah tidak menyimpan riwayat ke disk.
- Setelah rute dimuat, geometri, instruksi, pencocokan GPS dan sketsa tersedia di memori tanpa jaringan selama sesi aktif. Tidak ada unduhan ubin peta, pencarian atau penghitungan ulang offline. Menutup aplikasi atau penghentian proses dapat menghapus rute.
- Tidak ada jaminan pembaruan di latar belakang atau saat pergelangan diturunkan. Akurasi dapat turun di persimpangan, jalan paralel dan jalur berulang. Belum ada penghitungan ulang otomatis, profil motor/bus, suara, favorit, rute alternatif, peringatan kecepatan, atau sinkronisasi Android.

## Menjalankan GitHub Actions

1. [Arah watchOS](../.github/workflows/arah-watchos.yml) berjalan saat pull request atau push ke `main` mengubah `watch-apple/` atau workflow tersebut. Setelah workflow ada di cabang default, gunakan **Actions → Arah watchOS → Run workflow** untuk menjalankan ulang secara manual. Tidak perlu kunci atau akun Apple.
2. Periksa kedua pekerjaan (40 dan 44 mm). Masing-masing memakai Xcode 16.4 dan simulator Apple Watch SE generasi kedua watchOS 11.5 pada [macOS 15](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-Readme.md). Jika perangkat itu tidak tersedia, pekerjaan gagal tanpa beralih ke model lain.
3. Di **Artifacts**, unduh hasil per ukuran dalam 7 hari. Buka berkas `.xcresult` di Xcode untuk memeriksa hasil yang tersedia, termasuk saat gagal. Ekstrak `Arah-simulator.app.zip` dan seret `Arah.app` ke simulator watchOS yang sesuai. Aplikasi ini bukan untuk jam fisik atau TestFlight. Tes demo tidak memverifikasi GPS, getaran, atau rute nyata.

## Pengujian lokal dan distribusi

1. Gunakan Mac dengan Xcode 16 atau lebih baru dan runtime simulator watchOS yang sesuai. Buka `watch-apple/Arah.xcodeproj`, pilih skema bersama **Arah**, lalu simulator Apple Watch SE 40 mm dan 44 mm. Tidak ada dependensi paket eksternal.
2. Jalankan Product → Build, lalu Product → Test. Target **ArahUITests** mencakup belok kiri → kanan → tiba dan berhenti → mulai lagi pada rute sintetis. Uji terpisah izin ditolak, GPS hilang, rute nyata, keluar rute, kehilangan jaringan setelah rute dimuat, dan pemulihan setelah layar redup.
3. Untuk jam fisik, perlu persetujuan pemilik tim Apple Developer, bundle ID unik, sertifikat dan provisioning yang sesuai. Pilih Team di Signing & Capabilities, aktifkan Developer Mode sesuai petunjuk Xcode dan gunakan Mac yang bisa menjangkau iPhone dan jam yang dipasangkan. Mac cloud saja tidak otomatis terhubung ke jam pribadi.
4. Jika memakai TestFlight, siapkan keanggotaan Apple Developer Program, konfigurasi distribusi watch-only dan App Store Connect, lalu minta persetujuan sebelum mengunggah. Tidak ada unggahan atau distribusi dalam arsip ini.
