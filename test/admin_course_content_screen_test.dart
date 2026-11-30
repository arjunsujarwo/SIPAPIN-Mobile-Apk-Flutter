import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:si_learning/features/courses/data/repositories/course_learning_repository.dart';
import 'package:si_learning/features/courses/domain/models/course.dart';
import 'package:si_learning/features/courses/domain/models/course_learning_content.dart';
import 'package:si_learning/features/courses/presentation/providers/course_learning_provider.dart';
import 'package:si_learning/features/courses/presentation/screens/admin_course_content_screen.dart';
import 'package:si_learning/features/courses/presentation/screens/admin_lesson_editor_screen.dart';
import 'package:si_learning/features/courses/presentation/screens/course_lesson_preview_screen.dart';
import 'package:si_learning/features/courses/presentation/widgets/lesson_text_format.dart';
import 'package:si_learning/features/dashboard/data/repositories/student_learning_repository.dart';
import 'package:si_learning/features/dashboard/domain/models/student_learning_data.dart';
import 'package:si_learning/features/dashboard/presentation/providers/student_learning_provider.dart';

void main() {
  group('AdminCourseContentScreen', () {
    testWidgets('formats selected lesson text and saves it for students', (
      tester,
    ) async {
      final harness = await _mount(tester);
      await _tap(tester, 'add-lesson');
      await _enter(tester, 'lesson-title', 'Materi format');
      await _enter(tester, 'lesson-content', 'Teks penting');
      final controller = _field(tester, 'lesson-content').controller!;
      controller.selection = const TextSelection(
        baseOffset: 5,
        extentOffset: 12,
      );
      await _tap(tester, 'lesson-bold');
      expect(controller.text, 'Teks **penting**');
      await _tap(tester, 'save-lesson');
      final saved = LessonTextFormat.decode(
        harness.repository.saves.single.contentText,
      );
      expect(saved.formatted, isTrue);
      expect(saved.toSpan(const TextStyle()).toPlainText(), 'Teks penting');
      expect(tester.takeException(), isNull);
    });
    testWidgets('loads scoped admin content and filters lessons', (
      tester,
    ) async {
      final harness = await _mount(tester);

      expect(harness.repository.adminLoads, ['course-1']);
      expect(
        find.byKey(const ValueKey('edit-lesson-lesson-1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('edit-lesson-lesson-2')),
        findsOneWidget,
      );
      expect(harness.parent.adminLessons, isEmpty);
      final scoped = tester
          .element(find.byKey(const ValueKey('edit-lesson-lesson-1')))
          .read<CourseLearningProvider>();
      expect(scoped, isNot(same(harness.parent)));
      expect(scoped.adminLessons, hasLength(2));

      await _enter(tester, 'filter-lessons', 'Model data');
      expect(find.byKey(const ValueKey('edit-lesson-lesson-1')), findsNothing);
      expect(
        find.byKey(const ValueKey('edit-lesson-lesson-2')),
        findsOneWidget,
      );
      expect(harness.repository.studentLoads, 0);
    });

    testWidgets('creates a draft with custom SI reflection data', (
      tester,
    ) async {
      final harness = await _mount(tester);
      await _tap(tester, 'add-lesson');
      await _enter(tester, 'lesson-title', 'Menggali kebutuhan pengguna');
      await _enter(
        tester,
        'lesson-content',
        'Validasi kebutuhan bersama pengguna.',
      );
      await _enter(tester, 'lesson-order', '3');
      await _tap(tester, 'add-reflection');
      await _enter(tester, 'reflection-role-0', 'Analis kebutuhan');
      await _enter(
        tester,
        'reflection-prompt-0',
        'Siapa pengguna utama sistem KRS?',
      );
      await _enter(
        tester,
        'reflection-inspiration-0',
        'Mahasiswa dan dosen pembimbing.',
      );
      await _tap(tester, 'save-lesson');

      expect(find.byType(AdminLessonEditorScreen), findsNothing);
      final saved = harness.repository.saves.single;
      expect(saved.id, isNull);
      expect(saved.courseId, 'course-1');
      expect(saved.title, 'Menggali kebutuhan pengguna');
      expect(saved.sortOrder, 3);
      expect(saved.isPublished, isFalse);
      expect(saved.reflectionPrompts.single.toJson(), {
        'role': 'Analis kebutuhan',
        'prompt': 'Siapa pengguna utama sistem KRS?',
        'inspiration': 'Mahasiswa dan dosen pembimbing.',
      });
      expect(harness.repository.lessons, hasLength(3));
    });

    testWidgets(
      'invalid URLs, order, and empty published content stay in editor',
      (tester) async {
        final harness = await _mount(tester);
        await _tap(tester, 'add-lesson');
        await _enter(tester, 'lesson-title', 'Materi valid');
        await _enter(tester, 'lesson-video', 'http://contoh.com/video');
        await _enter(tester, 'lesson-order', '-1');
        await _tap(tester, 'save-lesson');

        expect(
          find.textContaining('Gunakan URL HTTPS yang valid'),
          findsWidgets,
        );
        expect(
          find.text('Urutan harus berupa bilangan bulat 0–9999.'),
          findsWidgets,
        );
        expect(harness.repository.saves, isEmpty);
        expect(find.byType(AdminLessonEditorScreen), findsOneWidget);

        await _enter(tester, 'lesson-video', '');
        await _enter(tester, 'lesson-order', '3');
        await _tap(tester, 'lesson-published');
        await _tap(tester, 'save-lesson');

        expect(
          find.text(
            'Isi materi, video, atau bahan belajar wajib tersedia untuk diterbitkan.',
          ),
          findsWidgets,
        );
        expect(harness.repository.saves, isEmpty);
        expect(_field(tester, 'lesson-title').controller!.text, 'Materi valid');
      },
    );

    testWidgets(
      'server save failures preserve entered values and allow retry',
      (tester) async {
        final repository = _AdminRepository()..failSave = true;
        await _mount(tester, repository: repository);
        await _tap(tester, 'add-lesson');
        await _enter(
          tester,
          'lesson-title',
          'Draft yang tetap tersimpan di editor',
        );
        await _enter(
          tester,
          'lesson-content',
          'Catatan rancangan proses bisnis.',
        );
        await _tap(tester, 'save-lesson');

        expect(find.byKey(const ValueKey('lesson-save-error')), findsOneWidget);
        expect(find.text('Server belum dapat menyimpan materi.'), findsWidgets);
        expect(
          _field(tester, 'lesson-title').controller!.text,
          'Draft yang tetap tersimpan di editor',
        );
        expect(
          _field(tester, 'lesson-content').controller!.text,
          'Catatan rancangan proses bisnis.',
        );
        expect(repository.lessons, hasLength(2));

        repository.failSave = false;
        await _tap(tester, 'save-lesson');
        expect(find.byType(AdminLessonEditorScreen), findsNothing);
        expect(repository.lessons, hasLength(3));
        expect(repository.saves, hasLength(2));
      },
    );

    testWidgets(
      'edits existing reflection without losing publication or content',
      (tester) async {
        final harness = await _mount(tester);
        await _tap(tester, 'edit-lesson-lesson-1');

        expect(
          _field(tester, 'lesson-title').controller!.text,
          'Proses bisnis KRS',
        );
        expect(
          _field(tester, 'reflection-role-0').controller!.text,
          'Analis sistem',
        );
        expect(
          _field(tester, 'reflection-prompt-0').controller!.text,
          'Di mana proses persetujuan KRS terhambat?',
        );
        await _enter(
          tester,
          'reflection-prompt-0',
          'Bagaimana mahasiswa melacak status KRS?',
        );
        await _tap(tester, 'save-lesson');

        final saved = harness.repository.saves.single;
        expect(saved.id, 'lesson-1');
        expect(saved.isPublished, isTrue);
        expect(
          saved.contentText,
          'Petakan aktor, aktivitas, masukan, dan keluaran proses.',
        );
        expect(
          saved.reflectionPrompts.single.prompt,
          'Bagaimana mahasiswa melacak status KRS?',
        );
        expect(
          saved.reflectionPrompts.single.inspiration,
          'Petakan mahasiswa, dosen, dan bagian akademik.',
        );
      },
    );

    testWidgets(
      'draft preview uses supplied data without enrollment or progress writes',
      (tester) async {
        final harness = await _mount(tester);
        await _tap(tester, 'preview-lesson-lesson-2');

        expect(find.byType(CourseLessonPreviewScreen), findsOneWidget);
        expect(
          find.text(
            'Hubungkan entitas, atribut, dan relasi sesuai kebutuhan bisnis.',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('complete-lesson')), findsNothing);
        expect(harness.repository.studentLoads, 0);
        expect(harness.repository.completeCalls, 0);
        expect(harness.repository.saves, isEmpty);
        expect(harness.dashboardRepository.loads, 0);
        expect(harness.dashboardRepository.enrollCalls, 0);
      },
    );

    testWidgets(
      'publishes and returns a lesson to draft using its saved fields',
      (tester) async {
        final harness = await _mount(tester);
        await _tap(tester, 'publish-lesson-lesson-2');
        expect(harness.repository.saves.single.id, 'lesson-2');
        expect(harness.repository.saves.single.isPublished, isTrue);
        expect(harness.repository.lessons[1]['is_published'], isTrue);

        await _tap(tester, 'publish-lesson-lesson-2');
        expect(harness.repository.saves.last.isPublished, isFalse);
        expect(
          harness.repository.saves.last.contentText,
          'Hubungkan entitas, atribut, dan relasi sesuai kebutuhan bisnis.',
        );
        expect(harness.repository.lessons[1]['is_published'], isFalse);
      },
    );

    testWidgets('deletion requires confirmation and reloads the admin list', (
      tester,
    ) async {
      final harness = await _mount(tester);
      await _tap(tester, 'delete-lesson-lesson-1');
      await tester.tap(find.widgetWithText(TextButton, 'Batal'));
      await tester.pumpAndSettle();
      expect(harness.repository.deletes, isEmpty);
      expect(
        find.byKey(const ValueKey('edit-lesson-lesson-1')),
        findsOneWidget,
      );

      await _tap(tester, 'delete-lesson-lesson-1');
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();
      expect(harness.repository.deletes, ['lesson-1']);
      expect(find.byKey(const ValueKey('edit-lesson-lesson-1')), findsNothing);
      expect(harness.repository.lessons, hasLength(1));
    });

    testWidgets(
      'validates focus duration boundaries and persists course settings',
      (tester) async {
        final harness = await _mount(tester);
        await _tap(tester, 'learning-settings');
        expect(_field(tester, 'focus-duration').controller!.text, '10');
        await _enter(tester, 'focus-duration', '4');
        await _tap(tester, 'save-settings');
        expect(
          find.text('Durasi fokus harus berupa bilangan bulat 5–60 menit.'),
          findsWidgets,
        );
        expect(harness.repository.settingsSaves, isEmpty);

        await _enter(tester, 'focus-duration', '61');
        await _tap(tester, 'save-settings');
        expect(harness.repository.settingsSaves, isEmpty);
        await _enter(tester, 'focus-duration', '25');
        await _tap(tester, 'save-settings');

        expect(harness.repository.settingsSaves, [
          (courseId: 'course-1', minutes: 25),
        ]);
        expect(find.byType(AlertDialog), findsNothing);
        await _tap(tester, 'learning-settings');
        expect(_field(tester, 'focus-duration').controller!.text, '25');
      },
    );

    testWidgets(
      'legacy backend blocks mutations while retaining read-only preview',
      (tester) async {
        final repository = _AdminRepository()..legacyBackend = true;
        await _mount(tester, repository: repository);

        expect(
          find.byKey(const ValueKey('authoring-upgrade-required')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<FilledButton>(find.byKey(const ValueKey('add-lesson')))
              .onPressed,
          isNull,
        );
        expect(
          tester
              .widget<TextButton>(
                find.byKey(const ValueKey('publish-lesson-lesson-1')),
              )
              .onPressed,
          isNull,
        );
        expect(
          tester
              .widget<TextButton>(
                find.byKey(const ValueKey('delete-lesson-lesson-1')),
              )
              .onPressed,
          isNull,
        );
        await _tap(tester, 'preview-lesson-lesson-2');
        expect(find.byType(CourseLessonPreviewScreen), findsOneWidget);
        expect(repository.studentLoads, 0);
        expect(repository.saves, isEmpty);
        expect(repository.deletes, isEmpty);
      },
    );

    testWidgets('course management does not expose arena authoring', (
      tester,
    ) async {
      final harness = await _mount(tester);
      expect(find.byKey(const ValueKey('games-tab')), findsNothing);
      expect(find.byKey(const ValueKey('add-challenge')), findsNothing);
      expect(
        find.byKey(const ValueKey('edit-lesson-lesson-1')),
        findsOneWidget,
      );
      expect(harness.repository.challengeSaves, isEmpty);
      expect(harness.repository.challengeDeletes, isEmpty);
    });

    testWidgets(
      'supports mobile layout and enlarged text through editor and preview',
      (tester) async {
        await _mount(tester, size: const Size(320, 900), textScale: 1.3);
        expect(tester.takeException(), isNull);
        await _tap(tester, 'add-lesson');
        await _enter(tester, 'lesson-title', 'Alur akademik kampus');
        await _enter(
          tester,
          'lesson-content',
          'Amati pengguna dan proses sebelum merancang solusi.',
        );
        expect(tester.takeException(), isNull);
        await _tap(tester, 'preview-lesson');
        expect(find.byType(CourseLessonPreviewScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

const _course = Course(
  id: 'course-1',
  title: 'Analisis dan Perancangan Sistem',
  slug: 'analisis-perancangan',
  status: 'published',
  categoryName: 'Sistem Informasi',
);

TextFormField _field(WidgetTester tester, String key) =>
    tester.widget<TextFormField>(find.byKey(ValueKey(key)));

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  if (finder.evaluate().isEmpty) {
    // Admin lists build rows lazily, including after a taller mobile header.
    final outerScrollable = find.byType(Scrollable).first;
    tester.state<ScrollableState>(outerScrollable).position.jumpTo(0);
    await tester.pumpAndSettle();
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        250,
        scrollable: outerScrollable,
        maxScrolls: 30,
      );
      await tester.pumpAndSettle();
    }
  }
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String key, String text) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.enterText(finder, text);
  await tester.pumpAndSettle();
}

Future<_Harness> _mount(
  WidgetTester tester, {
  _AdminRepository? repository,
  Size size = const Size(1280, 1000),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final source = repository ?? _AdminRepository();
  final parent = CourseLearningProvider(source);
  final dashboardRepository = _DashboardRepository();
  final dashboard = StudentLearningProvider(dashboardRepository);
  addTearDown(parent.dispose);
  addTearDown(dashboard.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: parent),
        ChangeNotifierProvider.value(value: dashboard),
      ],
      child: MaterialApp(
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B5B)),
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const AdminCourseContentScreen(course: _course),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return _Harness(source, parent, dashboardRepository);
}

class _Harness {
  _Harness(this.repository, this.parent, this.dashboardRepository);
  final _AdminRepository repository;
  final CourseLearningProvider parent;
  final _DashboardRepository dashboardRepository;
}

class _SavedLesson {
  _SavedLesson({
    required this.id,
    required this.courseId,
    required this.title,
    required this.contentText,
    required this.sortOrder,
    required this.isPublished,
    required this.reflectionPrompts,
  });
  final String? id;
  final String courseId;
  final String title;
  final String contentText;
  final int sortOrder;
  final bool isPublished;
  final List<LessonReflection> reflectionPrompts;
}

class _SavedChallenge {
  _SavedChallenge({
    required this.id,
    required this.courseId,
    required this.lessonId,
    required this.title,
    required this.solutionBlocks,
    required this.sortOrder,
    required this.isPublished,
  });
  final String? id;
  final String courseId;
  final String lessonId;
  final String title;
  final List<String> solutionBlocks;
  final int sortOrder;
  final bool isPublished;
}

class _AdminRepository implements CourseLearningRepository {
  final adminLoads = <String>[];
  final saves = <_SavedLesson>[];
  final deletes = <String>[];
  final settingsSaves = <({String courseId, int minutes})>[];
  final challengeSaves = <_SavedChallenge>[];
  final challengeDeletes = <String>[];
  bool failSave = false;
  bool legacyBackend = false;
  int studentLoads = 0;
  int completeCalls = 0;
  int focusDuration = 10;
  final lessons = <Map<String, dynamic>>[
    {
      'id': 'lesson-1',
      'course_id': 'course-1',
      'title': 'Proses bisnis KRS',
      'description': 'Kenali aktor dan alur persetujuan KRS.',
      'content_text': 'Petakan aktor, aktivitas, masukan, dan keluaran proses.',
      'video_url': null,
      'resource_url': null,
      'sort_order': 1,
      'is_published': true,
      'reflection_prompts': [
        {
          'role': 'Analis sistem',
          'prompt': 'Di mana proses persetujuan KRS terhambat?',
          'inspiration': 'Petakan mahasiswa, dosen, dan bagian akademik.',
        },
      ],
    },
    {
      'id': 'lesson-2',
      'course_id': 'course-1',
      'title': 'Model data akademik',
      'description': 'Terjemahkan kebutuhan menjadi model data.',
      'content_text':
          'Hubungkan entitas, atribut, dan relasi sesuai kebutuhan bisnis.',
      'video_url': null,
      'resource_url': null,
      'sort_order': 2,
      'is_published': false,
      'reflection_prompts': <Map<String, dynamic>>[],
    },
  ];
  final challenges = <Map<String, dynamic>>[
    {
      'id': 'challenge-1',
      'course_id': 'course-1',
      'lesson_id': 'lesson-1',
      'title': 'Misi alur KRS',
      'description': 'Bantu robot bergerak mengikuti alur sistem.',
      'available_blocks': [
        'move_forward',
        'turn_left',
        'turn_right',
        'say_hello',
      ],
      'solution_blocks': ['move_forward'],
      'sort_order': 1,
      'is_published': true,
    },
  ];

  @override
  Future<Map<String, dynamic>> loadAdminContent(String courseId) async {
    adminLoads.add(courseId);
    return {
      'lessons': lessons
          .map((lesson) => Map<String, dynamic>.from(lesson))
          .toList(),
      'challenges': challenges
          .map((challenge) => Map<String, dynamic>.from(challenge))
          .toList(),
      if (!legacyBackend) 'settings': {'focus_duration_minutes': focusDuration},
    };
  }

  @override
  Future<void> saveLesson({
    String? id,
    required String courseId,
    required String title,
    required String description,
    required String contentText,
    required String videoUrl,
    required String resourceUrl,
    required int sortOrder,
    bool isPublished = true,
    List<LessonReflection> reflectionPrompts = const [],
  }) async {
    saves.add(
      _SavedLesson(
        id: id,
        courseId: courseId,
        title: title,
        contentText: contentText,
        sortOrder: sortOrder,
        isPublished: isPublished,
        reflectionPrompts: List.of(reflectionPrompts),
      ),
    );
    if (failSave) throw Exception('Server belum dapat menyimpan materi.');
    final value = <String, dynamic>{
      'id': id ?? 'lesson-${lessons.length + 1}',
      'course_id': courseId,
      'title': title,
      'description': description,
      'content_text': contentText,
      'video_url': videoUrl,
      'resource_url': resourceUrl,
      'sort_order': sortOrder,
      'is_published': isPublished,
      'reflection_prompts': reflectionPrompts
          .map((item) => item.toJson())
          .toList(),
    };
    final index = lessons.indexWhere((lesson) => lesson['id'] == id);
    if (index < 0) {
      lessons.add(value);
    } else {
      lessons[index] = value;
    }
  }

  @override
  Future<void> deleteLesson(String id) async {
    deletes.add(id);
    lessons.removeWhere((lesson) => lesson['id'] == id);
  }

  @override
  Future<void> saveLearningSettings({
    required String courseId,
    required int focusDurationMinutes,
  }) async {
    settingsSaves.add((courseId: courseId, minutes: focusDurationMinutes));
    focusDuration = focusDurationMinutes;
  }

  @override
  Future<void> saveChallenge({
    String? id,
    required String courseId,
    required String lessonId,
    required String title,
    required String description,
    required List<String> availableBlocks,
    required List<String> solutionBlocks,
    required int sortOrder,
    bool isPublished = true,
  }) async {
    challengeSaves.add(
      _SavedChallenge(
        id: id,
        courseId: courseId,
        lessonId: lessonId,
        title: title,
        solutionBlocks: List.of(solutionBlocks),
        sortOrder: sortOrder,
        isPublished: isPublished,
      ),
    );
    final value = <String, dynamic>{
      'id': id ?? 'challenge-${challenges.length + 1}',
      'course_id': courseId,
      'lesson_id': lessonId.isEmpty ? null : lessonId,
      'title': title,
      'description': description,
      'available_blocks': List.of(availableBlocks),
      'solution_blocks': List.of(solutionBlocks),
      'sort_order': sortOrder,
      'is_published': isPublished,
    };
    final index = challenges.indexWhere((challenge) => challenge['id'] == id);
    if (index < 0) {
      challenges.add(value);
    } else {
      challenges[index] = value;
    }
  }

  @override
  Future<void> deleteChallenge(String id) async {
    challengeDeletes.add(id);
    challenges.removeWhere((challenge) => challenge['id'] == id);
  }

  @override
  Future<CourseLearningContent> loadStudentCourse(String courseId) async {
    studentLoads++;
    throw StateError('Admin preview must use supplied content.');
  }

  @override
  Future<Map<String, dynamic>> completeLesson(String lessonId) async {
    completeCalls++;
    return {};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DashboardRepository implements StudentLearningRepository {
  int loads = 0;
  int enrollCalls = 0;

  @override
  Future<StudentLearningDashboardData> getDashboard() async {
    loads++;
    return (
      enrollments: <Map<String, dynamic>>[],
      activities: <Map<String, dynamic>>[],
    );
  }

  @override
  Future<void> enroll(String courseId) async {
    enrollCalls++;
  }
}
