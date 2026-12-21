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
