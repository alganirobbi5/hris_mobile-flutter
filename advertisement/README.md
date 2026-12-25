# Iklan Dignity HRIS

`dignity-hris-iklan.mp4`: 42 detik, 1920 × 1080 (16:9), 30 fps, H.264, audio AAC stereo 48 kHz.

## Ide

Setiap kertas di meja kantor akhirnya menjadi satu ponsel. Iklan dibuka dengan formulir cuti satu hari yang tertahan menunggu tanda tangan, meja lalu penuh kertas, dan semuanya terkumpul menjadi aplikasi Dignity.

| Detik | Babak | Isi |
| --- | --- | --- |
| 0–4 | Pembuka | "Cuti sehari. Ngurusnya berhari-hari." |
| 4–8 | Masalah | Absen, cuti, klaim, dan slip gaji tertimbun kertas |
| 8–12 | Solusi | Tumpukan kertas menjadi satu ponsel: "Sekarang cukup satu." |
| 12–17 | Absen | Peta area kantor, tombol absen, hasil absen |
| 17–23 | Cuti | Karyawan mengajukan, atasan menyetujui, notifikasi masuk |
| 23–27 | Struktur | Gedung perusahaan, naik lantai demi lantai |
| 27–31 | Fitur lain | Slip gaji, klaim medis, kinerja, tiket HR, izin keluar, laporan |
| 31–36 | Tiga peran | Karyawan, atasan, dan HR memakai data yang sama |
| 36–42 | Penutup | Logo, "Urusan kerja, beres di satu aplikasi.", ajakan memakai |

Temponya 120 BPM. Pada 30 fps, satu ketukan tepat 15 frame, sehingga pergantian adegan, sentuhan tombol, dan pukulan musik jatuh di titik yang sama.

## Cara pembuatannya

- **Tampilan aplikasi** direkam dari aplikasi aslinya, terhubung ke backend percobaan di komputer sendiri. Tidak ada layar yang digambar ulang. Tambahan di atasnya hanya bingkai ponsel, status bar, dan lingkaran penanda sentuhan pada tombol yang ditekan saat perekaman.
- **Gambar** dihitung per frame dengan WebGL2 (`source/film/mesin.js`): kamera dengan fokus lensa, bayangan lembut, dan motion blur dari rata-rata 36–56 sampel per frame. Penutup memakai 8 sampel.
- **Musik dan efek suara** disintesis dari nol oleh `source/audio/musik.mjs`, lalu diatur ke sekitar −14 LUFS.

## Merender ulang

Yang dibutuhkan: Node.js 20 atau lebih baru, FFmpeg di PATH, dan Google Chrome. Tidak ada paket npm yang perlu dipasang.

```
cd advertisement/source
node buat.mjs
```

Prosesnya sekitar 8 menit di laptop Ryzen 3 dengan grafis bawaan. Untuk mencoba perubahan dengan cepat:

```
node film/rakit.mjs --foto 90,300,640
node film/rakit.mjs --dari 360 --sampai 510 --sampel 8 --kecil --nama coba.mp4
node buat.mjs --hanya-gabung
```

Hasil percobaan ada di `advertisement/keluaran`. Bila Chrome terpasang di lokasi lain, isi variabel lingkungan `CHROME`. Tulisan tangan di kertas memakai huruf Segoe Print milik Windows; di sistem lain bentuknya akan berbeda.

## Mengubah isi

- Tulisan, waktu, dan gerak kamera: `source/film/film.js`, satu fungsi per babak.
- Kertas di babak awal: `source/film/kertas.js`.
- Nada dan efek suara: `source/audio/musik.mjs`.
- Ajakan di akhir belum memuat kontak atau alamat situs. Tambahkan di fungsi `penutup` pada `film.js`.

## Isi folder

| Lokasi | Isi |
| --- | --- |
| `source/film/klip` | Rekaman layar bergerak, dibongkar otomatis saat merender |
| `source/film/rekaman` | Gambar layar diam |
| `source/audio/musik.wav`, `efek.wav` | Musik dan efek suara terpisah |
| `source/audio/efek/` | Tiap efek suara sebagai berkas sendiri |
| `source/capture` | Skrip perekam layar dan pengisi data contoh |

Merekam ulang layar membutuhkan backend percobaan di `127.0.0.1` dengan database kosong. `seed_demo_test.dart` menolak berjalan ke alamat lain. Kata sandi akun percobaan dibaca dari variabel lingkungan `SANDI_UJI`.

Informasi hak pakai ada di [LISENSI.md](LISENSI.md).
