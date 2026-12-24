# DEVELOPMENT ACTIVITY LOG

## 24 Desember 2026

### Project: hris_mobile
**Modul/Halaman:** Profile (Menu Karyawan), Edit Karyawan, Dokumen Karyawan, `employee_documents.php`

**Ringkasan:** Unggah dokumen pribadi karyawan dari Menu Karyawan dan akses baca saja bagi HR atas dokumen seluruh karyawan.

#### Fixed
- [x] HR tidak lagi dapat mengunggah, mengubah, atau menghapus dokumen pribadi karyawan lain dari halaman Edit Karyawan.

#### Add
- [x] Halaman Dokumen Karyawan di Settings HR menampilkan dokumen pribadi seluruh karyawan dikelompokkan per karyawan, dengan pencarian nama karyawan atau nama file dan aksi buka file.
- [x] Endpoint `employee_documents.php` mendukung `?semua=1` untuk HR dengan menyertakan nama karyawan (`employee_name`) dan batasan `company_id`.

#### UI Update
- [x] `PersonalDocumentsCard` memiliki mode `readOnly` yang menyembunyikan tombol Unggah Dokumen dan ikon hapus, menggantinya dengan ikon lihat dan keterangan hanya baca.
- [x] Menu "Dokumen Karyawan" ditambahkan di kategori Manajemen Karyawan pada Settings HR.

#### Logic Update
- [x] Karyawan tetap dapat mengunggah dan menghapus dokumen pribadinya sendiri dari halaman Profile/Menu Karyawan.
- [x] Dokumen pada Edit Karyawan dibuka dalam mode read-only.

#### Backend Update
- [x] Aksi unggah dan hapus di `employee_documents.php` hanya diizinkan untuk `employee_id` milik akun yang login; HR tidak dapat mengubah dokumen karyawan lain.
- [x] Response GET menyertakan `employee_name`, `employee_username`, `employee_nik`, dan penanda `read_only`.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] `EmployeeDocumentService.fetch` mendukung parameter `semua` dan membaca nama karyawan dari respons server.
- [x] Build web (`web.zip`) diperbarui; `flutter analyze` bersih dan seluruh test suite lulus 325 test.

**Commit terkait:**
- Menambahkan halaman dokumen karyawan hanya baca untuk HR
- Backend: Membatasi perubahan dokumen pribadi pemiliknya dan menambahkan daftar semua dokumen

---

### Project: hris_mobile
**Modul/Halaman:** Profile (tab ke-5), ProfilScreen (edit profil)

**Ringkasan:** Memindahkan tombol Logout dan tanda versi aplikasi ke paling bawah halaman Profile serta menyederhanakan halaman edit profil hanya berisi data yang dapat diubah.

#### Fixed
- [x] Tombol Logout dan tanda versi aplikasi tidak lagi tampil di halaman edit profil.
- [x] Baris data yang tidak dapat diedit (Nama Perusahaan, Kode Perusahaan, Jabatan, Sisa Kuota Cuti) dihapus dari halaman edit profil.

#### Add
- [x] `AppVersion` dan `ProfileVersionFooter` menampilkan merek dan versi aplikasi (`HRIS Dignity V2.9.8`) di bawah tombol Logout pada halaman Profile karyawan maupun HR/super admin.

#### UI Update
- [x] `ProfileLogoutButton` dan `ProfileVersionFooter` ditempatkan berurutan di paling bawah `MenuLainnyaScreen` dan `SettingsScreen`.
- [x] Pemisah garis pada baris informasi tersisa di `ProfilScreen` disesuaikan agar tidak ada divider di baris terakhir.

#### Logic Update
- [x] `ProfilScreen` tidak lagi memantau perubahan kuota cuti (`LeaveBalanceService.quotaRevision`) karena Sisa Kuota Cuti tidak ditampilkan di halaman edit profil.

#### Backend Update
- Tidak ada perubahan pada bagian ini.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Test profil, footer Profile, dan widget diperbarui; `flutter analyze` bersih dan seluruh test suite lulus 327 test.
- [x] Build web (`web.zip`) diperbarui.

**Commit terkait:**
- Memindahkan logout dan versi aplikasi ke halaman Profile serta merapikan edit profil

---

### Project: hris_mobile
**Modul/Halaman:** Profile (tab ke-5), ProfilScreen (edit profil), PersonalDocumentsCard

**Ringkasan:** Menghilangkan logo dan nama perusahaan di header tab Profile, menghapus keterangan "Dapat dilihat HR", dan menyederhanakan halaman edit profil tanpa kartu identitas.

#### Fixed
- [x] `DashboardIdentityBadges` (logo dan nama perusahaan di kanan atas) tidak lagi menimpa header pada tab Profile; tab lain tetap menampilkannya.
- [x] Keterangan "Dapat dilihat HR" dihapus dari deskripsi kartu Dokumen Pribadi.

#### Add
- Tidak ada perubahan pada bagian ini.

#### UI Update
- [x] `ProfilScreen` menampilkan langsung tampilan edit yang polos tanpa kartu identitas (`LanyardCard`) dan hint "Kartu identitas karyawan"; tampilan baca (`ProfileInfoCard`) tetap tampil langsung di tab Profile.
- [x] Pemuatan nama dan kode perusahaan untuk kartu identitas di `ProfilScreen` dihapus.

#### Logic Update
- Tidak ada perubahan pada bagian ini.

#### Backend Update
- Tidak ada perubahan pada bagian ini.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Test profil, footer Profile, dan akses dokumen diperbarui; `flutter analyze` bersih dan seluruh test suite lulus 328 test.
- [x] Build web (`web.zip`) diperbarui.

**Commit terkait:**
- Menyederhanakan header dan tampilan edit profil

---

### Project: hris_mobile
**Modul/Halaman:** Dokumen Pribadi, `employee_documents.php`

**Ringkasan:** Menghapus batasan jenis file dan ukuran file pada unggah dokumen pribadi karyawan.

#### Fixed
- [x] Unggah dokumen pribadi tidak lagi menolak ekstensi di luar daftar tertentu dan tidak lagi membatasi ukuran 20 MB di level endpoint.

#### Add
- Tidak ada perubahan pada bagian ini.

#### UI Update
- Tidak ada perubahan pada bagian ini.

#### Logic Update
- [x] `PersonalDocumentsCard` memakai pemilih file tanpa filter ekstensi (`FileType.any`).
- [x] `employee_documents.php` memanggil `UploadStorage::storeUploadedFile` tanpa batas ukuran aplikasi, mengikuti batas konfigurasi PHP server.

#### Backend Update
- [x] Daftar ekstensi yang diizinkan pada `employee_documents.php` dihapus; nama file tetap dibersihkan oleh `UploadStorage`.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Test dokumen pribadi diperbarui dengan kasus ekstensi bebas; `flutter analyze`, `php -l`, dan seluruh test suite lulus 329 test.
- [x] Build web (`web.zip`) diperbarui.

**Commit terkait:**
- Menghapus batasan jenis dan ukuran file pada dokumen pribadi
- Backend: Menghapus batasan jenis dan ukuran unggah dokumen pribadi

---
