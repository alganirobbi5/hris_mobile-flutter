import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/glass_app_bar.dart';

class KelolaDivisiDepartemenScreen extends StatefulWidget {
  const KelolaDivisiDepartemenScreen({super.key});

  @override
  State<KelolaDivisiDepartemenScreen> createState() =>
      _KelolaDivisiDepartemenScreenState();
}

class _KelolaDivisiDepartemenScreenState
    extends State<KelolaDivisiDepartemenScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final List<String> _divisi = <String>[];
  final List<String> _departemen = <String>[];
  final TextEditingController _inputController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _inputController.dispose();
    super.dispose();
  }

  List<String> get _activeList =>
      _tabController.index == 0 ? _divisi : _departemen;

  Future<void> _tambah() async {
    _inputController.clear();
    final String? nilai = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(
          _tabController.index == 0 ? 'Tambah Divisi' : 'Tambah Departemen',
        ),
        content: TextField(
          controller: _inputController,
          decoration: const InputDecoration(labelText: 'Nama'),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, _inputController.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (nilai == null || nilai.isEmpty) return;
    setState(() {
      if (!_activeList.contains(nilai)) _activeList.add(nilai);
    });
  }

  Future<void> _hapus(String value) async {
    setState(() => _activeList.remove(value));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const GlassAppBar(title: Text('Kelola Divisi & Departemen')),
      body: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            TabBar(
              controller: _tabController,
              tabs: const <Tab>[
                Tab(text: 'Divisi'),
                Tab(text: 'Departemen'),
              ],
              onTap: (_) => setState(() {}),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      _tabController.index == 0 ? 'Daftar Divisi' : 'Daftar Departemen',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _tambah,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Tambah'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: _activeList.length,
                itemBuilder: (BuildContext context, int index) {
                  final String item = _activeList[index];
                  return ListTile(
                    title: Text(item),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline_rounded,
                          color: AppColors.danger),
                      onPressed: () => _hapus(item),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}