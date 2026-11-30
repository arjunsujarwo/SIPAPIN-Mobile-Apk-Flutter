import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:si_learning/core/widgets/admin_theme.dart';
import 'package:si_learning/features/courses/data/repositories/course_repository.dart';
import 'package:si_learning/features/courses/presentation/providers/course_provider.dart';
import 'package:si_learning/features/courses/presentation/screens/manage_courses_screen.dart';

void main() {
  testWidgets('category and course forms close safely during animations', (
    tester,
  ) async {
    final repository = _CourseRepository();
    final provider = CourseProvider(repository);
    addTearDown(provider.dispose);
    await _pumpScreen(tester, provider, size: const Size(1024, 800));

    await tester.tap(find.text('Kelola Kategori').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah Kategori'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Kategori baru');
    await tester.tap(find.text('Simpan').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(repository.createdCategory, 'Kategori baru');
    expect(tester.takeException(), isNull);

    await tester.tap(find.byTooltip('Edit kategori').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Batal').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Tutup').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tambah Kursus'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ukuran file maksimal 5 MB'), findsOneWidget);
    expect(find.textContaining('1280 × 720 piksel'), findsOneWidget);
    await tester.tap(find.text('Batal').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('mobile keyboard keeps courses and pagination reachable', (
    tester,
  ) async {
    final repository = _CourseRepository();
    final provider = CourseProvider(repository);
    addTearDown(provider.dispose);
    await _pumpScreen(tester, provider, size: const Size(320, 740));

    await tester.tap(find.byType(TextField).first);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byType(TextField).first, 'Algoritma');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(repository.requests.last.search, 'Algoritma');

    await tester.scrollUntilVisible(
      find.byTooltip('Halaman berikutnya'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Halaman berikutnya'));
    await tester.pumpAndSettle();
    expect(repository.requests.last.page, 2);
    expect(repository.requests.last.search, 'Algoritma');
    expect(tester.takeException(), isNull);
  });

  testWidgets('large mobile text preserves all controls and course content', (
    tester,
  ) async {
    final provider = CourseProvider(_CourseRepository());
    addTearDown(provider.dispose);
    await _pumpScreen(
      tester,
      provider,
      size: const Size(320, 740),
      textScale: 1.8,
    );
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Kursus Algoritma 1'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Kursus Algoritma 1'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byTooltip('Halaman berikutnya'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('short desktop viewport scrolls through courses to pagination', (
    tester,
  ) async {
    final repository = _CourseRepository();
    final provider = CourseProvider(repository);
    addTearDown(provider.dispose);
    await _pumpScreen(tester, provider, size: const Size(1024, 600));
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.byTooltip('Halaman berikutnya'),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Halaman berikutnya'));
    await tester.pumpAndSettle();
    expect(repository.requests.last.page, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('draft shortcut clears stale filters and displays draft status', (
    tester,
  ) async {
    final repository = _CourseRepository();
    final provider = CourseProvider(repository);
    addTearDown(provider.dispose);
    await provider.filterByStatus('published');
    await provider.filterByCategory('old-category', search: 'Materi lama');
    await provider.nextPage();

    await _pumpScreen(
      tester,
      provider,
      size: const Size(1024, 600),
      initialStatus: 'draft',
    );

    expect(repository.requests.last, (
      search: '',
      status: 'draft',
      categoryId: '',
      page: 1,
    ));
    final dropdown = tester.widget<DropdownButton<String>>(
      find.byType(DropdownButton<String>),
    );
    expect(dropdown.value, 'draft');
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpScreen(
  WidgetTester tester,
  CourseProvider provider, {
  required Size size,
  double textScale = 1,
  String? initialStatus,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetViewInsets);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: AdminTheme(child: child!),
        ),
        home: ManageCoursesScreen(initialStatus: initialStatus),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

typedef _CourseRequest = ({
  String search,
  String status,
  String categoryId,
  int page,
});

class _CourseRepository implements CourseRepository {
  final requests = <_CourseRequest>[];
  String? createdCategory;

  @override
  Future<Map<String, dynamic>> createCategory({
    required String name,
    String description = '',
  }) async {
    createdCategory = name;
    return {'id': 'new-category', 'name': name};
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
      search: search,
      status: status,
      categoryId: categoryId,
      page: page,
    ));
    return {
      'data': List.generate(
        3,
        (index) => {
          'id': 'course-$index',
          'title': 'Kursus Algoritma ${index + 1}',
          'slug': 'algoritma-${index + 1}',
          'category_name': 'Pemrograman',
          'description': 'Latihan pemecahan masalah dan algoritma dasar.',
          'status': status.isEmpty ? 'published' : status,
        },
      ),
      'total': 13,
      'totalPages': 2,
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getCategories() async => [
    {'id': 'category-1', 'name': 'Pemrograman'},
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
