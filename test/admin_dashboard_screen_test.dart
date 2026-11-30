import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:si_learning/features/auth/data/repositories/auth_repository.dart';
import 'package:si_learning/features/auth/presentation/providers/auth_provider.dart';
import 'package:si_learning/core/branding/app_brand.dart';
import 'package:si_learning/features/auth/domain/models/user_profile.dart';
import 'package:si_learning/features/courses/domain/models/course.dart';
import 'package:si_learning/features/dashboard/data/repositories/admin_dashboard_repository.dart';
import 'package:si_learning/features/dashboard/domain/models/admin_dashboard_data.dart';
import 'package:si_learning/features/dashboard/presentation/screens/admin_dashboard_screen.dart';
import 'package:si_learning/features/users/domain/models/student.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (!_exportScreenshots) return;
    // Preview exports use readable local fonts; ordinary tests retain Ahem.
    const previewFont = String.fromEnvironment(
      'ADMIN_DASHBOARD_PREVIEW_FONT',
      defaultValue: 'C:/Windows/Fonts/segoeui.ttf',
    );
    final textFont = FontLoader('AdminPreviewSans')
      ..addFont(File(previewFont).readAsBytes().then(ByteData.sublistView));
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await Future.wait([textFont.load(), icons.load()]);
  });

  testWidgets(
    'admin avatar follows the latest profile and has initials fallback',
    (tester) async {
      _setViewport(tester, const Size(1280, 900));
      const initial = UserProfile(
        id: 'admin-id',
        nim: 'admin',
        fullName: 'Arjun Admin',
        role: 'admin',
        accountStatus: 'active',
      );
      const updated = UserProfile(
        id: 'admin-id',
        nim: 'admin',
        fullName: 'Arjun Admin',
        role: 'admin',
        accountStatus: 'active',
        avatarUrl: 'https://example.invalid/avatar.jpg',
      );
      final auth = AuthProvider(_FakeAuthRepository())..updateProfile(initial);
      addTearDown(auth.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthProvider>.value(
          value: auth,
          child: MaterialApp(
            home: AdminDashboardScreen(
              profile: initial,
              repository: _FakeDashboardRepository(_dashboardData()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('AA'), findsWidgets);
      auth.updateProfile(updated);
      await tester.pump();
      Finder photos() => find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is NetworkImage &&
            (widget.image as NetworkImage).url == updated.avatarUrl,
      );
      expect(photos(), findsNWidgets(2));
      await tester.tap(find.byTooltip('Akun admin'));
      await tester.pumpAndSettle();
      expect(photos(), findsWidgets);
      auth.updateProfile(initial);
      await tester.pump();
      expect(photos(), findsNothing);
      expect(find.text('AA'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  const sizes = [
    Size(320, 740),
    Size(430, 900),
    Size(800, 1024),
    Size(1024, 600),
    Size(1280, 900),
    Size(1920, 1080),
  ];

  for (final size in sizes) {
    testWidgets('dashboard fits ${size.width.toInt()}x${size.height.toInt()}', (
      tester,
    ) async {
      _setViewport(tester, size);
      final boundary = await _showDashboard(tester);

      expect(find.text('Dashboard admin'), findsWidgets);
      expect(
        find.byType(NavigationBar),
        size.width < 1050 ? findsOneWidget : findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  AppBrand.analyticsMascotAsset,
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await _savePreview(tester, boundary, 'admin_${size.width.toInt()}');
      await _checkScrollableContent(tester);
    });
  }

  testWidgets('compact phone supports larger text throughout the dashboard', (
    tester,
  ) async {
    _setViewport(tester, const Size(320, 740));
    final boundary = await _showDashboard(tester, textScale: 1.6);

    expect(tester.takeException(), isNull);
    await _savePreview(tester, boundary, 'admin_320_large_text');
    await _checkScrollableContent(tester);
  });

  testWidgets(
    'mobile management navigation keeps the shell and supports back',
    (tester) async {
      _setViewport(tester, const Size(430, 900));
      await _showDashboard(tester);

      await tester.tap(find.byKey(const ValueKey('admin-bottom-users')));
      await tester.pumpAndSettle();
      expect(find.text('Pengguna uji'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);

      await tester.tap(find.text('Buka rincian'));
      await tester.pumpAndSettle();
      expect(find.text('Rincian pengguna uji'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Pengguna uji'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Dashboard admin'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('hovering bottom navigation is safe on desktop-sized windows', (
    tester,
  ) async {
    _setViewport(tester, const Size(800, 800));
    await _showDashboard(tester);
      final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    for (final destination in ['overview', 'users', 'courses', 'arena']) {
      await mouse.moveTo(
        tester.getCenter(find.byKey(ValueKey('admin-bottom-$destination'))),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'keeps nested management routes while resizing across navigation layouts',
    (tester) async {
      _setViewport(tester, const Size(1049, 900));
      await _showDashboard(tester);
      await tester.tap(find.byKey(const ValueKey('admin-bottom-users')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buka rincian'));
      await tester.pumpAndSettle();

      for (final width in [1049.0, 1050.0, 1280.0, 430.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpAndSettle();

        expect(find.text('Rincian pengguna uji'), findsOneWidget);
        expect(
          find.byType(NavigationBar),
          width < 1050 ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
      }

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Pengguna uji'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Dashboard admin'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('desktop sidebar opens each management destination and account', (
    tester,
  ) async {
    _setViewport(tester, const Size(1280, 900));
    await _showDashboard(tester);

    for (final entry in {
      'users': 'Pengguna uji',
      'courses': 'Kursus uji',
      'arena': 'Arena uji',
    }.entries) {
      final destination = find.byKey(ValueKey('admin-nav-${entry.key}'));
      await tester.ensureVisible(destination);
      await tester.tap(destination);
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.takeException(), isNull);
    }

    final account = find.byKey(const ValueKey('admin-nav-account'));
    await tester.ensureVisible(account);
    await tester.tap(account);
    await tester.pumpAndSettle();
    expect(find.text('Akun uji'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone account action opens profile from the overview', (
    tester,
  ) async {
    _setViewport(tester, const Size(430, 900));
    await _showDashboard(tester);
    await tester.tap(find.byTooltip('Akun admin'));
    await tester.pumpAndSettle();

    expect(find.text('Akun uji'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('search opens recent course content and can be cleared', (
    tester,
  ) async {
    _setViewport(tester, const Size(1280, 900));
    await _showDashboard(tester);
    final search = find.byKey(const ValueKey('admin-dashboard-search'));

    await tester.enterText(search, 'Basis Data');
    await tester.pumpAndSettle();
    await tester.tap(find.text(_sampleCourse.title).first);
    await tester.pumpAndSettle();
    expect(find.text('Konten: ${_sampleCourse.title}'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hapus pencarian'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(search).controller!.text, isEmpty);

    await tester.enterText(search, 'tidak-ada-judul-ini');
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada hasil pencarian.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('search can open management menus', (tester) async {
    _setViewport(tester, const Size(430, 900));
    await _showDashboard(tester);
    final search = find.byKey(const ValueKey('admin-dashboard-search'));
    await tester.enterText(search, 'pengguna');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kelola pengguna').first);
    await tester.pumpAndSettle();
    expect(find.text('Pengguna uji'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('manual refresh updates dashboard statistics', (tester) async {
    _setViewport(tester, const Size(1280, 900));
    final repository = _FakeDashboardRepository(_dashboardData());
    await _showDashboard(tester, repository: repository);
    expect(repository.calls, 1);

    repository.data = _dashboardData(totalUsers: 234);
    await tester.tap(find.byTooltip('Muat ulang dashboard'));
    await tester.pumpAndSettle();

    expect(repository.calls, 2);
    expect(_statText('users', '234'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone users can refresh by pulling the overview down', (
    tester,
  ) async {
    _setViewport(tester, const Size(430, 900));
    final repository = _FakeDashboardRepository(_dashboardData());
    await _showDashboard(tester, repository: repository);
    repository.data = _dashboardData(totalUsers: 236);

    await tester.drag(find.byType(RefreshIndicator), const Offset(0, 400));
    await tester.pumpAndSettle();

    expect(repository.calls, 2);
    expect(_statText('users', '236'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed refresh preserves useful data and offers retry', (
    tester,
  ) async {
    _setViewport(tester, const Size(1280, 900));
    final repository = _FakeDashboardRepository(_dashboardData());
    await _showDashboard(tester, repository: repository);

    repository.data = AdminDashboardData(
      totalCourses: 7,
      publishedCourses: 5,
      draftCourses: 2,
      totalCategories: 2,
      recentCourses: const [_sampleCourse],
      errors: const {'users': 'Jaringan pengguna terputus.'},
      loadedAt: DateTime(2026, 11, 4, 12),
    );
    await tester.tap(find.byTooltip('Muat ulang dashboard'));
    await tester.pumpAndSettle();

    expect(_statText('users', '132'), findsOneWidget);
    expect(_statText('courses', '7'), findsOneWidget);
    expect(find.text('Sebagian data belum dapat dimuat.'), findsOneWidget);
    final retry = find.widgetWithText(TextButton, 'Coba lagi');
    expect(retry, findsWidgets);

    repository.data = _dashboardData(totalUsers: 235);
    await tester.ensureVisible(retry.first);
    await tester.tap(retry.first);
    await tester.pumpAndSettle();
    expect(_statText('users', '235'), findsOneWidget);
    expect(find.text('Sebagian data belum dapat dimuat.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('first load failure is recoverable without showing zero totals', (
    tester,
  ) async {
    _setViewport(tester, const Size(430, 900));
    final repository = _FakeDashboardRepository(
      AdminDashboardData(
        errors: const {
          'users': 'Tidak tersedia.',
          'courses': 'Tidak tersedia.',
          'published': 'Tidak tersedia.',
          'drafts': 'Tidak tersedia.',
          'categories': 'Tidak tersedia.',
        },
        loadedAt: DateTime(2026, 11, 4),
      ),
    );
    await _showDashboard(tester, repository: repository);

    expect(find.text('Dashboard belum dapat dimuat.'), findsOneWidget);
    expect(_statText('users', '0'), findsNothing);
    repository.data = _dashboardData();
    final retry = find.widgetWithText(TextButton, 'Coba lagi').first;
    await tester.ensureVisible(retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(_statText('users', '132'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty data shows zero totals and useful empty sections', (
    tester,
  ) async {
    _setViewport(tester, const Size(1280, 900));
    await _showDashboard(
      tester,
      repository: _FakeDashboardRepository(
        AdminDashboardData(
          totalUsers: 0,
          totalCourses: 0,
          publishedCourses: 0,
          draftCourses: 0,
          totalCategories: 0,
          loadedAt: DateTime(2026, 11, 4),
        ),
      ),
    );

    expect(_statText('users', '0'), findsOneWidget);
    expect(_statText('courses', '0'), findsOneWidget);
    await _checkScrollableContent(tester);
    expect(find.text('Belum ada kursus.'), findsOneWidget);
    expect(find.text('Belum ada pengguna.'), findsOneWidget);
    expect(find.text('Sebagian data belum dapat dimuat.'), findsNothing);
  });

  testWidgets('unexpected request failure can be retried', (tester) async {
    _setViewport(tester, const Size(430, 900));
    final repository = _FakeDashboardRepository(_dashboardData())
      ..error = StateError('Connection interrupted');
    await _showDashboard(tester, repository: repository);

    expect(find.text('Dashboard belum dapat dimuat.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    repository.error = null;
    final retry = find.widgetWithText(TextButton, 'Coba lagi').first;
    await tester.ensureVisible(retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(_statText('users', '132'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('finishing a request after disposing the dashboard is safe', (
    tester,
  ) async {
    final pending = Completer<AdminDashboardData>();
    final repository = _FakeDashboardRepository(_dashboardData())
      ..pending = pending;
    await _showDashboard(tester, repository: repository, settle: false);
    expect(repository.calls, 1);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    pending.complete(_dashboardData());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('non-admin profile does not request administrator data', (
    tester,
  ) async {
    final repository = _FakeDashboardRepository(_dashboardData());
    await _showDashboard(
      tester,
      repository: repository,
      profile: const UserProfile(
        nim: 'student-1',
        fullName: 'Mahasiswa',
        role: 'student',
        accountStatus: 'active',
      ),
    );

    expect(repository.calls, 0);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<GlobalKey> _showDashboard(
  WidgetTester tester, {
  _FakeDashboardRepository? repository,
  UserProfile? profile,
  double textScale = 1,
  bool settle = true,
}) async {
  final boundary = GlobalKey();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: _exportScreenshots ? 'AdminPreviewSans' : null,
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: RepaintBoundary(
        key: boundary,
        child: AdminDashboardScreen(
          profile:
              profile ??
              const UserProfile(
                id: 'admin-id',
                nim: 'admin',
                fullName: 'Arjun Administrator',
                role: 'admin',
                accountStatus: 'active',
              ),
          repository: repository ?? _FakeDashboardRepository(_dashboardData()),
          destinationBuilders: {
            AdminDestination.users: (_) =>
                const _TestManagementPage('Pengguna'),
            AdminDestination.courses: (_) =>
                const _TestManagementPage('Kursus'),
            AdminDestination.arena: (_) => const _TestManagementPage('Arena'),
            AdminDestination.account: (_) => const _TestManagementPage('Akun'),
          },
          courseContentBuilder: (_, course) => Scaffold(
            appBar: AppBar(title: Text('Konten: ${course.title}')),
            body: const Text('Konten kursus uji'),
          ),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return boundary;
}

Future<void> _checkScrollableContent(WidgetTester tester) async {
  // Jump through every dashboard scroll position to lay out lazy content too.
  final scrollables = tester.stateList<ScrollableState>(
    find.byType(Scrollable),
  );
  for (final scrollable in scrollables.toList()) {
    if (scrollable.axisDirection != AxisDirection.down ||
        !scrollable.position.hasContentDimensions) {
      continue;
    }
    while (scrollable.position.pixels < scrollable.position.maxScrollExtent) {
      scrollable.position.jumpTo(
        (scrollable.position.pixels + 350).clamp(
          0,
          scrollable.position.maxScrollExtent,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
  }
}

Finder _statText(String name, String value) => find.descendant(
  of: find.byKey(ValueKey('admin-stat-$name')),
  matching: find.text(value),
);

Future<void> _savePreview(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String name,
) async {
  if (!_exportScreenshots) return;
  await tester.runAsync(() async {
    await Future.wait([
      precacheImage(
        const AssetImage(AppBrand.mascotAsset),
        boundaryKey.currentContext!,
      ),
      precacheImage(
        const AssetImage(AppBrand.analyticsMascotAsset),
        boundaryKey.currentContext!,
      ),
    ]);
  });
  await tester.pumpAndSettle();
  final boundary =
      boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final folder = Directory('build/admin_dashboard_previews');
    await folder.create(recursive: true);
    await File(
      '${folder.path}/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
  });
}

class _TestManagementPage extends StatelessWidget {
  const _TestManagementPage(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('$label uji')),
    body: Center(
      child: FilledButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              appBar: AppBar(title: Text('Rincian ${label.toLowerCase()} uji')),
            ),
          ),
        ),
        child: const Text('Buka rincian'),
      ),
    ),
  );
}

class _FakeDashboardRepository implements AdminDashboardRepository {
  _FakeDashboardRepository(this.data);
  AdminDashboardData data;
  Completer<AdminDashboardData>? pending;
  Object? error;
  int calls = 0;

  @override
  Future<AdminDashboardData> loadDashboard() async {
    calls++;
    if (error != null) throw error!;
    return pending?.future ?? Future.value(data);
  }
}

AdminDashboardData _dashboardData({int totalUsers = 132}) => AdminDashboardData(
  totalUsers: totalUsers,
  totalCourses: 7,
  publishedCourses: 5,
  draftCourses: 2,
  totalCategories: 2,
  recentCourses: const [_sampleCourse, _longTitleCourse],
  recentUsers: const [
    Student(
      id: 'student-1',
      nim: '12345678901234567890',
      fullName: 'Mahasiswa Sistem Informasi dengan Nama Panjang',
      role: 'student',
      accountStatus: 'active',
    ),
  ],
  loadedAt: DateTime(2026, 11, 4, 10, 30),
);

const _sampleCourse = Course(
  id: 'course-1',
  title: 'Basis Data Akademik',
  slug: 'basis-data',
  status: 'published',
  categoryName: 'Sistem Informasi',
);

const _longTitleCourse = Course(
  id: 'course-2',
  title: 'Analisis dan Perancangan Sistem Informasi Akademik Terintegrasi',
  slug: 'analisis-sistem',
  status: 'draft',
  categoryName: 'Pengembangan dan Perencanaan Sistem Informasi',
);

const _exportScreenshots = bool.fromEnvironment('ADMIN_DASHBOARD_SCREENSHOTS');

class _FakeAuthRepository implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
