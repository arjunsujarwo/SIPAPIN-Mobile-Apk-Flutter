import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../../../auth/domain/models/user_profile.dart';
import '../../../users/presentation/screens/notification_settings_screen.dart';
import '../../data/repositories/notification_inbox_preferences.dart';
import '../../domain/models/student_learning_data.dart';
import '../providers/student_learning_provider.dart';

class StudentNotificationsScreen extends StatefulWidget {
  const StudentNotificationsScreen({
    required this.profile,
    this.onBrowseCourses,
    this.onSettings,
    super.key,
  });

  final UserProfile profile;
  final VoidCallback? onBrowseCourses;
  final Future<void> Function()? onSettings;

  @override
  State<StudentNotificationsScreen> createState() =>
      _StudentNotificationsScreenState();
}

class _StudentNotificationsScreenState
    extends State<StudentNotificationsScreen> {
  NotificationInboxPreferences? _preferences;
  NotificationInboxSettings _settings = const NotificationInboxSettings();
  NotificationInboxReadState _readState = NotificationInboxReadState();
  bool _loadingPreferences = true;
  bool _saving = false;
  bool _onlyUnread = false;
  bool _reloadAfterSave = false;
  String? _preferenceError;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    NotificationInboxPreferences.changes.addListener(_preferencesChanged);
    _loadPreferences();
  }

  @override
  void didUpdateWidget(covariant StudentNotificationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile.id != widget.profile.id ||
        oldWidget.profile.nim != widget.profile.nim) {
      _settings = const NotificationInboxSettings();
      _readState = NotificationInboxReadState();
      _onlyUnread = false;
      _saving = false;
      _reloadAfterSave = false;
      _loadPreferences();
    }
  }

  @override
  void dispose() {
    _generation++;
    NotificationInboxPreferences.changes.removeListener(_preferencesChanged);
    super.dispose();
  }

  void _preferencesChanged() {
    final change = NotificationInboxPreferences.changes.value;
    if (change?.scope == _preferences?.scope) _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    if (_saving) {
      _reloadAfterSave = true;
      return;
    }
    final generation = ++_generation;
    setState(() {
      _loadingPreferences = true;
      _preferenceError = null;
    });
    try {
      final preferences = NotificationInboxPreferences(widget.profile);
      final settings = await preferences.loadSettings();
      final readState = await preferences.loadReadState();
      if (!mounted || generation != _generation) return;
      setState(() {
        _preferences = preferences;
        _settings = settings;
        _readState = readState;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _preferenceError =
            'Status baca dan pengaturan belum dapat dimuat. Coba lagi untuk mengelola notifikasi.';
      });
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loadingPreferences = false);
      }
    }
  }

  Future<void> _refresh() async {
    await Future.wait([
      context.read<StudentLearningProvider>().loadDashboard(),
      _loadPreferences(),
    ]);
  }

  Future<void> _openSettings() async {
    if (widget.onSettings != null) {
      await widget.onSettings!();
    } else {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => NotificationSettingsScreen(profile: widget.profile),
        ),
      );
    }
    if (mounted) await _loadPreferences();
  }

  bool get _canSave =>
      !_saving && !_loadingPreferences && _preferenceError == null;

  Future<bool> _saveReadState(NotificationInboxReadState next) async {
    final preferences = _preferences;
    if (!_canSave || preferences == null) return false;
    final generation = _generation;
    setState(() => _saving = true);
    try {
      await preferences.saveReadState(next);
      if (!mounted || generation != _generation) return false;
      setState(() => _readState = next);
      return true;
    } catch (_) {
      if (mounted && generation == _generation) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Perubahan belum tersimpan. Silakan coba lagi.'),
          ),
        );
      }
      return false;
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _saving = false);
        if (_reloadAfterSave) {
          _reloadAfterSave = false;
          await _loadPreferences();
        }
      }
    }
  }

  Future<void> _toggleRead(String id) async {
    final read = {..._readState.readIds};
    if (!read.remove(id)) read.add(id);
    await _saveReadState(
      NotificationInboxReadState(
        readIds: read,
        hiddenIds: _readState.hiddenIds,
      ),
    );
  }

  Future<void> _markAllRead(List<StudentLearningActivity> activities) async {
    await _saveReadState(
      NotificationInboxReadState(
        readIds: {
          ..._readState.readIds,
          ...activities.map(notificationActivityId),
        },
        hiddenIds: _readState.hiddenIds,
      ),
    );
  }

  Future<void> _hide(Set<String> ids) async {
    final scope = _preferences?.scope;
    final saved = await _saveReadState(
      NotificationInboxReadState(
        readIds: _readState.readIds,
        hiddenIds: {..._readState.hiddenIds, ...ids},
      ),
    );
    if (!mounted || !saved) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Notifikasi dihapus dari daftar perangkat ini.'),
        action: SnackBarAction(
          label: 'Urungkan',
          onPressed: () {
            if (scope != _preferences?.scope) return;
            _saveReadState(
              NotificationInboxReadState(
                readIds: _readState.readIds,
                hiddenIds: _readState.hiddenIds.difference(ids),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmClear(List<StudentLearningActivity> activities) async {
    final scope = _preferences?.scope;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus semua notifikasi?'),
        content: const Text(
          'Notifikasi dihapus dari daftar perangkat ini. Aktivitas dan progres belajarmu tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus semua'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || scope != _preferences?.scope) return;
    await _hide(activities.map(notificationActivityId).toSet());
  }

  @override
  Widget build(BuildContext context) {
    final learning = context.watch<StudentLearningProvider>();
    final uniqueActivities = <String, StudentLearningActivity>{};
    for (final activity in learning.activities) {
      uniqueActivities.putIfAbsent(
        notificationActivityId(activity),
        () => activity,
      );
    }
    final allActivities = uniqueActivities.values.toList()
      ..sort((a, b) {
        if (a.createdAt == null) return b.createdAt == null ? 0 : 1;
        if (b.createdAt == null) return -1;
        return b.createdAt!.compareTo(a.createdAt!);
      });
    final allowed = allActivities.where(_settings.allows).toList();
    final visible = allowed
        .where(
          (activity) =>
              !_readState.hiddenIds.contains(notificationActivityId(activity)),
        )
        .toList();
    final unread = visible
        .where(
          (activity) =>
              !_readState.readIds.contains(notificationActivityId(activity)),
        )
        .toList();
    final filtered = _onlyUnread ? unread : visible;
    final loading =
        _loadingPreferences || (learning.isLoading && allActivities.isEmpty);

    return StudentLearningTheme(
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          key: const ValueKey('student-notifications-list'),
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _InboxHeader(
                      unreadCount: unread.length,
                      totalCount: visible.length,
                      isLoading: _loadingPreferences,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.end,
                      children: [
                        OutlinedButton.icon(
                          onPressed: learning.isLoading ? null : _refresh,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Perbarui'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _openSettings,
                          icon: const Icon(Icons.tune_rounded),
                          label: const Text('Pengaturan notifikasi'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          key: const ValueKey('notifications-filter-all'),
                          label: const Text('Semua'),
                          selected: !_onlyUnread,
                          onSelected: (_) =>
                              setState(() => _onlyUnread = false),
                        ),
                        ChoiceChip(
                          key: const ValueKey('notifications-filter-unread'),
                          label: const Text('Belum dibaca'),
                          selected: _onlyUnread,
                          onSelected: (_) => setState(() => _onlyUnread = true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        TextButton.icon(
                          key: const ValueKey('notifications-mark-all'),
                          onPressed: _canSave && unread.isNotEmpty
                              ? () => _markAllRead(visible)
                              : null,
                          icon: const Icon(Icons.done_all_rounded),
                          label: const Text('Tandai semua dibaca'),
                        ),
                        TextButton.icon(
                          key: const ValueKey('notifications-clear-all'),
                          onPressed: _canSave && visible.isNotEmpty
                              ? () => _confirmClear(visible)
                              : null,
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: const Text('Hapus semua'),
                        ),
                      ],
                    ),
                    if (loading || learning.isLoading || _saving) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(
                        semanticsLabel: 'Memuat notifikasi',
                      ),
                    ],
                    if (_preferenceError != null) ...[
                      const SizedBox(height: 14),
                      _InboxError(
                        message: _preferenceError!,
                        onRetry: _loadPreferences,
                      ),
                    ],
                    if (learning.errorMessage != null) ...[
                      const SizedBox(height: 14),
                      _InboxError(
                        message:
                            'Notifikasi terbaru belum dapat dimuat. ${learning.errorMessage}',
                        onRetry: _refresh,
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (!loading && filtered.isEmpty)
                      _emptyState(
                        learning: learning,
                        allActivities: allActivities,
                        allowed: allowed,
                        visible: visible,
                      )
                    else ...[
                      for (final activity in filtered) ...[
                        _ActivityNotificationCard(
                          activity: activity,
                          isRead: _readState.readIds.contains(
                            notificationActivityId(activity),
                          ),
                          enabled: _canSave,
                          onToggleRead: () =>
                              _toggleRead(notificationActivityId(activity)),
                          onDelete: () =>
                              _hide({notificationActivityId(activity)}),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                    const SizedBox(height: 12),
                    const Text(
                      'Kabar berasal dari aktivitas belajarmu. Status baca dan pengaturan disimpan untuk akun ini di perangkat ini.',
                      style: TextStyle(
                        color: StudentPalette.muted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState({
    required StudentLearningProvider learning,
    required List<StudentLearningActivity> allActivities,
    required List<StudentLearningActivity> allowed,
    required List<StudentLearningActivity> visible,
  }) {
    if (learning.errorMessage != null && allActivities.isEmpty) {
      return const _InboxEmpty(
        icon: Icons.wifi_off_rounded,
        title: 'Notifikasi belum bisa dimuat',
        description: 'Periksa koneksi lalu gunakan Coba lagi di atas.',
      );
    }
    if (!_settings.courseActivity && !_settings.learningProgress) {
      return _InboxEmpty(
        icon: Icons.notifications_paused_outlined,
        title: 'Notifikasi sedang dijeda',
        description:
            'Aktifkan kategori yang ingin kamu lihat di pengaturan notifikasi.',
        action: TextButton(
          onPressed: _openSettings,
          child: const Text('Buka pengaturan'),
        ),
      );
    }
    if (allActivities.isNotEmpty && allowed.isEmpty) {
      return _InboxEmpty(
        icon: Icons.filter_alt_outlined,
        title: 'Belum ada kabar di kategori aktif',
        description:
            'Kategori lain sedang disembunyikan oleh pengaturan notifikasi.',
        action: TextButton(
          onPressed: _openSettings,
          child: const Text('Buka pengaturan'),
        ),
      );
    }
    if (_onlyUnread && visible.isNotEmpty) {
      return _InboxEmpty(
        icon: Icons.mark_email_read_outlined,
        title: 'Semua sudah dibaca',
        description: 'Kamu sudah mengikuti seluruh kabar belajarmu.',
        action: TextButton(
          onPressed: () => setState(() => _onlyUnread = false),
          child: const Text('Lihat semua notifikasi'),
        ),
      );
    }
    if (allowed.isNotEmpty && visible.isEmpty) {
      return _InboxEmpty(
        icon: Icons.inbox_outlined,
        title: 'Daftar notifikasi sudah bersih',
        description: 'Aktivitas dan progres belajarmu tetap tersimpan.',
        action: TextButton(
          onPressed: _canSave
              ? () => _saveReadState(
                  NotificationInboxReadState(readIds: _readState.readIds),
                )
              : null,
          child: const Text('Tampilkan kembali notifikasi'),
        ),
      );
    }
    return _InboxEmpty(
      icon: Icons.notifications_none_rounded,
      title: 'Belum ada notifikasi',
      description:
          'Aktivitas kursus dan progres belajarmu akan muncul di sini setelah kamu mulai belajar.',
      action: widget.onBrowseCourses == null
          ? null
          : FilledButton.icon(
              onPressed: widget.onBrowseCourses,
              icon: const Icon(Icons.explore_outlined),
              label: const Text('Jelajah Ilmu'),
            ),
    );
  }
}

class _InboxHeader extends StatelessWidget {
  const _InboxHeader({
    required this.unreadCount,
    required this.totalCount,
    required this.isLoading,
  });
  final int unreadCount;
  final int totalCount;
  final bool isLoading;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [StudentPalette.navy, StudentPalette.blue],
      ),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'KABAR BELAJARMU',
                style: TextStyle(
                  color: StudentPalette.gold,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Notifikasi',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isLoading
                    ? 'Memuat status baca...'
                    : '$unreadCount belum dibaca dari $totalCount notifikasi',
                key: const ValueKey('notifications-unread-count'),
                style: const TextStyle(
                  color: Color(0xFFDCE6FF),
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const StudentMascot(pose: StudentMascotPose.study, size: 80),
      ],
    ),
  );
}

class _ActivityNotificationCard extends StatelessWidget {
  const _ActivityNotificationCard({
    required this.activity,
    required this.isRead,
    required this.enabled,
    required this.onToggleRead,
    required this.onDelete,
  });
  final StudentLearningActivity activity;
  final bool isRead;
  final bool enabled;
  final VoidCallback onToggleRead;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final progress = activity.activityType == 'course_progress';
    final id = notificationActivityId(activity);
    return Card(
      key: ValueKey('notification-card-$id'),
      margin: EdgeInsets.zero,
      color: isRead ? Colors.white : const Color(0xFFF0F4FF),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(0xFFE1E9FF),
                  child: Icon(
                    progress
                        ? Icons.trending_up_rounded
                        : Icons.auto_stories_outlined,
                    color: StudentPalette.blue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        progress ? 'Progres belajar' : 'Aktivitas kursus',
                        style: const TextStyle(
                          fontSize: 12,
                          color: StudentPalette.blue,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        activity.title.trim().isEmpty
                            ? 'Aktivitas belajar diperbarui'
                            : activity.title,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.4,
                          fontWeight: isRead
                              ? FontWeight.w600
                              : FontWeight.w800,
                        ),
                      ),
                      if (activity.courseTitle?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: 6),
                        Text(
                          activity.courseTitle!,
                          style: const TextStyle(
                            color: StudentPalette.muted,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Text(
                        _notificationDate(activity.createdAt),
                        style: const TextStyle(
                          color: StudentPalette.muted,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isRead) ...[
                  const SizedBox(width: 8),
                  Semantics(
                    label: 'Belum dibaca',
                    child: const Icon(
                      Icons.circle,
                      color: StudentPalette.blue,
                      size: 9,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  key: ValueKey('notification-read-$id'),
                  onPressed: enabled ? onToggleRead : null,
                  icon: Icon(
                    isRead
                        ? Icons.mark_email_unread_outlined
                        : Icons.done_rounded,
                  ),
                  label: Text(isRead ? 'Tandai belum dibaca' : 'Tandai dibaca'),
                ),
                IconButton(
                  key: ValueKey('notification-delete-$id'),
                  tooltip: 'Hapus notifikasi',
                  onPressed: enabled ? onDelete : null,
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InboxEmpty extends StatelessWidget {
  const _InboxEmpty({
    required this.icon,
    required this.title,
    required this.description,
    this.action,
  });
  final IconData icon;
  final String title;
  final String description;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(icon, size: 40, color: StudentPalette.blue),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(color: StudentPalette.muted, height: 1.5),
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    ),
  );
}

class _InboxError extends StatelessWidget {
  const _InboxError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: const TextStyle(color: StudentPalette.ink, height: 1.5),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );
}

String _notificationDate(DateTime? date) {
  if (date == null) return 'Waktu aktivitas tidak tersedia';
  final local = date.toLocal();
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${local.day} ${months[local.month - 1]} ${local.year}, $hour.$minute';
}
