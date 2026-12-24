import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/app_session.dart';
import '../services/company_profile.dart';
import '../theme/app_theme.dart';
import '../widgets/app_toast.dart';
import '../widgets/dashboard_welcome.dart';
import '../widgets/login_hero.dart';
import 'splash_after_login_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.httpClient});

  final http.Client? httpClient;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _companyController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  static Uri get _loginUrl => ApiConfig.uri('login.php');

  bool _isLoading = false;

  @override
  void dispose() {
    _companyController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _required(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Kolom ini wajib diisi';
    }
    return null;
  }

  Future<void> _saveSession(Map<String, dynamic> body) async {
    await AppSession.setFromLogin(body);
    final String? token = await AppSession.resolveToken();
    if (AppSession.responseDeclaresToken(body) &&
        (token == null || token.isEmpty)) {
      debugPrint(
        'Login session error: token gagal disimpan ke SharedPreferences',
      );
    }
  }

  bool _isSuccessResponse(Map<String, dynamic> body) {
    final dynamic success = body['success'];
    if (success == true) return true;
    if (success != null) return false;

    final String status =
        (body['status'] as String?)?.trim().toLowerCase() ?? '';
    return status == 'success' || status == 'ok';
  }

  String? _validateSessionData(Map<String, dynamic> body) {
    final Map<String, dynamic>? data = body['data'] is Map<String, dynamic>
        ? body['data'] as Map<String, dynamic>
        : null;
    final String bentuk = data != null && data['user'] is Map<String, dynamic>
        ? 'data.user'
        : 'format lama';

    final String? token = AppSession.getToken();
    if (AppSession.responseDeclaresToken(body) &&
        (token == null || token.isEmpty)) {
      debugPrint(
        'Login extraction error: token kosong (data.token / token / api_token)',
      );
      return 'Token autentikasi tidak diterima dari server.';
    }

    final int? userId = AppSession.getUserId();
    if (userId == null) {
      debugPrint(
        'Login extraction error: user_id kosong (data.user.user_id / user_id)',
      );
      return 'ID user tidak diterima dari server.';
    }

    final String? role = AppSession.getRole();
    if (role == null || role.isEmpty) {
      debugPrint('Login extraction error: role kosong (data.user.role / role)');
      return 'Role user tidak diterima dari server.';
    }

    debugPrint(
      'Login session extracted ($bentuk): user_id=$userId, role=$role',
    );
    return null;
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final String kodePerusahaan = _companyController.text.trim();

    setState(() => _isLoading = true);

    try {
      debugPrint('Login URL: $_loginUrl');

      final http.Client httpClient = widget.httpClient ?? http.Client();
      final http.Response response;
      try {
        response = await httpClient
            .post(
              _loginUrl,
              headers: <String, String>{'Content-Type': 'application/json'},
              body: jsonEncode(<String, String>{
                'company_code': kodePerusahaan,
                'username': _usernameController.text.trim(),
                'password': _passwordController.text,
              }),
            )
            .timeout(ApiConfig.requestTimeout);
      } finally {
        if (widget.httpClient == null) httpClient.close();
      }

      debugPrint('Login status code: ${response.statusCode}');

      if (!mounted) return;

      Map<String, dynamic>? body;
      try {
        final Object? decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          body = decoded;
        } else {
          debugPrint('Login JSON error: respons bukan objek JSON');
        }
      } on FormatException catch (e, stackTrace) {
        debugPrint('Login JSON error: $e');
        debugPrintStack(stackTrace: stackTrace);
      }

      if (body == null) {
        debugPrint(
          'Login response error: status=${response.statusCode}, '
          'body=${response.body.isEmpty ? "kosong" : "bukan objek JSON"}',
        );
        AppToast.error(
          'Server balas: ${response.body} (Status: ${response.statusCode})',
        );
      } else if (response.statusCode == 200 && _isSuccessResponse(body)) {
        await _saveSession(body);

        final String? extractionError = _validateSessionData(body);
        if (extractionError != null) {
          await AppSession.clear();
          if (!mounted) return;
          AppToast.error('$extractionError Silakan coba lagi.');
          return;
        }

        // Mode token: backend mengirim field token, jadi token wajib ada.
        // Backend lama tidak mengirim field token sama sekali dan tetap
        // diizinkan agar pengguna tidak terkunci.
        if (AppSession.responseDeclaresToken(body)) {
          final String? token = await AppSession.resolveToken();
          if (token == null || token.isEmpty) {
            await AppSession.clear();
            if (!mounted) return;
            AppToast.error(
              'Token autentikasi tidak diterima dari server. Silakan coba lagi.',
            );
            return;
          }
        }

        if (!mounted) return;

        // Ambil profil perusahaan (termasuk logo) sebelum splash tampil agar
        // layar loading tidak menampilkan placeholder.
        try {
          await CompanyProfile.fetch().timeout(const Duration(seconds: 4));
        } catch (_) {}

        if (!mounted) return;
        AppToast.success('Login Berhasil');
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => const SplashAfterLoginScreen(),
          ),
        );
      } else {
        debugPrint(
          'Login ditolak server: status=${response.statusCode}, '
          'success=${body['success']}, message=${body['message']}',
        );
        final String message =
            body['message'] as String? ??
            'Login gagal (${response.statusCode})';
        AppToast.error(message);
      }
    } on TimeoutException catch (e, stackTrace) {
      debugPrint('Login timeout: $e');
      debugPrintStack(stackTrace: stackTrace);
      AppToast.error(
        'Koneksi ke server timeout (${ApiConfig.baseUrl}). '
        'Pastikan HP dan server berada di jaringan yang sama.',
      );
    } catch (e, stackTrace) {
      final String err = e.toString().toLowerCase();
      if (!kIsWeb && err.contains('socketexception')) {
        debugPrint('Login SocketException: $e');
        debugPrintStack(stackTrace: stackTrace);
        AppToast.error(
          'Tidak dapat terhubung ke ${ApiConfig.baseUrl}. '
          'Periksa koneksi Wi-Fi dan pastikan server aktif.',
        );
      } else if (e is http.ClientException) {
        debugPrint('Login ClientException: $e');
        debugPrintStack(stackTrace: stackTrace);
        AppToast.error(
          'Tidak dapat terhubung ke ${ApiConfig.baseUrl}. '
          'Periksa koneksi Wi-Fi dan pastikan server aktif.',
        );
      } else if (e is FormatException) {
        debugPrint('Login FormatException: $e');
        debugPrintStack(stackTrace: stackTrace);
        AppToast.error('Respons server tidak valid.');
      } else {
        debugPrint('Login error: $e');
        debugPrintStack(stackTrace: stackTrace);
        if (mounted) AppToast.error('Error: ${e.toString()}');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool mengetik = MediaQuery.viewInsetsOf(context).bottom > 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints c) {
            if (c.maxWidth >= 860) {
              return Row(
                children: <Widget>[
                  const Expanded(child: LoginHero()),
                  SizedBox(
                    width: 480,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(40),
                        child: _buildForm(),
                      ),
                    ),
                  ),
                ],
              );
            }
            // Gambar mengecil saat keyboard terbuka agar isian tetap terlihat.
            final double atas = MediaQuery.paddingOf(context).top;
            final double hero = atas +
                (mengetik
                    ? 120
                    : (math.min(c.maxHeight * 0.42 - atas, c.maxHeight - 470))
                        .clamp(160, 400)
                        .toDouble());
            const double lengkung = 36;
            return SingleChildScrollView(
              child: Stack(
                children: <Widget>[
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    height: hero + lengkung,
                    padding: const EdgeInsets.only(bottom: lengkung),
                    color: AppColors.primary,
                    child: const LoginHero(),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    margin: EdgeInsets.only(top: hero - 4),
                    constraints: BoxConstraints(
                      minHeight: math.max(0, c.maxHeight - hero + 4),
                    ),
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(lengkung),
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Center(
                        heightFactor: 1,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                            child: _buildForm(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '${DashboardWelcome.sapaan(DateTime.now().hour)}!',
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 1.2,
              letterSpacing: -0.7,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Masuk dan mulai harimu bersama tim.',
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          _LoginField(
            label: 'Kode perusahaan',
            hint: 'Masukkan kode perusahaan',
            icon: Icons.business_outlined,
            controller: _companyController,
          ),
          const SizedBox(height: 12),
          _LoginField(
            label: 'Nama user',
            hint: 'Masukkan nama user dari HR',
            icon: Icons.person_outline_rounded,
            controller: _usernameController,
            validator: _required,
          ),
          const SizedBox(height: 12),
          _LoginField(
            label: 'Kata sandi',
            hint: 'Masukkan kata sandi',
            icon: Icons.lock_outline_rounded,
            controller: _passwordController,
            sandi: true,
            validator: _required,
            onSubmitted: _isLoading ? null : _handleLogin,
          ),
          const SizedBox(height: 18),
          _TombolMasuk(isLoading: _isLoading, onPressed: _handleLogin),
          const SizedBox(height: 16),
          const Center(
            child: Text(
              'Butuh bantuan? Hubungi tim HR perusahaanmu.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Isian login dengan ikon berlatar dan label di dalam kotak.
class _LoginField extends StatefulWidget {
  const _LoginField({
    required this.label,
    required this.hint,
    required this.icon,
    required this.controller,
    this.validator,
    this.sandi = false,
    this.onSubmitted,
  });

  final String label;
  final String hint;
  final IconData icon;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final bool sandi;
  final VoidCallback? onSubmitted;

  @override
  State<_LoginField> createState() => _LoginFieldState();
}

class _LoginFieldState extends State<_LoginField> {
  final FocusNode _fokus = FocusNode();
  late bool _tersembunyi = widget.sandi;

  @override
  void initState() {
    super.initState();
    _fokus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _fokus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool aktif = _fokus.hasFocus;
    _BorderDalam garis(Color warna, [double tebal = 1.4]) => _BorderDalam(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: warna, width: tebal),
        );
    return TextFormField(
      controller: widget.controller,
      focusNode: _fokus,
      obscureText: _tersembunyi,
      autocorrect: false,
      enableSuggestions: !widget.sandi,
      textInputAction:
          widget.sandi ? TextInputAction.done : TextInputAction.next,
      validator: widget.validator,
      onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: AppColors.textPrimary,
      ),
      decoration: InputDecoration(
        labelText: widget.label,
        hintText: widget.hint,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: AppColors.textSecondary,
        ),
        fillColor: aktif ? AppColors.surface : AppColors.field,
        contentPadding: const EdgeInsets.fromLTRB(0, 10, 14, 10),
        enabledBorder: garis(AppColors.border),
        focusedBorder: garis(AppColors.primary, 1.8),
        errorBorder: garis(AppColors.danger),
        focusedErrorBorder: garis(AppColors.danger, 1.8),
        prefixIcon: Padding(
          padding: const EdgeInsets.fromLTRB(10, 9, 12, 9),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.surface,
              gradient: aktif ? AppColors.primaryGradient : null,
              borderRadius: BorderRadius.circular(13),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x122A2A60),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Icon(
              widget.icon,
              size: 20,
              color: aktif ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
        suffixIcon: !widget.sandi
            ? null
            : IconButton(
                tooltip: _tersembunyi
                    ? 'Tampilkan kata sandi'
                    : 'Sembunyikan kata sandi',
                onPressed: () => setState(() => _tersembunyi = !_tersembunyi),
                icon: Icon(
                  _tersembunyi
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ),
      ),
    );
  }
}

/// Garis tepi membulat yang membiarkan label berada di dalam kotak, tidak
/// memotong garis seperti [OutlineInputBorder] biasa.
class _BorderDalam extends OutlineInputBorder {
  const _BorderDalam({super.borderSide, super.borderRadius});

  @override
  bool get isOutline => false;

  @override
  _BorderDalam copyWith({
    BorderSide? borderSide,
    BorderRadius? borderRadius,
    double? gapPadding,
  }) =>
      _BorderDalam(
        borderSide: borderSide ?? this.borderSide,
        borderRadius: borderRadius ?? this.borderRadius,
      );

  @override
  _BorderDalam scale(double t) => _BorderDalam(
        borderSide: borderSide.scale(t),
        borderRadius: borderRadius * t,
      );

  /// Garis selalu utuh; celah untuk label diabaikan.
  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    double? gapStart,
    double gapExtent = 0,
    double gapPercentage = 0,
    TextDirection? textDirection,
  }) =>
      super.paint(canvas, rect, textDirection: textDirection);

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is _BorderDalam
      ? _BorderDalam(
          borderSide: BorderSide.lerp(a.borderSide, borderSide, t),
          borderRadius: BorderRadius.lerp(a.borderRadius, borderRadius, t)!,
        )
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is _BorderDalam
      ? _BorderDalam(
          borderSide: BorderSide.lerp(borderSide, b.borderSide, t),
          borderRadius: BorderRadius.lerp(borderRadius, b.borderRadius, t)!,
        )
      : super.lerpTo(b, t);
}

class _TombolMasuk extends StatelessWidget {
  const _TombolMasuk({required this.isLoading, required this.onPressed});

  final bool isLoading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(19),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.45),
            blurRadius: 24,
            spreadRadius: -8,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: FilledButton(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          disabledForegroundColor: Colors.white,
          shadowColor: Colors.transparent,
          minimumSize: const Size.fromHeight(58),
          padding: const EdgeInsets.symmetric(horizontal: 9),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(19),
          ),
        ),
        child: Row(
          children: <Widget>[
            const SizedBox(width: 40),
            const Expanded(
              child: Text(
                'Masuk',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(13),
              ),
              child: isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.arrow_forward_rounded, size: 20),
            ),
          ],
        ),
      ),
    );
  }
}
