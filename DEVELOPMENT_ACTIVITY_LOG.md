# DEVELOPMENT ACTIVITY LOG

## 21 Desember 2026

### Project: hris_mobile
**Modul/Halaman:** Edit Karyawan

**Ringkasan:** Menghapus badge status aktif pada halaman Edit Karyawan karena seluruh karyawan yang bisa dipilih memang berstatus aktif, sehingga badge tersebut tidak berguna.

#### Fixed
- Tidak ada perubahan pada bagian ini.

#### Add
- Tidak ada perubahan pada bagian ini.

#### UI Update
- [x] Menghapus badge "Aktif/Nonaktif" pada kartu ringkasan karyawan terpilih di halaman Edit Karyawan.
- [x] Menghapus badge "Aktif/Nonaktif" pada daftar karyawan di sheet Pilih Karyawan.

#### Logic Update
- Tidak ada perubahan pada bagian ini.

#### Backend Update
- Tidak ada perubahan pada bagian ini.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- Tidak ada perubahan pada bagian ini.

**Commit terkait:**
- Menghapus badge status aktif di halaman edit karyawan

---

### Project: hris_mobile
**Modul/Halaman:** Edit Karyawan

**Ringkasan:** Menambahkan fitur ubah foto profil akun karyawan oleh HR pada halaman Edit Karyawan, dengan unggah ke server melalui `upload_avatar.php`.

#### Fixed
- Tidak ada perubahan pada bagian ini.

#### Add
- [x] Menambahkan `AvatarService` untuk mengunggah foto profil karyawan ke `upload_avatar.php`.
- [x] Menambahkan helper `avatarImageProvider` untuk menampilkan avatar dari data URL, URL http(s), atau path file terkelola.
- [x] Menambahkan test `avatar_service_test.dart` untuk payload unggah dan pesan penolakan server.

#### UI Update
- [x] Menampilkan foto profil karyawan pada kartu ringkasan terpilih di halaman Edit Karyawan.
- [x] Menambahkan tombol kamera pada foto profil untuk membuka pilihan Kamera/Galeri.
- [x] Menampilkan indikator proses saat foto sedang diunggah.
- [x] Menampilkan foto profil pada daftar karyawan di sheet Pilih Karyawan bila tersedia.

#### Logic Update
- [x] `KaryawanItem.copyWith` sekarang mendukung perubahan nilai `avatar`.
- [x] Setelah unggah berhasil, data karyawan terpilih dan daftar karyawan langsung diperbarui dengan avatar baru.

#### Backend Update
- Tidak ada perubahan pada bagian ini (memakai endpoint `upload_avatar.php` yang sudah tersedia).

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Mengintegrasikan halaman Edit Karyawan dengan endpoint `upload_avatar.php` untuk menyimpan foto ke akun karyawan.

**Commit terkait:**
- Menambahkan ubah foto profil karyawan di halaman edit karyawan

---

### Project: hris_mobile
**Modul/Halaman:** Kelola Divisi & Departemen, Tambah Karyawan, Edit Karyawan

**Ringkasan:** Menyamakan hierarki organisasi di seluruh form: Divisi sebagai induk dan Departemen sebagai anak, termasuk pemilihan tunggal divisi induk untuk departemen.

#### Fixed
- Tidak ada perubahan pada bagian ini.

#### Add
- Tidak ada perubahan pada bagian ini.

#### UI Update
- [x] Menukar urutan field pada form Tambah Karyawan: Divisi dipilih lebih dulu, lalu Departemen.
- [x] Menukar urutan field pada form Edit Karyawan: Divisi dipilih lebih dulu, lalu Departemen.
- [x] Mengubah sheet pemilihan divisi pada form Departemen menjadi pilihan tunggal "Divisi Induk".

#### Logic Update
- [x] Daftar Departemen kini difilter berdasarkan Divisi yang dipilih.
- [x] Saat Divisi berubah, Departemen direset dan otomatis dipilih bila divisi hanya memiliki satu departemen.
- [x] Form Departemen hanya menyimpan satu divisi induk, bukan beberapa divisi sekaligus.
- [x] Memperbarui test Tambah Karyawan sesuai alur Divisi lalu Departemen.

#### Backend Update
- Tidak ada perubahan pada bagian ini.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Menyesuaikan payload simpan departemen agar tetap kompatibel dengan `departments.php` (division_id dan division_ids berisi satu nilai).

**Commit terkait:**
- Membalik hierarki form organisasi menjadi divisi induk dan departemen anak

---

### Project: hris_mobile
**Modul/Halaman:** Resign (Pengajuan Resign, Resign HR, Persetujuan Resign)

**Ringkasan:** Menambahkan periode resign, lampiran surat resign (foto/PDF), alur persetujuan Leader/SLT sebelum HR, dan pembuatan data resign oleh HR.

#### Fixed
- Tidak ada perubahan pada bagian ini.

#### Add
- [x] Menambahkan `TambahResignScreen` untuk HR membuat data resign karyawan lama.
- [x] Menambahkan `ApprovalResignScreen` untuk Leader/SLT menyetujui atau menolak pengajuan resign.
- [x] Menambahkan menu Persetujuan Resign di Menu Lainnya untuk Leader/SLT.
- [x] Menambahkan test layanan resign untuk multipart, leader review, dan status menunggu leader.

#### UI Update
- [x] Menambahkan dua tanggal resign (mulai dan akhir periode notice) pada form karyawan dan form HR.
- [x] Menambahkan pemilih lampiran surat resign (foto/PDF) pada form karyawan dan form HR.
- [x] Menampilkan periode resign, nama lampiran, dan catatan Leader pada kartu pengajuan.
- [x] Menambahkan tombol Tambah Resign di halaman Resign HR.
- [x] Menampilkan status Menunggu Leader pada log pengajuan.

#### Logic Update
- [x] Alur resign: karyawan submit, Leader/SLT menyetujui, lalu HR memproses final.
- [x] HR hanya dapat menyetujui atau menolak pengajuan yang sudah lolos persetujuan Leader.
- [x] Data resign yang dibuat HR langsung berstatus final/disetujui.
- [x] Pembatalan pengajuan tetap diizinkan selama status menunggu Leader atau HR.
- [x] `ResignRequest` mendukung status `pending_leader`, periode resign, lampiran, dan catatan Leader.

#### Backend Update
- [x] `resign_requests.php` mendukung unggah lampiran multipart, periode resign, persetujuan Leader, dan pembuatan data oleh HR.

#### Database Update
- [x] Menambahkan kolom `resign_start_date`, `attachment`, `attachment_name`, `leader_id`, `leader_reviewed_at`, dan `leader_note` pada tabel `resign_requests` (dijalankan otomatis oleh endpoint).

#### Integration Update
- [x] Mengintegrasikan `ResignService` dengan `resign_requests.php` untuk unggah lampiran dan persetujuan dua tahap.

**Commit terkait:**
- Menambahkan alur resign berperiode dengan lampiran dan persetujuan leader

---

### Project: hris_mobile
**Modul/Halaman:** Semua fitur lampiran (Pratinjau Lampiran)

**Ringkasan:** Membuka lampiran server melalui browser eksternal (Chrome di perangkat) atau tab web baru agar jenis file tampil langsung sesuai dukungan browser.

#### Fixed
- Tidak ada perubahan pada bagian ini.

#### Add
- [x] Menambahkan helper `bukaLampiranDiBrowser` untuk membuka lampiran di browser/tab baru.
- [x] Menambahkan test helper peluncur lampiran.

#### UI Update
- [x] Mengetuk lampiran kini membuka browser eksternal di perangkat dan tab baru di web.
- [x] Tombol lihat pada daftar lampiran memakai jalur pembukaan yang sama.

#### Logic Update
- [x] Semua pembukaan lampiran remote dialihkan lewat helper browser sebelum jatuh ke pratinjau dalam aplikasi.
- [x] File lokal yang belum diunggah (data URL) tetap memakai pratinjau dalam aplikasi karena browser tidak bisa mengaksesnya.

#### Backend Update
- [x] `lampiran_file.php` mengirim PDF dan teks dengan `Content-Disposition: inline` agar tampil langsung di Chrome.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Menyatukan alur buka lampiran dari `LampiranPreview`, `LampiranDaftar`, dan `LampiranViewer`.

**Commit terkait:**
- Membuka semua lampiran lewat browser atau tab web baru

---

### Project: hris_mobile
**Modul/Halaman:** Build Web

**Ringkasan:** Membangun ulang versi web dari kode Flutter terbaru agar seluruh fitur dan tampilan web sama dengan aplikasi Flutter, lalu memperbarui arsip `web.zip`.

#### Fixed
- Tidak ada perubahan pada bagian ini.

#### Add
- Tidak ada perubahan pada bagian ini.

#### UI Update
- Tidak ada perubahan pada bagian ini.

#### Logic Update
- Tidak ada perubahan pada bagian ini (hanya artefak build, bukan kode sumber).

#### Backend Update
- Tidak ada perubahan pada bagian ini.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Memperbarui artefak `build/web` dari hasil `flutter build web` terbaru.
- [x] Membuat ulang `web.zip` dari hasil build terbaru agar siap dideploy.

**Commit terkait:**
- Menyamakan build web dengan kode Flutter terbaru

---

### Project: hris_mobile
**Modul/Halaman:** Edit Karyawan

**Ringkasan:** Menambahkan opsi Pilih Avatar pada fitur ubah foto profil karyawan, selain Kamera dan Galeri.

#### Fixed
- Tidak ada perubahan pada bagian ini.

#### Add
- Tidak ada perubahan pada bagian ini.

#### UI Update
- [x] Menambahkan opsi "Pilih Avatar" pada sheet ubah foto profil di halaman Edit Karyawan.

#### Logic Update
- [x] Avatar katalog dimuat dari asset lalu diunggah ke akun karyawan lewat `AvatarService`.
- [x] Proses unggah dari kamera, galeri, dan avatar katalog memakai satu fungsi `_unggahAvatar`.

#### Backend Update
- Tidak ada perubahan pada bagian ini.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Memakai `showAvatarPicker` dan `ProfileAvatarCatalog` yang sudah tersedia.

**Commit terkait:**
- Menambahkan pilihan avatar pada ubah foto profil karyawan

---

### Project: hris_mobile
**Modul/Halaman:** Edit Karyawan & Tambah Data Resign

**Ringkasan:** Memakai sheet pencarian karyawan yang sama pada form Tambah Data Resign HR seperti di halaman Edit Karyawan.

#### Fixed
- Tidak ada perubahan pada bagian ini.

#### Add
- [x] Menambahkan widget bersama `KaryawanPickerSheet` dan fungsi `showKaryawanPicker`.

#### UI Update
- [x] Form Tambah Data Resign memilih karyawan lewat sheet pencarian (nama, username, NIK), bukan dropdown.
- [x] Menampilkan nama karyawan terpilih beserta penanda nonaktif pada field.

#### Logic Update
- [x] Halaman Edit Karyawan memakai picker bersama tanpa mengubah perilaku pencarian.

#### Backend Update
- Tidak ada perubahan pada bagian ini.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- Tidak ada perubahan pada bagian ini.

**Commit terkait:**
- Menyamakan pemilih karyawan resign dengan pencarian di edit karyawan

---

### Project: hris_mobile
**Modul/Halaman:** Edit Karyawan

**Ringkasan:** Memperbaiki foto profil karyawan yang kembali ke default setelah halaman dibuka ulang, dan memastikan foto profil setiap karyawan tampil di daftar.

#### Fixed
- [x] Foto profil yang diunggah HR tidak lagi kembali ke default saat halaman Edit Karyawan dibuka ulang.

#### Add
- [x] Menambahkan test pembacaan field avatar pada data karyawan.

#### UI Update
- [x] Daftar pilih karyawan dan kartu karyawan terpilih menampilkan foto profil masing-masing karyawan dari server.

#### Logic Update
- [x] Data karyawan sekarang membawa nilai avatar pada setiap pemuatan ulang.

#### Backend Update
- [x] `employees.php` mengirim `u.avatar` dan memetakannya sebagai `avatar`/`avatar_url` pada respons karyawan.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Menghubungkan penyimpanan avatar di `users.avatar` dengan tampilan daftar karyawan di aplikasi.

**Commit terkait:**
- Menambahkan test pembacaan avatar pada data karyawan

---

### Project: hris_mobile
**Modul/Halaman:** Struktur Company (Kelola Divisi & Departemen)

**Ringkasan:** Menegaskan hierarki Divisi sebagai induk dan Departemen sebagai anak pada struktur company, serta menghapus tampilan departemen yang punya banyak divisi.

#### Fixed
- [x] Struktur company tidak lagi menampilkan departemen dengan beberapa divisi.

#### Add
- [x] Menambahkan test struktur untuk departemen dengan banyak relasi divisi.

#### UI Update
- [x] Node departemen hanya menampilkan satu divisi induk.
- [x] Daftar departemen hanya menampilkan satu chip divisi induk.

#### Logic Update
- [x] Parsing data organisasi menyimpan satu divisi induk utama per departemen.
- [x] Pohon struktur menempatkan setiap departemen hanya di bawah satu divisi.

#### Backend Update
- Tidak ada perubahan pada bagian ini.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- Tidak ada perubahan pada bagian ini.

**Commit terkait:**
- Memastikan struktur company memakai divisi sebagai induk departemen

---

### Project: hris_mobile
**Modul/Halaman:** Build APK & Web

**Ringkasan:** Membangun ulang APK release dan web dari kode terbaru, lalu memperbarui arsip `web.zip`.

#### Fixed
- Tidak ada perubahan pada bagian ini.

#### Add
- Tidak ada perubahan pada bagian ini.

#### UI Update
- Tidak ada perubahan pada bagian ini.

#### Logic Update
- Tidak ada perubahan pada bagian ini.

#### Backend Update
- Tidak ada perubahan pada bagian ini.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Build APK release berhasil dibuat (artefak lokal, tidak di-commit).
- [x] Artefak `build/web` diperbarui dari hasil build terbaru.
- [x] `web.zip` dibuat ulang dari hasil build terbaru.

**Commit terkait:**
- Memperbarui build web dari kode terbaru

---
