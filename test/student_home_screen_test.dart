import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:si_learning/core/branding/app_brand.dart';
import 'package:si_learning/core/widgets/student_learning_ui.dart';
import 'package:si_learning/features/auth/domain/models/user_profile.dart';
import 'package:si_learning/features/dashboard/data/repositories/student_learning_repository.dart';
import 'package:si_learning/features/dashboard/domain/models/student_learning_data.dart';
import 'package:si_learning/features/dashboard/presentation/providers/student_learning_provider.dart';
import 'package:si_learning/features/dashboard/presentation/screens/student_home_screen.dart';

void main() {
  testWidgets(
    'continues the latest unfinished course and uses the welcome owl',
    (tester) async {
      final opened = <StudentCourseEnrollment>[];
      final provider = await _showHome(
        tester,
        rows: [
          _enrollment('finished', 'Kursus Selesai', 100, '2026-10-26'),
          _enrollment('older', 'Dasar Sistem', 20, '2026-10-20'),
          _enrollment('current', 'Analisis Sistem', 45, '2026-10-25'),
        ],
        onOpenCourse: opened.add,
      );

      final mascot = tester.widget<StudentMascot>(find.byType(StudentMascot));
      expect(mascot.pose, StudentMascotPose.welcome);
      final mascotImage = tester.widget<Image>(
        find.descendant(
          of: find.byType(StudentMascot),
          matching: find.byType(Image),
        ),
      );
      expect(
        (mascotImage.image as AssetImage).assetName,
        AppBrand.welcomeMascotAsset,
      );

      final heroAction = find.descendant(
        of: find.byType(StudentHeroBanner),
        matching: find.byType(FilledButton),
      );
      await tester.ensureVisible(heroAction);
      await tester.pumpAndSettle();
      await tester.tap(heroAction);

      final current = provider.enrollments.singleWhere(
        (course) => course.courseId == 'current',
      );
      expect(opened, [same(current)]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('opens the enrollment chosen from a course card', (tester) async {
    final opened = <StudentCourseEnrollment>[];
    final provider = await _showHome(
      tester,
      rows: [
        _enrollment('first', 'Analisis Sistem', 45, '2026-10-25'),
        _enrollment('selected', 'Basis Data', 100, '2026-10-20'),
      ],
      onOpenCourse: opened.add,
    );

    final cardAction = find.byKey(const ValueKey('home-open-course-selected'));
    await tester.ensureVisible(cardAction);
    await tester.pumpAndSettle();
    await tester.tap(cardAction);

    final selected = provider.enrollments.singleWhere(
      (course) => course.courseId == 'selected',
    );
    expect(opened, [same(selected)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty dashboard offers working browse actions', (tester) async {
    var browseCount = 0;
    await _showHome(tester, onBrowseCourses: () => browseCount++);

    final heroAction = find.widgetWithText(FilledButton, 'Mulai jelajah ilmu');
    await tester.ensureVisible(heroAction);
    await tester.pumpAndSettle();
    await tester.tap(heroAction);
    expect(browseCount, 1);

    final emptyAction = find.widgetWithText(FilledButton, 'Jelajah Ilmu');
    await tester.ensureVisible(emptyAction);
    await tester.pumpAndSettle();
    await tester.tap(emptyAction);
    expect(browseCount, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact phone supports larger text throughout the dashboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _showHome(
      tester,
      textScale: 1.6,
      rows: [
        _enrollment(
          'long-title',
          'Analisis dan Perancangan Sistem Informasi Akademik',
          45,
          '2026-10-25',
        ),
      ],
    );
    expect(find.byTooltip('Perbarui beranda'), findsNothing);
    expect(find.byType(RefreshIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);

    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    while (scrollable.position.pixels < scrollable.position.maxScrollExtent) {
      scrollable.position.jumpTo(
        (scrollable.position.pixels + 500).clamp(
          0,
          scrollable.position.maxScrollExtent,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    expect(
      find.text('Aktivitas belajar akan tercatat di sini.'),
      findsOneWidget,
    );
  });
}

Future<StudentLearningProvider> _showHome(
  WidgetTester tester, {
  List<Map<String, dynamic>> rows = const [],
  ValueChanged<StudentCourseEnrollment>? onOpenCourse,
  VoidCallback? onBrowseCourses,
  double textScale = 1,
}) async {
  final provider = StudentLearningProvider(_HomeRepository(rows));
  addTearDown(provider.dispose);
  await provider.loadDashboard();
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: StudentHomeScreen(
            profile: const UserProfile(nim: '12345', fullName: 'Siswa Contoh'),
            onBrowseCourses: onBrowseCourses ?? () {},
            onMyCourses: () {},
            onProfile: () {},
            onGames: () {},
            onOpenCourse: onOpenCourse,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return provider;
}

class _HomeRepository implements StudentLearningRepository {
  const _HomeRepository(this.rows);
  final List<Map<String, dynamic>> rows;

  @override
  Future<StudentLearningDashboardData> getDashboard() async =>
      (enrollments: rows, activities: <Map<String, dynamic>>[]);

  @override
  Future<void> enroll(String courseId) async {}
}

Map<String, dynamic> _enrollment(
  String id,
  String title,
  int progress,
  String enrolledAt,
) => {
  'course_id': id,
  'progress_percent': progress,
  'enrolled_at': '${enrolledAt}T00:00:00Z',
  'courses': {
    'id': id,
    'title': title,
    'categories': {'name': 'Sistem Informasi'},
  },
};
