# DEVELOPMENT ACTIVITY LOG

## 21 Desember 2026

**Project:** hris_mobile (HRIS Mobile)

**Ringkasan:** Pembaruan data karyawan, struktur organisasi, fitur resign, lampiran, dan build aplikasi.

**Yang di-update:**
1. **Foto profil karyawan** bisa diubah HR lewat kamera, galeri, atau avatar, dan tampil konsisten di aplikasi.
2. **Struktur organisasi** dirapikan: Divisi sebagai induk, Departemen sebagai anak, dengan Ketua Divisi.
3. **Fitur Resign** dilengkapi: periode notice (tanggal mulai–akhir), lampiran surat (foto/PDF), persetujuan Leader/SLT lalu HR, dan HR bisa memasukkan data resign karyawan lama.
4. **Lampiran** dibuka lewat browser/Chrome atau tab web baru.
5. **Jabatan BOD** bisa ditandai HR dan muncul di Struktur Company.
6. **Perbaikan lain:** badge status dihapus, jenis kelamin bisa diedit, menu hapus karyawan dihapus, sesi akun yang dipakai di perangkat lain langsung diarahkan ke login.
7. **Build web dan APK** diperbarui ke versi 2.9.8.

---

## 22 Desember 2026

**Project:** hris_mobile (HRIS Mobile)

**Ringkasan:** Penyederhanaan tampilan, perbaikan pengumuman, dan pembaruan halaman Absen serta Settings.

**Yang di-update:**
1. **Hubungi Karyawan** dibuat lebih sederhana: kartu biasa berisi foto, nama, kontak, dan tombol chat.
2. **Pengumuman:** HR bisa mengatur apakah pengumuman boleh dikomentari, dan jam komentar memakai format AM/PM.
3. **Absen:** tampilan disederhanakan: peringatan "lewat jam masuk" dihapus, jam kerja masuk ke kartu utama, tombol **Detail Absen** menyatukan jam masuk/keluar/absen kedua/waktu kerja, **Menu Utama** berisi Tiket HR, Route Plan, Medical, Pay Slip, Kinerja, dan Resign dengan ikon dalam kotak (fitur lain yang tersisa ada di Menu Lainnya), dan **label Lokasi di kanan** bisa dibuka ke kiri dengan tombol Aktifkan Lokasi.
4. **Profil:** tab ke-5 bernama Profile dengan kartu profil berisi seluruh data user (akun, kepegawaian, pribadi, bank/BPJS) dan ikon edit; sapaan di Absen memakai first name + last name.
5. **Pin notifikasi** muncul di semua fitur dan lebih cepat tampil.
6. **Pemberi persetujuan cuti/izin:** Head Divisi tampil paling atas, lalu SLT.
7. **Ketua Divisi** bisa dipilih HR di master Divisi.
8. **Build web** diperbarui.
9. **Transisi halaman** diganti dari slide biasa menjadi efek fade + skala yang lebih modern.
10. **Web responsive:** meta viewport ditambahkan agar tampilan tidak nge-zoom saat dibuka di Android/iPhone.
11. **Company Regulation** dipindah ke halaman Absen (di bawah Lokasi) dalam bentuk daftar file dokumen yang bisa dibuka.
12. **Pusat notifikasi:** ikon lonceng di samping sapaan halaman Absen, dengan pin merah dan halaman Notifikasi yang menampung semua notifikasi.
13. **Login** bisa memakai username, first name, last name, atau nama lengkap; data akun `admins` sekarang punya kolom first name dan last name.
14. **Menu Profile HR** hanya menyisakan fitur yang belum ada di Menu Utama Absen (Tiket HR, Route Plan, Medical, Pay Slip, Kinerja, Resign dihapus dari Profile).
15. **Pemilih Tipe Request** di form cuti/izin dipoles menjadi sheet dengan ikon dan penanda pilihan.
16. **Kamera absen** memakai tampilan kamera aplikasi sendiri dengan panduan bentuk wajah dan animasi scan (bukan kamera bawaan HP).
17. **Regulasi Hari & Jam Kerja:** jam normal perusahaan, shift kerja (bisa ditugaskan ke karyawan), dan hari kerja per karyawan; karyawan tanpa shift memakai jam normal, dan daftar karyawan bisa dicari.
18. **Ubah Lokasi:** HR memilih karyawan lalu mengunci absennya ke salah satu lokasi kantor tertentu, melepasnya jadi bebas, atau membiarkannya ikut pengaturan perusahaan.
19. **Dokumen Pribadi:** karyawan bisa mengunggah CV, ijazah, sertifikat, dan dokumen lain dari halaman Profile; HR dapat melihat dan mengelolanya lewat Edit Karyawan.
20. **Halaman Profil:** header dihapus, kartu identitas selalu tampil dan seluruh data profil langsung ada di bawahnya (tanpa tombol Show/Hide).

---
