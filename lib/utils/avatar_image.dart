import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../config/api_config.dart';

/// Membuat [ImageProvider] dari nilai avatar yang dikirim server: data URL
/// base64, URL http(s), atau path file terkelola (`storage/`/`uploads/`).
ImageProvider? avatarImageProvider(String? value) {
  final String raw = (value ?? '').trim();
  if (raw.isEmpty) return null;

  if (raw.startsWith('data:image/')) {
    final int comma = raw.indexOf(',');
    if (comma < 0) return null;
    try {
      return MemoryImage(base64Decode(raw.substring(comma + 1)));
    } catch (_) {
      return null;
    }
  }

  final String resolved = ApiConfig.resolveFileUrl(raw);
  if (resolved.isEmpty) return null;
  return NetworkImage(resolved);
}
