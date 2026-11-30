import '../../../../core/errors/user_error_message.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/branding/app_brand.dart';
import '../../../../core/widgets/admin_theme.dart';
import '../../../auth/domain/models/user_profile.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../courses/domain/models/course.dart';
import '../../../courses/presentation/screens/admin_course_content_screen.dart';
import '../../../courses/presentation/screens/manage_courses_screen.dart';
import '../../../games/presentation/screens/arena_admin_screen.dart';
import '../../../users/domain/models/student.dart';
import '../../../users/presentation/screens/change_password_screen.dart';
import '../../../users/presentation/screens/edit_profile_screen.dart';
import '../../../users/presentation/screens/manage_students_screen.dart';
import '../../data/repositories/admin_dashboard_repository.dart';
import '../../domain/models/admin_dashboard_data.dart';

part 'admin_dashboard_navigation.dart';
part 'admin_dashboard_widgets.dart';

enum AdminDestination { overview, users, courses, arena, account }

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    required this.profile,
    this.repository,
    this.destinationBuilders,
    this.courseContentBuilder,
    super.key,
  });

  final UserProfile profile;
  final AdminDashboardRepository? repository;
  final Map<AdminDestination, WidgetBuilder>? destinationBuilders;
  final Widget Function(BuildContext, Course)? courseContentBuilder;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _navigator = GlobalKey<NavigatorState>();
  final _search = TextEditingController();
  final _dashboardChanges = ValueNotifier<int>(0);
  late final _repository = widget.repository ?? AdminDashboardRepository();
  late final _observer = _AdminRouteObserver(_routeChanged);
  AdminDestination _selected = AdminDestination.overview;
  AdminDashboardData? _data;
  bool _loading = true;
  bool _signingOut = false;
  bool _hasPreservedSections = false;
  String? _loadError;
  String? _loadErrorDetail;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    if (widget.profile.isAdmin) {
      _load();
    } else {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _request++;
    _search.dispose();
    _dashboardChanges.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!widget.profile.isAdmin) return;
    final request = ++_request;
    if (!_loading) _update(() => _loading = true);
    try {
      final next = await _repository.loadDashboard();
      if (!mounted || request != _request) return;
      _update(() {
        _hasPreservedSections = _data != null && next.hasErrors;
        _data = _merge(_data, next);
        _loadError = null;
        _loadErrorDetail = null;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      _update(() {
        _loadErrorDetail = userErrorMessage(error, action: 'Memuat dashboard');
        _hasPreservedSections = _data != null;
        _loadError = _data == null
            ? 'Dashboard belum dapat dimuat.'
            : 'Pembaruan gagal. Data terakhir tetap ditampilkan.';
      });
    } finally {
      if (mounted && request == _request) {
        _update(() => _loading = false);
      }
    }
  }

  void _update(VoidCallback change) {
    setState(change);
    _dashboardChanges.value++;
  }

  AdminDashboardData _merge(
    AdminDashboardData? previous,
    AdminDashboardData next,
  ) {
    if (previous == null || !next.hasErrors) return next;
    return AdminDashboardData(
      totalUsers: next.errors.containsKey('users')
          ? previous.totalUsers
          : next.totalUsers,
      totalCourses: next.errors.containsKey('courses')
          ? previous.totalCourses
          : next.totalCourses,
      publishedCourses: next.errors.containsKey('published')
          ? previous.publishedCourses
          : next.publishedCourses,
      draftCourses: next.errors.containsKey('drafts')
          ? previous.draftCourses
          : next.draftCourses,
      totalCategories: next.errors.containsKey('categories')
          ? previous.totalCategories
          : next.totalCategories,
      recentCourses: next.errors.containsKey('courses')
          ? previous.recentCourses
          : next.recentCourses,
      recentUsers: next.errors.containsKey('users')
          ? previous.recentUsers
          : next.recentUsers,
      errors: next.errors,
      loadedAt: next.errors.length == 5 ? previous.loadedAt : next.loadedAt,
    );
  }

  void _routeChanged(String? name) {
    final destination = _destinationFor(name);
    if (destination == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final refresh = destination == AdminDestination.overview;
      if (_selected != destination) {
        setState(() => _selected = destination);
      }
      if (refresh && !_loading) _load();
    });
  }

  void _go(AdminDestination destination, {String status = ''}) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (destination == AdminDestination.overview) {
      _navigator.currentState!.popUntil(ModalRoute.withName('/'));
      return;
    }
    if (_selected == destination && destination != AdminDestination.courses) {
      return;
    }
    setState(() => _selected = destination);
    _navigator.currentState!.pushNamedAndRemoveUntil(
      '/${destination.name}',
      ModalRoute.withName('/'),
      arguments: status,
    );
  }

  void _openCourse(Course course) {
    FocusManager.instance.primaryFocus?.unfocus();
    _navigator.currentState!.push<void>(
      MaterialPageRoute(
        builder: (context) =>
            widget.courseContentBuilder?.call(context, course) ??
            AdminCourseContentScreen(course: course),
      ),
    );
  }

  Route<void> _route(RouteSettings settings) {
    final destination =
        _destinationFor(settings.name) ?? AdminDestination.overview;
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (context) {
        if (destination == AdminDestination.overview) {
          return ListenableBuilder(
            listenable: _dashboardChanges,
            builder: (context, _) => _overview(context),
          );
        }
        final override = widget.destinationBuilders?[destination];
        if (override != null) return override(context);
        return switch (destination) {
          AdminDestination.users => const ManageStudentsScreen(),
          AdminDestination.courses => ManageCoursesScreen(
            initialStatus: settings.arguments as String? ?? '',
          ),
          AdminDestination.arena => const ArenaAdminScreen(),
          AdminDestination.account => _account(context),
          AdminDestination.overview => _overview(context),
        };
      },
    );
  }

  Future<void> _signOut(BuildContext context) async {
    if (_signingOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari akun admin?'),
        content: const Text(
          'Anda dapat masuk kembali menggunakan akun yang sama.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ya, keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || !context.mounted || _signingOut) {
      return;
    }
    setState(() => _signingOut = true);
    String? warning;
    try {
      await context.read<AuthProvider>().signOut();
    } catch (_) {
      warning =
          'Sesi perangkat ditutup. Server belum dapat dihubungi saat keluar.';
    }
    if (!mounted) return;
    final root = Navigator.of(this.context);
    final messenger = ScaffoldMessenger.of(this.context);
    root.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
      (_) => false,
    );
    if (warning != null) {
      messenger.showSnackBar(SnackBar(content: Text(warning)));
    }
  }

  void _help(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.auto_stories_outlined, color: AdminPalette.blue),
      title: const Text('Panduan admin'),
      content: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HelpItem(
            '01',
            'Kelola akses',
            'Buat akun mahasiswa dan periksa status akun melalui menu Pengguna.',
          ),
          SizedBox(height: 18),
          _HelpItem(
            '02',
            'Siapkan pembelajaran',
            'Tambahkan kategori, kursus, dan materi. Periksa draf sebelum menerbitkan kursus.',
          ),
          SizedBox(height: 18),
          _HelpItem(
            '03',
            'Hidupkan arena',
            'Atur misi, soal, publikasi, dan laporan progres di menu Arena Game.',
          ),
          SizedBox(height: 18),
          _HelpItem(
            '04',
            'Pantau perubahan',
            'Muat ulang ringkasan setelah mengubah konten. Jumlah pengguna mencakup admin dan mahasiswa.',
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Mengerti'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.profile.isAdmin) {
      return const Scaffold(
        body: Center(child: Text('Dashboard ini khusus admin.')),
      );
    }
    final profile = context.watch<AuthProvider?>()?.profile ?? widget.profile;
    final desktop = MediaQuery.sizeOf(context).width >= 1050;
    return AdminTheme(
      child: Builder(
        builder: (context) => Scaffold(
          body: Row(
            children: [
              if (desktop)
                _AdminSidebar(
                  profile: profile,
                  selected: _selected,
                  onSelect: _go,
                  onHelp: () => _help(context),
                  onSignOut: _signingOut ? null : () => _signOut(context),
                ),
              Expanded(
                key: const ValueKey('admin-content-slot'),
                child: NavigatorPopHandler<Object?>(
                  onPopWithResult: (result) =>
                      _navigator.currentState!.pop(result),
                  child: Navigator(
                    key: _navigator,
                    observers: [_observer],
                    onGenerateRoute: _route,
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: desktop
              ? null
              : TooltipVisibility(
                  visible: false,
                  child: NavigationBar(
                    selectedIndex: _selected.index < 4 ? _selected.index : 0,
                    onDestinationSelected: (index) =>
                        _go(AdminDestination.values[index]),
                    destinations: [
                      for (final destination in AdminDestination.values.take(4))
                        NavigationDestination(
                          key: ValueKey('admin-bottom-${destination.name}'),
                          icon: Icon(_icon(destination)),
                          selectedIcon: Icon(
                            _icon(destination, selected: true),
                          ),
                          label: _label(destination),
                        ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _overview(BuildContext context) {
    final profile = context.watch<AuthProvider?>()?.profile ?? widget.profile;
    final data = _data;
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final smallToolbar = MediaQuery.sizeOf(context).width < 380 || largeText;
    final query = _search.text.trim().toLowerCase();
    final hasData =
        data != null &&
        [
          data.totalUsers,
          data.totalCourses,
          data.publishedCourses,
          data.draftCourses,
          data.totalCategories,
        ].any((value) => value != null);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: largeText ? 88 : 64,
        title: const Text('Dashboard admin', maxLines: 2),
        actions: [
          if (!smallToolbar)
            IconButton(
              tooltip: 'Panduan admin',
              onPressed: () => _help(context),
              icon: const Icon(Icons.help_outline_rounded),
            ),
          IconButton(
            tooltip: 'Muat ulang dashboard',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              tooltip: 'Akun admin',
              onPressed: () => _go(AdminDestination.account),
              icon: _Avatar(
                name: profile.fullName,
                avatarUrl: profile.avatarUrl,
                size: 32,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: SingleChildScrollView(
                key: const PageStorageKey('admin-overview-scroll'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.all(
                  MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1320),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 820;
                        final search = TextField(
                          key: const ValueKey('admin-dashboard-search'),
                          controller: _search,
                          onChanged: (_) => _update(() {}),
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Cari menu atau kursus...',
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 21,
                            ),
                            suffixIcon: query.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Hapus pencarian',
                                    onPressed: () => _update(_search.clear),
                                    icon: const Icon(Icons.close_rounded),
                                  ),
                          ),
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (wide)
                              Row(
                                children: [
                                  Expanded(
                                    child: _SnapshotLabel(
                                      data: data,
                                      loading: _loading,
                                    ),
                                  ),
                                  const SizedBox(width: 24),
                                  SizedBox(width: 320, child: search),
                                ],
                              )
                            else ...[
                              search,
                              const SizedBox(height: 10),
                              _SnapshotLabel(data: data, loading: _loading),
                            ],
                            const SizedBox(height: 20),
                            if (_loadError != null ||
                                (data?.hasErrors ?? false)) ...[
                              _LoadWarning(
                                message:
                                    _loadError ??
                                    (hasData
                                        ? 'Sebagian data belum dapat dimuat.'
                                        : 'Dashboard belum dapat dimuat.'),
                                detail:
                                    _loadErrorDetail ??
                                    ((data?.errors.isNotEmpty ?? false)
                                        ? data!.errors.values.first
                                        : null),
                                preserved: _hasPreservedSections,
                                loading: _loading,
                                onRetry: _load,
                              ),
                              const SizedBox(height: 18),
                            ],
                            if (query.isNotEmpty)
                              _searchResults(context, query)
                            else ...[
                              _WelcomeBanner(
                                name: profile.fullName,
                                onCourses: () => _go(AdminDestination.courses),
                              ),
                              const SizedBox(height: 22),
                              _statGrid(constraints.maxWidth),
                              const SizedBox(height: 28),
                              const _SectionHeading(
                                title: 'Akses cepat',
                                subtitle:
                                    'Satu tempat untuk mengelola pengalaman belajar.',
                              ),
                              const SizedBox(height: 14),
                              _shortcutGrid(constraints.maxWidth),
                              const SizedBox(height: 28),
                              if (wide)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(flex: 7, child: _recentCourses()),
                                    const SizedBox(width: 22),
                                    Expanded(
                                      flex: 4,
                                      child: _publicationQueue(),
                                    ),
                                  ],
                                )
                              else ...[
                                _publicationQueue(),
                                const SizedBox(height: 20),
                                _recentCourses(),
                              ],
                              const SizedBox(height: 24),
                              _recentUsers(),
                              const SizedBox(height: 24),
                              if (smallToolbar)
                                TextButton.icon(
                                  onPressed: () => _help(context),
                                  icon: const Icon(Icons.help_outline_rounded),
                                  label: const Text('Panduan admin'),
                                ),
                              const Text(
                                'SIPAPIN · Ruang kelola pembelajaran',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AdminPalette.muted,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statGrid(double width) {
    final columns = width >= 850
        ? 4
        : width < 380 && MediaQuery.textScalerOf(context).scale(1) > 1.3
        ? 1
        : 2;
    final itemWidth = (width - (columns - 1) * 14) / columns;
    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: [
        for (final item in [
          (
            id: 'users',
            label: 'Total pengguna',
            value: _data?.totalUsers,
            hint: 'Admin dan mahasiswa',
            icon: Icons.people_outline_rounded,
            destination: AdminDestination.users,
            status: '',
          ),
          (
            id: 'courses',
            label: 'Total kursus',
            value: _data?.totalCourses,
            hint: '${_data?.totalCategories ?? '—'} kategori pembelajaran',
            icon: Icons.auto_stories_outlined,
            destination: AdminDestination.courses,
            status: '',
          ),
          (
            id: 'published',
            label: 'Kursus terbit',
            value: _data?.publishedCourses,
            hint: 'Siap untuk dipelajari',
            icon: Icons.verified_outlined,
            destination: AdminDestination.courses,
            status: 'published',
          ),
          (
            id: 'drafts',
            label: 'Draf kursus',
            value: _data?.draftCourses,
            hint: 'Siapkan untuk terbit',
            icon: Icons.edit_note_rounded,
            destination: AdminDestination.courses,
            status: 'draft',
          ),
        ])
          SizedBox(
            width: itemWidth,
            child: _StatCard(
              key: ValueKey('admin-stat-${item.id}'),
              label: item.label,
              value: item.value,
              hint: item.hint,
              icon: item.icon,
              gold: item.id == 'drafts',
              onTap: () => _go(item.destination, status: item.status),
            ),
          ),
      ],
    );
  }

  Widget _shortcutGrid(double width) {
    final columns = width >= 740 ? 3 : 1;
    return Wrap(
      spacing: 14,
      runSpacing: 12,
      children: [
        for (final destination in [
          AdminDestination.users,
          AdminDestination.courses,
          AdminDestination.arena,
        ])
          SizedBox(
            width: (width - (columns - 1) * 14) / columns,
            child: _ShortcutCard(
              destination: destination,
              onTap: () => _go(destination),
            ),
          ),
      ],
    );
  }

  Widget _recentCourses() => _Panel(
    title: 'Kursus terbaru',
    subtitle: 'Lima kursus yang terakhir ditambahkan.',
    action: TextButton(
      onPressed: () => _go(AdminDestination.courses),
      child: const Text('Lihat semua'),
    ),
    child: _data?.recentCourses.isNotEmpty ?? false
        ? Column(
            children: [
              for (final course in _data!.recentCourses)
                _CourseRow(course: course, onTap: () => _openCourse(course)),
            ],
          )
        : _EmptyState(
            icon: Icons.menu_book_outlined,
            message: _data?.errors.containsKey('courses') ?? false
                ? 'Daftar kursus belum tersedia.'
                : _loading
                ? 'Memuat kursus...'
                : 'Belum ada kursus.',
          ),
  );

  Widget _publicationQueue() {
    final draft = _data?.draftCourses;
    final total = _data?.totalCourses;
    final published = _data?.publishedCourses;
    final complete = total != null && published != null;
    return _Panel(
      title: 'Antrean publikasi',
      subtitle: 'Bantu materi berikutnya siap dipelajari.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7DE),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.inventory_2_outlined,
                  color: AdminPalette.navy,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        draft == null
                            ? 'Data draf belum tersedia'
                            : draft == 0
                            ? 'Tidak ada draf kursus'
                            : '$draft kursus masih berupa draf',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Periksa materi dan status publikasinya.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AdminPalette.muted,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (complete) ...[
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Kesiapan kursus',
                    style: TextStyle(fontSize: 12, color: AdminPalette.muted),
                  ),
                ),
                Text(
                  '$published / $total',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: total == 0 ? 0 : (published / total).clamp(0.0, 1.0),
              minHeight: 7,
            ),
            const SizedBox(height: 20),
          ],
          FilledButton.icon(
            onPressed: () => _go(AdminDestination.courses, status: 'draft'),
            icon: const Icon(Icons.fact_check_outlined, size: 19),
            label: const Text('Periksa draf'),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () => _go(AdminDestination.arena),
            icon: const Icon(Icons.sports_esports_outlined, size: 18),
            label: const Text('Kelola misi arena'),
          ),
        ],
      ),
    );
  }

  Widget _recentUsers() => _Panel(
    title: 'Pengguna terbaru',
    subtitle: 'Akun yang baru bergabung di SIPAPIN.',
    action: TextButton(
      onPressed: () => _go(AdminDestination.users),
      child: const Text('Kelola pengguna'),
    ),
    child: _data?.recentUsers.isNotEmpty ?? false
        ? LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 900
                  ? 3
                  : constraints.maxWidth >= 560
                  ? 2
                  : 1;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final user in _data!.recentUsers)
                    SizedBox(
                      width:
                          (constraints.maxWidth - (columns - 1) * 12) / columns,
                      child: _UserRow(user: user),
                    ),
                ],
              );
            },
          )
        : _EmptyState(
            icon: Icons.people_outline,
            message: _data?.errors.containsKey('users') ?? false
                ? 'Daftar pengguna belum tersedia.'
                : _loading
                ? 'Memuat pengguna...'
                : 'Belum ada pengguna.',
          ),
  );

  Widget _searchResults(BuildContext context, String query) {
    final destinations =
        [
              AdminDestination.users,
              AdminDestination.courses,
              AdminDestination.arena,
              AdminDestination.account,
            ]
            .where(
              (item) => '${_label(item)} ${_description(item)}'
                  .toLowerCase()
                  .contains(query),
            )
            .toList();
    final courses =
        _data?.recentCourses
            .where(
              (course) => '${course.title} ${course.categoryName ?? ''}'
                  .toLowerCase()
                  .contains(query),
            )
            .toList() ??
        <Course>[];
    return _Panel(
      title: 'Hasil pencarian',
      subtitle:
          'Mencari menu dan lima kursus terbaru. Untuk seluruh kursus, gunakan menu Kursus.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (destinations.isEmpty && courses.isEmpty)
            const _EmptyState(
              icon: Icons.search_off_rounded,
              message: 'Tidak ada hasil pencarian.',
            ),
          for (final destination in destinations) ...[
            _ShortcutCard(
              destination: destination,
              onTap: () => _go(destination),
            ),
            const SizedBox(height: 10),
          ],
          for (final course in courses)
            _CourseRow(course: course, onTap: () => _openCourse(course)),
        ],
      ),
    );
  }

  Widget _account(BuildContext context) {
    final profile = context.watch<AuthProvider?>()?.profile ?? widget.profile;
    return Scaffold(
      appBar: AppBar(title: const Text('Akun admin')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Panel(
                    title: 'Profil administrator',
                    child: Column(
                      children: [
                        _Avatar(
                          name: profile.fullName,
                          avatarUrl: profile.avatarUrl,
                          size: 76,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          profile.fullName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 24,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'NIM: ${profile.nim}',
                          style: const TextStyle(color: AdminPalette.muted),
                        ),
                        if (profile.email != null)
                          Text(
                            profile.email!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AdminPalette.muted),
                          ),
                        const SizedBox(height: 12),
                        const _StatusBadge(label: 'Administrator', gold: true),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _Panel(
                    title: 'Pengaturan akun',
                    child: Column(
                      children: [
                        _AccountAction(
                          icon: Icons.manage_accounts_outlined,
                          label: 'Edit profil & foto',
                          onTap: () => _navigator.currentState!.push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  EditProfileScreen(profile: profile),
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        _AccountAction(
                          icon: Icons.lock_outline_rounded,
                          label: 'Ganti kata sandi',
                          onTap: () => _navigator.currentState!.push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ChangePasswordScreen(),
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        _AccountAction(
                          icon: Icons.logout_rounded,
                          label: 'Keluar dari akun',
                          onTap: _signingOut ? null : () => _signOut(context),
                        ),
                      ],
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

class _AdminRouteObserver extends NavigatorObserver {
  _AdminRouteObserver(this.onChange);
  final ValueChanged<String?> onChange;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route.settings.name != '/') onChange(route.settings.name);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      onChange(previousRoute?.settings.name);
}

AdminDestination? _destinationFor(String? route) {
  if (route == '/') return AdminDestination.overview;
  for (final destination in AdminDestination.values) {
    if (route == '/${destination.name}') return destination;
  }
  return null;
}

String _label(AdminDestination destination) => switch (destination) {
  AdminDestination.overview => 'Ringkasan',
  AdminDestination.users => 'Pengguna',
  AdminDestination.courses => 'Kursus',
  AdminDestination.arena => 'Arena',
  AdminDestination.account => 'Akun admin',
};

String _description(AdminDestination destination) => switch (destination) {
  AdminDestination.users => 'Akun mahasiswa dan pengaturan akses.',
  AdminDestination.courses => 'Kategori, materi, dan publikasi kursus.',
  AdminDestination.arena => 'Misi permainan dan laporan progres.',
  AdminDestination.account => 'Profil, foto, dan keamanan akun.',
  AdminDestination.overview => 'Ringkasan pembelajaran SIPAPIN.',
};

IconData _icon(AdminDestination destination, {bool selected = false}) =>
    switch (destination) {
      AdminDestination.overview =>
        selected
            ? Icons.space_dashboard_rounded
            : Icons.space_dashboard_outlined,
      AdminDestination.users =>
        selected ? Icons.people_rounded : Icons.people_outline_rounded,
      AdminDestination.courses =>
        selected ? Icons.menu_book_rounded : Icons.menu_book_outlined,
      AdminDestination.arena =>
        selected ? Icons.sports_esports_rounded : Icons.sports_esports_outlined,
      AdminDestination.account =>
        selected ? Icons.person_rounded : Icons.person_outline_rounded,
    };

String _date(DateTime date) {
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
}

String _time(DateTime date) {
  final local = date.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}
