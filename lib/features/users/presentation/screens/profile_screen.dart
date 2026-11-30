import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../../../auth/domain/models/user_profile.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../dashboard/presentation/providers/student_learning_provider.dart';
import 'certificates_screen.dart';
import 'change_password_screen.dart';
import 'edit_profile_screen.dart';
import 'notification_settings_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.profile});
  final UserProfile profile;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _signingOut = false;

  void _open(Widget screen) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => screen));

  Future<void> _signOut(AuthProvider auth, BuildContext themedContext) async {
    final confirmed = await showDialog<bool>(
      context: themedContext,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.logout_rounded, color: StudentPalette.blue),
        title: const Text('Keluar dari SIPAPIN?'),
        content: const Text(
          'Progres yang sudah tersimpan tetap ada. Masuk kembali dengan akunmu untuk melanjutkan belajar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Tetap di sini'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Ya, keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _signingOut) return;
    setState(() => _signingOut = true);
    String? warning;
    try {
      await auth.signOut();
    } catch (_) {
      // AuthProvider also clears its local session when the server call fails.
      warning =
          'Sesi di perangkat ini sudah ditutup. Koneksi ke server terputus saat keluar.';
    }
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
    if (warning != null) {
      messenger.showSnackBar(SnackBar(content: Text(warning)));
    }
  }

  void _showHelp(BuildContext themedContext) => showDialog<void>(
    context: themedContext,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.support_agent_rounded, color: StudentPalette.blue),
      title: const Text('Bantuan belajar'),
      content: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HelpStep(
            title: 'Perbarui identitasmu',
            text:
                'Buka Edit Profil & Foto untuk mengganti nama atau foto. NIM mengikuti akun yang dibuat pengelola.',
          ),
          _HelpStep(
            title: 'Mulai atau lanjutkan kelas',
            text:
                'Temukan kelas di Jelajah Ilmu. Kelas yang sudah diikuti tersedia di Kursus Saya.',
          ),
          _HelpStep(
            title: 'Progres belum berubah?',
            text:
                'Periksa koneksi, lalu tarik halaman ke bawah untuk memperbarui data. Pastikan penyelesaian materi berhasil tersimpan.',
          ),
          _HelpStep(
            title: 'Kendala akses akun',
            text:
                'Hubungi pengelola akun yang memberikan akses SIPAPIN kepadamu. Jangan membagikan kata sandi kepada orang lain.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Mengerti'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider?>();
    final currentProfile = auth?.profile ?? widget.profile;
    final learning = context.watch<StudentLearningProvider>();
    final completed = learning.enrollments
        .where((c) => c.progressPercent >= 100)
        .length;
    final active = learning.enrollments.length - completed;
    final hasData = learning.enrollments.isNotEmpty;
    final unknown =
        !hasData && (learning.isLoading || learning.errorMessage != null);
    void edit() => _open(EditProfileScreen(profile: currentProfile));

    return StudentLearningTheme(
      child: Builder(
        builder: (themedContext) => Scaffold(
          backgroundColor: StudentPalette.background,
          body: RefreshIndicator(
            onRefresh: learning.loadDashboard,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return ListView(
                  key: const ValueKey('profile-scroll'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.all(constraints.maxWidth < 650 ? 16 : 24),
                  children: [
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _IdentityCard(
                              profile: currentProfile,
                              onEdit: edit,
                            ),
                            const SizedBox(height: 20),
                            _ProfileStats(
                              values: [
                                unknown
                                    ? '—'
                                    : '${learning.enrollments.length}',
                                unknown ? '—' : '$active',
                                unknown ? '—' : '$completed',
                                unknown
                                    ? '—'
                                    : '${learning.averageProgressPercent}%',
                              ],
                            ),
                            if (learning.isLoading) ...[
                              const SizedBox(height: 16),
                              const LinearProgressIndicator(
                                minHeight: 3,
                                semanticsLabel: 'Memperbarui statistik belajar',
                              ),
                            ],
                            if (learning.errorMessage != null) ...[
                              const SizedBox(height: 16),
                              Card(
                                margin: EdgeInsets.zero,
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.wifi_off_rounded),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          hasData
                                              ? 'Statistik menampilkan data terakhir. ${learning.errorMessage}'
                                              : 'Statistik belum dapat dimuat. ${learning.errorMessage}',
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Muat ulang statistik',
                                        onPressed: learning.isLoading
                                            ? null
                                            : learning.loadDashboard,
                                        icon: const Icon(Icons.refresh_rounded),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 28),
                            LayoutBuilder(
                              builder: (context, space) {
                                final account = _MenuGroup(
                                  title: 'Akun & keamanan',
                                  description: 'Identitas dan akses akunmu.',
                                  children: [
                                    _ProfileMenu(
                                      icon: Icons.person_outline_rounded,
                                      title: 'Edit Profil & Foto',
                                      subtitle:
                                          'Perbarui nama dan foto profil.',
                                      onTap: edit,
                                    ),
                                    _ProfileMenu(
                                      icon: Icons.lock_outline_rounded,
                                      title: 'Keamanan & Kata Sandi',
                                      subtitle:
                                          'Atur kata sandi untuk akses akun.',
                                      onTap: () =>
                                          _open(const ChangePasswordScreen()),
                                    ),
                                    _ProfileMenu(
                                      icon: Icons.notifications_none_rounded,
                                      title: 'Pengaturan Notifikasi',
                                      subtitle:
                                          'Sesuaikan informasi belajarmu.',
                                      onTap: () => _open(
                                        NotificationSettingsScreen(
                                          profile: currentProfile,
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                                final study = _MenuGroup(
                                  title: 'Belajar & dukungan',
                                  description:
                                      'Pencapaian dan panduan SIPAPIN.',
                                  children: [
                                    _ProfileMenu(
                                      icon: Icons.workspace_premium_outlined,
                                      title: 'Sertifikat Saya',
                                      subtitle:
                                          'Lihat ringkasan kursus yang selesai.',
                                      onTap: () =>
                                          _open(const CertificatesScreen()),
                                    ),
                                    _ProfileMenu(
                                      icon: Icons.help_outline_rounded,
                                      title: 'Bantuan & Dukungan',
                                      subtitle:
                                          'Panduan akun dan pembelajaran.',
                                      onTap: () => _showHelp(themedContext),
                                    ),
                                  ],
                                );
                                if (space.maxWidth < 800) {
                                  return Column(
                                    children: [
                                      account,
                                      const SizedBox(height: 18),
                                      study,
                                    ],
                                  );
                                }
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: account),
                                    const SizedBox(width: 18),
                                    Expanded(child: study),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 24),
                            Align(
                              alignment: Alignment.centerRight,
                              child: OutlinedButton.icon(
                                onPressed: _signingOut || auth == null
                                    ? null
                                    : () => _signOut(auth, themedContext),
                                icon: _signingOut
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.logout_rounded),
                                label: Text(
                                  _signingOut ? 'Sedang keluar...' : 'Keluar',
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.profile, required this.onEdit});
  final UserProfile profile;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) {
      final stacked =
          space.maxWidth < 600 ||
          MediaQuery.textScalerOf(context).scale(16) > 23;
      final avatar = Tooltip(
        message: 'Ubah foto dan profil',
        child: Semantics(
          button: true,
          label: 'Edit foto profil',
          child: InkWell(
            key: const ValueKey('edit-profile-avatar'),
            onTap: onEdit,
            borderRadius: BorderRadius.circular(60),
            child: Stack(
              children: [
                Container(
                  width: 108,
                  height: 108,
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: StudentPalette.gold,
                    shape: BoxShape.circle,
                  ),
                  child: ClipOval(child: _ProfilePhoto(profile: profile)),
                ),
                Positioned(
                  right: 0,
                  bottom: 2,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.edit_rounded,
                      size: 18,
                      color: StudentPalette.navy,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final details = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RUANG PRIBADIMU',
            style: TextStyle(
              color: StudentPalette.gold,
              fontSize: 11,
              letterSpacing: 1.3,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            profile.fullName.trim().isEmpty
                ? 'Pelajar SIPAPIN'
                : profile.fullName,
            key: const ValueKey('profile-full-name'),
            style: const TextStyle(
              fontSize: 28,
              color: Colors.white,
              fontWeight: FontWeight.w800,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'NIM ${profile.nim.isEmpty ? 'belum tersedia' : profile.nim}',
            style: const TextStyle(color: Color(0xFFDDE7FF), height: 1.5),
          ),
          if (profile.email?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 4),
            Text(
              profile.email!,
              style: const TextStyle(color: Color(0xFFDDE7FF), height: 1.5),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _IdentityTag(text: profile.isAdmin ? 'Administrator' : 'Siswa'),
              if (profile.accountStatus?.isNotEmpty == true)
                _IdentityTag(
                  text: profile.isActive
                      ? 'Akun aktif'
                      : 'Status: ${profile.accountStatus}',
                ),
            ],
          ),
        ],
      );
      return Container(
        padding: EdgeInsets.all(stacked ? 24 : 30),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            colors: [StudentPalette.navy, StudentPalette.blue],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: stacked
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [avatar, const SizedBox(height: 20), details],
              )
            : Row(
                children: [
                  avatar,
                  const SizedBox(width: 24),
                  Expanded(child: details),
                  if (space.maxWidth >= 900) ...[
                    const SizedBox(width: 20),
                    const StudentMascot(
                      pose: StudentMascotPose.welcome,
                      size: 150,
                    ),
                  ],
                ],
              ),
      );
    },
  );
}

class _ProfilePhoto extends StatelessWidget {
  const _ProfilePhoto({required this.profile});
  final UserProfile profile;
  @override
  Widget build(BuildContext context) {
    final words = profile.fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty);
    final initials = words.take(2).map((w) => w[0].toUpperCase()).join();
    final fallback = ColoredBox(
      color: const Color(0xFFE5EDFF),
      child: Center(
        child: Text(
          initials.isEmpty ? 'S' : initials,
          textScaler: TextScaler.noScaling,
          style: const TextStyle(
            color: StudentPalette.navy,
            fontWeight: FontWeight.w800,
            fontSize: 30,
          ),
        ),
      ),
    );
    if (profile.avatarUrl?.trim().isNotEmpty != true) return fallback;
    return Image.network(
      profile.avatarUrl!,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class _IdentityTag extends StatelessWidget {
  const _IdentityTag({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: const TextStyle(color: Colors.white, fontSize: 12),
    ),
  );
}

class _ProfileStats extends StatelessWidget {
  const _ProfileStats({required this.values});
  final List<String> values;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) {
      const labels = [
        'Kursus diikuti',
        'Sedang dipelajari',
        'Selesai',
        'Progres rata-rata',
      ];
      const icons = [
        Icons.auto_stories_outlined,
        Icons.timelapse_rounded,
        Icons.check_circle_outline_rounded,
        Icons.trending_up_rounded,
      ];
      final columns = space.maxWidth >= 850 ? 4 : 2;
      final width = (space.maxWidth - (columns - 1) * 12) / columns;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          for (var i = 0; i < labels.length; i++)
            SizedBox(
              width: width,
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icons[i], color: StudentPalette.blue, size: 22),
                      const SizedBox(height: 14),
                      Text(
                        values[i],
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          color: StudentPalette.navy,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        labels[i],
                        style: const TextStyle(
                          color: StudentPalette.muted,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _MenuGroup extends StatelessWidget {
  const _MenuGroup({
    required this.title,
    required this.description,
    required this.children,
  });
  final String title;
  final String description;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              color: StudentPalette.navy,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            style: const TextStyle(
              color: StudentPalette.muted,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );
}

class _ProfileMenu extends StatelessWidget {
  const _ProfileMenu({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 6),
    leading: Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF0FF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: StudentPalette.blue, size: 22),
    ),
    title: Text(
      title,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(subtitle, style: const TextStyle(fontSize: 12, height: 1.4)),
    ),
    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
    onTap: onTap,
  );
}

class _HelpStep extends StatelessWidget {
  const _HelpStep({required this.title, required this.text});
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        Text(text, style: const TextStyle(height: 1.5)),
      ],
    ),
  );
}
