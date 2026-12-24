import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/karyawan_service.dart';
import '../services/location_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_text_field.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/section_card.dart';

class UbahLokasiScreen extends StatefulWidget {
  const UbahLokasiScreen({
    super.key,
    this.companyId,
    this.companyName,
    this.client,
  });

  final int? companyId;
  final String? companyName;
  final http.Client? client;

  @override
  State<UbahLokasiScreen> createState() => _UbahLokasiScreenState();
}

class _UbahLokasiScreenState extends State<UbahLokasiScreen> {
  late final http.Client _client = widget.client ?? http.Client();
  bool _isLoading = true;
  bool _locationRequired = true;
  bool _savingSetting = false;
  String? _error;
  List<LocationItem> _locations = const <LocationItem>[];
  List<KaryawanItem> _karyawan = const <KaryawanItem>[];
  bool _isLoadingKaryawan = true;
  String? _errorKaryawan;
  final Set<int> _menyimpanKunci = <int>{};
  bool _menyimpanDivisi = false;
  final TextEditingController _cariKaryawanController = TextEditingController();
  String _cariKaryawan = '';

  int? get _effectiveCompanyId => widget.companyId ?? AppSession.getCompanyId();

  @override
  void initState() {
    super.initState();
    _fetch();
    _fetchKaryawan();
  }

  @override
  void dispose() {
    _cariKaryawanController.dispose();
    if (widget.client == null) _client.close();
    super.dispose();
  }

  Future<void> _fetchKaryawan() async {
    if (!mounted) return;
    setState(() {
      _isLoadingKaryawan = true;
      _errorKaryawan = null;
    });
    try {
      final List<KaryawanItem> hasil = await KaryawanService.fetchAll(client: _client);
      if (!mounted) return;
      setState(() {
        _karyawan = hasil;
        _isLoadingKaryawan = false;
        _errorKaryawan = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingKaryawan = false;
        _errorKaryawan = e.toString();
      });
    }
  }

  /// Mengembalikan `default`, `free`, `loc:<id>`, atau null bila dibatalkan.
  Future<String?> _bukaPilihanKunci({
    required String nama,
    bool ikutDefault = false,
    bool bebas = false,
    int? lokasiTerpilih,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Kunci Lokasi Absen',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        nama,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.domain_rounded,
                      color: AppColors.textSecondary),
                  title: const Text('Ikut pengaturan perusahaan'),
                  trailing: ikutDefault
                      ? const Icon(Icons.check_circle_rounded,
                          color: AppColors.primary)
                      : null,
                  onTap: () => Navigator.pop(ctx, 'default'),
                ),
                ListTile(
                  leading:
                      const Icon(Icons.public_rounded, color: AppColors.warning),
                  title: const Text('Bebas absen (tanpa kunci)'),
                  trailing: bebas
                      ? const Icon(Icons.check_circle_rounded,
                          color: AppColors.primary)
                      : null,
                  onTap: () => Navigator.pop(ctx, 'free'),
                ),
                const Divider(height: 1),
                for (final LocationItem lokasi in _locations)
                  ListTile(
                    leading: const Icon(Icons.place_outlined,
                        color: AppColors.primary),
                    title: Text(lokasi.name),
                    subtitle: Text(
                      '${lokasi.koordinat} • radius ${lokasi.radiusMeter} m',
                      style: const TextStyle(fontSize: 10.5),
                    ),
                    trailing: lokasiTerpilih == lokasi.id
                        ? const Icon(Icons.check_circle_rounded,
                            color: AppColors.primary)
                        : null,
                    onTap: () => Navigator.pop(ctx, 'loc:${lokasi.id}'),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _pilihKunci(KaryawanItem item) async {
    final String? pilihan = await _bukaPilihanKunci(
      nama: item.namaLengkap.isEmpty ? item.username : item.namaLengkap,
      ikutDefault: item.lockedLocationId == null && item.locationLocked == null,
      bebas: item.locationLocked == false,
      lokasiTerpilih: item.lockedLocationId,
    );
    if (pilihan == null || !mounted) return;

    setState(() => _menyimpanKunci.add(item.id));
    try {
      if (pilihan == 'default') {
        await LocationService.setUserLocationLock(
          item.id,
          mode: 'default',
          companyId: _effectiveCompanyId,
          client: _client,
        );
      } else if (pilihan == 'free') {
        await LocationService.setUserLocationLock(
          item.id,
          mode: 'free',
          companyId: _effectiveCompanyId,
          client: _client,
        );
      } else if (pilihan.startsWith('loc:')) {
        await LocationService.setUserLocationLock(
          item.id,
          mode: 'location',
          locationId: int.tryParse(pilihan.substring(4)),
          companyId: _effectiveCompanyId,
          client: _client,
        );
      }
      await _fetchKaryawan();
      if (mounted) AppToast.success('Lokasi absen karyawan diperbarui');
    } catch (e) {
      if (mounted) {
        AppToast.error(
          e is LocationException ? e.message : 'Gagal mengubah kunci lokasi.',
        );
      }
    } finally {
      if (mounted) setState(() => _menyimpanKunci.remove(item.id));
    }
  }

  /// Karyawan per divisi, urut nama divisi.
  List<List<KaryawanItem>> get _perDivisi {
    final Map<int, List<KaryawanItem>> hasil = <int, List<KaryawanItem>>{};
    for (final KaryawanItem item in _karyawan) {
      if (item.divisionId > 0) {
        hasil.putIfAbsent(item.divisionId, () => <KaryawanItem>[]).add(item);
      }
    }
    return hasil.values.toList()
      ..sort((List<KaryawanItem> a, List<KaryawanItem> b) =>
          a.first.divisi.toLowerCase().compareTo(b.first.divisi.toLowerCase()));
  }

  String _ringkasanDivisi(List<KaryawanItem> anggota) {
    final Set<String> status = anggota.map(_statusKunci).toSet();
    return '${anggota.length} karyawan • '
        '${status.length == 1 ? status.first : 'Pengaturan berbeda-beda'}';
  }

  Future<void> _aturPerDivisi() async {
    final List<KaryawanItem>? anggota =
        await showModalBottomSheet<List<KaryawanItem>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 4, 20, 6),
                child: Text(
                  'Pilih Divisi',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              for (final List<KaryawanItem> isi in _perDivisi)
                ListTile(
                  leading: const Icon(
                    Icons.groups_rounded,
                    color: AppColors.primary,
                  ),
                  title: Text(_namaDivisi(isi)),
                  subtitle: Text(
                    _ringkasanDivisi(isi),
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => Navigator.pop(ctx, isi),
                ),
            ],
          ),
        ),
      ),
    );
    if (anggota == null || !mounted) return;

    final String divisi = _namaDivisi(anggota);
    final String? pilihan = await _bukaPilihanKunci(
      nama: 'Divisi $divisi • ${anggota.length} karyawan',
    );
    if (pilihan == null || !mounted) return;
    final int? lokasi =
        pilihan.startsWith('loc:') ? int.tryParse(pilihan.substring(4)) : null;
    final String tujuan = switch (pilihan) {
      'default' => 'ikut pengaturan perusahaan',
      'free' => 'bebas absen di mana saja',
      _ => 'dikunci ke ${_namaLokasi(lokasi)}',
    };
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text('Terapkan ke Divisi $divisi?'),
        content: Text(
          '${anggota.length} karyawan akan $tujuan. Pengaturan lokasi '
          'masing-masing karyawan di divisi ini akan diganti.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Terapkan'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    setState(() => _menyimpanDivisi = true);
    try {
      await LocationService.setDivisionLocationLock(
        anggota.first.divisionId,
        mode: lokasi == null ? pilihan : 'location',
        locationId: lokasi,
        companyId: _effectiveCompanyId,
        client: _client,
      );
      await _fetchKaryawan();
      if (mounted) AppToast.success('Lokasi absen divisi $divisi diperbarui');
    } catch (e) {
      if (mounted) {
        AppToast.error(
          e is LocationException
              ? e.message
              : 'Gagal mengatur lokasi absen divisi.',
        );
      }
    } finally {
      if (mounted) setState(() => _menyimpanDivisi = false);
    }
  }

  String _namaDivisi(List<KaryawanItem> anggota) => anggota.first.divisi.isEmpty
      ? '#${anggota.first.divisionId}'
      : anggota.first.divisi;

  String _namaLokasi(int? id) {
    if (id == null || id <= 0) return '';
    for (final LocationItem lokasi in _locations) {
      if (lokasi.id == id) return lokasi.name;
    }
    return 'Lokasi #$id';
  }

  String _statusKunci(KaryawanItem item) {
    if (item.lockedLocationId != null) {
      return 'Dikunci: ${_namaLokasi(item.lockedLocationId)}';
    }
    if (item.locationLocked == false) return 'Bebas absen';
    return 'Ikut pengaturan perusahaan';
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      await AppSession.ensureLoaded();
      final String? token = await AppSession.resolveToken();
      final Map<String, String> params = <String, String>{};
      if (_effectiveCompanyId != null) params['company_id'] = '$_effectiveCompanyId';
      final http.Response response = await _client
          .get(
            ApiConfig.uri('office_locations.php').replace(
              queryParameters: params.isEmpty ? null : params,
            ),
            headers: ApiConfig.authHeaders(token),
          )
          .timeout(const Duration(seconds: 20));
      if (!mounted) return;
      if (response.statusCode != 200) {
        setState(() {
          _error = 'Gagal memuat lokasi';
        });
        return;
      }
      final dynamic decoded = jsonDecode(response.body);
      dynamic raw = decoded;
      if (decoded is Map<String, dynamic>) {
        raw = decoded['locations'] ??
            decoded['lokasi'] ??
            decoded['data'] ??
            decoded['result'];
        if (decoded['location_required'] is bool) {
          _locationRequired = decoded['location_required'] as bool;
        } else if (decoded['location_required'] != null) {
          final String v = decoded['location_required'].toString().toLowerCase();
          _locationRequired = !(v == '0' || v == 'false' || v == 'off');
        }
      }
      final List<LocationItem> items = <LocationItem>[];
      if (raw is List) {
        for (final dynamic item in raw) {
          if (item is Map<String, dynamic>) {
            items.add(LocationItem.fromJson(item));
          }
        }
      }
      setState(() {
        _locations = items;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal terhubung ke server';
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _post(Map<String, dynamic> body) async {
    final String? token = await AppSession.resolveToken();
    final http.Response response = await _client
        .post(
          ApiConfig.uri('office_locations.php'),
          headers: ApiConfig.authHeaders(token),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw LocationException('Gagal menyimpan lokasi.');
    }
    final dynamic decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic> && decoded['success'] == false) {
      throw LocationException(
        (decoded['message'] ?? 'Gagal menyimpan lokasi.').toString(),
      );
    }
  }

  Future<void> _toggleLocationRequired(bool value) async {
    if (_savingSetting) return;
    setState(() => _savingSetting = true);
    try {
      final Map<String, dynamic> body = <String, dynamic>{
        'action': 'set_location_required',
        'location_required': value,
      };
      if (_effectiveCompanyId != null) body['company_id'] = _effectiveCompanyId;
      await _post(body);
      if (!mounted) return;
      setState(() => _locationRequired = value);
      AppToast.success(value
          ? 'Lokasi perusahaan diaktifkan'
          : 'Lokasi perusahaan dinonaktifkan');
    } on LocationException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Gagal memperbarui pengaturan lokasi');
    } finally {
      if (mounted) setState(() => _savingSetting = false);
    }
  }

  Future<void> _tambahAtauEdit({LocationItem? existing}) async {
    final TextEditingController nama = TextEditingController(text: existing?.name ?? '');
    final TextEditingController lat = TextEditingController(text: existing?.latitude ?? '');
    final TextEditingController lng = TextEditingController(text: existing?.longitude ?? '');
    final TextEditingController radius = TextEditingController(
      text: (existing?.radiusMeter ?? 100).toString(),
    );

    Future<void> gunakanGps() async {
      try {
        final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          if (mounted) AppToast.warning('Aktifkan layanan lokasi terlebih dahulu.');
          return;
        }
        LocationPermission permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
          if (mounted) AppToast.warning('Izin lokasi diperlukan untuk mengambil GPS.');
          return;
        }
        final Position pos = await Geolocator.getCurrentPosition(
          locationSettings: LocationSettings(
            accuracy: kIsWeb ? LocationAccuracy.medium : LocationAccuracy.high,
            timeLimit: const Duration(seconds: 8),
          ),
        );
        lat.text = pos.latitude.toString();
        lng.text = pos.longitude.toString();
        if (mounted) AppToast.success('Lokasi GPS berhasil diambil.');
      } catch (_) {
        if (mounted) AppToast.error('Gagal mengambil lokasi GPS. Coba muat ulang lokasi.');
      }
    }

    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(existing == null ? 'Tambah Lokasi' : 'Edit Lokasi'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppTextField(
                label: 'Nama Lokasi',
                hint: 'Contoh: Kantor Pusat',
                controller: nama,
                prefixIcon: Icons.location_city_rounded,
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Latitude',
                hint: 'Contoh: -6.200000',
                controller: lat,
                prefixIcon: Icons.my_location_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Longitude',
                hint: 'Contoh: 106.816666',
                controller: lng,
                prefixIcon: Icons.explore_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: gunakanGps,
                icon: const Icon(Icons.gps_fixed_rounded, size: 18),
                label: const Text('Gunakan Lokasi GPS Saat Ini'),
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Radius (meter)',
                hint: '100',
                controller: radius,
                prefixIcon: Icons.radio_button_checked_rounded,
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final Map<String, dynamic> body = <String, dynamic>{
        'nama_lokasi': nama.text.trim(),
        'latitude': lat.text.trim(),
        'longitude': lng.text.trim(),
        'radius_meter': int.tryParse(radius.text.trim()) ?? 100,
      };
      if (_effectiveCompanyId != null) body['company_id'] = _effectiveCompanyId;
      if (existing == null) {
        body['action'] = 'create';
        await _post(body);
        AppToast.success('Lokasi berhasil ditambahkan');
      } else {
        body['action'] = 'update';
        body['id'] = existing.id;
        await _post(body);
        AppToast.success('Lokasi berhasil diperbarui');
      }
      await _fetch();
    } on LocationException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Gagal menyimpan lokasi');
    }
  }

  Future<void> _hapus(LocationItem item) async {
    final bool? konfirmasi = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Hapus lokasi?'),
        content: Text('Lokasi ${item.name} akan dihapus.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (konfirmasi != true) return;
    try {
      final Map<String, dynamic> body = <String, dynamic>{
        'action': 'delete',
        'id': item.id,
      };
      if (_effectiveCompanyId != null) body['company_id'] = _effectiveCompanyId;
      await _post(body);
      AppToast.success('Lokasi berhasil dihapus');
      await _fetch();
    } on LocationException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Gagal menghapus lokasi');
    }
  }

  Widget _buildKunciKaryawan() {
    final String keyword = _cariKaryawan.trim().toLowerCase();
    final List<KaryawanItem> tampil = keyword.isEmpty
        ? _karyawan
        : _karyawan.where((KaryawanItem e) {
            final String nama =
                e.namaLengkap.isEmpty ? e.username : e.namaLengkap;
            final String haystack =
                '$nama ${e.username} ${e.nik} ${e.email}'.toLowerCase();
            return haystack.contains(keyword);
          }).toList();
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'Kunci Lokasi Absen Karyawan',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Pilih karyawan atau satu divisi, lalu tentukan lokasi absennya.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          if (_perDivisi.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _menyimpanDivisi ? null : _aturPerDivisi,
                icon: _menyimpanDivisi
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.groups_rounded, size: 20),
                label: const Text('Atur per divisi'),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _cariKaryawanController,
            onChanged: (String value) => setState(() => _cariKaryawan = value),
            decoration: InputDecoration(
              hintText: 'Cari nama karyawan...',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _cariKaryawan.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Bersihkan pencarian',
                      onPressed: () {
                        _cariKaryawanController.clear();
                        setState(() => _cariKaryawan = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
              filled: true,
              fillColor: AppColors.field,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 6),
          if (_isLoadingKaryawan)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_errorKaryawan != null && _karyawan.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    _errorKaryawan!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.danger,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _fetchKaryawan,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            )
          else if (tampil.isEmpty)
            Text(
              _karyawan.isEmpty
                  ? 'Belum ada data karyawan.'
                  : 'Karyawan tidak ditemukan.',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            )
          else
            for (final KaryawanItem item in tampil)
              Material(
                type: MaterialType.transparency,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  onTap: _menyimpanKunci.contains(item.id)
                      ? null
                      : () => _pilihKunci(item),
                  title: Text(
                    item.namaLengkap.isEmpty ? item.username : item.namaLengkap,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    item.divisi.isEmpty
                        ? _statusKunci(item)
                        : '${item.divisi} • ${_statusKunci(item)}',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  trailing: _menyimpanKunci.contains(item.id)
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right_rounded, size: 20),
                ),
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String title = widget.companyName == null
        ? 'Ubah Lokasi'
        : 'Ubah Lokasi - ${widget.companyName}';
    return Scaffold(
      appBar: GlassAppBar(title: Text(title)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _tambahAtauEdit(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Lokasi'),
      ),
      body: SafeArea(
        top: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(child: Text(_error!))
                : RefreshIndicator(
                    onRefresh: _fetch,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
                      children: <Widget>[
                        SectionCard(
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    const Text(
                                      'Lokasi Perusahaan',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _locationRequired
                                          ? 'Aktif: absen wajib mengikuti lokasi perusahaan yang terdaftar.'
                                          : 'Off: absen bebas, tidak perlu mengikuti lokasi yang tertera.',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                children: <Widget>[
                                  Switch.adaptive(
                                    value: _locationRequired,
                                    onChanged: _savingSetting ? null : _toggleLocationRequired,
                                  ),
                                  Text(
                                    _locationRequired ? 'Aktif' : 'Off',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: _locationRequired ? AppColors.success : AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_locations.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Text(
                                'Belum ada lokasi terdaftar.',
                                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                              ),
                            ),
                          )
                        else
                          for (final LocationItem lokasi in _locations)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: SectionCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      lokasi.name,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Koordinat: ${lokasi.koordinat}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Radius Absensi: ${lokasi.radiusMeter} meter',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: <Widget>[
                                        OutlinedButton.icon(
                                          onPressed: () => _tambahAtauEdit(existing: lokasi),
                                          icon: const Icon(Icons.edit_outlined, size: 16),
                                          label: const Text('Edit'),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton.icon(
                                          onPressed: () => _hapus(lokasi),
                                          icon: const Icon(Icons.delete_outline, size: 16),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: AppColors.danger,
                                          ),
                                          label: const Text('Hapus'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        const SizedBox(height: 12),
                        _buildKunciKaryawan(),
                      ],
                    ),
                  ),
      ),
    );
  }
}