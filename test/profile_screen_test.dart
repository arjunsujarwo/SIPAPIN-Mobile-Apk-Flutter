import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:si_learning/features/auth/data/repositories/auth_repository.dart';
import 'package:si_learning/features/auth/domain/models/user_profile.dart';
import 'package:si_learning/features/auth/presentation/providers/auth_provider.dart';
import 'package:si_learning/features/auth/presentation/screens/login_screen.dart';
import 'package:si_learning/features/dashboard/data/repositories/student_learning_repository.dart';
import 'package:si_learning/features/dashboard/domain/models/student_learning_data.dart';
import 'package:si_learning/features/dashboard/presentation/providers/student_learning_provider.dart';
import 'package:si_learning/features/users/presentation/screens/edit_profile_screen.dart';
import 'package:si_learning/features/users/presentation/screens/profile_screen.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('uses the latest provider profile after a live update', (
    tester,
  ) async {
    final harness = await _showProfile(tester);
    final name = find.byKey(const ValueKey('profile-full-name'));
    expect(tester.widget<Text>(name).data, _liveProfile.fullName);
    expect(find.text(_snapshotProfile.fullName), findsNothing);

    harness.auth.updateProfile(
      const UserProfile(
        id: 'student-1',
        nim: '12345',
        fullName: 'Nama Pelajar Terbaru',
        email: 'pelajar@kampus.ac.id',
        role: 'user',
        accountStatus: 'active',
      ),
    );
    await tester.pump();

    expect(tester.widget<Text>(name).data, 'Nama Pelajar Terbaru');
    expect(find.text(_liveProfile.fullName), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('supports the constructor profile without an auth provider', (
    tester,
  ) async {
    await _showProfile(tester, provideAuth: false);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('profile-full-name'))).data,
      _snapshotProfile.fullName,
    );
    await _reveal(tester, find.text('Keluar'));
    final logout = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Keluar'),
    );
    expect(logout.onPressed, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ongoing statistics exclude completed courses', (tester) async {
    await _showProfile(
      tester,
      rows: [
        _enrollment('not-started', 0),
        _enrollment('in-progress', 50),
        _enrollment('completed', 100),
      ],
    );

    _expectStat('Kursus diikuti', '3');
    _expectStat('Sedang dipelajari', '2');
    _expectStat('Selesai', '1');
    _expectStat('Progres rata-rata', '50%');
    expect(tester.takeException(), isNull);
  });

  testWidgets('avatar opens editing with the current profile', (tester) async {
    final harness = await _showProfile(tester);
    await tester.tap(find.byKey(const ValueKey('edit-profile-avatar')));
    await tester.pumpAndSettle();

    expect(find.byType(EditProfileScreen), findsOneWidget);
    final edit = tester.widget<EditProfileScreen>(
      find.byType(EditProfileScreen),
    );
    expect(edit.profile, same(harness.auth.profile));
    expect(tester.takeException(), isNull);
  });

  testWidgets('help provides usable guidance without placeholder contacts', (
    tester,
  ) async {
    await _showProfile(tester);
    final help = find.text('Bantuan & Dukungan');
    await _reveal(tester, help);
    await tester.tap(help);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    final dialogText = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Text),
          ),
        )
        .map((text) => text.data ?? text.textSpan?.toPlainText() ?? '')
        .join('\n');
    expect(dialogText, contains('Jelajah Ilmu'));
    expect(dialogText, contains('Kursus Saya'));
    expect(dialogText, contains('Periksa koneksi'));
    expect(dialogText, contains('pengelola akun'));
    expect(dialogText, isNot(contains('.example')));
    expect(dialogText, isNot(contains('XXXX')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('canceling logout keeps the current session', (tester) async {
    final harness = await _showProfile(tester);
    await _reveal(tester, find.text('Keluar'));
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();

    expect(find.text('Keluar dari SIPAPIN?'), findsOneWidget);
    expect(harness.repository.signOutCalls, 0);
    await tester.tap(find.text('Tetap di sini'));
    await tester.pumpAndSettle();

    expect(harness.repository.signOutCalls, 0);
    expect(harness.auth.profile, same(_liveProfile));
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed server logout clears local auth and returns to login', (
    tester,
  ) async {
    final repository = _FakeAuthRepository()
      ..signOutFailure = StateError('offline');
    final harness = await _showProfile(tester, authRepository: repository);
    await _reveal(tester, find.text('Keluar'));
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, keluar'));
    await tester.pumpAndSettle();

    expect(repository.signOutCalls, 1);
    expect(harness.auth.profile, isNull);
    expect(harness.auth.isLoggedIn, isFalse);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(ProfileScreen), findsNothing);
    expect(
      tester.state<NavigatorState>(find.byType(Navigator).first).canPop(),
      isFalse,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('320-pixel phone supports larger text throughout the profile', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await _showProfile(
      tester,
      textScale: 1.6,
      currentProfile: const UserProfile(
        id: 'student-1',
        nim: '123456789012345',
        fullName: 'Pelajar dengan Nama Lengkap yang Sangat Panjang',
        email: 'pelajar.sistem.informasi@kampus.ac.id',
        role: 'user',
        accountStatus: 'active',
      ),
      rows: [_enrollment('in-progress', 50)],
    );
    expect(tester.takeException(), isNull);

    final scrollable = tester.state<ScrollableState>(_profileScrollable);
    while (scrollable.position.pixels < scrollable.position.maxScrollExtent) {
      scrollable.position.jumpTo(
        (scrollable.position.pixels + 450).clamp(
          0,
          scrollable.position.maxScrollExtent,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('Keluar').hitTestable(), findsOneWidget);
  });
}

Finder get _profileScrollable => find.descendant(
  of: find.byKey(const ValueKey('profile-scroll')),
  matching: find.byType(Scrollable),
);

Future<void> _reveal(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(target, 250, scrollable: _profileScrollable);
  await tester.pumpAndSettle();
}

void _expectStat(String label, String value) {
  final card = find.ancestor(of: find.text(label), matching: find.byType(Card));
  expect(card, findsOneWidget);
  expect(find.descendant(of: card, matching: find.text(value)), findsOneWidget);
}

Future<({AuthProvider auth, _FakeAuthRepository repository})> _showProfile(
  WidgetTester tester, {
  List<Map<String, dynamic>> rows = const [],
  _FakeAuthRepository? authRepository,
  UserProfile currentProfile = _liveProfile,
  bool provideAuth = true,
  double textScale = 1,
}) async {
  final repository = authRepository ?? _FakeAuthRepository();
  final auth = AuthProvider(repository)..updateProfile(currentProfile);
  final learning = StudentLearningProvider(_FakeLearningRepository(rows));
  addTearDown(auth.dispose);
  addTearDown(learning.dispose);
  await learning.loadDashboard();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        if (provideAuth)
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
        ChangeNotifierProvider<StudentLearningProvider>.value(value: learning),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const ProfileScreen(profile: _snapshotProfile),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (auth: auth, repository: repository);
}

const _snapshotProfile = UserProfile(
  id: 'student-1',
  nim: '12345',
  fullName: 'Nama Snapshot Lama',
  role: 'user',
  accountStatus: 'active',
);

const _liveProfile = UserProfile(
  id: 'student-1',
  nim: '12345',
  fullName: 'Pelajar SIPAPIN Saat Ini',
  role: 'user',
  accountStatus: 'active',
);

class _FakeAuthRepository implements AuthRepository {
  int signOutCalls = 0;
  Object? signOutFailure;

  @override
  Future<UserProfile> signIn({
    required String nim,
    required String password,
  }) async {
    return _liveProfile;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    final failure = signOutFailure;
    if (failure != null) throw failure;
  }
}

class _FakeLearningRepository implements StudentLearningRepository {
  const _FakeLearningRepository(this.rows);
  final List<Map<String, dynamic>> rows;

  @override
  Future<StudentLearningDashboardData> getDashboard() async =>
      (enrollments: rows, activities: <Map<String, dynamic>>[]);

  @override
  Future<void> enroll(String courseId) async {}
}

Map<String, dynamic> _enrollment(String id, int progress) => {
  'course_id': id,
  'progress_percent': progress,
  'enrolled_at': '2026-10-20T00:00:00Z',
  'courses': {
    'title': 'Kursus $id',
    'categories': {'name': 'Sistem Informasi'},
  },
};
