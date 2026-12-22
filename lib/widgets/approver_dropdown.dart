import 'package:flutter/material.dart';

import '../services/leave_leader_service.dart';
import '../theme/app_theme.dart';

/// Dropdown pemberi persetujuan cuti/izin keluar dengan urutan:
/// Head Divisi terlebih dahulu, lalu SLT lainnya.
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

  /// Employee ID yang tercatat sebagai Ketua/Head Divisi.
  final Set<int> headEmployeeIds;
  final int? selectedUserId;
  final ValueChanged<int?> onChanged;
  final bool isLoading;
  final FormFieldValidator<int>? validator;

  List<DropdownMenuItem<int>> _items() {
    final List<LeaveLeader> kepala = <LeaveLeader>[];
    final List<LeaveLeader> slt = <LeaveLeader>[];
    for (final LeaveLeader leader in leaders) {
      final int? employeeId = leader.employeeId;
      if (employeeId != null && headEmployeeIds.contains(employeeId)) {
        kepala.add(leader);
      } else {
        slt.add(leader);
      }
    }

    final List<DropdownMenuItem<int>> items = <DropdownMenuItem<int>>[];
    int headerValue = -1;
    Widget label(String text) => Text(
          text,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: AppColors.textSecondary,
          ),
        );
    void tambahGrup(String judul, List<LeaveLeader> anggota) {
      if (anggota.isEmpty) return;
      items.add(
        DropdownMenuItem<int>(
          value: headerValue--,
          enabled: false,
          child: label(judul),
        ),
      );
      for (final LeaveLeader leader in anggota) {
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

    tambahGrup('Head Divisi', kepala);
    tambahGrup('SLT', slt);
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<int>(
      initialValue: selectedUserId,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Pilih Head Pemberi Persetujuan',
      ),
      hint: Text(
        isLoading ? 'Memuat pemberi persetujuan...' : 'Pilih Head/SLT',
      ),
      items: _items(),
      validator: validator ??
          (int? value) =>
              value == null ? 'Head pemberi persetujuan wajib dipilih' : null,
      onChanged: onChanged,
    );
  }
}
