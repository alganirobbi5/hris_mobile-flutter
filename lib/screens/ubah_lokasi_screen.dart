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
  });

  final int? companyId;
  final String? companyName;

  @override
  State<UbahLokasiScreen> createState() => _UbahLokasiScreenState();
}

class _UbahLokasiScreenState extends State<UbahLokasiScreen> {
  bool _isLoading = true;
  bool _locationRequired = true;
  bool _savingSetting = false;
  String? _error;
  List<LocationItem> _locations = const <LocationItem>[];
  List<KaryawanItem> _karyawan = const <KaryawanItem>[];
  bool _isLoadingKaryawan = true;
  final Set<int> _menyimpanKunci = <int>{};

  int? get _effectiveCompanyId => widget.companyId ?? AppSession.getCompanyId();

  @override
  void initState() {
    super.initState();
    _fetch();
    _fetchKaryawan();
  }

  Future<void> _fetchKaryawan() async {
    if (!mounted) return;
    setState(() => _isLoadingKaryawan = true);
    try {
      final List<KaryawanItem> hasil = await KaryawanService.fetchAll();
      if (!mounted) return;
      setState(() {
        _karyawan = hasil;
        _isLoadingKaryawan = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingKaryawan = false);
    }
  }

  Future<void> _toggleKunci(KaryawanItem item, bool value) async {
    if (_menyimpanKunci.contains(item.id)) return;
    setState(() => _menyimpanKunci.add(item.id));
    try {
      await LocationService.setUserLocationLock(
        item.id,
        value,
        companyId: _effectiveCompanyId,
      );
      await _fetchKaryawan();
      if (mounted) {
        AppToast.success(
          value
              ? 'Lokasi absen ${item.namaLengkap.isEmpty ? item.username : item.namaLengkap} dikunci'
              : 'Lokasi absen ${item.namaLengkap.isEmpty ? item.username : item.namaLengkap} dilepas',
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(e is LocationException ? e.message : 'Gagal mengubah kunci lokasi.');
      }
    } finally {
      if (mounted) setState(() => _menyimpanKunci.remove(item.id));
    }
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
      final http.Response response = await http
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
    final http.Response response = await http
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
            'Aktif = absen harus di koordinat kantor. Nonaktif = absen bebas.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 6),
          if (_isLoadingKaryawan)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_karyawan.isEmpty)
            const Text(
              'Belum ada data karyawan.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            )
          else
            for (final KaryawanItem item in _karyawan)
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: item.locationLocked ?? false,
                onChanged: _menyimpanKunci.contains(item.id)
                    ? null
                    : (bool value) => _toggleKunci(item, value),
                title: Text(
                  item.namaLengkap.isEmpty ? item.username : item.namaLengkap,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  item.locationLocked == null
                      ? 'Ikut pengaturan perusahaan'
                      : (item.locationLocked!
                          ? 'Dikunci ke lokasi kantor'
                          : 'Bebas absen'),
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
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