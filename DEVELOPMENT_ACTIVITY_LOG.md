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
