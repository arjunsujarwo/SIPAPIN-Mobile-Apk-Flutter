import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:si_learning/features/auth/data/repositories/auth_repository.dart';
import 'package:si_learning/features/auth/domain/models/user_profile.dart';
import 'package:si_learning/features/auth/presentation/providers/auth_provider.dart';
import 'package:si_learning/features/auth/presentation/screens/login_screen.dart';
import 'package:si_learning/features/courses/data/repositories/course_repository.dart';
import 'package:si_learning/features/courses/presentation/providers/course_provider.dart';
import 'package:si_learning/features/dashboard/data/repositories/admin_dashboard_repository.dart';
import 'package:si_learning/features/dashboard/data/repositories/student_learning_repository.dart';
import 'package:si_learning/features/dashboard/domain/models/admin_dashboard_data.dart';
import 'package:si_learning/features/dashboard/domain/models/student_learning_data.dart';
import 'package:si_learning/features/dashboard/presentation/providers/student_learning_provider.dart';
import 'package:si_learning/features/dashboard/presentation/screens/admin_dashboard_screen.dart';
import 'package:si_learning/features/dashboard/presentation/screens/dashboard_screen.dart';
import 'package:si_learning/features/dashboard/presentation/screens/student_navigation_shell.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('admin can sign out through the dashboard and return to login', (
    tester,
  ) async {
    final repository = _FakeAuthRepository();
    final auth = AuthProvider(repository);
    addTearDown(auth.dispose);
    expect(await auth.signIn(nim: 'ADMIN01', password: 'password'), isTrue);
    await _mount(tester, auth: auth);
    expect(find.byType(AdminDashboardScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Keluar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, keluar'));
    await tester.pumpAndSettle();

    expect(repository.signOutCalls, 1);
    expect(auth.profile, isNull);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(AdminDashboardScreen), findsNothing);
    expect(find.text('Profil pengguna tidak tersedia.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('external sign-out replaces dashboard with login', (
    tester,
  ) async {
    final auth = AuthProvider(_FakeAuthRepository());
    addTearDown(auth.dispose);
    await auth.signIn(nim: 'ADMIN01', password: 'password');
    await _mount(tester, auth: auth);

    await auth.signOut();
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(AdminDashboardScreen), findsNothing);
    expect(find.text('Profil pengguna tidak tersedia.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signed-out dashboard shows login without loading admin data', (
    tester,
  ) async {
    final auth = AuthProvider(_FakeAuthRepository());
    addTearDown(auth.dispose);
    final dashboard = _FakeDashboardRepository();

    await _mount(tester, auth: auth, dashboard: dashboard);

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(dashboard.calls, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'student role keeps the student shell and does not load admin data',
    (tester) async {
      final auth = AuthProvider(_FakeAuthRepository())
        ..updateProfile(
          const UserProfile(
            id: 'student-1',
            nim: '20260001',
            fullName: 'Mahasiswa SIPAPIN',
            role: 'user',
            accountStatus: 'active',
          ),
        );
      addTearDown(auth.dispose);
      final dashboard = _FakeDashboardRepository();

      await _mount(tester, auth: auth, dashboard: dashboard);

      expect(find.byType(StudentNavigationShell), findsOneWidget);
      expect(find.byType(AdminDashboardScreen), findsNothing);
      expect(dashboard.calls, 0);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _mount(
  WidgetTester tester, {
  required AuthProvider auth,
  _FakeDashboardRepository? dashboard,
}) async {
  tester.view.physicalSize = const Size(1280, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider(
          create: (_) => CourseProvider(_FakeCourseRepository()),
        ),
        ChangeNotifierProvider(
          create: (_) => StudentLearningProvider(_FakeLearningRepository()),
        ),
      ],
      child: MaterialApp(
        home: DashboardScreen(
          adminRepository: dashboard ?? _FakeDashboardRepository(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeAuthRepository implements AuthRepository {
  int signOutCalls = 0;

  @override
  Future<UserProfile> signIn({
    required String nim,
    required String password,
  }) async => const UserProfile(
    id: 'admin-1',
    nim: 'ADMIN01',
    fullName: 'Admin SIPAPIN',
    role: 'admin',
    accountStatus: 'active',
  );

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

class _FakeDashboardRepository implements AdminDashboardRepository {
  int calls = 0;

  @override
  Future<AdminDashboardData> loadDashboard() async {
    calls++;
    return AdminDashboardData(
      totalUsers: 1,
      totalCourses: 0,
      publishedCourses: 0,
      draftCourses: 0,
      totalCategories: 0,
      loadedAt: DateTime(2026, 11, 4),
    );
  }
}

class _FakeCourseRepository implements CourseRepository {
  @override
  Future<List<Map<String, dynamic>>> getCategories() async => [];

  @override
  Future<Map<String, dynamic>> getCourses({
    String search = '',
    String status = '',
    String categoryId = '',
    int page = 1,
    int pageSize = 10,
  }) async => {'data': [], 'total': 0, 'totalPages': 0};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeLearningRepository implements StudentLearningRepository {
  @override
  Future<StudentLearningDashboardData> getDashboard() async => (
    enrollments: <Map<String, dynamic>>[],
    activities: <Map<String, dynamic>>[],
  );

  @override
  Future<void> enroll(String courseId) async {}
}
