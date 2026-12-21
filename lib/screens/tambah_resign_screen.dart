import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../services/karyawan_service.dart';
import '../services/resign_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_form_field.dart';
import '../widgets/app_text_field.dart';
import '../widgets/app_toast.dart';
import '../widgets/glass_app_bar.dart';
import '../widgets/karyawan_picker_sheet.dart';
import '../widgets/primary_button.dart';
import '../widgets/section_card.dart';

/// Form HR untuk memasukkan data resign karyawan, termasuk data historis
/// karyawan lama yang sudah resign.
class TambahResignScreen extends StatefulWidget {
  const TambahResignScreen({super.key});

  @override
  State<TambahResignScreen> createState() => _TambahResignScreenState();
}

class _TambahResignScreenState extends State<TambahResignScreen> {
  static const List<String> _allowedExtensions = <String>[
    'jpg',
    'jpeg',
    'png',
    'webp',
    'pdf',
  ];

  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _tanggalMulaiController = TextEditingController();
  final TextEditingController _tanggalAkhirController = TextEditingController();

  List<KaryawanItem> _karyawan = const <KaryawanItem>[];
  int? _employeeId;
  DateTime? _tanggalMulai;
  DateTime? _tanggalAkhir;
  PlatformFile? _lampiran;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchKaryawan();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _tanggalMulaiController.dispose();
    _tanggalAkhirController.dispose();
    super.dispose();
  }

  Future<void> _fetchKaryawan() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final List<KaryawanItem> hasil = await KaryawanService.fetchAll();
      if (!mounted) return;
      setState(() {
        _karyawan = hasil;
        _isLoading = false;
      });
    } on KaryawanServiceException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal terhubung ke server';
        _isLoading = false;
      });
    }
  }

  String _formatTanggal(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  Future<void> _pickTanggal({required bool mulai}) async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: (mulai ? _tanggalMulai : _tanggalAkhir) ??
          _tanggalMulai ??
          now,
      firstDate: DateTime(1990),
      lastDate: DateTime(now.year + 3),
    );
    if (picked == null) return;
    setState(() {
      if (mulai) {
        _tanggalMulai = picked;
        _tanggalMulaiController.text = _formatTanggal(picked);
        if (_tanggalAkhir != null && _tanggalAkhir!.isBefore(picked)) {
          _tanggalAkhir = null;
          _tanggalAkhirController.clear();
        }
      } else {
        _tanggalAkhir = picked;
        _tanggalAkhirController.text = _formatTanggal(picked);
      }
    });
  }

  Future<void> _pilihLampiran() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _allowedExtensions,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final PlatformFile file = result.files.first;
      final String ext = file.name.contains('.')
          ? file.name.split('.').last.toLowerCase()
          : '';
      if (!_allowedExtensions.contains(ext)) {
        AppToast.error('Lampiran hanya boleh berupa foto atau PDF.');
        return;
      }
      setState(() => _lampiran = file);
    } catch (_) {
      AppToast.error('Gagal membuka pemilih file.');
    }
  }

  Future<void> _simpan() async {
    final int? employeeId = _employeeId;
    if (employeeId == null || employeeId <= 0) {
      AppToast.warning('Pilih karyawan terlebih dahulu');
      return;
    }
    final String alasan = _reasonController.text.trim();
    if (alasan.length < 5) {
      AppToast.warning('Alasan resign wajib diisi (minimal 5 karakter)');
      return;
    }
    if (_tanggalMulai == null || _tanggalAkhir == null) {
      AppToast.warning('Pilih periode resign terlebih dahulu');
      return;
    }
    if (_tanggalAkhir!.isBefore(_tanggalMulai!)) {
      AppToast.warning('Tanggal akhir tidak boleh sebelum tanggal mulai');
      return;
    }

    KaryawanItem? terpilih;
    for (final KaryawanItem item in _karyawan) {
      if (item.id == employeeId) {
        terpilih = item;
        break;
      }
    }
    final String nama = terpilih == null
        ? 'Karyawan'
        : (terpilih.namaLengkap.isEmpty ? terpilih.username : terpilih.namaLengkap);
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Simpan Data Resign?'),
        content: Text(
          '$nama akan dicatat resign dan akunnya dinonaktifkan. '
          'Data karyawan tetap tersimpan dan bisa diaktifkan kembali oleh HR.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;

    setState(() => _isSaving = true);
    try {
      await ResignService.create(
        reason: alasan,
        resignStartDate: _formatTanggal(_tanggalMulai!),
        resignDate: _formatTanggal(_tanggalAkhir!),
        employeeId: employeeId,
        attachmentBytes: _lampiran?.bytes,
        attachmentName: _lampiran?.name ?? '',
      );
      if (!mounted) return;
      AppToast.success('Data resign berhasil disimpan');
      Navigator.of(context).pop(true);
    } on ResignServiceException catch (e) {
      if (mounted) AppToast.error(e.message);
    } catch (_) {
      if (mounted) AppToast.error('Gagal terhubung ke server');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  KaryawanItem? get _karyawanTerpilih {
    for (final KaryawanItem item in _karyawan) {
      if (item.id == _employeeId) return item;
    }
    return null;
  }

  Future<void> _pilihKaryawan() async {
    final KaryawanItem? hasil = await showKaryawanPicker(
      context,
      items: _karyawan,
      subtitle: 'Cari nama, username, atau NIK karyawan.',
    );
    if (hasil == null || !mounted) return;
    setState(() => _employeeId = hasil.id);
  }

  @override
  Widget build(BuildContext context) {
    final KaryawanItem? terpilih = _karyawanTerpilih;
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Tambah Data Resign')),
      body: SafeArea(
        top: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.danger),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _fetchKaryawan,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        SectionCard(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const FormSectionHeader(
                                title: 'Data Resign',
                                icon: Icons.person_off_outlined,
                              ),
                              const SizedBox(height: 16),
                              InkWell(
                                onTap: _pilihKaryawan,
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.field,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      const Icon(
                                        Icons.person_search_rounded,
                                        size: 19,
                                        color: AppColors.textSecondary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            const Text(
                                              'Karyawan',
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color:
                                                    AppColors.textSecondary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              terpilih == null
                                                  ? 'Pilih karyawan'
                                                  : '${terpilih.namaLengkap.isEmpty ? terpilih.username : terpilih.namaLengkap}'
                                                      '${terpilih.statusAktif ? '' : ' (nonaktif)'}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: terpilih == null
                                                    ? FontWeight.w500
                                                    : FontWeight.w700,
                                                color: terpilih == null
                                                    ? AppColors.textSecondary
                                                    : AppColors.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        color: AppColors.textSecondary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              AppTextField(
                                label: 'Tanggal Mulai Resign',
                                hint: 'Awal periode notice',
                                controller: _tanggalMulaiController,
                                prefixIcon: Icons.event_available_outlined,
                                readOnly: true,
                                onTap: () => _pickTanggal(mulai: true),
                              ),
                              const SizedBox(height: 14),
                              AppTextField(
                                label: 'Tanggal Akhir Resign',
                                hint: 'Tanggal efektif resign',
                                controller: _tanggalAkhirController,
                                prefixIcon: Icons.event_outlined,
                                readOnly: true,
                                onTap: () => _pickTanggal(mulai: false),
                              ),
                              const SizedBox(height: 14),
                              AppTextField(
                                label: 'Alasan Resign',
                                hint: 'Contoh: resign untuk data historis',
                                controller: _reasonController,
                                maxLines: 3,
                                prefixIcon: Icons.edit_note_rounded,
                              ),
                              const SizedBox(height: 14),
                              InkWell(
                                onTap: _pilihLampiran,
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 13,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.field,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: _lampiran == null
                                          ? Colors.transparent
                                          : AppColors.primary
                                              .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      const Icon(
                                        Icons.attach_file_rounded,
                                        size: 19,
                                        color: AppColors.textSecondary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            const Text(
                                              'Surat Resign (opsional)',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              _lampiran == null
                                                  ? 'Foto atau PDF surat resign'
                                                  : _lampiran!.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: _lampiran == null
                                                    ? AppColors.textSecondary
                                                    : AppColors.primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (_lampiran == null)
                                        const Icon(
                                          Icons.upload_file_rounded,
                                          color: AppColors.textSecondary,
                                        )
                                      else
                                        IconButton(
                                          onPressed: () => setState(
                                            () => _lampiran = null,
                                          ),
                                          icon: const Icon(
                                            Icons.close_rounded,
                                            size: 18,
                                          ),
                                          color: AppColors.danger,
                                          tooltip: 'Hapus lampiran',
                                          visualDensity:
                                              VisualDensity.compact,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        PrimaryButton(
                          label: 'Simpan Data Resign',
                          icon: Icons.save_rounded,
                          isLoading: _isSaving,
                          onPressed: _simpan,
                        ),
                      ],
                    ),
                  ),
      ),
    );
  }
}
