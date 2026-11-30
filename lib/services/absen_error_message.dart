import 'dart:convert';

String pesanGagalAbsen(
  String body, {
  required int statusCode,
  String? fallback,
}) {
  final String pesanDefault = fallback ?? 'Gagal menyimpan absen ($statusCode).';
  if (body.trim().isEmpty) return pesanDefault;

  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    return 'Balasan server tidak valid ($statusCode).';
  }
  if (decoded is! Map<String, dynamic>) return pesanDefault;

  const List<String> kunciPesan = <String>[
    'message',
    'error',
    'errors',
    'detail',
    'pesan',
  ];
  final String? utama = _firstText(decoded, kunciPesan);
  if (utama != null) return utama;

  final dynamic data = decoded['data'];
  if (data is Map<String, dynamic>) {
    final String? bersarang = _firstText(data, kunciPesan);
    if (bersarang != null) return bersarang;
  }
  return pesanDefault;
}

String? _firstText(Map<String, dynamic> source, List<String> keys) {
  for (final String key in keys) {
    final dynamic value = source[key];
    if (value == null) continue;
    if (value is String) {
      final String text = value.trim();
      if (text.isNotEmpty) return text;
    } else if (value is List) {
      final List<String> texts = value
          .map((dynamic item) => item?.toString().trim() ?? '')
          .where((String item) => item.isNotEmpty)
          .toList();
      if (texts.isNotEmpty) return texts.join('\n');
    } else if (value is Map<String, dynamic>) {
      final String? nested = _firstText(value, keys);
      if (nested != null) return nested;
    }
  }
  return null;
}
