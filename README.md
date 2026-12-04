# DompetKU

Aplikasi Flutter untuk manajemen keuangan pribadi dengan identitas visual DompetKU.

## Fitur MVP

- Dashboard saldo, pemasukan, pengeluaran, tabungan, dan cicilan
- Pencatatan transaksi manual dan parser asisten bahasa Indonesia
- Konfirmasi sebelum transaksi bot disimpan
- Tabungan dan target penyimpanan
- Kredit, tenor, dan pembayaran cicilan
- Penyimpanan lokal dengan SharedPreferences
- Mode gelap dan pengaturan persetujuan AI

## Menjalankan

```powershell
flutter pub get
flutter run
```

## Pengujian

```powershell
flutter analyze
flutter test
```

## Menjalankan di Chrome

Web app `DompetKU Web` sudah terdaftar di Firebase dan konfigurasinya tersedia
di `lib/firebase_options.dart`. Untuk pengembangan, jalankan:

```powershell
flutter run -d chrome
```

Mode debug memakai App Check Web Debug Provider. Salin token yang muncul di
console browser, lalu daftarkan di Firebase Console > **App Check > Apps >
DompetKU Web > Manage debug tokens**. Jangan masukkan token debug ke GitHub.

Untuk build web produksi, daftarkan Web app dengan reCAPTCHA v3 di App Check
dan isi site key saat build:

```powershell
flutter build web --release --dart-define=APP_CHECK_RECAPTCHA_SITE_KEY=<site-key>
```

Jangan gunakan debug provider atau token debug pada situs produksi.

## Mengaktifkan asisten AI (Firebase Spark)

Asisten memakai Firebase AI Logic dengan Gemini Developer API dan memerlukan
koneksi internet. Integrasi ini tidak memakai Cloud Functions, Secret Manager,
atau API key Gemini di aplikasi, dan tidak mengharuskan upgrade ke Blaze.

1. Buka Firebase Console untuk project `dompetku-391b5`, lalu pilih **AI
   Services > AI Logic > Get started** dan pilih **Gemini Developer API**.
   Tunggu beberapa menit bila layanan baru saja diaktifkan.
2. Di **App Check**, daftarkan aplikasi Android dengan **Play Integrity**.
   Untuk pengembangan lokal, gunakan debug provider dan daftarkan debug token
   yang tercetak di log. Untuk iOS, daftarkan aplikasi dengan **DeviceCheck**;
   gunakan debug token saat pengembangan.
3. Persetujuan **Izinkan Asisten AI** harus aktif di aplikasi. Pesan dan
   ringkasan keuangan yang diperlukan untuk menjawab akan dikirim ke Gemini.
   Pada jalur gratis, Google dapat menggunakan konten untuk peningkatan produk
   sesuai ketentuan Google. Jangan kirim kata sandi atau data rahasia.
4. Firebase AI Logic mengirim permintaan melalui project Firebase. Pantau
   batas penggunaan Gemini di Google AI Studio dan Firebase Console. Kuota
   dapat mencakup permintaan dan token per menit/hari; kuota efektif berubah
   menurut model dan project. Error kuota di aplikasi menjelaskan pemulihan
   batas per menit serta jadwal reset harian yang umum (00.00 waktu Pasifik).
   Di pengaturan Firebase AI Logic, turunkan batas permintaan per pengguna
   (default yang terdokumentasi 100 permintaan/menit) agar penyalahgunaan
   satu pengguna tidak menghabiskan kapasitas bersama.

Transaksi yang diusulkan asisten hanya disimpan setelah pengguna menekan
**Simpan** pada kartu konfirmasi. Mengaktifkan AI Logic dan App Check di
Firebase Console tetap perlu dilakukan oleh pemilik project; perubahan lokal
ini tidak men-deploy layanan maupun mengunggah APK.

## Android

Integrasi Firebase memerlukan Android API 24 (Android 7.0) atau lebih baru.
Untuk memakai asisten AI pada APK release, pastikan aplikasi Android yang
terdaftar di Firebase Console > **App Check > Apps** memakai **Play Integrity**
dan konfigurasi provider-nya aktif. Cocokkan application ID
(`com.dompetku.dompetku`) serta sertifikat SHA-256 APK yang dipasang dengan
konfigurasi aplikasi Android di Firebase/Play Console. Build debug memakai
**Android Debug Provider**; daftarkan token debug Android yang tercetak di log
di halaman **App Check > Apps > Manage debug tokens**. APK release memakai Play
Integrity, bukan token debug.

Untuk distribusi APK langsung dari GitHub:

1. Buat satu keystore release yang tetap dan simpan di luar repository. Catat
   password keystore, alias, dan password key di password manager. Jangan commit
   file keystore atau password.
2. Daftarkan SHA-256 sertifikat release ke aplikasi Android di Firebase App
   Check. Untuk distribusi di luar Play Store, atur Play Integrity agar tidak
   mewajibkan `PLAY_RECOGNIZED` maupun `LICENSED`, dan pilih minimum device
   integrity **Device integrity**. Hubungkan Play Integrity API ke project
   Firebase yang sama melalui Play Console.
3. Tambahkan GitHub Actions repository secrets berikut:
   `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
   dan `ANDROID_KEY_PASSWORD`. `ANDROID_KEYSTORE_BASE64` adalah isi keystore
   yang dikodekan Base64 satu baris. PowerShell dapat menghasilkan nilainya:

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:USERPROFILE\dompetku-release.jks"))
   ```

Workflow release menggunakan secrets tersebut untuk menandatangani semua APK
dengan keystore yang sama. Workflow juga menyamakan versi APK dengan tag rilis
agar pemeriksaan update mengenali versi yang sudah terpasang. Setiap push ke
branch `main` atau `master` otomatis menjalankan build dan membuat GitHub
Release. Jangan bagikan secret atau keystore; kehilangan keystore dapat membuat
Android menolak pembaruan APK yang sudah dipasang.
