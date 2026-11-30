import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:si_learning/features/auth/domain/models/user_profile.dart';
import 'package:si_learning/features/dashboard/data/repositories/notification_inbox_preferences.dart';
import 'package:si_learning/features/dashboard/data/repositories/student_learning_repository.dart';
import 'package:si_learning/features/dashboard/domain/models/student_learning_data.dart';
import 'package:si_learning/features/dashboard/presentation/providers/student_learning_provider.dart';
import 'package:si_learning/features/dashboard/presentation/screens/student_notifications_screen.dart';
import 'package:si_learning/features/users/presentation/screens/notification_settings_screen.dart';

const _studentA = UserProfile(
  id: 'student-a',
  nim: '12345',
  fullName: 'Siswa A',
);
const _studentB = UserProfile(
  id: 'student-b',
  nim: '12345',
  fullName: 'Siswa B',
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('uses real activities, sorts dates, and filters unread items', (
    tester,
  ) async {
    final repository = _InboxRepository([
      _activity(
        'enrolled',
        'course_enrolled',
        'Mulai kursus Basis Data',
        '2026-10-20T10:00:00Z',
      ),
      _activity(
        'progress',
        'course_progress',
        'Menyelesaikan materi ERD',
        '2026-10-25T10:00:00Z',
      ),
      _activity(
        'progress',
        'course_progress',
        'Menyelesaikan materi ERD',
        '2026-10-25T10:00:00Z',
      ),
    ]);
    final provider = await _learning(repository);
    await _showInbox(tester, provider);

    expect(_count(tester), '2 belum dibaca dari 2 notifikasi');
    expect(
      tester
          .getTopLeft(find.byKey(const ValueKey('notification-card-progress')))
          .dy,
      lessThan(
        tester
            .getTopLeft(
              find.byKey(const ValueKey('notification-card-enrolled')),
            )
            .dy,
      ),
    );
    await _tap(
      tester,
      find.byKey(const ValueKey('notification-read-progress')),
    );
    expect(_count(tester), '1 belum dibaca dari 2 notifikasi');
    await _tap(
      tester,
      find.byKey(const ValueKey('notifications-filter-unread')),
    );
    expect(
      find.byKey(const ValueKey('notification-card-progress')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('notification-card-enrolled')),
      findsOneWidget,
    );

    await _tap(tester, find.byKey(const ValueKey('notifications-mark-all')));
    expect(find.text('Semua sudah dibaca'), findsOneWidget);
    expect(repository.requests, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'read status survives reopening and stays isolated by id and nim',
    (tester) async {
      final provider = await _learning(_InboxRepository(_sampleActivities()));
      await _showInbox(tester, provider);
      await _tap(tester, find.byKey(const ValueKey('notifications-mark-all')));
      await tester.pumpWidget(const SizedBox.shrink());
      await _showInbox(tester, provider);
      expect(_count(tester), '0 belum dibaca dari 2 notifikasi');

      await _showInbox(tester, provider, profile: _studentB);
      expect(_count(tester), '2 belum dibaca dari 2 notifikasi');
      const nimOnlyA = UserProfile(nim: 'nim-a', fullName: 'Tanpa id A');
      const nimOnlyB = UserProfile(nim: 'nim-b', fullName: 'Tanpa id B');
      await _showInbox(tester, provider, profile: nimOnlyA);
      await _tap(tester, find.byKey(const ValueKey('notifications-mark-all')));
      await _showInbox(tester, provider, profile: nimOnlyB);
      expect(_count(tester), '2 belum dibaca dari 2 notifikasi');
      await _showInbox(tester, provider, profile: nimOnlyA);
      expect(_count(tester), '0 belum dibaca dari 2 notifikasi');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'clearing notifications confirms, persists, and can be restored',
    (tester) async {
      final provider = await _learning(_InboxRepository(_sampleActivities()));
      await _showInbox(tester, provider);
      await _tap(tester, find.byKey(const ValueKey('notifications-clear-all')));
      expect(find.text('Hapus semua notifikasi?'), findsOneWidget);
      await _tap(tester, find.widgetWithText(FilledButton, 'Hapus semua'));
      expect(find.text('Daftar notifikasi sudah bersih'), findsOneWidget);
      expect(provider.activities, hasLength(2));

      await tester.pumpWidget(const SizedBox.shrink());
      await _showInbox(tester, provider);
      expect(_count(tester), '0 belum dibaca dari 0 notifikasi');
      await _tap(tester, find.text('Tampilkan kembali notifikasi'));
      expect(_count(tester), '2 belum dibaca dari 2 notifikasi');

      await _tap(
        tester,
        find.byKey(const ValueKey('notification-delete-progress')),
      );
      expect(
        find.byKey(const ValueKey('notification-card-progress')),
        findsNothing,
      );
      await _tap(tester, find.text('Urungkan'));
      expect(
        find.byKey(const ValueKey('notification-card-progress')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'settings save controls actual categories and preserves read status',
    (tester) async {
      final provider = await _learning(_InboxRepository(_sampleActivities()));
      await _showInbox(tester, provider);
      await _tap(
        tester,
        find.byKey(const ValueKey('notification-read-enrolled')),
      );
      await _tap(
        tester,
        find.widgetWithText(OutlinedButton, 'Pengaturan notifikasi'),
      );
      expect(find.byType(NotificationSettingsScreen), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('notification-settings-learning-progress')),
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('notification-settings-save')),
      );

      expect(find.byType(NotificationSettingsScreen), findsNothing);
      expect(
        find.byKey(const ValueKey('notification-card-progress')),
        findsNothing,
      );
      expect(_count(tester), '0 belum dibaca dari 1 notifikasi');
      final preferences = NotificationInboxPreferences(_studentA);
      expect((await preferences.loadSettings()).learningProgress, isFalse);
      await preferences.saveSettings(const NotificationInboxSettings());
      await tester.pumpAndSettle();
      expect(_count(tester), '1 belum dibaca dari 2 notifikasi');

      await _showInbox(tester, provider, profile: _studentB);
      expect(_count(tester), '2 belum dibaca dari 2 notifikasi');
      expect(
        (await NotificationInboxPreferences(
          _studentB,
        ).loadSettings()).learningProgress,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('custom settings callback reloads scoped category preferences', (
    tester,
  ) async {
    final provider = await _learning(_InboxRepository(_sampleActivities()));
    var settingsOpened = 0;
    await _showInbox(
      tester,
      provider,
      onSettings: () async {
        settingsOpened++;
        await NotificationInboxPreferences(_studentA).saveSettings(
          const NotificationInboxSettings(
            courseActivity: false,
            learningProgress: false,
          ),
        );
      },
    );
    await _tap(
      tester,
      find.widgetWithText(OutlinedButton, 'Pengaturan notifikasi'),
    );
    expect(settingsOpened, 1);
    expect(find.text('Notifikasi sedang dijeda'), findsOneWidget);
    expect(_count(tester), '0 belum dibaca dari 0 notifikasi');
    expect(tester.takeException(), isNull);
  });

  testWidgets('two inbox instances synchronize read and deleted state', (
    tester,
  ) async {
    final provider = await _learning(_InboxRepository(_sampleActivities()));
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(
          home: Scaffold(
            body: Row(
              children: [
                Expanded(
                  child: StudentNotificationsScreen(
                    key: ValueKey('inbox-first'),
                    profile: _studentA,
                  ),
                ),
                Expanded(
                  child: StudentNotificationsScreen(
                    key: ValueKey('inbox-second'),
                    profile: _studentA,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Finder inside(String inbox, String child) => find.descendant(
      of: find.byKey(ValueKey(inbox)),
      matching: find.byKey(ValueKey(child)),
    );
    await _tap(tester, inside('inbox-first', 'notification-read-progress'));
    expect(
      tester
          .widget<Text>(inside('inbox-second', 'notifications-unread-count'))
          .data,
      '1 belum dibaca dari 2 notifikasi',
    );
    await _tap(tester, inside('inbox-first', 'notification-delete-progress'));
    expect(inside('inbox-second', 'notification-card-progress'), findsNothing);
    expect(
      tester
          .widget<Text>(inside('inbox-second', 'notifications-unread-count'))
          .data,
      '1 belum dibaca dari 1 notifikasi',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('empty inbox browses courses and failed refresh can retry', (
    tester,
  ) async {
    final repository = _InboxRepository([]);
    final provider = await _learning(repository);
    var browsed = 0;
    await _showInbox(tester, provider, onBrowseCourses: () => browsed++);
    expect(find.text('Belum ada notifikasi'), findsOneWidget);
    await _tap(tester, find.widgetWithText(FilledButton, 'Jelajah Ilmu'));
    expect(browsed, 1);

    repository.error = 'Koneksi terputus.';
    await _tap(tester, find.widgetWithText(OutlinedButton, 'Perbarui'));
    expect(find.text('Notifikasi belum bisa dimuat'), findsOneWidget);
    expect(find.text('Belum ada notifikasi'), findsNothing);
    repository.error = null;
    repository.rows.addAll(_sampleActivities());
    await _tap(tester, find.text('Coba lagi'));
    expect(_count(tester), '2 belum dibaca dari 2 notifikasi');
    expect(repository.requests, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pending backend load shows progress and waits for real data', (
    tester,
  ) async {
    final repository = _InboxRepository([]);
    final pending = Completer<StudentLearningDashboardData>();
    repository.pending = pending;
    final provider = StudentLearningProvider(repository);
    addTearDown(provider.dispose);
    final loading = provider.loadDashboard();
    await _showInbox(tester, provider, settle: false);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Belum ada notifikasi'), findsNothing);

    pending.complete((
      enrollments: <Map<String, dynamic>>[],
      activities: _sampleActivities(),
    ));
    await loading;
    await tester.pumpAndSettle();
    expect(_count(tester), '2 belum dibaca dari 2 notifikasi');
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('inbox and settings support narrow layouts with larger text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final provider = await _learning(
      _InboxRepository([
        _activity(
          'long',
          'course_progress',
          'Menyelesaikan materi Analisis dan Perancangan Sistem Informasi Akademik',
          null,
        ),
      ]),
    );
    await _showInbox(tester, provider);
    expect(find.text('Waktu aktivitas tidak tersedia'), findsOneWidget);
    await _scrollThrough(tester, 'student-notifications-list');
    await _tap(
      tester,
      find.widgetWithText(OutlinedButton, 'Pengaturan notifikasi'),
    );
    await _scrollThrough(tester, 'notification-settings-list');
    await _tap(
      tester,
      find.byKey(const ValueKey('notification-settings-save')),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings without an account never use shared global preferences', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: NotificationSettingsScreen()),
    );
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Identitas akun belum tersedia. Buka pengaturan melalui profil setelah masuk.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('notification-settings-save')),
          )
          .onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });
}

Future<StudentLearningProvider> _learning(_InboxRepository repository) async {
  final provider = StudentLearningProvider(repository);
  addTearDown(provider.dispose);
  await provider.loadDashboard();
  return provider;
}

Future<void> _showInbox(
  WidgetTester tester,
  StudentLearningProvider provider, {
  UserProfile profile = _studentA,
  VoidCallback? onBrowseCourses,
  Future<void> Function()? onSettings,
  bool settle = true,
}) async {
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider,
      child: MaterialApp(
        home: Scaffold(
          body: StudentNotificationsScreen(
            profile: profile,
            onBrowseCourses: onBrowseCourses,
            onSettings: onSettings,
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
}

String? _count(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('notifications-unread-count')))
    .data;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _scrollThrough(WidgetTester tester, String key) async {
  expect(tester.takeException(), isNull);
  final scrollable = tester.state<ScrollableState>(
    find
        .descendant(
          of: find.byKey(ValueKey(key)),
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
}

class _InboxRepository implements StudentLearningRepository {
  _InboxRepository(List<Map<String, dynamic>> activities)
    : rows = [...activities];
  final List<Map<String, dynamic>> rows;
  String? error;
  Completer<StudentLearningDashboardData>? pending;
  int requests = 0;

  @override
  Future<StudentLearningDashboardData> getDashboard() async {
    requests++;
    if (pending != null) return pending!.future;
    if (error != null) throw Exception(error);
    return (enrollments: <Map<String, dynamic>>[], activities: [...rows]);
  }

  @override
  Future<void> enroll(String courseId) async {}
}

List<Map<String, dynamic>> _sampleActivities() => [
  _activity(
    'enrolled',
    'course_enrolled',
    'Mulai kursus Basis Data',
    '2026-10-20T10:00:00Z',
  ),
  _activity(
    'progress',
    'course_progress',
    'Menyelesaikan materi ERD',
    '2026-10-25T10:00:00Z',
  ),
];

Map<String, dynamic> _activity(
  String id,
  String type,
  String title,
  String? createdAt,
) => {
  'id': id,
  'activity_type': type,
  'title': title,
  'created_at': createdAt,
  'courses': {'title': 'Basis Data Akademik'},
};
