import 'package:flutter/material.dart';

import '../services/leave_leader_service.dart';
import '../theme/app_theme.dart';

/// Dropdown pemberi persetujuan cuti/izin keluar: hanya Head/Atasan Divisi.
/// Formulir memuat head divisi pemohon sendiri.
class ApproverDropdown extends StatelessWidget {
  const ApproverDropdown({
    super.key,
    required this.leaders,
    required this.headEmployeeIds,
    required this.selectedUserId,
    required this.onChanged,
    this.isLoading = false,
    this.validator,
  });

  final List<LeaveLeader> leaders;

  /// Employee ID yang tercatat sebagai Ketua/Head/Atasan Divisi, dipakai bila server
  /// belum mengirim penanda Head/Atasan Divisi.
  final Set<int> headEmployeeIds;
  final int? selectedUserId;
  final ValueChanged<int?> onChanged;
  final bool isLoading;
  final FormFieldValidator<int>? validator;

  List<DropdownMenuItem<int>> _items() {
    // Hanya karyawan yang tercatat sebagai Head/Ketua Divisi yang boleh
    // menjadi pemberi persetujuan.
    final List<LeaveLeader> kepala =
        LeaveLeaderService.hanyaHeadDivisi(leaders, headEmployeeIds);

    final List<DropdownMenuItem<int>> items = <DropdownMenuItem<int>>[];
    if (kepala.isNotEmpty) {
      items.add(
        const DropdownMenuItem<int>(
          value: -1,
          enabled: false,
          child: Text(
            'Head/Atasan Divisi',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      );
      for (final LeaveLeader leader in kepala) {
        items.add(
          DropdownMenuItem<int>(
            value: leader.userId,
            child: Text(
              leader.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final List<DropdownMenuItem<int>> items = _items();
    // Pilihan lama yang sudah tidak tersedia dikosongkan agar wajib dipilih ulang.
    final bool masihTersedia = items.any(
      (DropdownMenuItem<int> item) => item.value == selectedUserId,
    );
    return DropdownButtonFormField<int>(
      initialValue: masihTersedia ? selectedUserId : null,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Pilih Head/Atasan Divisi Pemberi Persetujuan',
      ),
      hint: Text(
        isLoading ? 'Memuat Head/Atasan Divisi...' : 'Pilih Head/Atasan Divisi',
      ),
      items: items,
      validator: validator ??
          (int? value) =>
              value == null ? 'Head/Atasan Divisi wajib dipilih' : null,
      onChanged: onChanged,
    );
  }
}
