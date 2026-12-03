import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/haptic_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'main.dart';
import 'app_settings.dart';

enum AuthMode { welcome, login, register }

class AuthPage extends StatefulWidget {
  final AuthMode initialMode;

  const AuthPage({super.key, this.initialMode = AuthMode.welcome});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage>
    with SingleTickerProviderStateMixin {
  late AuthMode _mode;
  bool _isLoadingEmail = false;
  bool _isLoadingGoogle = false;
  bool _isLoadingGuest = false;
  bool _isSendingReset = false;
  bool _obscurePassword = true;

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  late final AnimationController _entryController;
  late final Animation<double> _entryFade;

  static const Color _bgDark = Color(0xFF1A1C19);
  static const Color _panelSurface = Color(0xFF242822);
  static const Color _sageAccent = Color(0xFFB2C8BA);
  static const Color _textPrimary = Color(0xFFF4F6F4);
  static const Color _textMuted = Color(0xFF9EA59B);

  bool get _isWelcome => _mode == AuthMode.welcome;
  bool get _isRegister => _mode == AuthMode.register;
  bool get _isAnyLoading =>
      _isLoadingEmail || _isLoadingGoogle || _isLoadingGuest || _isSendingReset;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    AppSettings().addListener(_onSettingsChange);
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _entryFade = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );
    _entryController.forward();
  }

  void _onSettingsChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AppSettings().removeListener(_onSettingsChange);
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _entryController.dispose();
    super.dispose();
  }

  void _setMode(AuthMode nextMode) {
    if (_isAnyLoading || _mode == nextMode) return;
    if (AppSettings().hapticEnabled) AppHaptics.selection();
    FocusScope.of(context).unfocus();
    setState(() => _mode = nextMode);
  }

  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'Email sudah terdaftar';
      case 'weak-password':
        return 'Kata sandi minimal 6 karakter';
      case 'invalid-email':
        return 'Format email tidak valid';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau kata sandi salah';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi nanti.';
      case 'network-request-failed':
        return 'Periksa koneksi internet Anda';
      case 'user-disabled':
        return 'Akun ini sedang dinonaktifkan';
      default:
        return 'Terjadi kesalahan (${e.code}). Silakan coba lagi.';
    }
  }

  // ── Manual Email & Password Auth (Preserved) ────────────────────────────────

  Future<void> _submitEmailAuth() async {
    FocusScope.of(context).unfocus();
    final colorScheme = Theme.of(context).colorScheme;
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final fullName = [firstName, lastName].where((s) => s.isNotEmpty).join(' ');
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (_isRegister && fullName.isEmpty) {
      showTopNotification(
        context,
        'Nama depan wajib diisi',
        bgColor: colorScheme.error,
      );
      return;
    }

    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      showTopNotification(
        context,
        'Format email tidak valid',
        bgColor: colorScheme.error,
      );
      return;
    }

    if (_isRegister && password.length < 6) {
      showTopNotification(
        context,
        'Kata sandi minimal 6 karakter',
        bgColor: colorScheme.error,
      );
      return;
    }

    if (!_isRegister && password.isEmpty) {
      showTopNotification(
        context,
        'Kata sandi wajib diisi',
        bgColor: colorScheme.error,
      );
      return;
    }

    setState(() => _isLoadingEmail = true);
    try {
      if (AppSettings().hapticEnabled) AppHaptics.medium();

      if (_isRegister) {
        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final user = cred.user;
        if (user != null) {
          await user.updateDisplayName(fullName);
          await user.reload();
          try {
            await FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .set({
              'name': fullName,
              'email': email,
              'updated_at': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true));
          } catch (e) {
            debugPrint('[AuthPage] Firestore profile save error: $e');
          }
        }
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }

      if (mounted) {
        Navigator.pushReplacement(
          context,
          _buildPageRoute(const HomePage()),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        showTopNotification(
          context,
          _mapAuthError(e),
          bgColor: colorScheme.error,
        );
      }
    } catch (e) {
      if (mounted) {
        showTopNotification(
          context,
          'Gagal memproses akun: $e',
          bgColor: colorScheme.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingEmail = false);
    }
  }

  Future<void> _sendPasswordResetEmail() async {
    FocusScope.of(context).unfocus();
    final colorScheme = Theme.of(context).colorScheme;
    final email = _emailController.text.trim();

    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      showTopNotification(
        context,
        'Masukkan email terlebih dahulu untuk reset kata sandi',
        bgColor: colorScheme.error,
      );
      return;
    }

    setState(() => _isSendingReset = true);
    try {
      if (AppSettings().hapticEnabled) AppHaptics.light();
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) {
        showTopNotification(
          context,
          'Tautan reset kata sandi telah dikirim ke $email',
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        showTopNotification(
          context,
          _mapAuthError(e),
          bgColor: colorScheme.error,
        );
      }
    } catch (e) {
      if (mounted) {
        showTopNotification(
          context,
          'Gagal mengirim email reset: $e',
          bgColor: colorScheme.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isSendingReset = false);
    }
  }

  // ── Existing Google & Guest Auth (Preserved) ────────────────────────────────

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoadingGoogle = true);
    final colorScheme = Theme.of(context).colorScheme;
    try {
      if (AppSettings().hapticEnabled) AppHaptics.medium();

      await GoogleSignIn.instance.initialize(
        serverClientId:
            '343296288430-k8avc2kauot2ms4umf7vplqc5mf1j8sj.apps.googleusercontent.com',
      );

      GoogleSignInAccount? googleUser;
      if (GoogleSignIn.instance.supportsAuthenticate()) {
        googleUser = await GoogleSignIn.instance.authenticate();
      } else {
        throw Exception('Platform tidak mendukung Google Sign-In');
      }

      if (googleUser == null) {
        if (mounted) setState(() => _isLoadingGoogle = false);
        return;
      }

      final GoogleSignInAuthentication googleAuth = googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
      );

      await FirebaseAuth.instance.signInWithCredential(credential);

      if (mounted) {
        Navigator.pushReplacement(
          context,
          _buildPageRoute(const HomePage()),
        );
      }
    } catch (e) {
      if (mounted) {
        String errMsg = "Gagal masuk: $e";
        if (e.toString().contains('[16]')) {
          errMsg =
              "Error [16]: SHA-1 Debug Key belum ditambahkan di Firebase Console.";
        } else if (e.toString().contains('canceled') ||
            e.toString().contains('cancelled')) {
          errMsg = "Login dibatalkan";
        }
        showTopNotification(context, errMsg, bgColor: colorScheme.error);
      }
    } finally {
      if (mounted) setState(() => _isLoadingGoogle = false);
    }
  }

  Future<void> _signInAnonymously() async {
    setState(() => _isLoadingGuest = true);
    final colorScheme = Theme.of(context).colorScheme;
    try {
      if (AppSettings().hapticEnabled) AppHaptics.light();
      await FirebaseAuth.instance.signInAnonymously();
      if (mounted) {
        Navigator.pushReplacement(context, _buildPageRoute(const HomePage()));
      }
    } catch (e) {
      if (mounted) {
        showTopNotification(context, "Error: $e", bgColor: colorScheme.error);
      }
    } finally {
      if (mounted) setState(() => _isLoadingGuest = false);
    }
  }

  PageRoute _buildPageRoute(Widget page) {
    return buildFadeRoute(page);
  }

  // ── Shared Compact UI Controls ──────────────────────────────────────────────

  Widget _buildInputField({
    required TextEditingController controller,
    required String hintText,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization textCapitalization = TextCapitalization.none,
    TextInputAction textInputAction = TextInputAction.next,
    bool obscureText = false,
    Widget? suffixIcon,
    ValueChanged<String>? onSubmitted,
  }) {
    return SizedBox(
      height: 48,
      child: TextField(
        controller: controller,
        enabled: !_isAnyLoading,
        keyboardType: keyboardType,
        textCapitalization: textCapitalization,
        textInputAction: textInputAction,
        obscureText: obscureText,
        onSubmitted: onSubmitted,
        cursorColor: _sageAccent,
        style: const TextStyle(
          color: _textPrimary,
          fontSize: 14.5,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: TextStyle(
            color: _textMuted.withValues(alpha: 0.75),
            fontSize: 13.5,
            fontWeight: FontWeight.w400,
          ),
          filled: true,
          fillColor: _bgDark,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 13,
          ),
          suffixIcon: suffixIcon,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: _sageAccent.withValues(alpha: 0.55),
              width: 1.2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordField() {
    return _buildInputField(
      controller: _passwordController,
      hintText: 'Kata Sandi',
      obscureText: _obscurePassword,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _submitEmailAuth(),
      suffixIcon: IconButton(
        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
        icon: Icon(
          _obscurePassword
              ? Icons.visibility_off_outlined
              : Icons.visibility_outlined,
          size: 19,
          color: _textMuted,
        ),
        tooltip: _obscurePassword
            ? 'Tampilkan kata sandi'
            : 'Sembunyikan kata sandi',
      ),
    );
  }

  Widget _buildPrimaryPillButton({required String label}) {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: FilledButton(
        onPressed: _isAnyLoading ? null : _submitEmailAuth,
        style: FilledButton.styleFrom(
          backgroundColor: _sageAccent,
          foregroundColor: _bgDark,
          disabledBackgroundColor: _sageAccent.withValues(alpha: 0.5),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: _isLoadingEmail
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: _bgDark,
                ),
              )
            : Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _bgDark,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }

  Widget _buildGooglePillButton({required String label}) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton(
        onPressed: _isAnyLoading ? null : _signInWithGoogle,
        style: OutlinedButton.styleFrom(
          backgroundColor: _bgDark,
          foregroundColor: _textPrimary,
          side: BorderSide(
            color: Colors.white.withValues(alpha: 0.12),
            width: 1.0,
          ),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        child: _isLoadingGoogle
            ? const SizedBox(
                width: 19,
                height: 19,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _textPrimary,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const GoogleLogoWidget(size: 18),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildOrDivider() {
    return Row(
      children: [
        Expanded(
          child: Divider(
            thickness: 1,
            color: Colors.white.withValues(alpha: 0.10),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'atau',
            style: TextStyle(
              color: _textMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Divider(
            thickness: 1,
            color: Colors.white.withValues(alpha: 0.10),
          ),
        ),
      ],
    );
  }

  // ── AREA ATAS: LOGO MORPHING + AMBIENT GLOW + BACK BUTTON ───────────────────

  Widget _buildTopLogoArea() {
    final bool canPopRoute = Navigator.canPop(context);
    final bool showBackButton = !_isWelcome || canPopRoute;
    final double logoSize = _isWelcome ? 148 : 96;
    final double glowSize = _isWelcome ? 280 : 188;

    return SafeArea(
      bottom: false,
      child: Stack(
        children: [
          // Logo + Ambient Radial Glow halus yang bergeser mulus saat sheet naik
          AnimatedAlign(
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            alignment:
                _isWelcome ? Alignment.center : const Alignment(0.0, 0.12),
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                vertical: _isWelcome ? 24 : 14,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutCubic,
                    width: glowSize,
                    height: glowSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          _sageAccent.withValues(alpha: 0.10),
                          _sageAccent.withValues(alpha: 0.0),
                        ],
                        stops: const [0.0, 1.0],
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutCubic,
                    width: logoSize,
                    height: logoSize,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(_isWelcome ? 20 : 15),
                      child: Image.asset(
                        'assets/images/kita462logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Tombol Kembali (<) muncul halus dengan AnimatedOpacity
          Positioned(
            top: 8,
            left: 12,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOut,
              opacity: showBackButton ? 1.0 : 0.0,
              child: IgnorePointer(
                ignoring: !showBackButton,
                child: IconButton(
                  onPressed: () {
                    if (!_isWelcome) {
                      _setMode(AuthMode.welcome);
                    } else if (canPopRoute) {
                      if (AppSettings().hapticEnabled) {
                        AppHaptics.light();
                      }
                      Navigator.pop(context);
                    }
                  },
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: _textPrimary,
                    size: 20,
                  ),
                  tooltip: 'Kembali',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── 3 STATE KONTEN PANEL BAWAH MORPHING (#242822) ───────────────────────────

  /// State 1: Welcome (~34% layar)
  Widget _buildWelcomePanelContent() {
    return Column(
      key: const ValueKey<AuthMode>(AuthMode.welcome),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Assalamualaikum',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          "Baca Al-Qur'an, lantunan murottal, dan panduan ibadah harian dalam satu tempat.",
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.65),
            fontSize: 13,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 24),

        // Dua tombol pill sejajar: Masuk (#B2C8BA) & Daftar (#1A1C19)
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: () => _setMode(AuthMode.login),
                  style: FilledButton.styleFrom(
                    backgroundColor: _sageAccent,
                    foregroundColor: _bgDark,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: const Text(
                    'Masuk',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _bgDark,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 50,
                child: OutlinedButton(
                  onPressed: () => _setMode(AuthMode.register),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: _bgDark,
                    foregroundColor: _textPrimary,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.12),
                      width: 1.0,
                    ),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  child: const Text(
                    'Daftar',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        Center(
          child: TextButton(
            onPressed: _isAnyLoading ? null : _signInAnonymously,
            style: TextButton.styleFrom(
              foregroundColor: _sageAccent,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: _isLoadingGuest
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: _sageAccent,
                    ),
                  )
                : const Text(
                    'Masuk sebagai Tamu',
                    style: TextStyle(
                      color: _sageAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  /// State 2: Login (~46% layar)
  Widget _buildLoginPanelContent() {
    return Column(
      key: const ValueKey<AuthMode>(AuthMode.login),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header dalam panel: Masuk di kiri & Daftar di kanan
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              'Masuk',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
            GestureDetector(
              onTap: () => _setMode(AuthMode.register),
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Text(
                  'Daftar',
                  style: TextStyle(
                    color: _sageAccent,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),

        _buildInputField(
          controller: _emailController,
          hintText: 'Email',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 10),
        _buildPasswordField(),

        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _isAnyLoading ? null : _sendPasswordResetEmail,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              _isSendingReset ? 'Mengirim...' : 'Lupa kata sandi?',
              style: const TextStyle(
                color: _sageAccent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),

        const SizedBox(height: 10),
        _buildPrimaryPillButton(label: 'Masuk'),
        const SizedBox(height: 14),
        _buildOrDivider(),
        const SizedBox(height: 14),
        _buildGooglePillButton(label: 'Lanjutkan dengan Google'),
      ],
    );
  }

  /// State 3: Register (~56% layar)
  Widget _buildRegisterPanelContent() {
    return Column(
      key: const ValueKey<AuthMode>(AuthMode.register),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header dalam panel: Buat Akun di kiri & Masuk di kanan
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              'Buat Akun',
              style: TextStyle(
                color: _textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
            GestureDetector(
              onTap: () => _setMode(AuthMode.login),
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Text(
                  'Masuk',
                  style: TextStyle(
                    color: _sageAccent,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),

        Row(
          children: [
            Expanded(
              child: _buildInputField(
                controller: _firstNameController,
                hintText: 'Nama Depan',
                keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildInputField(
                controller: _lastNameController,
                hintText: 'Nama Belakang',
                keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _buildInputField(
          controller: _emailController,
          hintText: 'Email',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 10),
        _buildPasswordField(),
        const SizedBox(height: 16),
        _buildPrimaryPillButton(label: 'Buat Akun'),
        const SizedBox(height: 14),
        _buildOrDivider(),
        const SizedBox(height: 14),
        _buildGooglePillButton(label: 'Daftar dengan Google'),
      ],
    );
  }

  Widget _buildActivePanelContent() {
    switch (_mode) {
      case AuthMode.welcome:
        return _buildWelcomePanelContent();
      case AuthMode.login:
        return _buildLoginPanelContent();
      case AuthMode.register:
        return _buildRegisterPanelContent();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: _isWelcome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isWelcome) {
          _setMode(AuthMode.welcome);
        }
      },
      child: Scaffold(
        backgroundColor: _bgDark,
        resizeToAvoidBottomInset: true,
        body: AnnotatedRegion<SystemUiOverlayStyle>(
          value: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarDividerColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            systemNavigationBarIconBrightness: Brightness.light,
          ),
          child: FadeTransition(
            opacity: _entryFade,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // ── AREA ATAS (Logo + Ambient Glow, mengecil saat panel naik)
                          Expanded(child: _buildTopLogoArea()),

                          // ── PANEL BAWAH MORPHING (#242822 + Border Atas Halus)
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: _panelSurface,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(32),
                              ),
                              border: Border(
                                top: BorderSide(
                                  color: _sageAccent.withValues(alpha: 0.18),
                                  width: 1,
                                ),
                              ),
                            ),
                            child: AnimatedSize(
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeOutCubic,
                              alignment: Alignment.bottomCenter,
                              child: Padding(
                                padding: EdgeInsets.fromLTRB(
                                  24,
                                  26,
                                  24,
                                  22 + bottomInset,
                                ),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 260),
                                  switchInCurve: Curves.easeOutCubic,
                                  switchOutCurve: Curves.easeInCubic,
                                  transitionBuilder: (child, animation) {
                                    final slide = Tween<Offset>(
                                      begin: const Offset(0, 0.04),
                                      end: Offset.zero,
                                    ).animate(animation);
                                    return FadeTransition(
                                      opacity: animation,
                                      child: SlideTransition(
                                        position: slide,
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: _buildActivePanelContent(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Official Google 4-color "G" Logo vector widget
class GoogleLogoWidget extends StatelessWidget {
  final double size;
  const GoogleLogoWidget({super.key, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: const CustomPaint(
        painter: GoogleLogoPainter(),
      ),
    );
  }
}

class GoogleLogoPainter extends CustomPainter {
  const GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, scale);

    final paint = Paint()..style = PaintingStyle.fill;

    // Blue
    paint.color = const Color(0xFF4285F4);
    final bluePath = Path()
      ..moveTo(23.745, 12.27)
      ..cubicTo(23.745, 11.48, 23.67, 10.73, 23.55, 10.0)
      ..lineTo(12.0, 10.0)
      ..lineTo(12.0, 14.73)
      ..lineTo(18.58, 14.73)
      ..cubicTo(18.3, 16.24, 17.45, 17.52, 16.17, 18.38)
      ..lineTo(16.17, 21.43)
      ..lineTo(20.06, 21.43)
      ..cubicTo(22.34, 19.33, 23.745, 16.24, 23.745, 12.27)
      ..close();
    canvas.drawPath(bluePath, paint);

    // Green
    paint.color = const Color(0xFF34A853);
    final greenPath = Path()
      ..moveTo(12.0, 24.0)
      ..cubicTo(15.24, 24.0, 17.96, 22.92, 19.95, 21.08)
      ..lineTo(16.06, 18.03)
      ..cubicTo(14.98, 18.76, 13.6, 19.19, 12.0, 19.19)
      ..cubicTo(8.89, 19.19, 6.26, 17.09, 5.32, 14.25)
      ..lineTo(1.29, 14.25)
      ..lineTo(1.29, 17.37)
      ..cubicTo(3.27, 21.3, 7.33, 24.0, 12.0, 24.0)
      ..close();
    canvas.drawPath(greenPath, paint);

    // Yellow
    paint.color = const Color(0xFFFBBC05);
    final yellowPath = Path()
      ..moveTo(5.32, 14.25)
      ..cubicTo(5.08, 13.52, 4.94, 12.74, 4.94, 12.0)
      ..cubicTo(4.94, 11.26, 5.08, 10.48, 5.32, 9.75)
      ..lineTo(5.32, 6.63)
      ..lineTo(1.29, 6.63)
      ..cubicTo(0.47, 8.26, 0.0, 10.08, 0.0, 12.0)
      ..cubicTo(0.0, 13.92, 0.47, 15.74, 1.29, 17.37)
      ..lineTo(5.32, 14.25)
      ..close();
    canvas.drawPath(yellowPath, paint);

    // Red
    paint.color = const Color(0xFFEA4335);
    final redPath = Path()
      ..moveTo(12.0, 4.81)
      ..cubicTo(13.76, 4.81, 15.34, 5.42, 16.59, 6.61)
      ..lineTo(20.03, 3.17)
      ..cubicTo(17.95, 1.23, 15.23, 0.0, 12.0, 0.0)
      ..cubicTo(7.33, 0.0, 3.27, 2.7, 1.29, 6.63)
      ..lineTo(5.32, 9.75)
      ..cubicTo(6.26, 6.91, 8.89, 4.81, 12.0, 4.81)
      ..close();
    canvas.drawPath(redPath, paint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
