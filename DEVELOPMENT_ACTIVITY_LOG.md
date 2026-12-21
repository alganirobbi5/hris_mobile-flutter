# DEVELOPMENT ACTIVITY LOG

## 21 Desember 2026

**Project:** hris_mobile

**Ringkasan:** Pengerjaan fitur, perbaikan, dan build HRIS Mobile pada hari ini.

**Perubahan:**
- Merapikan halaman Edit Karyawan: badge status aktif dihapus, foto profil karyawan bisa diubah HR lewat kamera, galeri, atau avatar katalog, dan foto profil tiap karyawan tampil dari server.
- Menyamakan hierarki organisasi menjadi Divisi sebagai induk dan Departemen sebagai anak di seluruh form serta Struktur Company.
- Menambahkan periode resign, lampiran surat resign (foto/PDF), alur persetujuan Leader/SLT lalu HR, dan pembuatan data resign oleh HR.
- Membuka semua lampiran lewat Chrome/browser atau tab web baru, dengan PDF dan teks tampil langsung di browser.
- Memakai sheet pencarian karyawan yang sama pada form Tambah Data Resign.
- Membangun ulang APK release dan web (`web.zip`).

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
- Backend: Mendukung periode resign, lampiran surat, dan persetujuan leader
- Backend: Menampilkan PDF dan teks secara inline pada lampiran
- Backend: Mengirim foto profil karyawan pada data karyawan
