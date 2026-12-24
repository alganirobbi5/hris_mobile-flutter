import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/struktur_company.dart';
import '../theme/app_theme.dart';
import '../utils/avatar_image.dart';
import 'company_logo_view.dart';

/// Warna gedung sengaja hanya tinta, abu, dan putih. [AppColors.primary]
/// dipakai khusus untuk lantai yang sedang dipilih dan tombol.
const Color _tinta = AppColors.textPrimary;
const Color _abu = Color(0xFF66667F);
const Color _sekat = Color(0xFFD5D7E2);
const Color _dindingLuar = Color(0xFFE9EAF0);

/// Struktur perusahaan sebagai potongan gedung: BOD di atap, divisi sebagai
/// lantai, departemen sebagai ruangan, dan karyawan di dalamnya.
class GedungStruktur extends StatefulWidget {
  const GedungStruktur({
    super.key,
    required this.namaPerusahaan,
    required this.struktur,
    required this.bod,
    required this.ketuaDivisi,
    required this.onRefresh,
    this.onUbahDivisi,
    this.onUbahDepartemen,
  });

  final String namaPerusahaan;
  final List<StrukturDivisi> struktur;
  final List<StrukturKaryawan> bod;
  final String Function(int divisiId) ketuaDivisi;
  final Future<void> Function() onRefresh;
  final ValueChanged<int>? onUbahDivisi;
  final ValueChanged<int>? onUbahDepartemen;

  @override
  State<GedungStruktur> createState() => _GedungStrukturState();
}

typedef _Lantai = ({
  int nomor,
  StrukturDivisi divisi,
  List<StrukturDepartemen> ruangan,
});

class _GedungStrukturState extends State<GedungStruktur> {
  final TextEditingController _cari = TextEditingController();
  final Map<int, GlobalKey> _kunciLantai = <int, GlobalKey>{};
  int? _dipilih;

  @override
  void dispose() {
    _cari.dispose();
    super.dispose();
  }

  /// Lantai teratas adalah divisi pertama. Nomor lantai tidak berubah saat
  /// daftar disaring pencarian.
  List<_Lantai> get _lantai {
    final String kata = _cari.text.trim().toLowerCase();
    bool cocok(String teks) => teks.toLowerCase().contains(kata);
    final int jumlah = widget.struktur.length;
    return <_Lantai>[
      for (final (int i, StrukturDivisi d) in widget.struktur.indexed)
        if (kata.isEmpty ||
            cocok(d.nama) ||
            cocok(widget.ketuaDivisi(d.id)))
          (nomor: jumlah - i, divisi: d, ruangan: d.departemen)
        else
          (
            nomor: jumlah - i,
            divisi: d,
            ruangan: <StrukturDepartemen>[
              for (final StrukturDepartemen r in d.departemen)
                if (cocok(r.nama) ||
                    r.jabatan.any(
                      (StrukturJabatan j) =>
                          cocok(j.nama) ||
                          j.karyawan.any(
                            (StrukturKaryawan k) => cocok(k.nama),
                          ),
                    ))
                  r,
            ],
          ),
    ].where((_Lantai l) {
      return kata.isEmpty ||
          l.ruangan.isNotEmpty ||
          cocok(l.divisi.nama) ||
          cocok(widget.ketuaDivisi(l.divisi.id));
    }).toList();
  }

  void _keLantai(int nomor) {
    setState(() => _dipilih = nomor);
    final BuildContext? tujuan = _kunciLantai[nomor]?.currentContext;
    if (tujuan == null) return;
    Scrollable.ensureVisible(
      tujuan,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
      alignment: 0.08,
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<_Lantai> lantai = _lantai;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: _kepala(),
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: widget.onRefresh,
                      color: AppColors.primary,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          16,
                          14,
                          lantai.length > 1 ? 8 : 16,
                          110,
                        ),
                        child: _gedung(lantai),
                      ),
                    ),
                  ),
                  if (lantai.length > 1)
                    _Lift(
                      nomor: <int>[for (final _Lantai l in lantai) l.nomor],
                      nama: <String>[
                        for (final _Lantai l in lantai) l.divisi.nama,
                      ],
                      dipilih: _dipilih,
                      onPilih: _keLantai,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kepala() {
    int departemen = 0;
    int karyawan = 0;
    final Set<String> jabatan = <String>{};
    for (final StrukturDivisi d in widget.struktur) {
      departemen += d.departemen.length;
      karyawan += d.jumlahKaryawan;
      for (final StrukturDepartemen r in d.departemen) {
        jabatan.addAll(r.jabatan.map((StrukturJabatan j) => j.nama));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        TextField(
          controller: _cari,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 14, color: _tinta),
          decoration: InputDecoration(
            hintText: 'Cari divisi, departemen, atau nama',
            isDense: true,
            fillColor: AppColors.surface,
            prefixIcon: const Icon(Icons.search_rounded, size: 20, color: _abu),
            suffixIcon: _cari.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Hapus pencarian',
                    onPressed: () => setState(_cari.clear),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _sekat),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          '$karyawan karyawan, ${widget.struktur.length} divisi, '
          '$departemen departemen, ${jabatan.length} jabatan',
          style: const TextStyle(fontSize: 12.5, color: _abu),
        ),
      ],
    );
  }

  Widget _gedung(List<_Lantai> lantai) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: _atap(),
        ),
        const _Pelat(tebal: 8),
        if (lantai.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 34),
            decoration: _dinding,
            child: Text(
              widget.struktur.isEmpty
                  ? 'Belum ada divisi terdaftar.'
                  : 'Tidak ada yang cocok dengan "${_cari.text.trim()}".',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: _abu),
            ),
          ),
        for (final _Lantai l in lantai) ...<Widget>[
          _lantaiDivisi(l),
          const _Pelat(),
        ],
        const SizedBox(
          height: 62,
          child: CustomPaint(painter: _LobiPainter()),
        ),
      ],
    );
  }

  static const BoxDecoration _dinding = BoxDecoration(
    color: AppColors.surface,
    border: Border.symmetric(vertical: BorderSide(color: _tinta, width: 2)),
  );

  Widget _atap() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Papan nama perusahaan berdiri di atas atap.
        Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 260),
            padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: _tinta, width: 2),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: FittedBox(
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: CompanyLogoView(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    widget.namaPerusahaan,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: _tinta,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(
          height: 12,
          child: CustomPaint(painter: _TiangPainter()),
        ),
        const _Pelat(tebal: 6),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: _dinding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text(
                'Board of Directors (BOD)',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: _tinta,
                ),
              ),
              const SizedBox(height: 8),
              if (widget.bod.isEmpty)
                const Text(
                  'Belum ada jabatan BOD. Tandai jabatan sebagai BOD di tab '
                  'Jabatan.',
                  style: TextStyle(fontSize: 12, height: 1.4, color: _abu),
                )
              else
                for (final StrukturKaryawan orang in widget.bod)
                  _BarisOrang(orang: orang, keterangan: orang.jabatan),
            ],
          ),
        ),
      ],
    );
  }

  Widget _lantaiDivisi(_Lantai l) {
    final bool dipilih = _dipilih == l.nomor;
    final String ketua = widget.ketuaDivisi(l.divisi.id);
    return Container(
      key: _kunciLantai.putIfAbsent(l.nomor, GlobalKey.new),
      decoration: _dinding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 4, 9),
            child: Row(
              children: <Widget>[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  constraints: const BoxConstraints(minWidth: 30),
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: dipilih ? AppColors.primary : _tinta,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    '${l.nomor}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l.divisi.nama,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: _tinta,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        <String>[
                          if (ketua.isNotEmpty) 'Head: $ketua',
                          '${l.divisi.jumlahKaryawan} orang',
                        ].join(', '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: _abu),
                      ),
                    ],
                  ),
                ),
                if (widget.onUbahDivisi != null && l.divisi.id > 0)
                  IconButton(
                    tooltip: 'Edit divisi ${l.divisi.nama}',
                    onPressed: () => widget.onUbahDivisi!(l.divisi.id),
                    icon: const Icon(Icons.edit_outlined, size: 18, color: _abu),
                  ),
              ],
            ),
          ),
          Container(height: 1, color: _sekat),
          if (l.ruangan.isEmpty)
            const _RuangKosong(teks: 'Belum ada departemen')
          else
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints c) {
                final int kolom = math.max(1, math.min(4, c.maxWidth ~/ 116));
                return Column(
                  children: <Widget>[
                    for (int i = 0; i < l.ruangan.length; i += kolom)
                      _barisRuangan(
                        l,
                        l.ruangan.sublist(
                          i,
                          math.min(i + kolom, l.ruangan.length),
                        ),
                        i > 0,
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _barisRuangan(
    _Lantai l,
    List<StrukturDepartemen> ruangan,
    bool garisAtas,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: garisAtas
            ? const Border(top: BorderSide(color: _tinta, width: 2))
            : null,
      ),
      child: Row(
        children: <Widget>[
          for (final (int i, StrukturDepartemen r) in ruangan.indexed)
            Expanded(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: i == 0
                      ? null
                      : const Border(left: BorderSide(color: _tinta, width: 2)),
                ),
                child: _Ruangan(
                  departemen: r,
                  onTap: () {
                    setState(() => _dipilih = l.nomor);
                    _bukaRuangan(l.divisi, r);
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _bukaRuangan(StrukturDivisi divisi, StrukturDepartemen r) async {
    final bool? ubah = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      constraints: const BoxConstraints(maxWidth: 560),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) => _IsiRuangan(
        divisi: divisi,
        departemen: r,
        bisaUbah: widget.onUbahDepartemen != null && r.id > 0,
      ),
    );
    if (ubah == true && mounted) widget.onUbahDepartemen!(r.id);
  }
}

/// Pelat beton di antara dua lantai.
class _Pelat extends StatelessWidget {
  const _Pelat({this.tebal = 5});

  final double tebal;

  @override
  Widget build(BuildContext context) => Container(height: tebal, color: _tinta);
}

class _Ruangan extends StatelessWidget {
  const _Ruangan({required this.departemen, required this.onTap});

  final StrukturDepartemen departemen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final List<StrukturKaryawan> orang = <StrukturKaryawan>[
      for (final StrukturJabatan j in departemen.jabatan) ...j.karyawan,
    ];
    return Semantics(
      button: true,
      label: '${departemen.nama}, ${orang.length} orang',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: CustomPaint(
            painter: orang.isEmpty ? const _ArsirPainter() : null,
            child: SizedBox(
              height: 96,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 8, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      departemen.nama,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: orang.isEmpty ? _abu : _tinta,
                      ),
                    ),
                    const Spacer(),
                    if (orang.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 9),
                        child: Text(
                          'Kosong',
                          style: TextStyle(fontSize: 12, color: _abu),
                        ),
                      )
                    else
                      _penghuni(orang),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Karyawan berdiri di lantai ruangan; sisanya ditulis sebagai angka.
  Widget _penghuni(List<StrukturKaryawan> orang) {
    const double lebar = 32;
    const double jarak = 25;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        int muat = math.max(1, ((c.maxWidth - lebar) ~/ jarak) + 1);
        if (orang.length > muat) {
          muat = math.max(1, ((c.maxWidth - 34 - lebar) ~/ jarak) + 1);
        }
        final int tampil = math.min(muat, orang.length);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            SizedBox(
              width: lebar + (tampil - 1) * jarak,
              height: 44,
              child: Stack(
                children: <Widget>[
                  for (int i = 0; i < tampil; i++)
                    Positioned(
                      left: i * jarak,
                      top: 0,
                      child: _Sosok(orang: orang[i], lebar: lebar),
                    ),
                ],
              ),
            ),
            if (orang.length > tampil)
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.only(left: 5, bottom: 17),
                  child: Text(
                    '+${orang.length - tampil}',
                    maxLines: 1,
                    softWrap: false,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _abu,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Kepala berupa foto atau inisial, dengan bahu di bawahnya.
class _Sosok extends StatelessWidget {
  const _Sosok({required this.orang, required this.lebar});

  final StrukturKaryawan orang;
  final double lebar;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: lebar,
      height: 44,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: 1,
            right: 1,
            bottom: 0,
            height: 20,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: orang.aktif ? _tinta : const Color(0xFFA9ABBA),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(12)),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
            ),
          ),
          FotoKaryawan(orang: orang, ukuran: lebar),
        ],
      ),
    );
  }
}

/// Foto profil karyawan, atau inisial bila belum ada foto.
class FotoKaryawan extends StatefulWidget {
  const FotoKaryawan({super.key, required this.orang, required this.ukuran});

  final StrukturKaryawan orang;
  final double ukuran;

  @override
  State<FotoKaryawan> createState() => _FotoKaryawanState();
}

class _FotoKaryawanState extends State<FotoKaryawan> {
  ImageProvider? _foto;

  @override
  void initState() {
    super.initState();
    _siapkan();
  }

  @override
  void didUpdateWidget(FotoKaryawan lama) {
    super.didUpdateWidget(lama);
    if (lama.orang.avatar != widget.orang.avatar) _siapkan();
  }

  void _siapkan() {
    final ImageProvider? asli = avatarImageProvider(widget.orang.avatar);
    // Foto didekode kecil agar gedung berisi banyak orang tetap ringan.
    _foto = asli == null ? null : ResizeImage(asli, width: 120);
  }

  @override
  Widget build(BuildContext context) {
    final Widget inisial = Center(
      child: Text(
        widget.orang.inisial,
        style: TextStyle(
          fontSize: widget.ukuran * 0.35,
          fontWeight: FontWeight.w800,
          color: _tinta,
        ),
      ),
    );
    final ImageProvider? foto = _foto;
    return Container(
      width: widget.ukuran,
      height: widget.ukuran,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: _dindingLuar,
        shape: BoxShape.circle,
      ),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: foto == null
          ? inisial
          : Image(
              image: foto,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => inisial,
            ),
    );
  }
}

class _BarisOrang extends StatelessWidget {
  const _BarisOrang({required this.orang, this.keterangan = ''});

  final StrukturKaryawan orang;
  final String keterangan;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          FotoKaryawan(orang: orang, ukuran: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  orang.nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _tinta,
                  ),
                ),
                if (keterangan.isNotEmpty)
                  Text(
                    keterangan,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: _abu),
                  ),
              ],
            ),
          ),
          if (!orang.aktif)
            const Text(
              'Nonaktif',
              style: TextStyle(fontSize: 12, color: _abu),
            ),
        ],
      ),
    );
  }
}

/// Isi satu departemen: karyawan dikelompokkan per jabatan.
class _IsiRuangan extends StatelessWidget {
  const _IsiRuangan({
    required this.divisi,
    required this.departemen,
    required this.bisaUbah,
  });

  final StrukturDivisi divisi;
  final StrukturDepartemen departemen;
  final bool bisaUbah;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        departemen.nama,
                        style: const TextStyle(
                          fontSize: 19,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          color: _tinta,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${divisi.nama}, ${departemen.jumlahKaryawan} orang',
                        style: const TextStyle(fontSize: 13, color: _abu),
                      ),
                    ],
                  ),
                ),
                if (bisaUbah)
                  TextButton.icon(
                    onPressed: () => Navigator.pop(context, true),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Edit'),
                  ),
              ],
            ),
          ),
          Container(height: 1, color: _sekat),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.fromLTRB(
                20,
                6,
                20,
                20 + MediaQuery.paddingOf(context).bottom,
              ),
              children: <Widget>[
                if (departemen.jabatan.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Belum ada karyawan di departemen ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: _abu),
                    ),
                  ),
                for (final StrukturJabatan j in departemen.jabatan) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 3),
                    child: Text(
                      '${j.nama} (${j.karyawan.length})',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _abu,
                      ),
                    ),
                  ),
                  for (final StrukturKaryawan k in j.karyawan)
                    _BarisOrang(orang: k),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Panel lift yang tetap di sisi kanan untuk pindah lantai.
class _Lift extends StatelessWidget {
  const _Lift({
    required this.nomor,
    required this.nama,
    required this.dipilih,
    required this.onPilih,
  });

  final List<int> nomor;
  final List<String> nama;
  final int? dipilih;
  final ValueChanged<int> onPilih;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 14, 10, 110),
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          width: 44,
          decoration: BoxDecoration(
            color: AppColors.surface,
            border: Border.all(color: _tinta, width: 2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final (int i, int n) in nomor.indexed)
                  Semantics(
                    button: true,
                    selected: n == dipilih,
                    child: Tooltip(
                      message: 'Lantai $n, ${nama[i]}',
                      child: InkResponse(
                        onTap: () => onPilih(n),
                        radius: 22,
                        child: SizedBox(
                          width: 40,
                          height: 42,
                          child: Center(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 32,
                              height: 32,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: n == dipilih
                                    ? AppColors.primary
                                    : AppColors.surface,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color:
                                      n == dipilih ? AppColors.primary : _sekat,
                                  width: 1.5,
                                ),
                              ),
                              child: Text(
                                '$n',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      n == dipilih ? Colors.white : _tinta,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RuangKosong extends StatelessWidget {
  const _RuangKosong({required this.teks});

  final String teks;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: const _ArsirPainter(),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Text(
            teks,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: _abu),
          ),
        ),
      );
}

/// Arsiran gambar arsitek, menandai ruangan yang belum terisi.
class _ArsirPainter extends CustomPainter {
  const _ArsirPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.background);
    final Paint garis = Paint()
      ..color = const Color(0xFFE1E3EB)
      ..strokeWidth = 1;
    for (double x = -size.height; x < size.width; x += 9) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        garis,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArsirPainter oldDelegate) => false;
}

class _TiangPainter extends CustomPainter {
  const _TiangPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint p = Paint()
      ..color = _tinta
      ..strokeWidth = 2;
    for (final double geser in <double>[-44, 44]) {
      final double x = size.width / 2 + geser;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_TiangPainter oldDelegate) => false;
}

/// Lantai dasar: kaca lobi, pintu ganda, dan garis tanah.
class _LobiPainter extends CustomPainter {
  const _LobiPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double dasar = size.height - 4;
    final Paint garis = Paint()
      ..color = _tinta
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(
      Rect.fromLTRB(0, 0, size.width, dasar),
      Paint()..color = _dindingLuar,
    );
    final Paint kusen = Paint()
      ..color = const Color(0xFFBFC2D0)
      ..strokeWidth = 1.5;
    final double tengah = size.width / 2;
    for (double x = 30; x < tengah - 34; x += 30) {
      canvas.drawLine(Offset(x, 0), Offset(x, dasar), kusen);
      canvas.drawLine(
        Offset(size.width - x, 0),
        Offset(size.width - x, dasar),
        kusen,
      );
    }
    final Rect pintu = Rect.fromLTRB(tengah - 24, 12, tengah + 24, dasar);
    canvas.drawRect(pintu, Paint()..color = AppColors.surface);
    canvas.drawRect(pintu, garis);
    canvas.drawLine(Offset(tengah, 12), Offset(tengah, dasar), garis);
    canvas.drawLine(
      Offset(tengah - 5, 32),
      Offset(tengah - 5, 42),
      garis,
    );
    canvas.drawLine(
      Offset(tengah + 5, 32),
      Offset(tengah + 5, 42),
      garis,
    );
    canvas.drawLine(const Offset(1, 0), Offset(1, dasar), garis);
    canvas.drawLine(
      Offset(size.width - 1, 0),
      Offset(size.width - 1, dasar),
      garis,
    );
    canvas.drawRect(
      Rect.fromLTRB(-10, dasar, size.width + 6, size.height),
      Paint()..color = _tinta,
    );
  }

  @override
  bool shouldRepaint(_LobiPainter oldDelegate) => false;
}
