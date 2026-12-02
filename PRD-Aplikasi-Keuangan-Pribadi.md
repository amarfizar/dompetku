# PRD: Aplikasi Manajemen Keuangan Pribadi dengan Asisten AI Gemini

**Nama kerja produk:** DompetKu (dapat diganti)
**Platform:** Android & iOS (Flutter)
**Lingkungan pengembangan:** Visual Studio Code
**Versi dokumen:** 1.0 | **Tanggal:** 2 Desember 2026

## 1. Ringkasan Produk

DompetKu adalah aplikasi mobile untuk mengelola keuangan pribadi secara lengkap: mencatat pemasukan dan pengeluaran, mengatur tabungan dan target, serta memantau cicilan atau kredit barang. Keunggulan utamanya adalah **asisten AI berbasis Gemini** yang dapat mencatat transaksi dari bahasa sehari-hari (misalnya ‘tadi beli bakso 25 ribu’), menjawab pertanyaan tentang data keuangan, dan memberi saran penghematan yang dipersonalisasi.

## 2. Latar Belakang dan Masalah

- Banyak orang tidak konsisten mencatat keuangan karena input manual terasa merepotkan.
- Cicilan atau kredit barang sering terlupa jatuh temponya dan sulit dipantau total bebannya.
- Data keuangan ada tetapi tidak diolah menjadi wawasan yang mudah dipahami.
- Aplikasi pencatat yang ada cenderung kaku dan tidak interaktif.

## 3. Tujuan dan Metrik Keberhasilan

| Tujuan | Metrik | Target (3 bulan setelah rilis) |
|---|---|---|
| Mempermudah pencatatan | Waktu rata-rata mencatat satu transaksi | Kurang dari 10 detik via bot, kurang dari 30 detik manual |
| Meningkatkan konsistensi | Pengguna aktif mencatat minimal 4 hari per minggu | Minimal 40% |
| Akurasi bot | Transaksi hasil bot yang dikonfirmasi tanpa diedit | Minimal 85% |
| Disiplin cicilan | Pembayaran cicilan tercatat tepat waktu | Minimal 90% |
| Retensi | Pengguna aktif di hari ke-30 | Minimal 30% |

## 4. Target Pengguna

**Persona utama:** pelajar, mahasiswa, pekerja muda, dan keluarga kecil (usia 18–40 tahun) yang ingin mengatur uang bulanan, menabung untuk tujuan tertentu, dan memiliki cicilan barang atau paylater.

**Kebutuhan utama:** pencatatan cepat, gambaran jelas ke mana uang pergi, pengingat tagihan, dan saran praktis tanpa istilah keuangan yang rumit.

## 5. Ruang Lingkup

**Termasuk (MVP):** pencatatan pemasukan dan pengeluaran, multi-dompet, kategori, tabungan dan target, kredit/cicilan barang, laporan dan grafik, bot AI Gemini, notifikasi pengingat, penyimpanan data lokal dengan opsi backup, kunci PIN/biometrik.

**Tidak termasuk (rilis awal):** integrasi langsung ke rekening bank atau e-wallet, investasi saham/reksa dana, berbagi keuangan antar-pengguna, versi web.

## 6. Kebutuhan Fungsional

### 6.1 Manajemen Pemasukan dan Pengeluaran

- Tambah, ubah, hapus transaksi (jumlah, kategori, tanggal, dompet, catatan, foto struk opsional).
- Kategori bawaan (makan, transportasi, belanja, tagihan, gaji, dan lain-lain) serta kategori kustom.
- Transaksi berulang (gaji bulanan, langganan).
- Transfer antar-dompet (tunai, rekening bank, e-wallet).
- Pencarian dan filter berdasarkan tanggal, kategori, dompet, dan nominal.

### 6.2 Anggaran (Budget)

- Batas anggaran bulanan per kategori.
- Indikator progres dan peringatan saat pemakaian mencapai 80% dan 100%.

### 6.3 Tabungan dan Target

- Buat target tabungan (nama, nominal target, tenggat, gambar opsional).
- Setor dan tarik dana ke target; progres dalam persen dan estimasi tanggal tercapai.
- Saran nominal setoran bulanan berdasarkan tenggat.

### 6.4 Kredit dan Cicilan Barang

- Catat barang kredit: nama barang, harga tunai, uang muka, tenor, cicilan per bulan, bunga/biaya, tanggal jatuh tempo, penyedia (toko, leasing, paylater).
- Jadwal cicilan otomatis dengan status: belum bayar, lunas, terlambat.
- Tombol Bayar Cicilan yang otomatis membuat transaksi pengeluaran.
- Ringkasan total sisa utang, total cicilan bulan ini, dan perkiraan tanggal lunas.
- Notifikasi pengingat H-3 dan H-1 sebelum jatuh tempo.

### 6.5 Dashboard dan Laporan

- Dashboard: saldo total, pemasukan vs pengeluaran bulan ini, anggaran, cicilan terdekat, progres tabungan.
- Grafik: pie per kategori, tren bulanan, perbandingan antar-bulan.
- Ekspor laporan ke PDF dan CSV.

### 6.6 Asisten AI (Gemini)

**A. Input data otomatis (bahasa natural)**

- Pengguna mengetik atau berbicara, misalnya: ‘tadi makan siang 30 ribu pakai gopay’, ‘gajian 5 juta masuk BCA’, ‘beli HP kredit 12 bulan cicilan 450 ribu’.
- Bot mengekstrak jenis transaksi, nominal, kategori, dompet, tanggal, dan catatan.
- **Wajib ada kartu konfirmasi** sebelum data disimpan; pengguna dapat mengedit atau membatalkan.
- Mendukung beberapa transaksi sekaligus dalam satu pesan.
- Opsional (fase lanjutan): membaca foto struk (multimodal) dan input suara.

**B. Pencarian dan penyajian data**

- Contoh pertanyaan: ‘Berapa pengeluaran makan bulan ini?’, ‘Tampilkan 5 transaksi terbesar minggu lalu’, ‘Kapan cicilan HP lunas?’.
- Jawaban berupa teks ringkas, tabel mini, atau grafik di dalam chat, dengan tautan ke layar detail.

**C. Saran dan wawasan keuangan**

- Analisis pola pengeluaran, deteksi kategori yang boros, dan saran penghematan.
- Rekomendasi besar tabungan bulanan dan peringatan jika total cicilan melebihi batas sehat (misalnya lebih dari 30% pemasukan).
- Ringkasan mingguan/bulanan otomatis.
- Disclaimer bahwa saran bersifat informatif, bukan nasihat keuangan profesional.

**D. Batasan perilaku bot**

- Bot tidak menyimpan, mengubah, atau menghapus data tanpa konfirmasi pengguna.
- Bot hanya menjawab seputar keuangan pengguna dan topik keuangan umum.
- Jika informasi kurang (misalnya nominal tidak disebut), bot bertanya balik dan tidak menebak.
- Riwayat chat dapat dihapus pengguna kapan saja.

### 6.7 Notifikasi

- Pengingat jatuh tempo cicilan dan tagihan.
- Peringatan anggaran hampir habis.
- Pengingat harian untuk mencatat transaksi (dapat dimatikan).

### 6.8 Pengaturan dan Keamanan

- Kunci aplikasi dengan PIN dan biometrik.
- Mata uang (default Rupiah), format tanggal, bahasa Indonesia.
- Backup dan restore data; mode gelap.

## 7. Kebutuhan Non-Fungsional

| Aspek | Persyaratan |
|---|---|
| Performa | Aplikasi terbuka kurang dari 2 detik; respons bot kurang dari 5 detik pada koneksi normal |
| Offline | Pencatatan manual, dashboard, dan cicilan berfungsi tanpa internet; bot butuh internet |
| Keamanan | Data lokal terenkripsi; API key Gemini tidak disimpan di dalam aplikasi produksi |
| Privasi | Hanya data relevan yang dikirim ke Gemini; persetujuan eksplisit sebelum fitur AI dipakai pertama kali |
| Kompatibilitas | Android 8.0+ dan iOS 13+ |
| Aksesibilitas | Ukuran teks dapat diatur, kontras warna memadai |
| Skala data | Tetap lancar dengan minimal 50.000 transaksi |

## 8. Arsitektur dan Teknologi

| Komponen | Pilihan |
|---|---|
| Framework | Flutter (Dart), dikembangkan di VS Code |
| State management | Riverpod (alternatif: Bloc) |
| Database lokal | Drift (SQLite) atau Isar |
| Backend ringan (disarankan) | Firebase (Auth, Firestore untuk backup, Cloud Functions sebagai proxy Gemini) |
| AI | Gemini API (misalnya model Gemini Flash untuk respons cepat dan biaya rendah) |
| Grafik | fl_chart |
| Notifikasi | flutter_local_notifications |
| Keamanan | local_auth, flutter_secure_storage |
| Ekspor | pdf, csv |

**Ekstensi VS Code yang disarankan:** Flutter, Dart, Error Lens, Awesome Flutter Snippets.

**Struktur folder (clean architecture sederhana):** folder `lib` berisi `core` (tema, util, konstanta), `data` (database, repository, model), `domain` (entitas, use case), `features` (transaksi, anggaran, tabungan, kredit, laporan, asisten_ai, pengaturan), dan `main.dart`.

### Desain Integrasi Gemini

1. Pengguna mengirim pesan di chat.
2. Aplikasi menyusun prompt: instruksi sistem plus ringkasan konteks keuangan yang relevan (kategori, dompet, bulan berjalan).
3. Permintaan dikirim ke Gemini melalui backend proxy (Cloud Functions) agar API key aman.
4. Gunakan **function calling** dengan fungsi seperti `tambah_transaksi`, `cari_transaksi`, `ringkasan_pengeluaran`, `info_cicilan`, dan `saran_hemat`.
5. Gemini mengembalikan pemanggilan fungsi terstruktur (JSON); aplikasi memvalidasi lalu menampilkan kartu konfirmasi.
6. Setelah disetujui, data disimpan ke database lokal; hasil pencarian dieksekusi secara lokal lalu dikirim balik ke Gemini untuk dirangkai menjadi jawaban natural.

**Catatan penting:** pada tahap pengembangan awal, API key boleh dipakai langsung dari sisi klien, tetapi jangan dirilis ke produksi dengan cara itu karena key dapat diekstrak dari aplikasi.

## 9. Model Data (Garis Besar)

| Entitas | Atribut utama |
|---|---|
| Dompet | id, nama, jenis, saldo awal |
| Kategori | id, nama, jenis (masuk/keluar), ikon, warna |
| Transaksi | id, jenis, nominal, kategori_id, dompet_id, tanggal, catatan, sumber (manual/bot), struk |
| Anggaran | id, kategori_id, bulan, batas |
| TargetTabungan | id, nama, target, terkumpul, tenggat |
| KreditBarang | id, nama_barang, harga, uang_muka, tenor, cicilan, bunga, tanggal_mulai, penyedia |
| Cicilan | id, kredit_id, jatuh_tempo, nominal, status, transaksi_id |
| PesanChat | id, peran, isi, waktu, aksi_terkait |

## 10. Alur Pengguna Utama

1. **Onboarding:** pengenalan singkat, pilih mata uang, buat dompet pertama, atur PIN, persetujuan fitur AI.
2. **Catat lewat bot:** buka tab Asisten, ketik kalimat, cek kartu konfirmasi, simpan.
3. **Tambah kredit:** isi data barang dan tenor, jadwal cicilan dibuat otomatis, pengingat aktif.
4. **Tinjau bulanan:** buka dashboard, lihat laporan, tanya bot tentang kondisi keuangan bulan ini.

## 11. Navigasi dan Layar

Bottom navigation: **Beranda, Transaksi, Asisten AI, Tabungan & Kredit, Pengaturan**. Tombol aksi cepat (+) di beranda untuk menambah transaksi manual.

## 12. Rencana Rilis dan Milestone

| Fase | Durasi | Cakupan |
|---|---|---|
| Fase 1: Fondasi | 2 minggu | Setup proyek, database, tema, CRUD transaksi, dompet, kategori |
| Fase 2: Inti keuangan | 3 minggu | Anggaran, tabungan, kredit dan cicilan, notifikasi, dashboard |
| Fase 3: Asisten AI | 3 minggu | Integrasi Gemini, function calling, konfirmasi, chat UI, pencarian data, saran |
| Fase 4: Penyempurnaan | 2 minggu | Laporan dan ekspor, keamanan, backup, pengujian, perbaikan bug |
| Fase 5: Rilis | 1 minggu | Uji beta, publikasi Play Store/App Store |
| Fase 6 (lanjutan) | Menyusul | Scan struk, input suara, widget layar utama |

## 13. Risiko dan Mitigasi

| Risiko | Dampak | Mitigasi |
|---|---|---|
| Bot salah mengekstrak data | Data keuangan keliru | Konfirmasi wajib, validasi nominal, mudah diedit |
| Kebocoran API key | Biaya membengkak | Proxy backend, pembatasan kuota per pengguna |
| Kekhawatiran privasi | Pengguna enggan memakai AI | Persetujuan eksplisit, kirim data seminimal mungkin, jelaskan penggunaan data |
| Biaya API Gemini | Biaya operasional naik | Pakai model Flash, batasi panjang konteks, caching, kuota harian |
| Kehilangan data lokal | Pengguna kecewa | Backup otomatis dan ekspor |
| Saran AI dianggap nasihat resmi | Risiko kepercayaan | Disclaimer dan bahasa yang netral |

## 14. Kriteria Penerimaan (Contoh)

- Pesan ‘beli kopi 20 ribu’ menghasilkan kartu konfirmasi berisi pengeluaran Rp20.000 kategori Makan & Minum, dan tersimpan hanya setelah dikonfirmasi.
- Pertanyaan tentang total pengeluaran transportasi bulan ini menghasilkan angka yang sama dengan laporan di layar Transaksi.
- Menandai cicilan lunas otomatis membuat transaksi pengeluaran dan memperbarui sisa utang.
- Notifikasi jatuh tempo muncul tepat H-3 dan H-1.
- Aplikasi tetap dapat mencatat transaksi manual tanpa internet.

## 15. Pertanyaan Terbuka

- Apakah data perlu sinkron antar-perangkat sejak versi awal, atau cukup backup manual?
- Apakah aplikasi dipakai pribadi saja atau dirilis ke publik (memengaruhi kebijakan privasi dan model biaya AI)?
- Apakah diperlukan dukungan multi-mata uang?
- Apakah ada rencana monetisasi (gratis dengan kuota AI, atau langganan premium)?
