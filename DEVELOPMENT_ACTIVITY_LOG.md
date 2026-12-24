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

### Project: hris_mobile
**Modul/Halaman:** Hubungi Karyawan, `KaryawanService`, `employees.php`

**Ringkasan:** Memperbaiki kegagalan memuat daftar karyawan pada Hubungi Karyawan akibat kolom kunci lokasi yang belum tersedia di database server.

#### Fixed
- [x] `employees.php` kini memastikan kolom `location_locked` dan `locked_location_id` ada serta memilihnya secara dinamis, sehingga query daftar karyawan tidak gagal bila skema belum termigrasi.
- [x] `KaryawanService.fetchAll` memiliki fallback ke `kontak_karyawan.php` bila `employees.php` gagal, sehingga Hubungi Karyawan tetap menampilkan daftar karyawan.
- [x] `KontakKaryawanScreen` menampilkan pesan error dari service dan annotation `@override` ganda dihapus.

#### Add
- [x] Test fallback `fetchAll` dan test tampilan Hubungi Karyawan saat endpoint utama gagal.

#### UI Update
- Tidak ada perubahan pada bagian ini.

#### Logic Update
- [x] `KaryawanService.fetchAll` menutup klien HTTP internal setelah selesai dan mencoba kedua endpoint secara berurutan.

#### Backend Update
- [x] `employees.php` menambahkan helper `employeesEnsureColumns` dan `employeesLocationSelect` untuk query yang tahan terhadap perbedaan skema database.

#### Database Update
- [x] Kolom `location_locked` dan `locked_location_id` dibuat otomatis bila belum ada pada tabel `employees`.

#### Integration Update
- [x] `flutter analyze`, `php -l`, dan seluruh test suite lulus 331 test.
- [x] Build web (`web.zip`) diperbarui.

**Commit terkait:**
- Memperbaiki pemuatan daftar karyawan pada Hubungi Karyawan
- Backend: Menjaga query daftar karyawan tetap aman saat kolom lokasi belum ada

---

### Project: hris_mobile
**Modul/Halaman:** Pengajuan Cuti, Izin Keluar, Persetujuan, `LeaveLeaderService`

**Ringkasan:** Pemberi persetujuan cuti dan izin keluar kini hanya Head Divisi, dijaga di aplikasi maupun backend.

#### Fixed
- [x] SLT lama yang bukan ketua divisi tidak lagi diberi label "Head Divisi".
- [x] Karyawan yang memimpin beberapa divisi tampil satu kali dengan nama divisi digabung.
- [x] Pemberi persetujuan tidak lagi tertukar saat ID dari tabel berbeda bernilai sama; `user_id` diutamakan.
- [x] Pilihan calon Head Divisi tidak lagi mencocokkan ID karyawan dengan ID akun.
- [x] Pilihan pemberi persetujuan yang sudah tidak tersedia dikosongkan agar dipilih ulang.

#### Add
- [x] Penanda `is_head_divisi` dari server dibaca aplikasi, dengan daftar ketua divisi sebagai cadangan.
- [x] Test dropdown untuk penanda server, pilihan yang tidak berlaku, dan pembacaan respons.

#### UI Update
- [x] Dropdown Pengajuan Cuti dan Izin Keluar hanya menampilkan Head Divisi.
- [x] Pesan dan tombol Muat Ulang tampil saat tidak ada Head Divisi yang dapat dipilih.
- [x] Teks SLT pada halaman cuti, izin keluar, persetujuan, dan detail riwayat diganti menjadi Head Divisi.
- [x] Daftar kelola HR menandai SLT lama dengan "(bukan Head Divisi)".

#### Logic Update
- [x] Kartu pemberi izin di halaman Cuti & Izin tidak menampilkan SLT lama yang bukan Head Divisi.

#### Backend Update
- [x] `cuti.php`, `leave-requests.php`, dan `izin_keluar.php` menolak pengajuan baru yang ditujukan kepada selain Head Divisi terdaftar.
- [x] Persetujuan tanpa tujuan hanya dapat diputuskan Head Divisi; pengajuan lama yang sudah ditujukan kepada seorang SLT tetap dapat diselesaikan olehnya.
- [x] Penambahan pemberi persetujuan ditolak bila karyawan belum menjadi ketua divisi di Struktur Company.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Aturan backend diuji pada database MySQL sementara; `php -l`, analyzer Dart, dan seluruh test suite lulus 334 test.
- [x] Build web (`web.zip`) diperbarui.

**Commit terkait:**
- Membatasi pemberi persetujuan cuti dan izin keluar hanya Head Divisi
- Backend: Membatasi pemberi persetujuan cuti dan izin keluar hanya Head Divisi

---

### Project: hris_mobile
**Modul/Halaman:** Ubah Lokasi

**Ringkasan:** Memperluas pencarian karyawan dan menampilkan kegagalan memuat daftar karyawan.

#### Fixed
- [x] Kegagalan memuat daftar karyawan kini menampilkan pesan error, bukan daftar kosong.

#### Add
- Tidak ada perubahan pada bagian ini.

#### UI Update
- [x] Tombol Coba lagi ditambahkan saat daftar karyawan gagal dimuat.

#### Logic Update
- [x] Pencarian karyawan mencakup nama, username, NIK, dan email.

#### Backend Update
- Tidak ada perubahan pada bagian ini.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Analyzer Dart bersih dan seluruh test suite lulus 334 test; belum ada test khusus untuk halaman ini.

**Commit terkait:**
- Memperbaiki pencarian dan pesan gagal daftar karyawan pada Ubah Lokasi

---

### Project: hris_mobile
**Modul/Halaman:** Persetujuan Cuti, Izin Keluar, Performance, dan Resign

**Ringkasan:** Mengganti istilah SLT menjadi Head/Atasan Divisi dan membatasi tujuan pengajuan ke head divisi pemohon sendiri.

#### Fixed
- [x] Head yang terdaftar kini dapat meninjau performance; sebelumnya dianggap HR dan ditolak.
- [x] Karyawan non-HR kini dapat mengajukan performance; sebelumnya pengecekan akses di backend gagal.

#### Add
- [x] Head divisi langsung terpilih bila hanya ada satu pilihan.

#### UI Update
- [x] Istilah SLT dan SLT/Leader diganti menjadi Head/Atasan Divisi.
- [x] Pesan khusus tampil bila head divisi pemohon belum ditetapkan.

#### Logic Update
- [x] Cuti, izin keluar, dan performance hanya menampilkan head divisi pemohon.
- [x] Ketua divisi dan karyawan tanpa divisi memilih dari head divisi lain.

#### Backend Update
- [x] Head diambil otomatis dari ketua divisi di Struktur Company.
- [x] Pengajuan ke head divisi lain ditolak.
- [x] Resign hanya terlihat dan diproses oleh head divisi karyawan; tanpa head langsung ke HR.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] 31 pemeriksaan endpoint lulus pada database MySQL sementara; analyzer Dart bersih dan 336 test lulus.

**Commit terkait:**
- Mengganti SLT menjadi Head Divisi dan membatasi pilihan ke divisi sendiri
- Backend: Membatasi pemberi persetujuan ke head divisi pemohon sendiri

---

### Project: hris_mobile
**Modul/Halaman:** Profil dan Edit Profil

**Ringkasan:** Mendesain ulang tampilan profil dengan warna tema aplikasi.

#### Fixed
- Tidak ada perubahan pada bagian ini.

#### Add
- [x] Ringkasan sisa cuti, masa kerja, dan status kepegawaian pada kartu profil.

#### UI Update
- [x] Header profil memakai gradient tema dengan corak orbit dan gelombang.
- [x] Data profil dikelompokkan per bagian pada tab Profil dan halaman edit profil.

#### Logic Update
- [x] Masa kerja dihitung dari tanggal bergabung.

#### Backend Update
- Tidak ada perubahan pada bagian ini.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Tampilan diperiksa pada lebar 390 dan 320 piksel; analyzer Dart bersih dan 338 test lulus.

**Commit terkait:**
- Mempercantik tampilan profil dan edit profil

---

### Project: hris_mobile
**Modul/Halaman:** Performance Management

**Ringkasan:** Head Divisi dan karyawan dapat mengajukan performance tanpa saling menunggu, serta perbaikan upload lampiran.

#### Fixed
- [x] Upload lampiran performance tidak lagi gagal karena pengecekan akses lama di backend.
- [x] Head kini dapat membalas permintaan revisi atas pengajuannya sendiri.

#### Add
- [x] Pesan yang jelas saat file gagal dibaca atau ukurannya melebihi batas server.

#### UI Update
- [x] Setelah mengirim, daftar berpindah ke tab Pengajuan Saya.

#### Logic Update
- [x] Pemilik pengajuan dapat langsung membalas tanpa mengunduh lampirannya sendiri.

#### Backend Update
- [x] Lampiran dipindahkan langsung ke penyimpanan agar file besar tidak memenuhi memori.
- [x] Menambahkan `.user.ini` untuk batas upload 100 MB pada PHP-FPM/FastCGI.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] 21 pemeriksaan upload lulus pada PHP 8.3 dan 7.4 dengan database sementara; analyzer Dart bersih dan 341 test lulus.

**Commit terkait:**
- Memperbaiki pengajuan performance untuk Head dan karyawan
- Backend: Memperbaiki upload lampiran performance

---

### Project: hris_mobile
**Modul/Halaman:** Absen

**Ringkasan:** Halaman Absen memakai desain peta dengan batas lokasi sesuai aturan tiap karyawan.

#### Fixed
- [x] Karyawan bebas lokasi tidak lagi ditolak saat absen pulang di luar kantor.
- [x] Karyawan yang dikunci ke satu lokasi kini diperiksa ke lokasi yang sama saat absen pulang.
- [x] Peta pada Detail Absensi kini menampilkan koordinat yang benar.

#### Add
- [x] Peta posisi GPS dengan garis batas dari koordinat dan radius lokasi kantor.
- [x] Tombol untuk membuka lokasi di Google Maps.

#### UI Update
- [x] Jam, langkah absen, dan tombol absen berada tepat di bawah peta.

#### Logic Update
- [x] Tampilan dibedakan untuk karyawan terkunci, ikut perusahaan, dan bebas lokasi.

#### Backend Update
- [x] Endpoint `lokasi_absen.php` memberi aturan lokasi milik pengguna yang login.
- [x] Absen masuk, absen pulang, dan peta memakai satu aturan lokasi yang sama.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] 18 pemeriksaan endpoint lulus pada PHP 8.3 dan 7.4 dengan database sementara; analyzer Dart bersih dan 349 test lulus.

**Commit terkait:**
- Menerapkan desain peta pada halaman Absen sesuai kunci lokasi karyawan
- Backend: Menyamakan aturan lokasi absen masuk, pulang, dan peta

---

### Project: hris_mobile
**Modul/Halaman:** Ubah Lokasi

**Ringkasan:** HR dapat mengatur lokasi absen seluruh karyawan satu divisi sekaligus.

#### Fixed
- [x] Efek sentuh pada daftar karyawan kini terlihat.

#### Add
- [x] Tombol "Atur per divisi" untuk membebaskan, mengunci ke satu lokasi, atau mengikuti pengaturan perusahaan.

#### UI Update
- [x] Nama divisi tampil di daftar karyawan, dan perubahan divisi meminta konfirmasi.

#### Logic Update
- Tidak ada perubahan pada bagian ini.

#### Backend Update
- [x] Action `set_division_lock` pada `locations.php` untuk karyawan aktif di divisi dan perusahaan HR sendiri.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Pemeriksaan endpoint divisi lulus pada PHP 8.3 dan 7.4 dengan database sementara.

**Commit terkait:**
- Menambahkan pengaturan lokasi absen per divisi
- Backend: Menambahkan pengaturan lokasi absen per divisi

---

### Project: hris_mobile
**Modul/Halaman:** Absen dan Detail Absensi

**Ringkasan:** Peta dapat memakai gambar Google Maps setelah API key dipasang di server.

#### Fixed
- Tidak ada perubahan pada bagian ini.

#### Add
- [x] Lapisan peta bersama yang memakai Google Maps, atau OpenStreetMap bila Google belum aktif atau gagal.

#### UI Update
- [x] Teks sumber dan hak cipta peta tampil pada kedua halaman.

#### Logic Update
- Tidak ada perubahan pada bagian ini.

#### Backend Update
- [x] Endpoint `peta_google.php` mengambil peta dari Google tanpa mengirim API key ke aplikasi.

#### Database Update
- Tidak ada perubahan pada bagian ini.

#### Integration Update
- [x] Alur Google lulus dengan server tiruan pada PHP 8.3 dan 7.4; belum diuji dengan API key asli.
- [x] Analyzer Dart bersih dan 354 test lulus.

**Commit terkait:**
- Menyiapkan peta Google Maps pada halaman Absen dan Detail Absensi
- Backend: Menyiapkan peta Google Maps dengan API key di server

---

### Project: hris_mobile
**Modul/Halaman:** Backend - Konfigurasi notifikasi

**Ringkasan:** File contoh konfigurasi Firebase tidak lagi memuat kunci asli.

#### Fixed
- [x] Kunci privat dihapus dari `fcm.local.php.example` dan diganti contoh kosong.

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
- Tidak ada perubahan pada bagian ini.

**Commit terkait:**
- Mencatat pembersihan file contoh konfigurasi Firebase
- Backend: Menghapus kunci asli dari file contoh konfigurasi Firebase

---
