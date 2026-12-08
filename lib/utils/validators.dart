class AppValidators {
  AppValidators._();

  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$',
  );

  /// Email wajib diisi dan harus memiliki struktur nama@domain.tld.
  static String? email(String? value) {
    final String text = (value ?? '').trim();
    if (text.isEmpty) return 'Email wajib diisi';
    if (text.length > 30) return 'Email maksimal 30 karakter';
    if (!_emailPattern.hasMatch(text)) {
      return 'Format email tidak valid (contoh: nama@perusahaan.com)';
    }
    return null;
  }
}
