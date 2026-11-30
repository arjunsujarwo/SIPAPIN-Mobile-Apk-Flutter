import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:si_learning/features/courses/data/repositories/course_repository.dart';
import 'package:si_learning/features/courses/presentation/providers/course_provider.dart';
import 'package:si_learning/features/courses/presentation/screens/course_catalog_screen.dart';
import 'package:si_learning/features/dashboard/data/repositories/student_learning_repository.dart';
import 'package:si_learning/features/dashboard/presentation/providers/student_learning_provider.dart';

void main() {
  testWidgets('filters all published courses by category and latest search', (
    tester,
  ) async {
    final repository = _CatalogRepository();
    await _showCatalog(tester, repository);

    expect(find.text('Jelajah Ilmu'), findsOneWidget);
    expect(find.text('Kategori belajar'), findsOneWidget);
    expect(find.text('Geometri Ceria'), findsNothing);

    await tester.enterText(find.byType(TextField), 'Geometri');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Matematika'));
    await tester.pumpAndSettle();

    expect(repository.requests.last.categoryId, 'math');
    expect(repository.requests.last.search, 'Geometri');
    expect(repository.requests.last.status, 'published');
    await _revealCatalogText(tester, 'Geometri Ceria');
    expect(find.text('Geometri Ceria'), findsOneWidget);
    expect(find.text('Rahasia Admin'), findsNothing);
    expect(find.text('Kelas Sains 1'), findsNothing);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Matematika'))
          .selected,
      isTrue,
    );
  });

  testWidgets('empty filtered results can reset category and search together', (
    tester,
  ) async {
    final repository = _CatalogRepository();
    await _showCatalog(tester, repository);

    await tester.enterText(find.byType(TextField), 'Tidak ditemukan');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Matematika'));
    await tester.pumpAndSettle();

    await _revealCatalogText(tester, 'Belum ada kelas yang cocok.');
    expect(find.text('Belum ada kelas yang cocok.'), findsOneWidget);
    await tester.ensureVisible(find.text('Reset filter'));
    await tester.tap(find.text('Reset filter'));
    await tester.pumpAndSettle();

    expect(repository.requests.last.categoryId, isEmpty);
    expect(repository.requests.last.search, isEmpty);
    await _revealCatalogText(tester, 'Mau belajar apa hari ini?');
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );
    await _revealCatalogText(tester, 'Kelas Sains 1');
    expect(find.text('Kelas Sains 1'), findsOneWidget);
    await _revealCatalogText(tester, 'Kategori belajar');
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Semua'))
          .selected,
      isTrue,
    );
  });

  testWidgets('allows reaching courses beyond the first page', (tester) async {
    final repository = _CatalogRepository();
    await _showCatalog(tester, repository);

    await tester.scrollUntilVisible(
      find.byTooltip('Halaman berikutnya'),
      500,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.byTooltip('Halaman berikutnya'));
    await tester.pumpAndSettle();

    expect(repository.requests.last.page, 2);
    expect(find.text('Halaman 2 dari 2'), findsOneWidget);
    await tester.ensureVisible(find.text('Geometri Ceria'));
    expect(find.text('Geometri Ceria'), findsOneWidget);
  });

  testWidgets('category failure can retry while courses remain available', (
    tester,
  ) async {
    final repository = _CatalogRepository()..failCategories = true;
    await _showCatalog(tester, repository);

    expect(find.text('Kategori gagal dimuat.'), findsOneWidget);
    await _revealCatalogText(tester, 'Kelas Sains 1');
    expect(find.text('Kelas Sains 1'), findsOneWidget);
    repository.failCategories = false;
    await _revealCatalogText(tester, 'Muat ulang kategori');
    await tester.tap(find.text('Muat ulang kategori'));
    await tester.pumpAndSettle();

    expect(find.text('Kategori gagal dimuat.'), findsNothing);
    await _revealCatalogText(tester, 'Kategori belajar');
    expect(find.widgetWithText(ChoiceChip, 'Matematika'), findsOneWidget);
  });

  testWidgets('remains scrollable on a small phone with the keyboard open', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    await _showCatalog(tester, _CatalogRepository());

    await tester.enterText(find.byType(TextField), 'Geometri');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 430.0]) {
    testWidgets('supports large text on a ${width.toInt()} pixel phone', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await _showCatalog(
        tester,
        _CatalogRepository(),
        textScaler: TextScaler.linear(1.6),
      );

      await _revealCatalogText(tester, 'Kelas Sains 1');
      expect(find.text('Kelas Sains 1'), findsOneWidget);
      await _revealCatalogText(tester, 'Halaman 1 dari 2');
      expect(find.byTooltip('Halaman berikutnya'), findsOneWidget);
    });
  }
}

Future<void> _revealCatalogText(WidgetTester tester, String text) async {
  final scrollable = find
      .descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      )
      .first;
  tester.state<ScrollableState>(scrollable).position.jumpTo(0);
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text(text), 300, scrollable: scrollable);
  await tester.pumpAndSettle();
}

Future<void> _showCatalog(
  WidgetTester tester,
  _CatalogRepository repository, {
  TextScaler textScaler = TextScaler.noScaling,
}) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CourseProvider(repository)),
        ChangeNotifierProvider(
          create: (_) => StudentLearningProvider(_LearningRepository()),
        ),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: textScaler),
          child: child!,
        ),
        home: const CourseCatalogScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _CatalogRepository implements CourseRepository {
  bool failCategories = false;
  final requests =
      <({String categoryId, String search, String status, int page})>[];

  final _courses = <Map<String, dynamic>>[
    for (var index = 1; index <= 10; index++)
      {
        'id': 'science-$index',
        'title': 'Kelas Sains $index',
        'slug': 'sains-$index',
        'status': 'published',
        'category_id': 'science',
        'categories': {'name': 'Sains'},
      },
    {
      'id': 'math-1',
      'title': 'Geometri Ceria',
      'slug': 'geometri',
      'status': 'published',
      'category_id': 'math',
      'categories': {'name': 'Matematika'},
    },
    {
      'id': 'draft',
      'title': 'Rahasia Admin',
      'slug': 'draft',
      'status': 'draft',
      'category_id': 'math',
    },
  ];

  @override
  Future<List<Map<String, dynamic>>> getCategories() async {
    if (failCategories) throw Exception('Kategori gagal dimuat.');
    return [
      {'id': 'science', 'name': 'Sains'},
      {'id': 'math', 'name': 'Matematika'},
    ];
  }

  @override
  Future<Map<String, dynamic>> getCourses({
    String search = '',
    String status = '',
    String categoryId = '',
    int page = 1,
    int pageSize = 10,
  }) async {
    requests.add((
      categoryId: categoryId,
      search: search,
      status: status,
      page: page,
    ));
    final matches = _courses.where((course) {
      return (status.isEmpty || course['status'] == status) &&
          (categoryId.isEmpty || course['category_id'] == categoryId) &&
          course['title'].toString().toLowerCase().contains(
            search.toLowerCase(),
          );
    }).toList();
    return {
      'data': matches.skip((page - 1) * pageSize).take(pageSize).toList(),
      'total': matches.length,
      'totalPages': (matches.length / pageSize).ceil(),
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _LearningRepository implements StudentLearningRepository {
  @override
  Future<
    ({
      List<Map<String, dynamic>> enrollments,
      List<Map<String, dynamic>> activities,
    })
  >
  getDashboard() async => (
    enrollments: <Map<String, dynamic>>[],
    activities: <Map<String, dynamic>>[],
  );

  @override
  Future<void> enroll(String courseId) async {}
}
