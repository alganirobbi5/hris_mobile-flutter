# DEVELOPMENT ACTIVITY LOG

## 25 Desember 2026

### Project: hris_mobile
**Modul/Halaman:** Video iklan aplikasi (folder `advertisement`)

**Ringkasan:** Membuat video iklan Dignity HRIS berdurasi 42 detik dari tampilan aplikasi yang asli, lengkap dengan musik, efek suara, dan berkas sumbernya.

#### Add
- [x] **Video Iklan:** `advertisement/dignity-hris-iklan.mp4` berdurasi 42 detik, 1920x1080, 30 fps, video H.264 dan audio AAC.
- [x] **Video Iklan:** Tampilan absen, cuti, persetujuan, struktur perusahaan, slip gaji, klaim medis, kinerja, tiket HR, izin keluar, dan laporan direkam langsung dari aplikasi dengan data contoh.
- [x] **Video Iklan:** Musik dan efek suara dibuat sendiri tanpa sampel pihak lain; keterangan hak pakai dicatat di `advertisement/LISENSI.md`.
- [x] **Video Iklan:** Berkas sumber dan panduan merender ulang tersedia di `advertisement/source` dan `advertisement/README.md`.

**Commit terkait:**
- Menambahkan video iklan Dignity HRIS beserta berkas sumbernya

---

## 24 Desember 2026

### Project: hris_mobile
**Modul/Halaman:** Login, Loading setelah login, Dokumen Karyawan, Profil, Hubungi Karyawan, Cuti & Izin Keluar, Resign, Performance, Absen, Detail Absensi, Ubah Lokasi, Struktur Company, Notifikasi, Room Chat, Hari Libur, Super Admin, dan backend terkait

**Ringkasan:** Merapikan profil dan dokumen karyawan, mengarahkan persetujuan ke head divisi masing-masing, memperbaiki performance, menampilkan peta dan aturan lokasi absen per karyawan dan per divisi, serta memperbarui tampilan login, loading setelah login, dan Struktur Company, serta memeriksa dan memperbaiki fitur di seluruh aplikasi.

#### Fixed
- [x] **Dokumen Karyawan:** HR tidak lagi dapat mengunggah, mengubah, atau menghapus dokumen pribadi karyawan lain dari halaman Edit Karyawan.
- [x] **Profil:** Tombol Logout dan tanda versi aplikasi tidak lagi tampil di halaman edit profil.
- [x] **Profil:** Baris data yang tidak dapat diedit (Nama Perusahaan, Kode Perusahaan, Jabatan, Sisa Kuota Cuti) dihapus dari halaman edit profil.
- [x] **Profil:** `DashboardIdentityBadges` (logo dan nama perusahaan di kanan atas) tidak lagi menimpa header pada tab Profile; tab lain tetap menampilkannya.
- [x] **Profil:** Keterangan "Dapat dilihat HR" dihapus dari deskripsi kartu Dokumen Pribadi.
- [x] **Dokumen Pribadi:** Unggah dokumen pribadi tidak lagi menolak ekstensi di luar daftar tertentu dan tidak lagi membatasi ukuran 20 MB di level endpoint.
- [x] **Hubungi Karyawan:** `employees.php` kini memastikan kolom `location_locked` dan `locked_location_id` ada serta memilihnya secara dinamis, sehingga query daftar karyawan tidak gagal bila skema belum termigrasi.
- [x] **Hubungi Karyawan:** `KaryawanService.fetchAll` memiliki fallback ke `kontak_karyawan.php` bila `employees.php` gagal, sehingga Hubungi Karyawan tetap menampilkan daftar karyawan.
- [x] **Hubungi Karyawan:** `KontakKaryawanScreen` menampilkan pesan error dari service dan annotation `@override` ganda dihapus.
- [x] **Cuti & Izin Keluar:** SLT lama yang bukan ketua divisi tidak lagi diberi label "Head Divisi".
- [x] **Cuti & Izin Keluar:** Karyawan yang memimpin beberapa divisi tampil satu kali dengan nama divisi digabung.
- [x] **Cuti & Izin Keluar:** Pemberi persetujuan tidak lagi tertukar saat ID dari tabel berbeda bernilai sama; `user_id` diutamakan.
- [x] **Cuti & Izin Keluar:** Pilihan calon Head Divisi tidak lagi mencocokkan ID karyawan dengan ID akun.
- [x] **Cuti & Izin Keluar:** Pilihan pemberi persetujuan yang sudah tidak tersedia dikosongkan agar dipilih ulang.
- [x] **Ubah Lokasi:** Kegagalan memuat daftar karyawan kini menampilkan pesan error, bukan daftar kosong.
- [x] **Head Divisi:** Head yang terdaftar kini dapat meninjau performance; sebelumnya dianggap HR dan ditolak.
- [x] **Head Divisi:** Karyawan non-HR kini dapat mengajukan performance; sebelumnya pengecekan akses di backend gagal.
- [x] **Performance:** Upload lampiran performance tidak lagi gagal karena pengecekan akses lama di backend.
- [x] **Performance:** Head kini dapat membalas permintaan revisi atas pengajuannya sendiri.
- [x] **Absen:** Karyawan bebas lokasi tidak lagi ditolak saat absen pulang di luar kantor.
- [x] **Absen:** Karyawan yang dikunci ke satu lokasi kini diperiksa ke lokasi yang sama saat absen pulang.
- [x] **Absen:** Peta pada Detail Absensi kini menampilkan koordinat yang benar.
- [x] **Ubah Lokasi:** Efek sentuh pada daftar karyawan kini terlihat.
- [x] **Konfigurasi:** Kunci privat dihapus dari `fcm.local.php.example` dan diganti contoh kosong.
- [x] **Login:** Pesan wajib diisi langsung hilang setelah kolomnya diisi.
- [x] **Ubah Lokasi:** Daftar dan penghapusan lokasi kantor di Kelola Perusahaan tidak lagi gagal karena alamat endpoint yang salah.
- [x] **Cuti & Izin Keluar:** Riwayat Semua milik HR kini berisi data seluruh karyawan, bukan hanya milik HR sendiri.
- [x] **Room Chat:** Lampiran yang berhasil terkirim tidak lagi ditampilkan sebagai gagal.
- [x] **Lampiran:** Lampiran dibuka di browser lewat tautan sementara, dan foto di grup chat dimuat dengan akses akun.
- [x] **Super Admin:** Data profil kini dapat dimuat dan akun HR baru dapat dibuat.
- [x] **Notifikasi:** Notifikasi untuk satu penerima kini tersimpan; sebelumnya gagal tanpa pesan.
- [x] **Laporan:** `laporan_absensi_admin.php` dan `ringkasan_cuti.php` tidak lagi error.

#### Add
- [x] **Dokumen Karyawan:** Halaman Dokumen Karyawan di Settings HR menampilkan dokumen pribadi seluruh karyawan dikelompokkan per karyawan, dengan pencarian nama karyawan atau nama file dan aksi buka file.
- [x] **Dokumen Karyawan:** Endpoint `employee_documents.php` mendukung `?semua=1` untuk HR dengan menyertakan nama karyawan (`employee_name`) dan batasan `company_id`.
- [x] **Profil:** `AppVersion` dan `ProfileVersionFooter` menampilkan merek dan versi aplikasi (`HRIS Dignity V2.9.8`) di bawah tombol Logout pada halaman Profile karyawan maupun HR/super admin.
- [x] **Hubungi Karyawan:** Test fallback `fetchAll` dan test tampilan Hubungi Karyawan saat endpoint utama gagal.
- [x] **Cuti & Izin Keluar:** Penanda `is_head_divisi` dari server dibaca aplikasi, dengan daftar ketua divisi sebagai cadangan.
- [x] **Cuti & Izin Keluar:** Test dropdown untuk penanda server, pilihan yang tidak berlaku, dan pembacaan respons.
- [x] **Head Divisi:** Head divisi langsung terpilih bila hanya ada satu pilihan.
- [x] **Profil:** Ringkasan sisa cuti, masa kerja, dan status kepegawaian pada kartu profil.
- [x] **Performance:** Pesan yang jelas saat file gagal dibaca atau ukurannya melebihi batas server.
- [x] **Absen:** Peta posisi GPS dengan garis batas dari koordinat dan radius lokasi kantor.
- [x] **Absen:** Tombol untuk membuka lokasi di Google Maps.
- [x] **Ubah Lokasi:** Tombol "Atur per divisi" untuk membebaskan, mengunci ke satu lokasi, atau mengikuti pengaturan perusahaan.
- [x] **Peta:** Lapisan peta bersama yang memakai Google Maps, atau OpenStreetMap bila Google belum aktif atau gagal.
- [x] **Loading setelah login:** Kartu karyawan menampilkan foto profil, nama, jabatan, dan perusahaan pengguna; inisial dipakai bila belum ada foto.
- [x] **Struktur Company:** Pencarian divisi, departemen, dan nama karyawan pada tampilan struktur.

#### UI Update
- [x] **Dokumen Karyawan:** `PersonalDocumentsCard` memiliki mode `readOnly` yang menyembunyikan tombol Unggah Dokumen dan ikon hapus, menggantinya dengan ikon lihat dan keterangan hanya baca.
- [x] **Dokumen Karyawan:** Menu "Dokumen Karyawan" ditambahkan di kategori Manajemen Karyawan pada Settings HR.
- [x] **Profil:** `ProfileLogoutButton` dan `ProfileVersionFooter` ditempatkan berurutan di paling bawah `MenuLainnyaScreen` dan `SettingsScreen`.
- [x] **Profil:** Pemisah garis pada baris informasi tersisa di `ProfilScreen` disesuaikan agar tidak ada divider di baris terakhir.
- [x] **Profil:** `ProfilScreen` menampilkan langsung tampilan edit yang polos tanpa kartu identitas (`LanyardCard`) dan hint "Kartu identitas karyawan"; tampilan baca (`ProfileInfoCard`) tetap tampil langsung di tab Profile.
- [x] **Profil:** Pemuatan nama dan kode perusahaan untuk kartu identitas di `ProfilScreen` dihapus.
- [x] **Cuti & Izin Keluar:** Dropdown Pengajuan Cuti dan Izin Keluar hanya menampilkan Head Divisi.
- [x] **Cuti & Izin Keluar:** Pesan dan tombol Muat Ulang tampil saat tidak ada Head Divisi yang dapat dipilih.
- [x] **Cuti & Izin Keluar:** Teks SLT pada halaman cuti, izin keluar, persetujuan, dan detail riwayat diganti menjadi Head Divisi.
- [x] **Cuti & Izin Keluar:** Daftar kelola HR menandai SLT lama dengan "(bukan Head Divisi)".
- [x] **Ubah Lokasi:** Tombol Coba lagi ditambahkan saat daftar karyawan gagal dimuat.
- [x] **Head Divisi:** Istilah SLT dan SLT/Leader diganti menjadi Head/Atasan Divisi.
- [x] **Head Divisi:** Pesan khusus tampil bila head divisi pemohon belum ditetapkan.
- [x] **Profil:** Header profil memakai gradient tema dengan corak orbit dan gelombang.
- [x] **Profil:** Data profil dikelompokkan per bagian pada tab Profil dan halaman edit profil.
- [x] **Performance:** Setelah mengirim, daftar berpindah ke tab Pengajuan Saya.
- [x] **Absen:** Jam, langkah absen, dan tombol absen berada tepat di bawah peta.
- [x] **Ubah Lokasi:** Nama divisi tampil di daftar karyawan, dan perubahan divisi meminta konfirmasi.
- [x] **Peta:** Teks sumber dan hak cipta peta tampil pada kedua halaman.
- [x] **Login:** Tampilan baru dengan logo Dignity, avatar tim, sapaan sesuai jam, dan isian berikon.
- [x] **Login:** Gambar atas mengecil saat keyboard terbuka, dan tampilan dua kolom dipakai di layar lebar.
- [x] **Struktur Company:** Struktur ditampilkan sebagai gedung: BOD di atap, divisi sebagai lantai, departemen sebagai ruangan berisi foto karyawan, dan tombol lift untuk pindah lantai.
- [x] **Struktur Company:** Warna disederhanakan menjadi hitam, putih, abu, dan satu warna aksen pada seluruh tab.
- [x] **Super Admin:** Kartu Dokumen Pribadi disembunyikan karena akun Super Admin bukan karyawan.

#### Logic Update
- [x] **Dokumen Karyawan:** Karyawan tetap dapat mengunggah dan menghapus dokumen pribadinya sendiri dari halaman Profile/Menu Karyawan.
- [x] **Dokumen Karyawan:** Dokumen pada Edit Karyawan dibuka dalam mode read-only.
- [x] **Profil:** `ProfilScreen` tidak lagi memantau perubahan kuota cuti (`LeaveBalanceService.quotaRevision`) karena Sisa Kuota Cuti tidak ditampilkan di halaman edit profil.
- [x] **Dokumen Pribadi:** `PersonalDocumentsCard` memakai pemilih file tanpa filter ekstensi (`FileType.any`).
- [x] **Dokumen Pribadi:** `employee_documents.php` memanggil `UploadStorage::storeUploadedFile` tanpa batas ukuran aplikasi, mengikuti batas konfigurasi PHP server.
- [x] **Hubungi Karyawan:** `KaryawanService.fetchAll` menutup klien HTTP internal setelah selesai dan mencoba kedua endpoint secara berurutan.
- [x] **Cuti & Izin Keluar:** Kartu pemberi izin di halaman Cuti & Izin tidak menampilkan SLT lama yang bukan Head Divisi.
- [x] **Ubah Lokasi:** Pencarian karyawan mencakup nama, username, NIK, dan email.
- [x] **Head Divisi:** Cuti, izin keluar, dan performance hanya menampilkan head divisi pemohon.
- [x] **Head Divisi:** Ketua divisi dan karyawan tanpa divisi memilih dari head divisi lain.
- [x] **Profil:** Masa kerja dihitung dari tanggal bergabung.
- [x] **Performance:** Pemilik pengajuan dapat langsung membalas tanpa mengunduh lampirannya sendiri.
- [x] **Absen:** Tampilan dibedakan untuk karyawan terkunci, ikut perusahaan, dan bebas lokasi.
- [x] **Loading setelah login:** Foto profil diambil dari server, sehingga tampil juga di perangkat baru; loading tetap 3 sampai 4,5 detik.

#### Backend Update
- [x] **Dokumen Karyawan:** Aksi unggah dan hapus di `employee_documents.php` hanya diizinkan untuk `employee_id` milik akun yang login; HR tidak dapat mengubah dokumen karyawan lain.
- [x] **Dokumen Karyawan:** Response GET menyertakan `employee_name`, `employee_username`, `employee_nik`, dan penanda `read_only`.
- [x] **Dokumen Pribadi:** Daftar ekstensi yang diizinkan pada `employee_documents.php` dihapus; nama file tetap dibersihkan oleh `UploadStorage`.
- [x] **Hubungi Karyawan:** `employees.php` menambahkan helper `employeesEnsureColumns` dan `employeesLocationSelect` untuk query yang tahan terhadap perbedaan skema database.
- [x] **Cuti & Izin Keluar:** `cuti.php`, `leave-requests.php`, dan `izin_keluar.php` menolak pengajuan baru yang ditujukan kepada selain Head Divisi terdaftar.
- [x] **Cuti & Izin Keluar:** Persetujuan tanpa tujuan hanya dapat diputuskan Head Divisi; pengajuan lama yang sudah ditujukan kepada seorang SLT tetap dapat diselesaikan olehnya.
- [x] **Cuti & Izin Keluar:** Penambahan pemberi persetujuan ditolak bila karyawan belum menjadi ketua divisi di Struktur Company.
- [x] **Head Divisi:** Head diambil otomatis dari ketua divisi di Struktur Company.
- [x] **Head Divisi:** Pengajuan ke head divisi lain ditolak.
- [x] **Head Divisi:** Resign hanya terlihat dan diproses oleh head divisi karyawan; tanpa head langsung ke HR.
- [x] **Performance:** Lampiran dipindahkan langsung ke penyimpanan agar file besar tidak memenuhi memori.
- [x] **Performance:** Menambahkan `.user.ini` untuk batas upload 100 MB pada PHP-FPM/FastCGI.
- [x] **Absen:** Endpoint `lokasi_absen.php` memberi aturan lokasi milik pengguna yang login.
- [x] **Absen:** Absen masuk, absen pulang, dan peta memakai satu aturan lokasi yang sama.
- [x] **Ubah Lokasi:** Action `set_division_lock` pada `locations.php` untuk karyawan aktif di divisi dan perusahaan HR sendiri.
- [x] **Peta:** Endpoint `peta_google.php` mengambil peta dari Google tanpa mengirim API key ke aplikasi.
- [x] **Notifikasi:** Pengajuan cuti memberi tahu head dan HR; keputusan cuti dan izin keluar memberi tahu pemohon.
- [x] **Notifikasi:** Notifikasi ke HR dan head hanya dikirim di perusahaan yang sama.
- [x] **Keamanan:** Profil, pengaktifan kembali karyawan, dan penggantian foto dibatasi sesuai perusahaan dan peran.
- [x] **Keamanan:** No. KTP, NPWP, BPJS, rekening, alamat, dan kontak darurat karyawan lain tidak lagi dikirim ke karyawan biasa.
- [x] **Keamanan:** Unduhan absensi `export_excel.php` hanya untuk HR.
- [x] **Keamanan:** Lampiran hanya dapat dibuka oleh pemilik, HR, dan pihak yang berhak di fiturnya; akses langsung ke folder file ditutup.
- [x] **Keamanan:** Endpoint `lampiran_tautan.php` memberi tautan yang berlaku 15 menit untuk membuka lampiran di browser.
- [x] **Notifikasi:** Performance mengirim notifikasi saat pengajuan, pemilihan karyawan, revisi, komentar, dan tinjauan.
- [x] **Notifikasi:** Resign mengirim notifikasi saat pengajuan, pembatalan, keputusan head, dan keputusan HR.
- [x] **Room Chat:** Grup buatan pengguna dipisahkan dari grup perusahaan.
- [x] **Hari Libur:** Pengambilan kalender dibatasi 8 detik dan tidak diulang selama 6 jam bila gagal; libur perusahaan terlihat oleh semua karyawan.
- [x] **Edit Perusahaan:** Kode perusahaan yang sudah dipakai ditolak sebelum data disimpan.

#### Database Update
- [x] **Hubungi Karyawan:** Kolom `location_locked` dan `locked_location_id` dibuat otomatis bila belum ada pada tabel `employees`.

#### Integration Update
- [x] **Dokumen Karyawan:** `EmployeeDocumentService.fetch` mendukung parameter `semua` dan membaca nama karyawan dari respons server.
- [x] **Cuti & Izin Keluar:** Aturan backend diuji pada database MySQL sementara.
- [x] **Head Divisi:** 31 pemeriksaan endpoint lulus pada database MySQL sementara.
- [x] **Profil:** Tampilan diperiksa pada lebar 390 dan 320 piksel.
- [x] **Performance:** 21 pemeriksaan upload lulus pada PHP 8.3 dan 7.4 dengan database sementara.
- [x] **Absen:** 18 pemeriksaan endpoint lulus pada PHP 8.3 dan 7.4 dengan database sementara.
- [x] **Ubah Lokasi:** Pemeriksaan endpoint divisi lulus pada PHP 8.3 dan 7.4 dengan database sementara.
- [x] **Peta:** Alur Google lulus dengan server tiruan pada PHP 8.3 dan 7.4; belum diuji dengan API key asli.
- [x] **Semua modul:** Analyzer Dart bersih; test bertambah dari 325 menjadi 369 dan seluruhnya lulus.
- [x] **Build web:** `web.zip` diperbarui sampai pembatasan persetujuan ke Head Divisi.
- [x] **Login dan loading:** Tampilan diperiksa pada ukuran 390 dan 320 piksel; login juga pada lebar 1280 piksel.
- [x] **Semua modul:** 224 pemeriksaan layanan aplikasi lulus untuk Super Admin, HR, head, dan karyawan pada server lokal dengan database sementara (PHP 8.3).
- [x] **Lampiran:** Hak akses diperiksa untuk tanpa login, pemilik, karyawan lain, head, HR, dan HR perusahaan lain; penutupan folder file diuji pada Apache.

**Commit terkait:**
- Menambahkan halaman dokumen karyawan hanya baca untuk HR
- Backend: Membatasi perubahan dokumen pribadi pemiliknya dan menambahkan daftar semua dokumen
- Memindahkan logout dan versi aplikasi ke halaman Profile serta merapikan edit profil
- Menyederhanakan header dan tampilan edit profil
- Menghapus batasan jenis dan ukuran file pada dokumen pribadi
- Backend: Menghapus batasan jenis dan ukuran unggah dokumen pribadi
- Memperbaiki pemuatan daftar karyawan pada Hubungi Karyawan
- Backend: Menjaga query daftar karyawan tetap aman saat kolom lokasi belum ada
- Membatasi pemberi persetujuan cuti dan izin keluar hanya Head Divisi
- Backend: Membatasi pemberi persetujuan cuti dan izin keluar hanya Head Divisi
- Memperbaiki pencarian dan pesan gagal daftar karyawan pada Ubah Lokasi
- Mengganti SLT menjadi Head Divisi dan membatasi pilihan ke divisi sendiri
- Backend: Membatasi pemberi persetujuan ke head divisi pemohon sendiri
- Mempercantik tampilan profil dan edit profil
- Memperbaiki pengajuan performance untuk Head dan karyawan
- Backend: Memperbaiki upload lampiran performance
- Menerapkan desain peta pada halaman Absen sesuai kunci lokasi karyawan
- Backend: Menyamakan aturan lokasi absen masuk, pulang, dan peta
- Menambahkan pengaturan lokasi absen per divisi
- Backend: Menambahkan pengaturan lokasi absen per divisi
- Menyiapkan peta Google Maps pada halaman Absen dan Detail Absensi
- Backend: Menyiapkan peta Google Maps dengan API key di server
- Mencatat pembersihan file contoh konfigurasi Firebase
- Backend: Menghapus kunci asli dari file contoh konfigurasi Firebase
- Menggabungkan log development menjadi satu bagian per hari
- Memperbarui tampilan halaman login
- Menampilkan kartu karyawan dengan foto profil saat loading setelah login
- Mengubah tampilan Struktur Company menjadi gedung perusahaan
- Memperbaiki daftar lokasi kantor dan profil Super Admin
- Memperbaiki riwayat cuti semua karyawan dan lampiran chat
- Backend: Memperbaiki notifikasi cuti dan izin keluar yang tidak terkirim
- Backend: Membatasi akses data karyawan sesuai perusahaan dan peran
- Backend: Memisahkan grup chat buatan pengguna dari grup perusahaan
- Backend: Memperbaiki daftar hari libur yang lambat dan tidak lengkap
- Backend: Memperbaiki pembuatan akun HR, laporan absensi, dan data perusahaan
- Mencatat hasil pemeriksaan seluruh fitur aplikasi
- Membuka lampiran lewat tautan sementara yang aman
- Backend: Membatasi lampiran hanya untuk akun yang berhak
- Backend: Menambahkan notifikasi performance dan resign
- Mencatat pengamanan lampiran dan notifikasi baru

---
