import 'package:flutter/material.dart';

import '../models/company_regulation.dart';

const Color _kInk = Color(0xFF1F2933);
const Color _kMuted = Color(0xFF667085);
const Color _kRule = Color(0xFFD8DEE6);
const Color _kPaper = Color(0xFFFFFFFF);

class CompanyRegulationCard extends StatelessWidget {
  const CompanyRegulationCard({
    super.key,
    required this.doc,
    required this.onTap,
    this.onEdit,
    this.onDelete,
    this.isHr = false,
    this.featured = false,
  });

  final Map<String, dynamic> doc;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool isHr;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final CompanyRegulationDoc data = CompanyRegulationDoc(doc);
    final bool compact = MediaQuery.sizeOf(context).width < 360;
    final String meta = data.divisiLabel;
    final String tanggal = data.tanggal.trim();
    final int jumlahLampiran = data.lampiran.length;

    return Material(
      color: _kPaper,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: _kRule),
            borderRadius: BorderRadius.circular(4),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(width: featured ? 4 : 2, color: _kInk),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      compact ? 12 : 16,
                      14,
                      compact ? 12 : 16,
                      12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                data.nomor.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.6,
                                  color: _kMuted,
                                ),
                              ),
                            ),
                            if (tanggal.isNotEmpty && tanggal != '-')
                              Text(
                                tanggal,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: _kMuted,
                                ),
                              ),
                            if (isHr && (onEdit != null || onDelete != null)) ...<Widget>[
                              const SizedBox(width: 2),
                              PopupMenuButton<String>(
                                tooltip: 'Opsi dokumen',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 36,
                                  minHeight: 36,
                                ),
                                icon: const Icon(
                                  Icons.more_horiz_rounded,
                                  size: 19,
                                  color: _kMuted,
                                ),
                                onSelected: (String value) {
                                  if (value == 'edit') onEdit?.call();
                                  if (value == 'delete') onDelete?.call();
                                },
                                itemBuilder: (BuildContext context) =>
                                    <PopupMenuEntry<String>>[
                                  if (onEdit != null)
                                    const PopupMenuItem<String>(
                                      value: 'edit',
                                      child: Text('Edit Dokumen'),
                                    ),
                                  if (onDelete != null)
                                    const PopupMenuItem<String>(
                                      value: 'delete',
                                      child: Text('Hapus Dokumen'),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                        if (featured) ...<Widget>[
                          const SizedBox(height: 10),
                          const Text(
                            'DOKUMEN UTAMA',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2.2,
                              color: _kMuted,
                            ),
                          ),
                        ],
                        const SizedBox(height: 7),
                        Text(
                          data.judul,
                          maxLines: featured ? 3 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: featured
                                ? (compact ? 18 : 21)
                                : (compact ? 15 : 16),
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                            letterSpacing: -0.3,
                            color: _kInk,
                          ),
                        ),
                        if (meta.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 8),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                              color: _kMuted,
                            ),
                          ),
                        ],
                        if (data.deskripsi.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 9),
                          Text(
                            data.deskripsi,
                            maxLines: featured ? 3 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.6,
                              color: _kMuted,
                            ),
                          ),
                        ],
                        if (jumlahLampiran > 0) ...<Widget>[
                          const SizedBox(height: 11),
                          Row(
                            children: <Widget>[
                              const Icon(
                                Icons.attach_file_rounded,
                                size: 14,
                                color: _kMuted,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                '$jumlahLampiran Lampiran',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _kMuted,
                                ),
                              ),
                              if (jumlahLampiran > 1) ...<Widget>[
                                const SizedBox(width: 8),
                                Text(
                                  '+${jumlahLampiran - 1} lampiran lainnya',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: _kMuted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                        const SizedBox(height: 13),
                        const Divider(height: 1, color: _kRule),
                        const SizedBox(height: 9),
                        const Row(
                          children: <Widget>[
                            Text(
                              'BACA DOKUMEN',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                                color: _kInk,
                              ),
                            ),
                            Spacer(),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                              color: _kInk,
                            ),
                          ],
                        ),
                      ],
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
