# DEVELOPMENT ACTIVITY LOG

## 21 Desember 2026

### Project: hris_mobile
**Modul/Halaman:** Edit Karyawan, Kelola Divisi & Departemen, Resign, Lampiran

**Ringkasan:** Pengerjaan fitur, perbaikan, dan build HRIS Mobile: pengelolaan foto profil karyawan, hierarki organisasi, alur resign, pembukaan lampiran, serta build APK dan web.

#### Fixed
- [x] Foto profil karyawan tidak kembali ke default setelah halaman Edit Karyawan dibuka ulang.
- [x] Foto profil di halaman Profil sendiri tidak lagi memakai cache lama saat server sudah punya foto terbaru.
- [x] Akun yang dipakai di perangkat lain menampilkan dialog OK lalu langsung diarahkan ke halaman login.
- [x] Edit pengumuman dari aplikasi web tidak lagi gagal dengan pesan "gagal terhubung ke server".
- [x] Struktur company tidak lagi menampilkan departemen yang punya beberapa divisi.

#### Add
- [x] Ubah foto profil karyawan oleh HR lewat kamera, galeri, atau avatar katalog.
- [x] Persetujuan resign dua tahap (Leader/SLT lalu HR) dan pembuatan data resign oleh HR.
- [x] Halaman Persetujuan Resign untuk Leader/SLT di Menu Lainnya.
- [x] Form edit Divisi dapat menambah banyak Departemen (pilih dari daftar).
- [x] HR dapat menandai jabatan sebagai BOD dari form Jabatan.
- [x] HR dapat mengajukan resign untuk akunnya sendiri dari menu Settings.

#### UI Update
- [x] Badge status aktif di halaman Edit Karyawan dihapus.
- [x] Form karyawan dan form departemen memakai urutan Divisi lalu Departemen.
- [x] Form resign memiliki periode tanggal dan lampiran surat resign (foto/PDF).
- [x] Lampiran dibuka di Chrome/browser atau tab web baru.
- [x] Foto profil karyawan tampil pada daftar karyawan dari server.
- [x] Form edit Departemen hanya menampilkan field nama.
- [x] Form edit karyawan HR menampilkan field Jenis Kelamin.
- [x] Menu Hapus Karyawan dihapus dari halaman Update Karyawan HR.
- [x] Node BOD di Struktur Company mengikuti jabatan yang ditandai HR, bukan daftar statis.
- [x] Kartu jabatan menampilkan badge BOD.
- [x] Form karyawan hanya memakai daftar divisi dan departemen dari database; daftar cadangan statis dihapus.
- [x] Departemen tanpa divisi tetap tampil dan dapat dipilih, dan dropdown departemen tidak terkunci saat data divisi kosong.

#### Logic Update
- [x] Daftar Departemen difilter berdasarkan Divisi yang dipilih.
- [x] Satu departemen hanya menyimpan satu divisi induk.
- [x] Alur resign berjalan dari karyawan, Leader/SLT, lalu HR.
- [x] Data resign yang dibuat HR langsung berstatus final.
- [x] Server menjadi sumber utama foto profil; cache lokal diperbarui dari server.
- [x] Perubahan foto dari halaman Profil (kamera, galeri, avatar) ikut diunggah ke server.
- [x] Halaman pengajuan resign self-service hanya menampilkan pengajuan milik sendiri (`scope=me`), termasuk untuk akun HR.
- [x] Relasi departemen-divisi diselaraskan saat form Divisi disimpan (termasuk departemen baru).
- [x] Pemetaan tipe notifikasi diperluas (absen, resign, regulasi, route plan, izin masuk ke cuti).
- [x] Polling notifikasi dipercepat dari 15 detik menjadi 5 detik agar pin cepat muncul.
- [x] Pin dibersihkan otomatis saat fitur dibuka dari menu.
- [x] Head Divisi diambil dari Ketua Divisi pada master divisi dan ditampilkan paling atas pada pilihan pemberi persetujuan.

#### Backend Update
- [x] `resign_requests.php` mendukung periode resign, lampiran multipart, persetujuan Leader, dan pembuatan data oleh HR.
- [x] `employees.php` mengirim `u.avatar` pada data karyawan.
- [x] `lampiran_file.php` menampilkan PDF dan teks secara inline.
- [x] `designations.php` menyimpan penanda `is_bod` dan hanya HR yang boleh mengubahnya.
- [x] `employees.php` mengirim nilai `gender` dan menerimanya saat HR mengubah karyawan.
- [x] `resign_requests.php` mendukung `scope=me` agar daftar self-service hanya berisi pengajuan sendiri.

#### Database Update
- [x] Menambahkan kolom periode resign, lampiran, dan catatan Leader pada tabel `resign_requests` (otomatis oleh endpoint).
- [x] Menambahkan kolom `is_bod` pada tabel jabatan (otomatis oleh endpoint `designations.php`).

#### Integration Update
- [x] Lampiran diarahkan ke browser eksternal/tab baru lewat `url_launcher`.
- [x] Foto profil disinkronkan antara halaman Edit Karyawan, server, dan halaman Profil.
- [x] Build web (`web.zip`) diperbarui dan APK release dibangun ulang.
- [x] Versi project dinaikkan ke 2.9.8+30.
- [x] Build web diperbarui ke versi 2.9.8 (build 30) dan `web.zip` dibuat ulang.
- [x] APK release dan web dibangun ulang setelah fitur penanda BOD.
- [x] APK release dan web dibangun ulang setelah penghapusan menu hapus karyawan.

**Commit terkait:**
- Menghapus badge status aktif di halaman edit karyawan
- Menambahkan ubah foto profil karyawan di halaman edit karyawan
- Membalik hierarki form organisasi menjadi divisi induk dan departemen anak
- Menambahkan alur resign berperiode dengan lampiran dan persetujuan leader
- Membuka semua lampiran lewat browser atau tab web baru
- Menyamakan build web dengan kode Flutter terbaru
- Menambahkan pilihan avatar pada ubah foto profil karyawan
- Menyamakan pemilih karyawan resign dengan pencarian di edit karyawan
- Menambahkan test pembacaan avatar pada data karyawan
- Memastikan struktur company memakai divisi sebagai induk departemen
- Memperbarui build web dari kode terbaru
- Menyinkronkan foto profil karyawan dengan server
- Menambahkan pengelolaan departemen pada edit divisi dan menyederhanakan edit departemen
- Menaikkan versi project ke 2.9.8
- Menangani sesi akun yang dipakai di perangkat lain
- Memperbarui build web ke versi 2.9.8
- Menambahkan penanda BOD pada master jabatan
- Memperbarui build web setelah fitur BOD
- Menyambungkan pilihan divisi dan departemen dengan data database
- Menambahkan jenis kelamin pada form edit karyawan
- Menambahkan pengajuan resign untuk akun HR
- Menghapus menu hapus karyawan di HR
- Memperbarui build web setelah penghapusan menu hapus karyawan
- Backend: Mendukung periode resign, lampiran surat, dan persetujuan leader
- Backend: Menampilkan PDF dan teks secara inline pada lampiran
- Backend: Mengirim foto profil karyawan pada data karyawan
- Backend: Menyimpan penanda BOD pada master jabatan
- Backend: Mendukung daftar resign milik sendiri untuk akun HR
- Backend: Mengirim data jenis kelamin pada karyawan

---

## 22 Desember 2026

### Project: hris_mobile
**Modul/Halaman:** Hubungi Karyawan, Pengumuman

**Ringkasan:** Penyederhanaan kartu Hubungi Karyawan dan penambahan pengaturan izin komentar pada pengumuman.

#### Fixed
- Tidak ada perubahan pada bagian ini.

#### Add
- [x] HR dapat mengatur izin komentar saat membuat atau mengedit pengumuman.
- [x] HR dapat memilih Ketua Divisi pada form Divisi.
- [x] Pintasan Pengajuan Cepat (Cuti/Izin, Tiket HR, Resign, Medical, Pay Slip, Kinerja) di halaman Absen.
- [x] Kartu profil di bagian atas halaman Settings dengan menu fitur di bawahnya.
- [x] Pin notifikasi merah kini tersedia di seluruh kartu menu fitur (Menu Lainnya dan Settings).

#### UI Update
- [x] Kartu di halaman Hubungi Karyawan disederhanakan menjadi kartu daftar biasa (avatar, nama, role, kontak, tombol chat).
- [x] Form pengumuman menampilkan switch "Izinkan Komentar".
- [x] Struktur Company dan kartu Divisi menampilkan nama Ketua Divisi.
- [x] Pin merah tampil pada ikon fitur di menu dan navigasi bawah.
- [x] Waktu komentar pengumuman ditampilkan dalam format AM/PM.
- [x] Dropdown pemberi persetujuan cuti/izin keluar menjadi "Pilih Head Pemberi Persetujuan" dengan grup Head Divisi lalu SLT.
- [x] Halaman Absen disederhanakan: peringatan lewat jam masuk dihapus dan jam kerja digabung ke kartu utama bersama tombol absen.
- [x] Profil dipindah dari header ke dalam halaman Settings (tampilan tetap sederhana).

#### Logic Update
- [x] Tombol komentar disembunyikan bila izin komentar dinonaktifkan.

#### Backend Update
- [x] `pengumuman.php`, `tambah_pengumuman.php`, dan `edit_pengumuman.php` mendukung pengaturan `allow_comments`.
- [x] `divisions.php` dan `CompanyMasterService` menyimpan serta mengirim data Ketua Divisi.
- [x] `tambah_pengumuman.php` dan `edit_pengumuman.php` mengizinkan header `X-Authorization` (CORS web) dan membaca data multipart dari `$_POST`.

#### Database Update
- [x] Menambahkan kolom `allow_comments` pada tabel `notices` (otomatis oleh endpoint pengumuman).
- [x] Menambahkan kolom `head_employee_id` pada tabel `divisions` (otomatis oleh endpoint `divisions.php`).

#### Integration Update
- [x] Build web diperbarui setelah penyederhanaan kartu Hubungi Karyawan.

**Commit terkait:**
- Menyederhanakan kartu Hubungi Karyawan
- Memperbarui build web setelah penyederhanaan kartu Hubungi Karyawan
- Menambahkan pengaturan izin komentar pada pengumuman
- Backend: Mendukung pengaturan izin komentar pada pengumuman
- Menambahkan ketua divisi pada struktur company
- Backend: Menyimpan ketua divisi pada master divisi
- Menampilkan pin notifikasi di semua fitur
- Memperjelas pesan gagal simpan pengumuman
- Backend: Memperbaiki edit pengumuman dari aplikasi web
- Menampilkan jam komentar pengumuman dalam format AM/PM
- Menghapus input nama departemen baru pada edit divisi
- Mengelompokkan pemberi persetujuan cuti dan izin keluar
- Menyederhanakan halaman absen dan menambahkan pintasan pengajuan
- Memindahkan profil ke dalam halaman Settings

---
