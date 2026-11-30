import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/branding/app_brand.dart';
import '../../../dashboard/presentation/screens/dashboard_screen.dart';
import '../providers/auth_provider.dart';

const _ink = Color(0xFF132958);
const _blue = Color(0xFF244CC2);
const _gold = Color(0xFFFFD66D);
const _background = Color(0xFFF3F6FC);
const _rememberedNimKey = 'sipapin.remembered_nim';

const _features = [
  (
    title: 'Jelajah Ilmu',
    icon: Icons.explore_outlined,
    heading: 'Temukan topik yang bikin kamu penasaran.',
    description:
        'Jelajahi kategori dan pilih kursus Sistem Informasi sesuai minatmu, dari proses bisnis hingga pengembangan sistem.',
    greeting: 'Rasa ingin tahu adalah awal ide hebat. Yuk, mulai!',
  ),
  (
    title: 'Ruang Belajar',
    icon: Icons.auto_stories_outlined,
    heading: 'Pahami konsep. Hubungkan dengan dunia nyata.',
    description:
        'Ikuti peta materi, atur sesi fokus, dan eksplorasi kasus SI dari sudut pandang analis sistem, perancang data, atau pengembang.',
    greeting: 'Satu konsep baru, satu langkah lebih pintar.',
  ),
  (
    title: 'Arena Game',
    icon: Icons.sports_esports_outlined,
    heading: 'Asah logika lewat misi yang seru.',
    description:
        'Susun blok perintah, bantu robot mencapai tujuan, dan selesaikan tantangan dari kursus yang kamu ikuti.',
    greeting: 'Siap menyusun strategi dan menuntaskan misi?',
  ),
];

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.launchRegistrationUrl});

  final Future<bool> Function(Uri)? launchRegistrationUrl;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nimController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nimFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _introAnchor = GlobalKey();
  Future<void> _preferenceWrites = Future.value();
  bool _obscurePassword = true;
  bool _rememberNim = false;
  bool _nimEdited = false;
  bool _rememberTouched = false;
  bool _submitting = false;
  bool _openingRegistration = false;
  int _selectedFeature = 0;
  int _greetingCount = 0;
  String? _loginError;

  Future<void> _openRegistration() async {
    if (_openingRegistration) return;
    setState(() => _openingRegistration = true);
    final uri = Uri.https('wa.me', '/6288975607406', {
      'text': 'Halo, saya ingin mendaftar akun pengguna SIPAPIN.',
    });
    var opened = false;
    try {
      opened =
          await (widget.launchRegistrationUrl?.call(uri) ??
              launchUrl(uri, mode: LaunchMode.externalApplication));
    } catch (_) {
      // Show the contact details if the device cannot open the link.
    }
    if (!mounted) return;
    setState(() => _openingRegistration = false);
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'WhatsApp belum dapat dibuka. Periksa koneksi atau hubungi '
            '0889 7560 7406 melalui WhatsApp.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _nimFocus.addListener(_focusChanged);
    _passwordFocus.addListener(_focusChanged);
    unawaited(_restoreNim());
  }

  void _focusChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _restoreNim() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = preferences.getString(_rememberedNimKey)?.trim() ?? '';
      if (!mounted || _rememberTouched) return;
      setState(() {
        _rememberNim = saved.isNotEmpty;
        if (!_nimEdited && _nimController.text.isEmpty) {
          _nimController.text = saved;
        }
      });
    } catch (_) {
      // Device preferences are optional; the sign-in flow remains available.
    }
  }

  Future<void> _writeRememberedNim(String? nim) {
    _preferenceWrites = _preferenceWrites.then((_) async {
      try {
        final preferences = await SharedPreferences.getInstance();
        if (nim == null) {
          await preferences.remove(_rememberedNimKey);
        } else {
          await preferences.setString(_rememberedNimKey, nim);
        }
      } catch (_) {
        // A local preference failure must not reject valid credentials.
      }
    });
    return _preferenceWrites;
  }

  @override
  void dispose() {
    _nimFocus.removeListener(_focusChanged);
    _passwordFocus.removeListener(_focusChanged);
    _nimFocus.dispose();
    _passwordFocus.dispose();
    _nimController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final auth = context.read<AuthProvider>();
    if (_submitting || auth.isLoading || !_formKey.currentState!.validate()) {
      return;
    }
    final nim = _nimController.text.trim();
    final password = _passwordController.text;
    final remember = _rememberNim;
    setState(() {
      _submitting = true;
      _loginError = null;
      _rememberTouched = true;
    });
    FocusScope.of(context).unfocus();
    try {
      final success = await auth.signIn(nim: nim, password: password);
      if (!mounted) return;
      if (!success) {
        final message = auth.errorMessage ?? 'Login gagal. Silakan coba lagi.';
        setState(() => _loginError = message);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
        );
        return;
      }
      await _writeRememberedNim(remember ? nim : null);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const DashboardScreen()),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _showHelp() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bantuan masuk'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Akun SIPAPIN disiapkan oleh administrator kampus.',
                style: TextStyle(fontWeight: FontWeight.w700, height: 1.5),
              ),
              SizedBox(height: 14),
              Text(
                'Gunakan NIM dan password yang diberikan. Jika belum memiliki akun, lupa password, atau akun belum aktif, hubungi administrator atau pengelola pembelajaran.',
                style: TextStyle(height: 1.65),
              ),
              SizedBox(height: 14),
              Text(
                'Pilihan Ingat NIM saya hanya menyimpan NIM pada perangkat ini. Password tetap perlu diisi saat masuk.',
                style: TextStyle(height: 1.65),
              ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            style: FilledButton.styleFrom(backgroundColor: _blue),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  void _revealIntro() {
    final target = _introAnchor.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: 0.05,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  String get _mascotMessage {
    if (_submitting) return 'Sebentar, kita siapkan perjalanan belajarmu...';
    if (_passwordFocus.hasFocus) {
      return 'Sedikit lagi. Petualangan belajarmu siap dimulai!';
    }
    if (_nimFocus.hasFocus) {
      return 'Mulai dari NIM kamu, lalu lanjutkan dengan password.';
    }
    if (_greetingCount > 0) {
      const greetings = [
        'Hai, teman SI! Ide hebatmu dimulai dari sini.',
        'Belajar sedikit demi sedikit, berkembang setiap hari.',
        'Bawa rasa ingin tahumu. Kita eksplorasi bareng!',
      ];
      return greetings[(_greetingCount - 1) % greetings.length];
    }
    return _features[_selectedFeature].greeting;
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final theme = Theme.of(context);
    final loginTheme = theme.copyWith(
      colorScheme: ColorScheme.fromSeed(
        seedColor: _blue,
        primary: _blue,
        secondary: const Color(0xFF9A6500),
      ),
      scaffoldBackgroundColor: _background,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF7F9FE),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFDDE4F3)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: _blue, width: 1.7),
        ),
        errorMaxLines: 3,
      ),
    );
    return Theme(
      data: loginTheme,
      child: Scaffold(
        backgroundColor: _background,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final desktop = constraints.maxWidth >= 1020;
              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1400),
                    child: Padding(
                      padding: EdgeInsets.all(desktop ? 30 : 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Expanded(child: _BrandLockup()),
                              if (constraints.maxWidth > 420)
                                TextButton.icon(
                                  onPressed: _revealIntro,
                                  icon: const Icon(
                                    Icons.auto_awesome_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Kenali SIPAPIN'),
                                ),
                            ],
                          ),
                          const SizedBox(height: 25),
                          if (desktop)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 6,
                                  child: _buildIntroduction(large: true),
                                ),
                                const SizedBox(width: 30),
                                Expanded(
                                  flex: 5,
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 18),
                                    child: _buildForm(auth, showMascot: false),
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            _buildForm(auth, showMascot: true),
                            const SizedBox(height: 22),
                            _buildIntroduction(large: false),
                          ],
                          const SizedBox(height: 24),
                          const Text(
                            'SIPAPIN · Si Paling Pintar\nTeman bertumbuh mahasiswa Sistem Informasi.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF6E7C99),
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildForm(AuthProvider auth, {required bool showMascot}) {
    final busy = _submitting || auth.isLoading;
    return Material(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: Color(0xFFE0E7F5)),
      ),
      child: Padding(
        padding: EdgeInsets.all(showMascot ? 22 : 32),
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showMascot) ...[
                  _MascotGreeting(
                    compact: true,
                    message: _mascotMessage,
                    greetingCount: _greetingCount,
                    onGreet: () => setState(() => _greetingCount++),
                  ),
                  const SizedBox(height: 16),
                ],
                const Align(
                  alignment: Alignment.centerLeft,
                  child: _SmallBadge(
                    icon: Icons.school_outlined,
                    text: 'SIAP JADI SI PALING PINTAR?',
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Masuk, yuk!',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: _ink,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Lanjutkan langkah kecilmu menuju ide dan solusi digital yang lebih besar.',
                  style: TextStyle(
                    color: Color(0xFF64738F),
                    height: 1.65,
                    fontSize: 13,
                  ),
                ),
                if (_loginError != null) ...[
                  const SizedBox(height: 18),
                  Semantics(
                    liveRegion: true,
                    child: Material(
                      key: const ValueKey('login-error'),
                      color: const Color(0xFFFFF0EC),
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Text(
                          _loginError!,
                          style: const TextStyle(
                            color: Color(0xFF9A3B28),
                            height: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 26),
                const _FieldLabel('Nomor Induk Mahasiswa (NIM)'),
                const SizedBox(height: 8),
                TextFormField(
                  key: const ValueKey('login-nim'),
                  controller: _nimController,
                  focusNode: _nimFocus,
                  enabled: !busy,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.username],
                  autocorrect: false,
                  enableSuggestions: false,
                  onChanged: (_) {
                    _nimEdited = true;
                    if (_loginError != null) setState(() => _loginError = null);
                  },
                  decoration: const InputDecoration(
                    hintText: 'Masukkan NIM kamu',
                    prefixIcon: Icon(Icons.badge_outlined, size: 21),
                  ),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'NIM wajib diisi'
                      : value.trim().length < 3
                      ? 'Periksa kembali NIM kamu'
                      : null,
                ),
                const SizedBox(height: 20),
                const _FieldLabel('Password'),
                const SizedBox(height: 8),
                TextFormField(
                  key: const ValueKey('login-password'),
                  controller: _passwordController,
                  focusNode: _passwordFocus,
                  enabled: !busy,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  autocorrect: false,
                  enableSuggestions: false,
                  onChanged: (_) {
                    if (_loginError != null) setState(() => _loginError = null);
                  },
                  onFieldSubmitted: (_) => _handleLogin(),
                  decoration: InputDecoration(
                    hintText: 'Masukkan password',
                    prefixIcon: const Icon(
                      Icons.lock_outline_rounded,
                      size: 21,
                    ),
                    suffixIcon: IconButton(
                      key: const ValueKey('login-password-visibility'),
                      tooltip: _obscurePassword
                          ? 'Tampilkan password'
                          : 'Sembunyikan password',
                      onPressed: busy
                          ? null
                          : () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 21,
                      ),
                    ),
                  ),
                  validator: (value) => value == null || value.isEmpty
                      ? 'Password wajib diisi'
                      : null,
                ),
                const SizedBox(height: 9),
                CheckboxListTile(
                  key: const ValueKey('login-remember-nim'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  title: const Text(
                    'Ingat NIM saya',
                    style: TextStyle(fontSize: 12, color: _ink),
                  ),
                  value: _rememberNim,
                  onChanged: busy
                      ? null
                      : (value) {
                          setState(() {
                            _rememberNim = value ?? false;
                            _rememberTouched = true;
                          });
                          if (!_rememberNim) {
                            unawaited(_writeRememberedNim(null));
                          }
                        },
                ),
                const SizedBox(height: 15),
                FilledButton(
                  key: const ValueKey('login-submit'),
                  onPressed: busy ? null : _handleLogin,
                  style: FilledButton.styleFrom(
                    backgroundColor: _blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 18,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (busy)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      else
                        const Icon(Icons.arrow_forward_rounded, size: 20),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          busy ? 'Sedang masuk...' : 'Masuk ke SIPAPIN',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextButton.icon(
                  key: const ValueKey('login-register-whatsapp'),
                  onPressed: busy || _openingRegistration
                      ? null
                      : _openRegistration,
                  icon: const Icon(Icons.chat_outlined, size: 18),
                  label: const Text(
                    'Daftar akun pengguna lewat WhatsApp',
                    textAlign: TextAlign.center,
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('login-help'),
                  onPressed: busy ? null : _showHelp,
                  icon: const Icon(Icons.help_outline_rounded, size: 18),
                  label: const Text('Butuh bantuan masuk?'),
                ),
                const SizedBox(height: 18),
                const Divider(color: Color(0xFFEBEFF7), height: 1),
                const SizedBox(height: 18),
                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.verified_user_outlined,
                      size: 17,
                      color: Color(0xFF7A88A3),
                    ),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Akun mahasiswa dan admin disiapkan oleh administrator SIPAPIN.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFF74829B),
                          height: 1.6,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildIntroduction({required bool large}) {
    final feature = _features[_selectedFeature];
    return Container(
      key: _introAnchor,
      padding: EdgeInsets.all(large ? 30 : 23),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF142A61), Color(0xFF244BA0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SmallBadge(
            icon: Icons.auto_awesome_outlined,
            text: 'RUANG TUMBUH ANAK SI',
            dark: true,
          ),
          const SizedBox(height: 18),
          Text(
            'Belajar SI\njadi lebih seru.',
            style: TextStyle(
              color: Colors.white,
              fontSize: large ? 39 : 29,
              height: 1.13,
              letterSpacing: -1.1,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 13),
          const Text(
            'Kenalan dengan SIPAPIN, Si Paling Pintar. Teman belajarmu untuk memahami konsep, merancang sistem, dan melatih logika.',
            style: TextStyle(
              color: Color(0xFFD6E2FC),
              height: 1.7,
              fontSize: 13,
            ),
          ),
          if (large) ...[
            const SizedBox(height: 18),
            _MascotGreeting(
              compact: false,
              message: _mascotMessage,
              greetingCount: _greetingCount,
              onGreet: () => setState(() => _greetingCount++),
            ),
          ],
          const SizedBox(height: 24),
          const Text(
            'PILIH CARA EKSPLORASIMU',
            style: TextStyle(
              color: Color(0xFFB9CCF3),
              fontWeight: FontWeight.w700,
              fontSize: 10,
              letterSpacing: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var index = 0; index < _features.length; index++)
                ChoiceChip(
                  key: ValueKey('login-intro-tab-$index'),
                  label: Text(
                    _features[index].title,
                    style: TextStyle(
                      color: _selectedFeature == index ? _ink : Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                  avatar: Icon(
                    _features[index].icon,
                    size: 16,
                    color: _selectedFeature == index
                        ? _ink
                        : const Color(0xFFD6E2FC),
                  ),
                  selected: _selectedFeature == index,
                  showCheckmark: false,
                  selectedColor: _gold,
                  backgroundColor: const Color(0xFF2B4B8E),
                  side: const BorderSide(color: Color(0xFF5474B5)),
                  onSelected: (_) => setState(() {
                    _selectedFeature = index;
                    _greetingCount = 0;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            key: const ValueKey('login-intro-description'),
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color.fromARGB(20, 255, 255, 255),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              child: Column(
                key: ValueKey(_selectedFeature),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    feature.heading,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      height: 1.45,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    feature.description,
                    style: const TextStyle(
                      color: Color(0xFFD6E2FC),
                      height: 1.65,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MascotGreeting extends StatelessWidget {
  const _MascotGreeting({
    required this.compact,
    required this.message,
    required this.greetingCount,
    required this.onGreet,
  });
  final bool compact;
  final String message;
  final int greetingCount;
  final VoidCallback onGreet;

  @override
  Widget build(BuildContext context) {
    final image = Tooltip(
      message: 'Sapa maskot SIPAPIN',
      child: Semantics(
        label: 'Maskot burung hantu SIPAPIN. Ketuk untuk menyapa.',
        image: true,
        child: TweenAnimationBuilder<double>(
          key: ValueKey(greetingCount),
          tween: Tween(begin: 0.95, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 350),
          builder: (_, value, child) =>
              Transform.scale(scale: value, child: child),
          child: Image.asset(
            AppBrand.mascotAsset,
            height: compact ? 132 : 300,
            fit: BoxFit.contain,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
    final interactiveImage = GestureDetector(
      key: const ValueKey('login-mascot'),
      behavior: HitTestBehavior.opaque,
      onTap: onGreet,
      child: SizedBox(
        width: compact ? 132 : 300,
        height: compact ? 132 : 300,
        child: image,
      ),
    );
    if (compact) {
      return Column(
        children: [
          interactiveImage,
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF64738F),
              fontSize: 11,
              height: 1.6,
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 245,
                height: 245,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                    width: 16,
                  ),
                ),
              ),
              interactiveImage,
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF2C6),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 18,
                color: Color(0xFF9A6500),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BrandLockup extends StatelessWidget {
  const _BrandLockup();
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 43,
        height: 43,
        decoration: BoxDecoration(
          color: _blue,
          borderRadius: BorderRadius.circular(13),
        ),
        child: const Icon(Icons.school_rounded, color: _gold, size: 24),
      ),
      const SizedBox(width: 11),
      const Flexible(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppBrand.name,
              style: TextStyle(
                color: _ink,
                fontSize: 21,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.7,
              ),
            ),
            Text(
              AppBrand.tagline,
              style: TextStyle(
                color: Color(0xFF7A88A3),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _SmallBadge extends StatelessWidget {
  const _SmallBadge({
    required this.icon,
    required this.text,
    this.dark = false,
  });
  final IconData icon;
  final String text;
  final bool dark;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      color: dark
          ? Colors.white.withValues(alpha: 0.09)
          : const Color(0xFFEEF3FF),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: dark ? _gold : _blue, size: 15),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              color: dark ? _gold : _blue,
              fontSize: 9,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
        ),
      ],
    ),
  );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Text(
    label,
    style: const TextStyle(
      fontWeight: FontWeight.w700,
      fontSize: 12,
      color: _ink,
    ),
  );
}
