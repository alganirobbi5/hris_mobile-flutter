import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../services/app_session.dart';
import '../services/pengumuman_service.dart';
import '../theme/app_theme.dart';
import 'app_toast.dart';

class PengumumanInteraksiBar extends StatefulWidget {
  const PengumumanInteraksiBar({
    super.key,
    required this.item,
    this.httpClient,
  });

  final PengumumanItem item;
  final http.Client? httpClient;

  @override
  State<PengumumanInteraksiBar> createState() => _PengumumanInteraksiBarState();
}

class _PengumumanInteraksiBarState extends State<PengumumanInteraksiBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _likeController;
  late final Animation<double> _scale;
  late bool _liked;
  late int _likes;
  late int _comments;
  bool _mengirimLike = false;

  @override
  void initState() {
    super.initState();
    _liked = widget.item.likedByMe;
    _likes = widget.item.likesCount;
    _comments = widget.item.commentsCount;
    _likeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _scale = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1, end: 1.45)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 35,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.45, end: 1)
            .chain(CurveTween(curve: Curves.elasticOut)),
        weight: 65,
      ),
    ]).animate(_likeController);
  }

  @override
  void didUpdateWidget(covariant PengumumanInteraksiBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id) {
      _liked = widget.item.likedByMe;
      _likes = widget.item.likesCount;
      _comments = widget.item.commentsCount;
    }
  }

  @override
  void dispose() {
    _likeController.dispose();
    super.dispose();
  }

  Future<void> _toggleLike() async {
    final int? id = widget.item.id;
    if (id == null || _mengirimLike) return;
    final bool sebelumnya = _liked;
    final int jumlahSebelumnya = _likes;
    setState(() {
      _liked = !sebelumnya;
      _likes = jumlahSebelumnya + (sebelumnya ? -1 : 1);
    });
    if (_liked) {
      HapticFeedback.lightImpact();
      _likeController.forward(from: 0);
    }
    _mengirimLike = true;
    try {
      final PengumumanLikeResult hasil = await PengumumanService.toggleLike(
        id,
        client: widget.httpClient,
      );
      if (!mounted) return;
      setState(() {
        _liked = hasil.liked;
        _likes = hasil.likesCount;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _liked = sebelumnya;
        _likes = jumlahSebelumnya;
      });
      AppToast.error('Gagal menyukai pengumuman. Coba lagi.');
    } finally {
      _mengirimLike = false;
    }
  }

  Future<void> _bukaKomentar() async {
    final int? id = widget.item.id;
    if (id == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext sheetContext) {
        final MediaQueryData media = MediaQuery.of(sheetContext);
        final double inset = media.viewInsets.bottom;
        final double tersedia = media.size.height - inset;
        return Padding(
          padding: EdgeInsets.only(bottom: inset),
          child: SizedBox(
            height: tersedia < 320 ? tersedia : tersedia * 0.75,
            child: KomentarPengumumanSheet(
              noticeId: id,
              httpClient: widget.httpClient,
              onCountChanged: (int jumlah) {
                if (mounted) setState(() => _comments = jumlah);
              },
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Row(
        children: <Widget>[
          _tombolLike(),
          if (widget.item.allowComments) ...<Widget>[
            const SizedBox(width: 6),
            _tombolAksi(
              icon: Icons.chat_bubble_outline_rounded,
              jumlah: _comments,
              tooltip: 'Komentar',
              onTap: _bukaKomentar,
            ),
          ],
        ],
      ),
    );
  }

  Widget _tombolLike() {
    return Tooltip(
      message: _liked ? 'Batal suka' : 'Suka',
      child: InkWell(
        onTap: _toggleLike,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                width: 26,
                height: 26,
                child: AnimatedBuilder(
                  animation: _likeController,
                  builder: (BuildContext context, Widget? child) {
                    return Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        CustomPaint(
                          size: const Size(26, 26),
                          painter: _LikeBurstPainter(_likeController.value),
                        ),
                        Transform.scale(
                          scale: _scale.value,
                          child: Icon(
                            _liked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 19,
                            color: _liked
                                ? AppColors.danger
                                : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '$_likes',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _liked ? AppColors.danger : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tombolAksi({
    required IconData icon,
    required int jumlah,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 5),
              Text(
                '$jumlah',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LikeBurstPainter extends CustomPainter {
  const _LikeBurstPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || progress >= 1) return;
    final Offset pusat = size.center(Offset.zero);
    final double jarak = 5 + 11 * Curves.easeOut.transform(progress);
    final double opacity = (1 - progress).clamp(0.0, 1.0);
    final Paint paint = Paint()
      ..color = AppColors.danger.withValues(alpha: 0.75 * opacity);
    for (int i = 0; i < 8; i++) {
      final double sudut = (i / 8) * 2 * math.pi;
      final Offset titik =
          pusat + Offset(math.cos(sudut), math.sin(sudut)) * jarak;
      canvas.drawCircle(titik, 2.0 * (1 - progress) + 0.6, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _LikeBurstPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Sheet komentar setengah layar: daftar komentar bisa digulir dan input
/// hanya menerima teks (tanpa lampiran).
class KomentarPengumumanSheet extends StatefulWidget {
  const KomentarPengumumanSheet({
    super.key,
    required this.noticeId,
    this.httpClient,
    this.onCountChanged,
  });

  final int noticeId;
  final http.Client? httpClient;
  final ValueChanged<int>? onCountChanged;

  @override
  State<KomentarPengumumanSheet> createState() =>
      _KomentarPengumumanSheetState();
}

class _KomentarPengumumanSheetState extends State<KomentarPengumumanSheet> {
  static const List<String> _bulan = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  final TextEditingController _controller = TextEditingController();
  List<PengumumanComment> _comments = const <PengumumanComment>[];
  bool _isLoading = true;
  bool _isSending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final List<PengumumanComment> hasil = await PengumumanService.comments(
        widget.noticeId,
        client: widget.httpClient,
      );
      if (!mounted) return;
      setState(() {
        _comments = hasil;
        _isLoading = false;
      });
      widget.onCountChanged?.call(hasil.length);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '').trim();
        _isLoading = false;
      });
    }
  }

  Future<void> _editKomentar(PengumumanComment komentar) async {
    final String? teks = await showDialog<String>(
      context: context,
      builder: (_) => _EditKomentarDialog(awal: komentar.comment),
    );
    if (teks == null || !mounted) return;
    try {
      await PengumumanService.editComment(
        komentar.id,
        teks,
        client: widget.httpClient,
      );
      if (!mounted) return;
      setState(() {
        _comments = _comments
            .map(
              (PengumumanComment c) => c.id == komentar.id
                  ? PengumumanComment(
                      id: c.id,
                      nama: c.nama,
                      comment: teks,
                      createdAt: c.createdAt,
                      userId: c.userId,
                    )
                  : c,
            )
            .toList();
      });
      AppToast.success('Komentar diperbarui.');
    } catch (_) {
      if (mounted) AppToast.error('Gagal memperbarui komentar.');
    }
  }

  Future<void> _hapusKomentar(PengumumanComment komentar) async {
    final bool? yakin = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Hapus komentar?'),
        content: const Text('Komentar yang dihapus tidak dapat dikembalikan.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yakin != true || !mounted) return;
    try {
      final int? jumlah = await PengumumanService.deleteComment(
        komentar.id,
        client: widget.httpClient,
      );
      if (!mounted) return;
      setState(() {
        _comments =
            _comments.where((PengumumanComment c) => c.id != komentar.id).toList();
      });
      widget.onCountChanged?.call(jumlah ?? _comments.length);
      AppToast.success('Komentar dihapus.');
    } catch (_) {
      if (mounted) AppToast.error('Gagal menghapus komentar.');
    }
  }

  Future<void> _kirim() async {
    final String teks = _controller.text.trim();
    if (teks.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    try {
      final PengumumanComment komentar = await PengumumanService.addComment(
        widget.noticeId,
        teks,
        client: widget.httpClient,
      );
      if (!mounted) return;
      _controller.clear();
      setState(() {
        _comments = <PengumumanComment>[..._comments, komentar];
        _isSending = false;
      });
      widget.onCountChanged?.call(_comments.length);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSending = false);
      AppToast.error('Gagal mengirim komentar. Coba lagi.');
    }
  }

  String _waktu(String value) {
    final DateTime? parsed = DateTime.tryParse(value.trim());
    if (parsed == null) return value;
    // Ikuti jam perangkat (di Indonesia = WIB/WITA/WIT), tampil AM/PM.
    final DateTime tanggal = parsed.toLocal();
    final int jam12 = tanggal.hour % 12 == 0 ? 12 : tanggal.hour % 12;
    final String menit = tanggal.minute.toString().padLeft(2, '0');
    final String ampm = tanggal.hour < 12 ? 'AM' : 'PM';
    final bool wib = tanggal.timeZoneOffset == const Duration(hours: 7);
    return '${tanggal.day} ${_bulan[tanggal.month - 1]} ${tanggal.year} • '
        '${jam12.toString().padLeft(2, '0')}:$menit $ampm${wib ? ' WIB' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Container(
          width: 40,
          height: 4,
          margin: const EdgeInsets.only(top: 10),
          decoration: BoxDecoration(
            color: AppColors.border,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 8, 8),
          child: Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Komentar',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Tutup',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.border),
        Expanded(child: _buildIsi()),
        const Divider(height: 1, color: AppColors.border),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    // Enter membuat baris baru; kirim hanya lewat tombol.
                    textInputAction: TextInputAction.newline,
                    decoration: const InputDecoration(
                      hintText: 'Tulis komentar (teks saja)...',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Kirim komentar',
                  onPressed: _isSending ? null : _kirim,
                  icon: const Icon(Icons.send_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildIsi() {
    if (_isLoading) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          for (int i = 0; i < 3; i++)
            Container(
              height: 58,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: AppColors.field,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
        ],
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.cloud_off_rounded,
                color: AppColors.textSecondary,
                size: 32,
              ),
              const SizedBox(height: 8),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _muat,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }
    if (_comments.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 38,
                color: AppColors.textSecondary,
              ),
              SizedBox(height: 10),
              Text(
                'Belum ada komentar.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Mulai diskusi dengan menulis komentar di bawah.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      itemCount: _comments.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (BuildContext context, int index) {
        final PengumumanComment komentar = _comments[index];
        final String inisial = komentar.nama.trim().isEmpty
            ? 'K'
            : komentar.nama.trim().substring(0, 1).toUpperCase();
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.10),
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                inisial,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          komentar.nama,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        _waktu(komentar.createdAt),
                        style: const TextStyle(
                          fontSize: 9.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (komentar.userId > 0 &&
                          komentar.userId == AppSession.userId)
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: PopupMenuButton<String>(
                            padding: EdgeInsets.zero,
                            tooltip: 'Aksi komentar',
                            icon: const Icon(
                              Icons.more_horiz_rounded,
                              size: 17,
                              color: AppColors.textSecondary,
                            ),
                            onSelected: (String value) {
                              if (value == 'edit') {
                                _editKomentar(komentar);
                              } else {
                                _hapusKomentar(komentar);
                              }
                            },
                            itemBuilder: (_) =>
                                const <PopupMenuEntry<String>>[
                              PopupMenuItem<String>(
                                value: 'edit',
                                child: Row(
                                  children: <Widget>[
                                    Icon(Icons.edit_outlined, size: 18),
                                    SizedBox(width: 8),
                                    Text('Edit'),
                                  ],
                                ),
                              ),
                              PopupMenuItem<String>(
                                value: 'hapus',
                                child: Row(
                                  children: <Widget>[
                                    Icon(Icons.delete_outline_rounded, size: 18),
                                    SizedBox(width: 8),
                                    Text('Hapus'),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    komentar.comment,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _EditKomentarDialog extends StatefulWidget {
  const _EditKomentarDialog({required this.awal});

  final String awal;

  @override
  State<_EditKomentarDialog> createState() => _EditKomentarDialogState();
}

class _EditKomentarDialogState extends State<_EditKomentarDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.awal);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _simpan() {
    final String teks = _controller.text.trim();
    if (teks.isEmpty) {
      setState(() => _error = 'Komentar wajib diisi.');
      return;
    }
    Navigator.of(context).pop(teks);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Edit Komentar'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 2,
        maxLines: 5,
        decoration: InputDecoration(
          labelText: 'Komentar',
          errorText: _error,
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _simpan,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}