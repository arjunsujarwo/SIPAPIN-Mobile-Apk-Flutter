import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/branding/app_brand.dart';
import '../../../../core/widgets/student_learning_ui.dart';
import '../../../auth/domain/models/user_profile.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../courses/domain/models/course.dart';
import '../../../courses/presentation/providers/course_provider.dart';
import '../../../courses/presentation/screens/course_catalog_screen.dart';
import '../../../courses/presentation/screens/course_learning_screen.dart';
import '../../domain/models/student_learning_data.dart';
import '../providers/student_learning_provider.dart';
import '../../../users/presentation/screens/profile_screen.dart';
import '../../../users/presentation/screens/notification_settings_screen.dart';
import 'student_games_screen.dart';
import 'student_home_screen.dart';
import 'student_notifications_screen.dart';

class StudentNavigationShell extends StatefulWidget {
  const StudentNavigationShell({required this.profile, super.key});

  final UserProfile profile;

  @override
  State<StudentNavigationShell> createState() => _StudentNavigationShellState();
}

class _StudentNavigationShellState extends State<StudentNavigationShell> {
  static const _destinations = [
    _StudentDestination(
      label: 'Beranda',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home,
    ),
    _StudentDestination(
      label: 'Jelajah Ilmu',
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view,
    ),
    _StudentDestination(
      label: 'Kursus Saya',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book,
    ),
    _StudentDestination(
      label: 'Arena Game',
      icon: Icons.sports_esports_outlined,
      selectedIcon: Icons.sports_esports,
    ),
    _StudentDestination(
      label: 'Notifikasi',
      icon: Icons.notifications_none_outlined,
      selectedIcon: Icons.notifications,
    ),
    _StudentDestination(
      label: 'Profil',
      icon: Icons.person_outline,
      selectedIcon: Icons.person,
    ),
  ];

  int _selectedIndex = 0;
  static const _mobileDestinationIndices = [0, 1, 2, 3, 5];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<StudentLearningProvider>().loadDashboard();
      }
    });
  }

  void _selectDestination(int index) {
    setState(() => _selectedIndex = index);
  }

  Future<void> _openCourse(Course course) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CourseLearningScreen(course: course),
      ),
    );
    if (mounted) context.read<StudentLearningProvider>().loadDashboard();
  }

  void _openEnrolledCourse(StudentCourseEnrollment enrollment) {
    _openCourse(
      Course(
        id: enrollment.courseId,
        title: enrollment.courseTitle,
        slug: enrollment.courseId,
        status: 'published',
        categoryName: enrollment.categoryName,
        thumbnailUrl: enrollment.thumbnailUrl,
      ),
    );
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StudentLearningTheme(
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: Colors.white,
              foregroundColor: StudentPalette.navy,
              title: const Text('Notifikasi'),
            ),
            body: StudentNotificationsScreen(
              profile: context.read<AuthProvider?>()?.profile ?? widget.profile,
              onBrowseCourses: () {
                Navigator.of(context).pop();
                _selectDestination(1);
              },
              onSettings: _openNotificationSettings,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openNotificationSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => NotificationSettingsScreen(
          profile: context.read<AuthProvider?>()?.profile ?? widget.profile,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= 850;
    final profile = context.watch<AuthProvider?>()?.profile ?? widget.profile;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: StudentPalette.navy,
        title: Text(_destinations[_selectedIndex].label),
        leading: !isDesktop && _selectedIndex == 4
            ? BackButton(onPressed: () => _selectDestination(0))
            : !isDesktop
            ? Padding(
                padding: const EdgeInsets.all(8),
                child: Image.asset(
                  AppBrand.mascotAsset,
                  fit: BoxFit.contain,
                  semanticLabel: 'Logo burung hantu SIPAPIN',
                ),
              )
            : null,
        actions: [
          if (_selectedIndex != 4)
            IconButton(
              tooltip: 'Notifikasi',
              onPressed: isDesktop
                  ? () => _selectDestination(4)
                  : _openNotifications,
              icon: const Icon(Icons.notifications_none_outlined),
            ),
          if (isDesktop)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: _StudentHeaderAvatar(profile: profile),
            ),
        ],
      ),
      body: Row(
        children: [
          if (isDesktop) _buildSidebar(context),
          Expanded(
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                StudentHomeScreen(
                  profile: profile,
                  onBrowseCourses: () => _selectDestination(1),
                  onMyCourses: () => _selectDestination(2),
                  onProfile: () => _selectDestination(5),
                  onOpenCourse: _openEnrolledCourse,
                  onGames: () => _selectDestination(3),
                ),
                CourseCatalogScreen(
                  showAppBar: false,
                  onOpenCourse: _openCourse,
                ),
                StudentLearningTheme(
                  child: _MyCoursesPage(
                    onBrowseCourses: () => _selectDestination(1),
                    onOpenCourse: _openEnrolledCourse,
                  ),
                ),
                StudentGamesScreen(
                  onBrowseCourses: () => _selectDestination(1),
                ),
                StudentNotificationsScreen(
                  profile: profile,
                  onBrowseCourses: () => _selectDestination(1),
                  onSettings: _openNotificationSettings,
                ),
                ProfileScreen(profile: profile),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: isDesktop || _selectedIndex == 4
          ? null
          : NavigationBar(
              backgroundColor: Colors.white,
              indicatorColor: const Color(0xFFE5EDFF),
              selectedIndex: _mobileDestinationIndices.indexOf(_selectedIndex),
              onDestinationSelected: (index) =>
                  _selectDestination(_mobileDestinationIndices[index]),
              destinations: [
                for (final index in _mobileDestinationIndices)
                  NavigationDestination(
                    icon: Icon(
                      _destinations[index].icon,
                      color: StudentPalette.muted,
                    ),
                    selectedIcon: Icon(
                      _destinations[index].selectedIcon,
                      color: StudentPalette.blue,
                    ),
                    label: _destinations[index].label,
                  ),
              ],
            ),
    );
  }

  Widget _buildSidebar(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: 240,
      decoration: BoxDecoration(
        color: StudentPalette.navy,
        border: Border(
          right: BorderSide(color: theme.dividerColor.withValues(alpha: 0.2)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 16, 20),
            child: Row(
              children: [
                Image.asset(
                  AppBrand.mascotAsset,
                  width: 42,
                  height: 46,
                  fit: BoxFit.contain,
                  semanticLabel: 'Logo burung hantu SIPAPIN',
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    AppBrand.name,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (var index = 0; index < _destinations.length; index++)
                  _SidebarDestination(
                    destination: _destinations[index],
                    selected: index == _selectedIndex,
                    onTap: () => _selectDestination(index),
                  ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.auto_stories_outlined,
                            color: Colors.white,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Semangat Belajar!',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Setiap langkah kecil membawamu lebih dekat pada tujuan.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white70,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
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

class _MyCoursesPage extends StatefulWidget {
  const _MyCoursesPage({
    required this.onBrowseCourses,
    required this.onOpenCourse,
  });

  final VoidCallback onBrowseCourses;
  final ValueChanged<StudentCourseEnrollment> onOpenCourse;

  @override
  State<_MyCoursesPage> createState() => _MyCoursesPageState();
}

class _MyCoursesPageState extends State<_MyCoursesPage> {
  final _searchController = TextEditingController();
  String _query = '';
  String _filter = 'all';
  String _sort = 'recent';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<StudentCourseEnrollment> _visibleCourses(
    List<StudentCourseEnrollment> enrollments,
  ) {
    final query = _query.trim().toLowerCase();
    final filtered = enrollments.where((course) {
      final matchesQuery =
          query.isEmpty ||
          course.courseTitle.toLowerCase().contains(query) ||
          (course.categoryName ?? '').toLowerCase().contains(query);
      final matchesFilter =
          _filter == 'all' ||
          (_filter == 'completed' && course.progressPercent >= 100) ||
          (_filter == 'active' && course.progressPercent < 100);
      return matchesQuery && matchesFilter;
    }).toList();

    filtered.sort((a, b) {
      if (_sort == 'progress') {
        return b.progressPercent.compareTo(a.progressPercent);
      }
      final aDate = a.enrolledAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.enrolledAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });
    return filtered;
  }

  void _setFilter(String value) => setState(() => _filter = value);

  @override
  Widget build(BuildContext context) {
    final learning = context.watch<StudentLearningProvider>();
    final theme = Theme.of(context);
    final isLoadingOnly = learning.isLoading && learning.enrollments.isEmpty;
    final visibleCourses = _visibleCourses(learning.enrollments);
    final completedCount = learning.enrollments
        .where((course) => course.progressPercent >= 100)
        .length;

    return RefreshIndicator(
      onRefresh: learning.loadDashboard,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 620;
          final sidePadding = constraints.maxWidth > 1148
              ? (constraints.maxWidth - 1100) / 2
              : compact
              ? 16.0
              : 24.0;
          return ListView(
            key: const ValueKey('my-courses-list'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: sidePadding,
              vertical: compact ? 16 : 24,
            ),
            children: [
              _MyCoursesHero(
                compact: compact,
                courseCount: learning.enrollments.length,
                averageProgress: learning.averageProgressPercent,
                onBrowseCourses: widget.onBrowseCourses,
              ),
              const SizedBox(height: 18),
              if (!compact) ...[
                _MyCoursesStats(
                  total: learning.enrollments.length,
                  completed: completedCount,
                  averageProgress: learning.averageProgressPercent,
                  compact: compact,
                ),
                const SizedBox(height: 24),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Perjalanan belajarmu',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Pilih kursus untuk melanjutkan langkah berikutnya.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!compact)
                    Text(
                      '${learning.enrollments.length} kursus',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                key: const ValueKey('my-courses-search'),
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => FocusScope.of(context).unfocus(),
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  labelText: 'Cari kursus',
                  hintText: 'Cari kursus atau kategori...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pencarian',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final option in const [
                    ('all', 'Semua'),
                    ('active', 'Sedang berjalan'),
                    ('completed', 'Selesai'),
                  ])
                    ChoiceChip(
                      key: ValueKey('my-courses-filter-${option.$1}'),
                      label: Text(option.$2),
                      selected: _filter == option.$1,
                      onSelected: (_) => _setFilter(option.$1),
                    ),
                  SizedBox(
                    width: compact
                        ? constraints.maxWidth - sidePadding * 2
                        : 230,
                    child: DropdownButtonFormField<String>(
                      initialValue: _sort,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Urutkan kursus',
                        prefixIcon: Icon(Icons.sort_rounded),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'recent',
                          child: Text(
                            'Terbaru diikuti',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'progress',
                          child: Text(
                            'Progres tertinggi',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) setState(() => _sort = value);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (compact) ...[
                _MyCoursesStats(
                  total: learning.enrollments.length,
                  completed: completedCount,
                  averageProgress: learning.averageProgressPercent,
                  compact: compact,
                ),
                const SizedBox(height: 18),
              ],
              Text(
                '${visibleCourses.length} dari ${learning.enrollments.length} kursus',
                style: const TextStyle(
                  color: StudentPalette.muted,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 14),
              if (learning.isLoading && learning.enrollments.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(minHeight: 3),
                ),
              if (learning.errorMessage != null &&
                  learning.enrollments.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _InlineError(
                    message: learning.errorMessage!,
                    onRetry: learning.loadDashboard,
                  ),
                ),
              if (isLoadingOnly)
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (learning.errorMessage != null &&
                  learning.enrollments.isEmpty)
                _InlineError(
                  message: learning.errorMessage!,
                  onRetry: learning.loadDashboard,
                )
              else if (learning.enrollments.isEmpty)
                _EmptyCourses(onBrowseCourses: widget.onBrowseCourses)
              else if (visibleCourses.isEmpty)
                _NoMatchingCourses(
                  onReset: () {
                    _searchController.clear();
                    setState(() {
                      _query = '';
                      _filter = 'all';
                    });
                  },
                )
              else
                LayoutBuilder(
                  builder: (context, space) {
                    final columns = space.maxWidth >= 900
                        ? 3
                        : space.maxWidth >= 650
                        ? 2
                        : 1;
                    final width =
                        (space.maxWidth - (columns - 1) * 14) / columns;
                    return Wrap(
                      spacing: 14,
                      runSpacing: 14,
                      children: [
                        for (final enrollment in visibleCourses)
                          SizedBox(
                            width: width,
                            child: _EnrolledCourseCard(
                              enrollment: enrollment,
                              onOpen: () => widget.onOpenCourse(enrollment),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              if (learning.activities.isNotEmpty &&
                  learning.enrollments.isNotEmpty) ...[
                const SizedBox(height: 18),
                _RecentLearningActivity(activities: learning.activities),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _MyCoursesHero extends StatelessWidget {
  const _MyCoursesHero({
    required this.compact,
    required this.courseCount,
    required this.averageProgress,
    required this.onBrowseCourses,
  });
  final bool compact;
  final int courseCount;
  final int averageProgress;
  final VoidCallback onBrowseCourses;

  @override
  Widget build(BuildContext context) => StudentHeroBanner(
    eyebrow: 'SIPAPIN / KURSUS SAYA',
    title: courseCount == 0
        ? 'Siap memulai\npetualanganmu?'
        : 'Lanjutkan\nlangkah pintarmu.',
    description: courseCount == 0
        ? 'Temukan kelas pertama dan mulai membangun solusi digital.'
        : '$courseCount kursus diikuti. Progres rata-rata $averageProgress%.',
    mascot: StudentMascotPose.study,
    action: FilledButton.icon(
      onPressed: onBrowseCourses,
      icon: const Icon(Icons.explore_outlined, size: 18),
      label: Text(courseCount == 0 ? 'Jelajah Ilmu' : 'Tambah kursus'),
    ),
  );
}

class _MyCoursesStats extends StatelessWidget {
  const _MyCoursesStats({
    required this.total,
    required this.completed,
    required this.averageProgress,
    required this.compact,
  });

  final int total;
  final int completed;
  final int averageProgress;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 800 ? 4 : 2;
        final width = (constraints.maxWidth - (columns - 1) * 10) / columns;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _CourseStat(
              width: width,
              icon: Icons.menu_book_outlined,
              value: '$total',
              label: 'Kursus diikuti',
            ),
            _CourseStat(
              width: width,
              icon: Icons.pending_actions_outlined,
              value: '${total - completed}',
              label: 'Sedang berjalan',
            ),
            _CourseStat(
              width: width,
              icon: Icons.check_circle_outline,
              value: '$completed',
              label: 'Selesai',
            ),
            _CourseStat(
              width: width,
              icon: Icons.trending_up_rounded,
              value: '$averageProgress%',
              label: 'Rata-rata progres',
            ),
          ],
        );
      },
    );
  }
}

class _CourseStat extends StatelessWidget {
  const _CourseStat({
    required this.width,
    required this.icon,
    required this.value,
    required this.label,
  });
  final double width;
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    child: Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: StudentPalette.blue, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                      color: Color(0xFF152C62),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF62708A),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _EnrolledCourseCard extends StatefulWidget {
  const _EnrolledCourseCard({required this.enrollment, required this.onOpen});

  final StudentCourseEnrollment enrollment;
  final VoidCallback onOpen;

  @override
  State<_EnrolledCourseCard> createState() => _EnrolledCourseCardState();
}

class _EnrolledCourseCardState extends State<_EnrolledCourseCard> {
  Future<String?>? _thumbnailUrl;
  DateTime? _thumbnailRequestedAt;

  @override
  void initState() {
    super.initState();
    _loadThumbnail();
  }

  @override
  void didUpdateWidget(covariant _EnrolledCourseCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enrollment.thumbnailUrl != widget.enrollment.thumbnailUrl ||
        (_thumbnailRequestedAt != null &&
            DateTime.now().difference(_thumbnailRequestedAt!) >=
                const Duration(minutes: 45))) {
      _loadThumbnail();
    }
  }

  void _loadThumbnail() {
    final path = widget.enrollment.thumbnailUrl;
    _thumbnailRequestedAt = DateTime.now();
    _thumbnailUrl = path == null || path.trim().isEmpty
        ? null
        : context.read<CourseProvider>().getThumbnailUrl(path);
  }

  @override
  Widget build(BuildContext context) {
    final enrollment = widget.enrollment;
    final theme = Theme.of(context);
    final progress = (enrollment.progressPercent / 100).clamp(0.0, 1.0);
    final isComplete = enrollment.progressPercent >= 100;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 112,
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
                if (enrollment.categoryName?.isNotEmpty == true)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.category_outlined, size: 15),
                        label: Text(
                          enrollment.categoryName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      if (isComplete)
                        const Chip(
                          avatar: Icon(Icons.verified_rounded, size: 15),
                          label: Text('Selesai'),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                if (enrollment.categoryName?.isNotEmpty != true && isComplete)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Chip(
                      avatar: Icon(Icons.verified_rounded, size: 15),
                      label: Text('Selesai'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  enrollment.courseTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        label: 'Progres ${enrollment.courseTitle}',
                        value: '${enrollment.progressPercent}%',
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 9,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${enrollment.progressPercent}%',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  isComplete
                      ? 'Semua materi selesai. Kamu bisa meninjau ulang kapan saja.'
                      : enrollment.progressPercent == 0
                      ? 'Belum dimulai — siapkan langkah pertamamu.'
                      : 'Lanjutkan dari materi terakhir yang kamu buka.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    key: ValueKey('open-course-${enrollment.courseId}'),
                    onPressed: widget.onOpen,
                    icon: Icon(
                      isComplete
                          ? Icons.replay_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    label: Text(
                      isComplete ? 'Tinjau ulang' : 'Lanjutkan belajar',
                    ),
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

class _EmptyCourses extends StatelessWidget {
  const _EmptyCourses({required this.onBrowseCourses});

  final VoidCallback onBrowseCourses;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            const SizedBox(
              height: 135,
              child: StudentMascot(pose: StudentMascotPose.study, size: 135),
            ),
            const SizedBox(height: 8),
            const Text(
              'Belum ada kursus yang diikuti',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            const Text(
              'Pilih kursus di Jelajah Ilmu dan biarkan SIPAPIN menemani langkah pertamamu.',
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.5),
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
    );
  }
}

class _NoMatchingCourses extends StatelessWidget {
  const _NoMatchingCourses({required this.onReset});

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(
            Icons.filter_alt_off_outlined,
            size: 42,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 12),
          const Text(
            'Belum ada kursus yang cocok',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Coba kata kunci atau filter lain untuk menemukan kursusmu.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: onReset,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reset pencarian'),
          ),
        ],
      ),
    ),
  );
}

class _RecentLearningActivity extends StatelessWidget {
  const _RecentLearningActivity({required this.activities});

  final List<StudentLearningActivity> activities;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, color: Color(0xFFB47600)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Jejak belajar terbaru',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final activity in activities.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 3),
                    child: Icon(
                      Icons.check_circle_outline,
                      size: 17,
                      color: StudentPalette.blue,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      activity.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, height: 1.4),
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

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.error_outline),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
            IconButton(
              tooltip: 'Coba lagi',
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarDestination extends StatelessWidget {
  const _SidebarDestination({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final _StudentDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          selected: selected,
          selectedTileColor: const Color(0xFF2563EB),
          selectedColor: Colors.white,
          iconColor: Colors.white70,
          textColor: Colors.white70,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          leading: Icon(selected ? destination.selectedIcon : destination.icon),
          title: Text(destination.label),
          onTap: onTap,
        ),
      ),
    );
  }
}

class _StudentDestination {
  const _StudentDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

String _initials(String name) {
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty);
  return words.take(2).map((word) => word[0].toUpperCase()).join();
}

class _StudentHeaderAvatar extends StatelessWidget {
  const _StudentHeaderAvatar({required this.profile});

  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    final avatarUrl = profile.avatarUrl?.trim();
    final fallback = CircleAvatar(
      radius: 16,
      backgroundColor: const Color(0xFFE5EDFF),
      child: Text(
        _initials(profile.fullName),
        style: const TextStyle(
          color: StudentPalette.navy,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

    return Semantics(
      label: 'Foto profil ${profile.fullName}',
      child: avatarUrl == null || avatarUrl.isEmpty
          ? fallback
          : ClipOval(
              child: Image.network(
                avatarUrl,
                width: 32,
                height: 32,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              ),
            ),
    );
  }
}
