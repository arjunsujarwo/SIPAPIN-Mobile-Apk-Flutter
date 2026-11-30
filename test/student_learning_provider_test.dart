import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:si_learning/features/auth/data/repositories/auth_repository.dart';
import 'package:si_learning/features/auth/domain/models/user_profile.dart';
import 'package:si_learning/features/auth/presentation/providers/auth_provider.dart';
import 'package:si_learning/features/dashboard/data/repositories/student_learning_repository.dart';
import 'package:si_learning/features/dashboard/domain/models/student_learning_data.dart';
import 'package:si_learning/features/dashboard/presentation/providers/student_learning_provider.dart';

void main() {
  group('StudentLearningProvider', () {
    test('loads enrollments, activities, and average progress', () async {
      final repository = _FakeStudentLearningRepository()
        ..enrollmentRows.add(_enrollment('course-1', 40))
        ..activityRows.add(_activity('activity-1', 'course_enrolled'));
      final provider = StudentLearningProvider(repository);
      addTearDown(provider.dispose);

      await provider.loadDashboard();

      expect(provider.enrollments, hasLength(1));
      expect(provider.enrollments.single.courseTitle, 'Dasar Python');
      expect(provider.enrollments.single.progressPercent, 40);
      expect(provider.averageProgressPercent, 40);
      expect(provider.activities, hasLength(1));
      expect(provider.errorMessage, isNull);
    });

    test('enrolls a course and refreshes dashboard data', () async {
      final repository = _FakeStudentLearningRepository();
      final provider = StudentLearningProvider(repository);
      addTearDown(provider.dispose);

      final success = await provider.enroll('course-1');

      expect(success, isTrue);
      expect(provider.isEnrolled('course-1'), isTrue);
      expect(provider.activities.single.activityType, 'course_enrolled');
    });

    test(
      'first scope binding discards legacy cache and null blocks requests',
      () async {
        final repository = _ControlledStudentLearningRepository();
        final provider = StudentLearningProvider(repository);
        addTearDown(provider.dispose);
        final legacyLoad = provider.loadDashboard();
        repository.dashboardRequests.single.complete(_dashboard('legacy'));
        await legacyLoad;
        expect(provider.isEnrolled('legacy'), isTrue);

        provider.setAccountScope(null);

        expect(provider.enrollments, isEmpty);
        expect(provider.activities, isEmpty);
        expect(provider.isEnrolled('legacy'), isFalse);
        expect(provider.isLoading, isFalse);
        expect(provider.errorMessage, isNull);
        await provider.loadDashboard();
        expect(await provider.enroll('blocked'), isFalse);
        expect(repository.dashboardRequests, hasLength(1));
        expect(repository.enrollmentRequests, isEmpty);

        provider.setAccountScope('account-a');
        final authenticatedLoad = provider.loadDashboard();
        expect(repository.dashboardRequests, hasLength(2));
        repository.dashboardRequests.last.complete(
          _dashboard('account-a-course'),
        );
        await authenticatedLoad;
        expect(provider.isEnrolled('account-a-course'), isTrue);
      },
    );

    test(
      'same account binding preserves cache, errors, and enrollment work',
      () async {
        final repository = _ControlledStudentLearningRepository();
        final provider = StudentLearningProvider(repository);
        addTearDown(provider.dispose);
        provider.setAccountScope('account-a');
        final initialLoad = provider.loadDashboard();
        repository.dashboardRequests.single.complete(_dashboard('course-a'));
        await initialLoad;
        var notifications = 0;
        provider.addListener(() => notifications++);

        provider.setAccountScope('account-a');

        expect(notifications, 0);
        expect(provider.isEnrolled('course-a'), isTrue);
        expect(provider.activities.single.id, 'activity-course-a');

        final refresh = provider.loadDashboard();
        repository.dashboardRequests.last.completeError(
          Exception('Refresh gagal'),
        );
        await refresh;
        provider.setAccountScope('account-a');
        expect(provider.errorMessage, 'Refresh gagal');
        expect(provider.enrollments.single.courseId, 'course-a');
        expect(provider.activities.single.id, 'activity-course-a');
        expect(provider.isEnrolled('course-a'), isTrue);

        final enrollment = provider.enroll('pending');
        provider.setAccountScope('account-a');
        expect(provider.isEnrolling('pending'), isTrue);
        repository.enrollmentRequests.single.result.completeError(
          Exception('Enrollment gagal'),
        );
        expect(await enrollment, isFalse);
        expect(provider.isEnrolling('pending'), isFalse);
      },
    );

    test(
      'different account clears old state even when its refresh fails',
      () async {
        final repository = _ControlledStudentLearningRepository();
        final provider = StudentLearningProvider(repository);
        addTearDown(provider.dispose);
        provider.setAccountScope('account-a');
        final initialLoad = provider.loadDashboard();
        repository.dashboardRequests.single.complete(_dashboard('course-a'));
        await initialLoad;
        final failedRefresh = provider.loadDashboard();
        repository.dashboardRequests.last.completeError(
          Exception('Kesalahan akun A'),
        );
        await failedRefresh;
        expect(provider.errorMessage, 'Kesalahan akun A');

        provider.setAccountScope('account-b');

        expect(provider.enrollments, isEmpty);
        expect(provider.activities, isEmpty);
        expect(provider.isEnrolled('course-a'), isFalse);
        expect(provider.errorMessage, isNull);
        expect(provider.isLoading, isFalse);
        final accountBLoad = provider.loadDashboard();
        repository.dashboardRequests.last.completeError(
          Exception('Kesalahan akun B'),
        );
        await accountBLoad;
        expect(provider.enrollments, isEmpty);
        expect(provider.activities, isEmpty);
        expect(provider.isEnrolled('course-a'), isFalse);
        expect(provider.errorMessage, 'Kesalahan akun B');
      },
    );

    for (final oldRequestFails in [false, true]) {
      test(
        'stale account load ${oldRequestFails ? 'failure' : 'success'} cannot finish the new account load',
        () async {
          final repository = _ControlledStudentLearningRepository();
          final provider = StudentLearningProvider(repository);
          addTearDown(provider.dispose);
          provider.setAccountScope('account-a');
          final accountALoad = provider.loadDashboard();
          provider.setAccountScope('account-b');
          expect(provider.isLoading, isFalse);
          final accountBLoad = provider.loadDashboard();

          if (oldRequestFails) {
            repository.dashboardRequests.first.completeError(
              Exception('Stale error A'),
            );
          } else {
            repository.dashboardRequests.first.complete(_dashboard('course-a'));
          }
          await accountALoad;

          expect(provider.isLoading, isTrue);
          expect(provider.errorMessage, isNull);
          expect(provider.enrollments, isEmpty);
          expect(provider.activities, isEmpty);
          expect(provider.isEnrolled('course-a'), isFalse);
          repository.dashboardRequests.last.complete(_dashboard('course-b'));
          await accountBLoad;
          expect(provider.isLoading, isFalse);
          expect(provider.enrollments.single.courseId, 'course-b');
          expect(provider.activities.single.id, 'activity-course-b');
        },
      );

      test(
        'stale enrollment ${oldRequestFails ? 'failure' : 'success'} preserves the new account busy course',
        () async {
          final repository = _ControlledStudentLearningRepository();
          final provider = StudentLearningProvider(repository);
          addTearDown(provider.dispose);
          provider.setAccountScope('account-a');
          final accountAEnrollment = provider.enroll('shared-course');
          expect(provider.isEnrolling('shared-course'), isTrue);

          provider.setAccountScope('account-b');
          expect(provider.isEnrolling('shared-course'), isFalse);
          final accountBEnrollment = provider.enroll('shared-course');
          expect(repository.enrollmentRequests, hasLength(2));
          if (oldRequestFails) {
            repository.enrollmentRequests.first.result.completeError(
              Exception('Stale enrollment A'),
            );
          } else {
            repository.enrollmentRequests.first.result.complete();
          }
          expect(await accountAEnrollment, isFalse);

          expect(provider.isEnrolling('shared-course'), isTrue);
          expect(provider.isEnrolled('shared-course'), isFalse);
          expect(provider.errorMessage, isNull);
          expect(repository.dashboardRequests, isEmpty);
          repository.enrollmentRequests.last.result.complete();
          await Future<void>.delayed(Duration.zero);
          expect(repository.dashboardRequests, hasLength(1));
          repository.dashboardRequests.single.complete(
            _dashboard('shared-course'),
          );
          expect(await accountBEnrollment, isTrue);
          expect(provider.isEnrolling('shared-course'), isFalse);
          expect(provider.isEnrolled('shared-course'), isTrue);
        },
      );

      test(
        'stale enrollment dashboard ${oldRequestFails ? 'failure' : 'success'} cannot replace the new account state',
        () async {
          final repository = _ControlledStudentLearningRepository();
          final provider = StudentLearningProvider(repository);
          addTearDown(provider.dispose);
          provider.setAccountScope('account-a');
          final accountAEnrollment = provider.enroll('shared-course');
          repository.enrollmentRequests.first.result.complete();
          await Future<void>.delayed(Duration.zero);
          expect(repository.dashboardRequests, hasLength(1));
          expect(provider.isLoading, isTrue);

          provider.setAccountScope('account-b');
          expect(provider.isLoading, isFalse);
          expect(provider.isEnrolled('shared-course'), isFalse);
          final accountBEnrollment = provider.enroll('shared-course');
          repository.enrollmentRequests.last.result.complete();
          await Future<void>.delayed(Duration.zero);
          expect(repository.dashboardRequests, hasLength(2));

          if (oldRequestFails) {
            repository.dashboardRequests.first.completeError(
              Exception('Stale dashboard A'),
            );
          } else {
            repository.dashboardRequests.first.complete(_dashboard('course-a'));
          }
          expect(await accountAEnrollment, isFalse);
          expect(provider.isLoading, isTrue);
          expect(provider.isEnrolling('shared-course'), isTrue);
          expect(provider.errorMessage, isNull);
          expect(provider.enrollments, isEmpty);
          expect(provider.activities, isEmpty);
          expect(provider.isEnrolled('course-a'), isFalse);

          repository.dashboardRequests.last.complete(
            _dashboard('shared-course'),
          );
          expect(await accountBEnrollment, isTrue);
          expect(provider.isLoading, isFalse);
          expect(provider.isEnrolling('shared-course'), isFalse);
          expect(provider.enrollments.single.courseId, 'shared-course');
          expect(provider.activities.single.id, 'activity-shared-course');
        },
      );
    }

    test(
      'binding null invalidates pending load and enrollment responses',
      () async {
        final repository = _ControlledStudentLearningRepository();
        final provider = StudentLearningProvider(repository);
        addTearDown(provider.dispose);
        provider.setAccountScope('account-a');
        final pendingLoad = provider.loadDashboard();
        final pendingEnrollment = provider.enroll('course-a');
        expect(provider.isLoading, isTrue);
        expect(provider.isEnrolling('course-a'), isTrue);

        provider.setAccountScope(null);
        expect(provider.isLoading, isFalse);
        expect(provider.isEnrolling('course-a'), isFalse);
        repository.dashboardRequests.single.complete(_dashboard('course-a'));
        repository.enrollmentRequests.single.result.complete();
        await pendingLoad;
        expect(await pendingEnrollment, isFalse);
        expect(provider.enrollments, isEmpty);
        expect(provider.activities, isEmpty);
        expect(provider.errorMessage, isNull);
        expect(provider.isEnrolled('course-a'), isFalse);
        await provider.loadDashboard();
        expect(await provider.enroll('course-a'), isFalse);
        expect(repository.dashboardRequests, hasLength(1));
        expect(repository.enrollmentRequests, hasLength(1));
      },
    );

    testWidgets(
      'auth proxy clears account cache before the next account renders',
      (tester) async {
        final auth = AuthProvider(_ImmediateAuthRepository());
        addTearDown(auth.dispose);
        final repository = _ControlledStudentLearningRepository();
        final learning = StudentLearningProvider(repository);
        final observed =
            <
              ({
                String? accountId,
                List<String> courseIds,
                List<String> activityIds,
              })
            >[];
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: auth),
              ChangeNotifierProxyProvider<
                AuthProvider,
                StudentLearningProvider
              >(
                lazy: false,
                create: (_) => learning,
                update: (_, currentAuth, previous) {
                  final value = previous ?? learning;
                  final profile = currentAuth.profile;
                  final id = profile?.id?.trim();
                  value.setAccountScope(
                    profile == null
                        ? null
                        : id?.isNotEmpty == true
                        ? 'id:$id'
                        : 'nim:${profile.nim}',
                  );
                  return value;
                },
              ),
            ],
            child: MaterialApp(
              home: Builder(
                builder: (context) {
                  final currentAuth = context.watch<AuthProvider>();
                  final currentLearning = context
                      .watch<StudentLearningProvider>();
                  observed.add((
                    accountId: currentAuth.profile?.id,
                    courseIds: currentLearning.enrollments
                        .map((course) => course.courseId)
                        .toList(),
                    activityIds: currentLearning.activities
                        .map((activity) => activity.id)
                        .toList(),
                  ));
                  return Text(
                    '${currentAuth.profile?.id ?? 'signed-out'} | '
                    '${currentLearning.enrollments.map((course) => course.courseId).join(',')} | '
                    '${currentLearning.errorMessage ?? ''}',
                    key: const ValueKey('account-learning-state'),
                  );
                },
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        auth.updateProfile(_authProfileA);
        await tester.pump();
        expect(tester.takeException(), isNull);
        final accountALoad = learning.loadDashboard();
        repository.dashboardRequests.single.complete(_dashboard('course-a'));
        await accountALoad;
        await tester.pump();
        expect(find.text('account-a | course-a | '), findsOneWidget);

        await auth.signOut();
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(learning.enrollments, isEmpty);
        expect(learning.activities, isEmpty);
        auth.updateProfile(_authProfileB);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.text('account-b |  | '), findsOneWidget);
        expect(learning.isEnrolled('course-a'), isFalse);

        final accountBLoad = learning.loadDashboard();
        repository.dashboardRequests.last.completeError(
          Exception('Refresh akun B gagal'),
        );
        await accountBLoad;
        await tester.pump();
        expect(
          find.text('account-b |  | Refresh akun B gagal'),
          findsOneWidget,
        );
        final accountBSnapshots = observed.where(
          (snapshot) => snapshot.accountId == 'account-b',
        );
        expect(accountBSnapshots, isNotEmpty);
        expect(
          accountBSnapshots.every(
            (snapshot) =>
                snapshot.courseIds.isEmpty && snapshot.activityIds.isEmpty,
          ),
          isTrue,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}

const _authProfileA = UserProfile(
  id: 'account-a',
  nim: '11111',
  fullName: 'Pelajar A',
);
const _authProfileB = UserProfile(
  id: 'account-b',
  nim: '22222',
  fullName: 'Pelajar B',
);

class _ImmediateAuthRepository implements AuthRepository {
  @override
  Future<UserProfile> signIn({
    required String nim,
    required String password,
  }) async => _authProfileA;

  @override
  Future<void> signOut() async {}
}

class _ControlledStudentLearningRepository
    implements StudentLearningRepository {
  final dashboardRequests = <Completer<StudentLearningDashboardData>>[];
  final enrollmentRequests = <({String courseId, Completer<void> result})>[];

  @override
  Future<StudentLearningDashboardData> getDashboard() {
    final request = Completer<StudentLearningDashboardData>();
    dashboardRequests.add(request);
    return request.future;
  }

  @override
  Future<void> enroll(String courseId) {
    final request = Completer<void>();
    enrollmentRequests.add((courseId: courseId, result: request));
    return request.future;
  }
}

StudentLearningDashboardData _dashboard(String courseId) => (
  enrollments: [_enrollment(courseId, 40)],
  activities: [_activity('activity-$courseId', 'course_enrolled')],
);

class _FakeStudentLearningRepository implements StudentLearningRepository {
  final List<Map<String, dynamic>> enrollmentRows = [];
  final List<Map<String, dynamic>> activityRows = [];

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
  Future<void> enroll(String courseId) async {
    if (enrollmentRows.any((row) => row['course_id'] == courseId)) return;

    enrollmentRows.add(_enrollment(courseId, 0));
    activityRows.insert(
      0,
      _activity('activity-${activityRows.length + 1}', 'course_enrolled'),
    );
  }
}

Map<String, dynamic> _enrollment(String courseId, int progress) => {
  'course_id': courseId,
  'progress_percent': progress,
  'enrolled_at': '2026-10-20T00:00:00Z',
  'courses': {
    'id': courseId,
    'title': 'Dasar Python',
    'categories': {'name': 'Pemrograman'},
  },
};

Map<String, dynamic> _activity(String id, String type) => {
  'id': id,
  'activity_type': type,
  'title': 'Mulai mengikuti kursus Dasar Python',
  'created_at': '2026-10-20T00:00:00Z',
  'courses': {'title': 'Dasar Python'},
};
