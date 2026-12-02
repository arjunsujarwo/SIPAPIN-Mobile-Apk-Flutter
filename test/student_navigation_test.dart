import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:si_learning/core/widgets/student_learning_ui.dart';
import 'package:si_learning/features/auth/domain/models/user_profile.dart';
import 'package:si_learning/features/courses/data/repositories/course_repository.dart';
import 'package:si_learning/features/courses/presentation/providers/course_provider.dart';
import 'package:si_learning/features/dashboard/data/repositories/student_learning_repository.dart';
import 'package:si_learning/features/dashboard/presentation/providers/student_learning_provider.dart';
import 'package:si_learning/features/dashboard/presentation/screens/student_navigation_shell.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  group('StudentNavigationShell', () {
    testWidgets('dashboard resolves enrolled course thumbnails', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(430, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final enrollment = _enrollmentRow('course-1', 'Analisis Sistem', 45);
      (enrollment['courses'] as Map<String, dynamic>)['thumbnail_url'] =
          'courses/image.png';
      await tester.pumpWidget(
        _testApp(
          learningRepository: _FakeStudentLearningRepository(
            enrollmentRows: [enrollment],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final visual = tester.widget<StudentCourseVisual>(
        find.byType(StudentCourseVisual).first,
      );
      expect(visual.thumbnailUrl, 'https://example.com/signed-image');
      expect(tester.takeException(), isNull);
    });

    testWidgets('enrolled course resolves its thumbnail', (tester) async {
      final enrollment = _enrollmentRow('course-1', 'Analisis Sistem', 45);
      (enrollment['courses'] as Map<String, dynamic>)['thumbnail_url'] =
          'courses/image.png';
      await tester.pumpWidget(
        _testApp(
          learningRepository: _FakeStudentLearningRepository(
            enrollmentRows: [enrollment],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kursus Saya').last);
      await tester.pumpAndSettle();
      final scroll = find
          .descendant(
            of: find.byKey(const ValueKey('my-courses-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Analisis Sistem'),
        300,
        scrollable: scroll,
      );
      await tester.pumpAndSettle();
      final visual = tester.widget<StudentCourseVisual>(
        find.byType(StudentCourseVisual).first,
      );
      expect(visual.thumbnailUrl, 'https://example.com/signed-image');
    });
    testWidgets('shows bottom navigation on mobile and changes destinations', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(430, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_testApp());
      await tester.pump();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.text('Beranda'), findsWidgets);
      expect(find.byTooltip('Buka profil'), findsNothing);

      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Jelajah Ilmu'),
        ),
      );
      await tester.pump();

      expect(find.text('Temukan hal baru.'), findsOneWidget);
      expect(find.text('Katalog Kursus'), findsNothing);

      await tester.tap(find.text('Arena Game').last);
      await tester.pump();
      expect(find.text('Pilih petualanganmu!'), findsOneWidget);
      expect(find.byType(NavigationDestination), findsNWidgets(5));

      await tester.tap(find.byTooltip('Notifikasi'));
      await tester.pumpAndSettle();
      expect(find.text('Belum ada notifikasi'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Pilih petualanganmu!'), findsOneWidget);

      await tester.tap(find.text('Profil').last);
      await tester.pump();
      expect(find.text('Edit Profil & Foto'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows sidebar navigation on desktop', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_testApp());
      await tester.pump();

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('SIPAPIN'), findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Arena Game'), findsOneWidget);

      await tester.tap(find.widgetWithText(ListTile, 'Jelajah Ilmu'));
      await tester.pump();

      expect(find.text('Temukan hal baru.'), findsOneWidget);

      await tester.tap(find.widgetWithText(ListTile, 'Arena Game'));
      await tester.pump();
      expect(find.text('Pilih petualanganmu!'), findsOneWidget);

      await tester.tap(find.text('Notifikasi'));
      await tester.pump();
      expect(find.text('Belum ada notifikasi'), findsOneWidget);
    });

    testWidgets('shows the profile photo in the desktop app bar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _testApp(avatarUrl: 'https://example.com/profile.png'),
      );
      await tester.pump();

      final avatar = tester.widget<Image>(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is NetworkImage &&
              (widget.image as NetworkImage).url ==
                  'https://example.com/profile.png',
        ),
      );
      expect(avatar.fit, BoxFit.cover);
      expect(tester.takeException(), isNull);
    });

    testWidgets('keeps desktop navigation usable in a short window', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1024, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_testApp());
      await tester.pump();
      expect(tester.takeException(), isNull);

      final arena = find.widgetWithText(ListTile, 'Arena Game');
      await tester.ensureVisible(arena);
      await tester.tap(arena);
      await tester.pump();
      expect(find.text('Pilih petualanganmu!'), findsOneWidget);

      final profile = find.widgetWithText(ListTile, 'Profil');
      await tester.ensureVisible(profile);
      await tester.tap(profile);
      await tester.pump();
      expect(find.text('Edit Profil & Foto'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows the SIPAPIN course workspace with local filters', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(430, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _testApp(
          learningRepository: _FakeStudentLearningRepository(
            enrollmentRows: [
              _enrollmentRow('course-1', 'Analisis Sistem', 45),
              _enrollmentRow('course-2', 'Basis Data Akademik', 100),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kursus Saya').last);
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('my-courses-search')), findsOneWidget);
      expect(find.text('Lanjutkan\nlangkah pintarmu.'), findsOneWidget);
      final coursesScroll = find
          .descendant(
            of: find.byKey(const ValueKey('my-courses-list')),
            matching: find.byType(Scrollable),
          )
          .first;
      final coursesScrollState = tester.state<ScrollableState>(coursesScroll);
      await tester.scrollUntilVisible(
        find.text('Analisis Sistem'),
        300,
        scrollable: coursesScroll,
      );
      expect(find.text('Analisis Sistem'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Basis Data Akademik'),
        300,
        scrollable: coursesScroll,
      );
      expect(find.text('Basis Data Akademik'), findsOneWidget);

      coursesScrollState.position.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('my-courses-search')),
        'basis',
      );
      await tester.pump();
      expect(find.text('Analisis Sistem'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Basis Data Akademik'),
        300,
        scrollable: coursesScroll,
      );
      expect(find.text('Basis Data Akademik'), findsOneWidget);

      coursesScrollState.position.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('my-courses-filter-completed')),
      );
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Basis Data Akademik'),
        300,
        scrollable: coursesScroll,
      );
      expect(find.text('Basis Data Akademik'), findsOneWidget);
      expect(find.text('Analisis Sistem'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('course workspace supports larger text on a compact phone', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await tester.pumpWidget(
        _testApp(
          learningRepository: _FakeStudentLearningRepository(
            enrollmentRows: [
              _enrollmentRow(
                'course-1',
                'Analisis dan Perancangan Sistem Informasi Akademik',
                45,
              ),
              _enrollmentRow('course-2', 'Basis Data Akademik', 100),
            ],
            activityRows: [
              {
                'id': 'activity-1',
                'activity_type': 'course_enrolled',
                'title': 'Mulai mempelajari Analisis dan Perancangan Sistem',
                'created_at': '2026-10-25T00:00:00Z',
                'courses': {'title': 'Analisis dan Perancangan Sistem'},
              },
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Kursus Saya'),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final scrollable = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byKey(const ValueKey('my-courses-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      while (scrollable.position.pixels < scrollable.position.maxScrollExtent) {
        scrollable.position.jumpTo(
          (scrollable.position.pixels + 400).clamp(
            0,
            scrollable.position.maxScrollExtent,
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('course workspace fits a compact phone layout', (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        _testApp(
          learningRepository: _FakeStudentLearningRepository(
            enrollmentRows: [_enrollmentRow('course-1', 'Analisis Sistem', 45)],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kursus Saya').last);
      await tester.pumpAndSettle();

      expect(find.text('Lanjutkan\nlangkah pintarmu.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

Widget _testApp({
  StudentLearningRepository? learningRepository,
  String? avatarUrl,
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider(
      create: (_) => StudentLearningProvider(
        learningRepository ?? _FakeStudentLearningRepository(),
      ),
    ),
    ChangeNotifierProvider<CourseProvider>(
      create: (_) => _TestCourseProvider(),
    ),
  ],
  child: MaterialApp(
    home: StudentNavigationShell(
      profile: UserProfile(
        id: 'student-1',
        nim: '12345',
        fullName: 'Siswa Contoh',
        role: 'user',
        accountStatus: 'active',
        avatarUrl: avatarUrl,
      ),
    ),
  ),
);

class _TestCourseProvider extends CourseProvider {
  _TestCourseProvider()
    : super(
        CourseRepository(
          SupabaseClient(
            'https://example.supabase.co',
            'test-anon-key',
            authOptions: const AuthClientOptions(autoRefreshToken: false),
          ),
        ),
      );

  @override
  void clearError() {}

  @override
  Future<void> loadCategories() async {}

  @override
  Future<void> filterByStatus(String value) async {}

  @override
  Future<String?> getThumbnailUrl(String? storagePath) async =>
      storagePath == 'courses/image.png'
      ? 'https://example.com/signed-image'
      : null;
}

class _FakeStudentLearningRepository implements StudentLearningRepository {
  _FakeStudentLearningRepository({
    this.enrollmentRows = const [],
    this.activityRows = const [],
  });

  final List<Map<String, dynamic>> enrollmentRows;
  final List<Map<String, dynamic>> activityRows;

  @override
  Future<
    ({
      List<Map<String, dynamic>> activities,
      List<Map<String, dynamic>> enrollments,
    })
  >
  getDashboard() async => (
    enrollments: List<Map<String, dynamic>>.from(enrollmentRows),
    activities: List<Map<String, dynamic>>.from(activityRows),
  );

  @override
  Future<void> enroll(String courseId) async {}
}

Map<String, dynamic> _enrollmentRow(String id, String title, int progress) => {
  'course_id': id,
  'progress_percent': progress,
  'enrolled_at': '2026-10-20T00:00:00Z',
  'courses': {
    'id': id,
    'title': title,
    'categories': {'name': 'Sistem Informasi'},
  },
};
