import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../../../auth/domain/models/user_profile.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../dashboard/data/repositories/notification_inbox_preferences.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({this.profile, super.key});

  final UserProfile? profile;

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  NotificationInboxPreferences? _preferences;
  UserProfile? _profile;
  bool _initialized = false;
  bool _loading = true;
  bool _saving = false;
  bool _courseActivity = true;
  bool _learningProgress = true;
  String? _error;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _profile = widget.profile ?? context.read<AuthProvider?>()?.profile;
    _loadSettings();
  }

  @override
  void didUpdateWidget(covariant NotificationSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile?.id != widget.profile?.id ||
        oldWidget.profile?.nim != widget.profile?.nim) {
      _profile = widget.profile ?? context.read<AuthProvider?>()?.profile;
      _loadSettings();
    }
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _saving = false;
      _error = null;
    });
    try {
      final profile = _profile;
      if (profile == null) throw StateError('Identitas akun belum tersedia.');
      final preferences = NotificationInboxPreferences(profile);
      final settings = await preferences.loadSettings();
      if (!mounted || generation != _generation) return;
      setState(() {
        _preferences = preferences;
        _courseActivity = settings.courseActivity;
        _learningProgress = settings.learningProgress;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = _profile == null
            ? 'Identitas akun belum tersedia. Buka pengaturan melalui profil setelah masuk.'
            : 'Pengaturan belum dapat dimuat dari perangkat ini. Silakan coba lagi.';
      });
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _saveSettings() async {
    final preferences = _preferences;
    if (preferences == null || _loading || _saving || _error != null) return;
    final generation = _generation;
    setState(() => _saving = true);
    try {
      await preferences.saveSettings(
        NotificationInboxSettings(
          courseActivity: _courseActivity,
          learningProgress: _learningProgress,
        ),
      );
      if (!mounted || generation != _generation) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengaturan notifikasi disimpan.')),
      );
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    } catch (_) {
      if (mounted && generation == _generation) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pengaturan belum tersimpan. Silakan coba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = !_loading && !_saving && _error == null;
    return StudentLearningTheme(
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: StudentPalette.navy,
          title: const Text(
            'Pengaturan notifikasi',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        body: ListView(
          key: const ValueKey('notification-settings-list'),
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [StudentPalette.navy, StudentPalette.blue],
                        ),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Atur kabar belajarmu',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'Pilih aktivitas yang ingin kamu lihat di kotak masuk notifikasi.',
                                  style: TextStyle(
                                    color: Color(0xFFDCE6FF),
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const StudentMascot(
                            pose: StudentMascotPose.welcome,
                            size: 72,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (_loading || _saving) ...[
                      const LinearProgressIndicator(
                        semanticsLabel: 'Memuat pengaturan notifikasi',
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_error != null) ...[
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _error!,
                                style: const TextStyle(height: 1.5),
                              ),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: _loadSettings,
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Coba lagi'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Card(
                      margin: EdgeInsets.zero,
                      child: Column(
                        children: [
                          SwitchListTile.adaptive(
                            key: const ValueKey(
                              'notification-settings-course-activity',
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            title: const Text(
                              'Aktivitas kursus',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: const Text(
                              'Kabar saat kamu mulai mengikuti kursus.',
                              style: TextStyle(height: 1.5),
                            ),
                            value: _courseActivity,
                            onChanged: enabled
                                ? (value) =>
                                      setState(() => _courseActivity = value)
                                : null,
                          ),
                          const Divider(height: 1, indent: 18, endIndent: 18),
                          SwitchListTile.adaptive(
                            key: const ValueKey(
                              'notification-settings-learning-progress',
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            title: const Text(
                              'Progres belajar',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            subtitle: const Text(
                              'Kabar penyelesaian materi dan tantangan belajarmu.',
                              style: TextStyle(height: 1.5),
                            ),
                            value: _learningProgress,
                            onChanged: enabled
                                ? (value) =>
                                      setState(() => _learningProgress = value)
                                : null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Pilihan ini berlaku untuk akunmu di perangkat ini. Riwayat aktivitas dan progres belajarmu tetap tersimpan.',
                      style: TextStyle(
                        color: StudentPalette.muted,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      key: const ValueKey('notification-settings-save'),
                      onPressed: enabled ? _saveSettings : null,
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        _saving ? 'Menyimpan...' : 'Simpan pengaturan',
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
