import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/hr_ticket_service.dart';
import '../theme/app_theme.dart';
import '../utils/platform_file_io.dart' as platform_file;

Future<List<PlatformFile>> pickTicketFiles() async {
  final FilePickerResult? result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: HrTicketService.attachmentExtensions,
    allowMultiple: true,
    withData: true,
  );
  if (result == null) return const <PlatformFile>[];
  return result.files
      .where((PlatformFile file) => file.name.isNotEmpty)
      .toList();
}

Future<HrTicketUpload> toTicketUpload(PlatformFile file) async {
  List<int>? bytes = file.bytes;
  final String? safePath = kIsWeb ? null : file.path;
  if (bytes == null && !kIsWeb && safePath != null && safePath.isNotEmpty) {
    bytes = await platform_file.readFileBytes(safePath);
  }
  if (bytes == null) {
    throw const HrTicketException('Gagal membaca file lampiran.');
  }
  return HrTicketUpload(
    name: file.name,
    bytes: bytes,
    mime: HrTicketService.mimeFromExtension(
      (file.extension ?? '').toLowerCase(),
    ),
  );
}

class TicketAttachmentPreview extends StatelessWidget {
  const TicketAttachmentPreview({
    super.key,
    required this.file,
    this.onRemove,
    this.compact = false,
  });

  final PlatformFile file;
  final VoidCallback? onRemove;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final String ext = (file.extension ?? '').toLowerCase();
    final String mime = HrTicketService.mimeFromExtension(ext);
    final bool isImage = mime.startsWith('image/');
    final bool isVideo = mime.startsWith('video/');

    Widget thumbnail;
    if (isImage) {
      final String? safePath = kIsWeb ? null : file.path;
      final Widget? fileThumb =
          (!kIsWeb && safePath != null && safePath.isNotEmpty)
              ? platform_file.fileImage(
                  safePath,
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(Icons.image_outlined),
                )
              : null;
      thumbnail = file.bytes != null
          ? Image.memory(
              file.bytes!,
              width: 44,
              height: 44,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Icon(Icons.image_outlined),
            )
          : (fileThumb ?? const Icon(Icons.image_outlined));
    } else {
      thumbnail = Icon(
        isVideo ? Icons.video_file_rounded : Icons.description_outlined,
        color: isVideo ? AppColors.blue : AppColors.primary,
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.field,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(width: 44, height: 44, child: thumbnail),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${isVideo ? 'Video' : isImage ? 'Foto' : 'Dokumen'} • ${_formatSize(file.size)}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (!compact && onRemove != null)
            IconButton(
              tooltip: 'Hapus lampiran',
              onPressed: onRemove,
              icon: const Icon(Icons.close_rounded, size: 18),
              color: AppColors.danger,
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }

  static String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
