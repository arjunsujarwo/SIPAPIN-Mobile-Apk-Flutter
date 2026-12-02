import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../../../auth/domain/models/user_profile.dart';
import '../../../courses/presentation/providers/course_provider.dart';
import '../../domain/models/student_learning_data.dart';
import '../providers/student_learning_provider.dart';

class StudentHomeScreen extends StatelessWidget {
  const StudentHomeScreen({
    super.key,
    required this.profile,
    required this.onBrowseCourses,
    required this.onMyCourses,
    required this.onProfile,
    this.onOpenCourse,
    this.onGames,
  });
  final UserProfile profile;
  final VoidCallback onBrowseCourses;
  final VoidCallback onMyCourses;
  final VoidCallback onProfile;
  final ValueChanged<StudentCourseEnrollment>? onOpenCourse;
  final VoidCallback? onGames;

  void _open(StudentCourseEnrollment course) {
    if (onOpenCourse != null) {
      onOpenCourse!(course);
    } else {
      onMyCourses();
    }
  }

  @override
  Widget build(BuildContext context) {
    final learning = context.watch<StudentLearningProvider>();
    final courses = [...learning.enrollments]
      ..sort((a, b) {
        final done = (a.progressPercent >= 100 ? 1 : 0).compareTo(
          b.progressPercent >= 100 ? 1 : 0,
        );
        return done != 0
            ? done
            : (b.enrolledAt ?? DateTime(1970)).compareTo(
                a.enrolledAt ?? DateTime(1970),
              );
      });
    final completed = courses.where((e) => e.progressPercent >= 100).length;
    final firstName = profile.fullName.trim().split(RegExp(r'\s+')).first;
    final nextCourse = courses
        .where((e) => e.progressPercent < 100)
        .firstOrNull;
    return StudentLearningTheme(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return RefreshIndicator(
            onRefresh: learning.loadDashboard,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.all(constraints.maxWidth < 620 ? 16 : 24),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Halo, ${firstName.isEmpty ? 'teman belajar' : firstName}!',
                                    style: const TextStyle(
                                      fontSize: 25,
                                      fontWeight: FontWeight.w800,
                                      color: StudentPalette.navy,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  const Text(
                                    'Senang melihatmu kembali. Yuk, belajar sesuatu hari ini!',
                                    style: TextStyle(
                                      color: StudentPalette.muted,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (MediaQuery.sizeOf(context).width >= 850)
                              IconButton.outlined(
                                tooltip: 'Perbarui beranda',
                                onPressed: learning.isLoading
                                    ? null
                                    : learning.loadDashboard,
                                icon: const Icon(Icons.refresh_rounded),
                              ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        StudentHeroBanner(
                          eyebrow: 'SATU LANGKAH, MAKIN PINTAR',
                          title:
                              'Petualangan hebat\ndimulai dari rasa ingin tahu.',
                          description: nextCourse == null
                              ? 'Temukan ilmu baru, pelajari dengan caramu, dan asah kemampuanmu bersama SIPAPIN.'
                              : 'Sedikit demi sedikit, kamu makin menguasai ${nextCourse.courseTitle}. Siap melanjutkan?',
                          mascot: StudentMascotPose.welcome,
                          action: FilledButton.icon(
                            onPressed: nextCourse == null
                                ? onBrowseCourses
                                : () => _open(nextCourse),
                            icon: Icon(
                              nextCourse == null
                                  ? Icons.explore_outlined
                                  : Icons.play_arrow_rounded,
                            ),
                            label: Text(
                              nextCourse == null
                                  ? 'Mulai jelajah ilmu'
                                  : 'Lanjutkan belajar',
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        _ResponsiveCards(
                          minWidth: 210,
                          children: [
                            _Stat(
                              icon: Icons.auto_stories_rounded,
                              label: 'Kursus diikuti',
                              value: '${courses.length}',
                              color: StudentPalette.blue,
                            ),
                            _Stat(
                              icon: Icons.verified_rounded,
                              label: 'Kursus selesai',
                              value: '$completed',
                              color: const Color(0xFF0D9488),
                            ),
                            _Stat(
                              icon: Icons.trending_up_rounded,
                              label: 'Progres rata-rata',
                              value: '${learning.averageProgressPercent}%',
                              color: const Color(0xFF995E00),
                            ),
                          ],
                        ),
                        if (learning.isLoading) ...[
                          const SizedBox(height: 16),
                          const LinearProgressIndicator(
                            minHeight: 3,
                            semanticsLabel: 'Memuat aktivitas belajar',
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
                                  const Icon(
                                    Icons.wifi_off_rounded,
                                    color: StudentPalette.muted,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(child: Text(learning.errorMessage!)),
                                  TextButton(
                                    onPressed: learning.isLoading
                                        ? null
                                        : learning.loadDashboard,
                                    child: const Text('Coba lagi'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 28),
                        _SectionHeading(
                          title: 'Lanjutkan perjalananmu',
                          subtitle:
                              'Langkah kecil hari ini, kemampuan baru esok hari.',
                          action: 'Lihat semua',
                          onAction: onMyCourses,
                        ),
                        const SizedBox(height: 14),
                        if (courses.isEmpty &&
                            !learning.isLoading &&
                            learning.errorMessage == null)
                          Card(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.auto_stories_outlined,
                                    size: 36,
                                    color: StudentPalette.blue,
                                  ),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Belum ada kursus yang diikuti',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  const Text(
                                    'Pilih topik yang kamu suka dan mulai petualangan pertamamu.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: StudentPalette.muted,
                                      height: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  FilledButton.icon(
                                    onPressed: onBrowseCourses,
                                    icon: const Icon(Icons.explore_outlined),
                                    label: const Text('Jelajah Ilmu'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (courses.isNotEmpty)
                          _ResponsiveCards(
                            minWidth: 260,
                            children: [
                              for (final course in courses.take(3))
                                _HomeCourseCard(
                                  enrollment: course,
                                  onOpen: () => _open(course),
                                ),
                            ],
                          ),
                        const SizedBox(height: 28),
                        const _SectionHeading(
                          title: 'Mau belajar dengan cara apa?',
                          subtitle: 'Pilih ruang belajar yang cocok untukmu.',
                        ),
                        const SizedBox(height: 14),
                        _ResponsiveCards(
                          minWidth: 240,
                          children: [
                            _QuickLink(
                              icon: Icons.explore_rounded,
                              color: StudentPalette.blue,
                              title: 'Jelajah Ilmu',
                              text: 'Temukan topik dan kelas favoritmu.',
                              onTap: onBrowseCourses,
                            ),
                            _QuickLink(
                              icon: Icons.menu_book_rounded,
                              color: const Color(0xFF0D9488),
                              title: 'Kursus Saya',
                              text: 'Lihat progres dan lanjutkan materi.',
                              onTap: onMyCourses,
                            ),
                            _QuickLink(
                              icon: onGames == null
                                  ? Icons.person_rounded
                                  : Icons.sports_esports_rounded,
                              color: const Color(0xFF9333EA),
                              title: onGames == null ? 'Profil' : 'Arena Game',
                              text: onGames == null
                                  ? 'Kelola informasi akun belajarmu.'
                                  : 'Asah kemampuan lewat permainan.',
                              onTap: onGames ?? onProfile,
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        _SectionHeading(
                          title: 'Jejak belajarmu',
                          subtitle: 'Setiap kemajuan layak dirayakan.',
                          action: 'Perbarui',
                          onAction: learning.isLoading
                              ? null
                              : learning.loadDashboard,
                        ),
                        const SizedBox(height: 14),
                        if (learning.activities.isEmpty)
                          const Card(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.history_rounded,
                                    color: StudentPalette.muted,
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Aktivitas belajar akan tercatat di sini.',
                                      style: TextStyle(
                                        color: StudentPalette.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          Card(
                            margin: EdgeInsets.zero,
                            child: Column(
                              children: [
                                for (final activity in learning.activities.take(
                                  4,
                                ))
                                  ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 6,
                                    ),
                                    leading: const CircleAvatar(
                                      backgroundColor: Color(0xFFEAF0FF),
                                      child: Icon(
                                        Icons.check_rounded,
                                        color: StudentPalette.blue,
                                      ),
                                    ),
                                    title: Text(
                                      activity.title,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      _activityDate(activity.createdAt),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: StudentPalette.muted,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ResponsiveCards extends StatelessWidget {
  const _ResponsiveCards({required this.minWidth, required this.children});
  final double minWidth;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, space) {
      final columns = ((space.maxWidth + 14) / (minWidth + 14)).floor().clamp(
        1,
        3,
      );
      final width = (space.maxWidth - (columns - 1) * 14) / columns;
      return Wrap(
        spacing: 14,
        runSpacing: 14,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: StudentPalette.navy,
                  ),
                ),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: StudentPalette.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.subtitle,
    this.action,
    this.onAction,
  });
  final String title;
  final String subtitle;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: StudentPalette.navy,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: StudentPalette.muted,
              ),
            ),
          ],
        ),
      ),
      if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
    ],
  );
}

class _HomeCourseCard extends StatefulWidget {
  const _HomeCourseCard({required this.enrollment, required this.onOpen});
  final StudentCourseEnrollment enrollment;
  final VoidCallback onOpen;

  @override
  State<_HomeCourseCard> createState() => _HomeCourseCardState();
}

class _HomeCourseCardState extends State<_HomeCourseCard> {
  Future<String?>? _thumbnailUrl;
  DateTime? _thumbnailRequestedAt;

  @override
  void initState() {
    super.initState();
    _loadThumbnail();
  }

  @override
  void didUpdateWidget(covariant _HomeCourseCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enrollment.thumbnailUrl != widget.enrollment.thumbnailUrl ||
        (_thumbnailRequestedAt != null &&
            DateTime.now().difference(_thumbnailRequestedAt!) >=
                const Duration(minutes: 45))) {
      _loadThumbnail();
    }
  }

  void _loadThumbnail() {
    final path = widget.enrollment.thumbnailUrl?.trim();
    _thumbnailRequestedAt = DateTime.now();
    if (path == null || path.isEmpty) {
      _thumbnailUrl = null;
      return;
    }

    final uri = Uri.tryParse(path);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      _thumbnailUrl = Future.value(path);
      return;
    }

    _thumbnailUrl = context.read<CourseProvider?>()?.getThumbnailUrl(path);
  }

  @override
  Widget build(BuildContext context) {
    final enrollment = widget.enrollment;
    final done = enrollment.progressPercent >= 100;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 120,
            child: FutureBuilder<String?>(
              future: _thumbnailUrl,
              builder: (context, snapshot) => StudentCourseVisual(
                title: enrollment.courseTitle,
                categoryName: enrollment.categoryName,
                thumbnailUrl: snapshot.data,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  enrollment.categoryName ?? 'Kursus pilihan',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: StudentPalette.blue,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  enrollment.courseTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        done ? 'Selesai dipelajari' : 'Progres belajarmu',
                        style: const TextStyle(
                          fontSize: 12,
                          color: StudentPalette.muted,
                        ),
                      ),
                    ),
                    Text(
                      '${enrollment.progressPercent}%',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (enrollment.progressPercent / 100).clamp(0.0, 1.0),
                  minHeight: 7,
                  semanticsLabel: 'Progres ${enrollment.courseTitle}',
                  semanticsValue: '${enrollment.progressPercent}%',
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    key: ValueKey('home-open-course-${enrollment.courseId}'),
                    onPressed: widget.onOpen,
                    icon: Icon(
                      done ? Icons.replay_rounded : Icons.play_arrow_rounded,
                    ),
                    label: Text(done ? 'Tinjau ulang' : 'Lanjutkan belajar'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickLink extends StatelessWidget {
  const _QuickLink({
    required this.icon,
    required this.color,
    required this.title,
    required this.text,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final String title;
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    text,
                    style: const TextStyle(
                      fontSize: 12,
                      color: StudentPalette.muted,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: StudentPalette.muted,
            ),
          ],
        ),
      ),
    ),
  );
}

String _activityDate(DateTime? date) {
  if (date == null) return 'Tanggal tidak tersedia';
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
  return '${local.day} ${months[local.month - 1]} ${local.year}';
}
