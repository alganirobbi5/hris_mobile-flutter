// Rekaman layar asli untuk iklan. Urutan penting: pengajuan cuti Laras direkam
// lebih dulu, lalu disetujui Nadia, lalu notifikasinya difoto.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hris_mobile/screens/absen_screen.dart';
import 'package:hris_mobile/screens/absen_success_screen.dart';
import 'package:hris_mobile/screens/approval_cuti_screen.dart';
import 'package:hris_mobile/screens/cuti_screen.dart';
import 'package:hris_mobile/screens/hr_ticket_screen.dart';
import 'package:hris_mobile/screens/izin_keluar_screen.dart';
import 'package:hris_mobile/screens/kelola_divisi_departemen_screen.dart';
import 'package:hris_mobile/screens/laporan_screen.dart';
import 'package:hris_mobile/screens/main_screen.dart';
import 'package:hris_mobile/screens/medical_claim_screen.dart';
import 'package:hris_mobile/screens/notifikasi_screen.dart';
import 'package:hris_mobile/screens/pay_slip_screen.dart';
import 'package:hris_mobile/screens/performance_management_screen.dart';
import 'package:hris_mobile/screens/profil_screen.dart';
import 'package:hris_mobile/screens/semua_absensi_screen.dart';
import 'package:hris_mobile/screens/splash_after_login_screen.dart';

import 'alat.dart';

Widget _absen() => AbsenScreen(positionProvider: () async => posisi(-6.1749, 106.8275));

void main() {
  tearDownAll(() => exit(0));
  rekaman('kartu', (WidgetTester t) async {
    await t.runAsync(() => masuk('laras'));
    // Putaran pertama mengisi cache foto dan data, lalu direkam dari awal.
    await pasang(t, SplashAfterLoginScreen(key: UniqueKey(), tujuan: (_) => _absen()));
    await tunggu(t, kali: 60, nyata: 60, animasi: 50);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    await pasang(t, SplashAfterLoginScreen(key: UniqueKey(), tujuan: (_) => _absen()));
    await rekam(t, 'kartu', 150);
  });

  rekaman('absen', (WidgetTester t) async {
    await t.runAsync(() => masuk('laras'));
    await pasang(t, _absen());
    await tunggu(t, kali: 60, nyata: 160);
    await foto(t, 'absen');
    final Uint8List wajah = File('assets/avatars/08-laras.png').readAsBytesSync();
    final Finder tombol = find.textContaining('Absen Masuk').last;
    TestGesture? jari;
    await rekam(t, 'absen', 135, tiap: (int i) async {
      if (i == 45) jari = await t.startGesture(t.getCenter(tombol));
      if (i == 51) {
        // Kamera HP tidak tersedia di alat rekam: langsung ke layar hasilnya.
        await jari!.cancel();
        final DateTime now = DateTime.now();
        final String jam = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
        t.state<NavigatorState>(find.byType(Navigator).first).push<void>(MaterialPageRoute<void>(
            builder: (_) => AbsenSuccessScreen(
                photoBytes: wajah, latitude: -6.1749, longitude: 106.8275, takenAt: now,
                jamMasuk: jam, jamMulaiKerja: '10:00', jamSelesaiKerja: '18:00')));
      }
    });
  });

  rekaman('cuti', (WidgetTester t) async {
    await t.runAsync(() => masuk('laras'));
    await pasang(t, const CutiScreen());
    await tunggu(t, kali: 25, nyata: 150);
    final Finder isian = find.byType(EditableText);
    const String judul = 'Cuti Tahunan', alasan = 'Acara keluarga';
    await t.showKeyboard(isian.at(0));
    await rekam(t, 'cuti_isi', 75, tiap: (int i) async {
      if (i >= 6 && i <= 28 && i.isEven) await t.enterText(isian.at(0), judul.substring(0, (i - 4) ~/ 2));
      if (i >= 36 && i <= 62 && i.isEven) await t.enterText(isian.at(1), alasan.substring(0, (i - 34) ~/ 2));
    });
    await t.enterText(isian.at(0), judul);
    FocusManager.instance.primaryFocus?.unfocus();
    await tunggu(t, kali: 3);
    await t.ensureVisible(find.text('Pilih kategori cuti'));
    await t.tap(find.text('Pilih kategori cuti'));
    await tunggu(t, kali: 6);
    await foto(t, 'cuti_kategori');
    await t.tap(find.text('Cuti Tahunan').last);
    await tunggu(t, kali: 6);
    for (int k = 0; k < 2; k++) {
      final Finder f = find.widgetWithIcon(TextFormField, Icons.calendar_today_outlined).at(k);
      await t.ensureVisible(f);
      await tunggu(t, kali: 2);
      await t.tap(f);
      await tunggu(t, kali: 6);
      if (k == 0) await foto(t, 'cuti_tanggal');
      await t.tap(find.text('28').last);
      await tunggu(t, kali: 2);
      await t.tap(find.text('OK'));
      await tunggu(t, kali: 5);
    }
    await t.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await tunggu(t, kali: 6);
    await t.tap(find.text('Karyawan Pengganti'));
    await tunggu(t, kali: 8);
    await foto(t, 'cuti_pengganti');
    await t.enterText(find.widgetWithText(TextField, 'Cari nama karyawan...').last, 'Yoga');
    await tunggu(t, kali: 3);
    await t.tap(find.text('Yoga Pratama').last);
    await tunggu(t, kali: 6);
    final Finder kirim = find.text('Ajukan Cuti');
    await foto(t, 'cuti_siap');
    await rekam(t, 'cuti_kirim', 90, tiap: (int i) async {
      if (i == 15) await t.tap(kirim);
    });
    await foto(t, 'cuti_terkirim');
  });

  rekaman('setuju', (WidgetTester t) async {
    await t.runAsync(() => masuk('nadia'));
    await pasang(t, const ApprovalCutiScreen());
    await tunggu(t, kali: 26, nyata: 150);
    final Finder nama = find.textContaining('Laras Pratiwi');
    await t.scrollUntilVisible(nama.first, 300, scrollable: find.byType(Scrollable).first);
    // Geser sedikit agar kartu Laras terlihat penuh di bawah judul halaman.
    final double y = t.getTopLeft(nama.first).dy;
    await t.drag(find.byType(Scrollable).first, Offset(0, 330 - y));
    await tunggu(t, kali: 4);
    await foto(t, 'setuju_daftar');
    await rekam(t, 'setuju', 120, tiap: (int i) async {
      if (i == 15) await t.tap(find.text('Setujui').first);
      if (i == 48) await t.tap(find.text('Setujui').last);
    });
    await foto(t, 'setuju_selesai');
  });

  rekaman('hr', (WidgetTester t) async {
    await t.runAsync(() => masuk('sari'));
    await pasang(t, const MainScreen(initialIndex: 4));
    await tunggu(t, kali: 25, nyata: 150);
    final ScrollableState s = t.stateList<ScrollableState>(find.byType(Scrollable))
        .firstWhere((ScrollableState s) => s.position.axis == Axis.vertical && s.position.maxScrollExtent > 0);
    await rekam(t, 'hr', 90, tiap: (int i) async {
      if (i == 12) {
        s.position.animateTo(470, duration: const Duration(milliseconds: 1700), curve: Curves.easeInOutCubic);
      }
    });
  });

  final Map<String, (String, double, Widget Function())> layar =
      <String, (String, double, Widget Function())>{
    'notif': ('laras', tinggi, () => const NotifikasiScreen()),
    'beranda': ('laras', tinggi, () => const MainScreen(initialIndex: 0)),
    'layanan': ('laras', tinggi, () => const MainScreen(initialIndex: 1)),
    'slip': ('laras', tinggi, () => const PaySlipScreen()),
    'klaim': ('laras', tinggi, () => const MedicalClaimScreen()),
    'performance': ('laras', tinggi, () => const PerformanceManagementScreen()),
    'tiket': ('laras', 1500, () => const HrTicketScreen()),
    'izin': ('laras', tinggi, () => const IzinKeluarScreen()),
    'profil': ('laras', tinggi, () => const ProfilScreen()),
    'struktur': ('sari', 1560, () => const KelolaDivisiDepartemenScreen()),
    'struktur_hp': ('sari', tinggi, () => const KelolaDivisiDepartemenScreen()),
    'laporan': ('sari', tinggi, () => const LaporanScreen()),
    'absensi': ('sari', tinggi, () => const SemuaAbsensiScreen()),
  };
  layar.forEach((String n, (String, double, Widget Function()) v) {
    rekaman(n, (WidgetTester t) async {
      await t.runAsync(() => masuk(v.$1));
      await pasang(t, v.$3(), h: v.$2);
      await tunggu(t, kali: 28, nyata: 150);
      await foto(t, n);
    });
  });
}
