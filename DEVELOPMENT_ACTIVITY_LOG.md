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
