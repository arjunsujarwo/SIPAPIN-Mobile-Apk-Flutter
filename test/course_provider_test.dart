import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/courses/data/repositories/course_repository.dart';
import 'package:si_learning/features/courses/presentation/providers/course_provider.dart';

void main() {
  group('CourseProvider category filters', () {
    test('resetFilters opens drafts without stale filters or page', () async {
      final repository = _FakeCourseRepository();
      final provider = CourseProvider(repository);
      addTearDown(provider.dispose);

      await provider.filterByStatus('published');
      await provider.filterByCategory('category-1', search: 'Python');
      await provider.nextPage();
      expect(provider.currentPage, 2);

      final requestsBeforeReset = repository.requests.length;
      await provider.resetFilters(status: 'draft');

      expect(repository.requests, hasLength(requestsBeforeReset + 1));
      expect(repository.requests.last, (
        search: '',
        status: 'draft',
        categoryId: '',
        page: 1,
        pageSize: 10,
      ));
      expect(provider.search, isEmpty);
      expect(provider.categoryFilter, isEmpty);
      expect(provider.statusFilter, 'draft');
      expect(provider.currentPage, 1);
    });

    test(
      'keeps category and search across pages and resets both together',
      () async {
        final repository = _FakeCourseRepository();
        final provider = CourseProvider(repository);
        addTearDown(provider.dispose);

        await provider.filterByStatus('published');
        await provider.nextPage();
        expect(provider.currentPage, 2);

        await provider.filterByCategory(' category-1 ', search: ' Python ');

        expect(provider.categoryFilter, 'category-1');
        expect(provider.search, 'Python');
        expect(provider.currentPage, 1);
        expect(repository.requests.last, (
          search: 'Python',
          status: 'published',
          categoryId: 'category-1',
          page: 1,
          pageSize: 10,
        ));
        expect(provider.totalCourses, 23);
        expect(provider.totalPages, 3);

        await provider.nextPage();
        expect(repository.requests.last.categoryId, 'category-1');
        expect(repository.requests.last.search, 'Python');
        expect(repository.requests.last.page, 2);

        final requestsBeforeReset = repository.requests.length;
        await provider.filterByCategory('', search: '');

        expect(repository.requests, hasLength(requestsBeforeReset + 1));
        expect(repository.requests.last.categoryId, isEmpty);
        expect(repository.requests.last.search, isEmpty);
        expect(repository.requests.last.status, 'published');
        expect(provider.currentPage, 1);
      },
    );

    test(
      'ignores an older response after changing category and search',
      () async {
        final repository = _FakeCourseRepository()..deferCourses = true;
        final provider = CourseProvider(repository);
        addTearDown(provider.dispose);

        final previous = provider.searchCourses('Java');
        final current = provider.filterByCategory('python', search: 'Python');

        repository.pendingCourses[1].complete(_courseResult('python-course'));
        await current;
        expect(provider.courses.single.id, 'python-course');

        repository.pendingCourses[0].complete(_courseResult('java-course'));
        await previous;

        expect(provider.courses.single.id, 'python-course');
        expect(provider.categoryFilter, 'python');
        expect(provider.search, 'Python');
        expect(provider.isLoading, isFalse);
        expect(provider.errorMessage, isNull);
      },
    );

    test('an older failure cannot stop loading the latest filter', () async {
      final repository = _FakeCourseRepository()..deferCourses = true;
      final provider = CourseProvider(repository);
      addTearDown(provider.dispose);

      final previous = provider.filterByCategory('old');
      final current = provider.filterByCategory('new');

      repository.pendingCourses[0].completeError(Exception('Permintaan lama.'));
      await previous;
      expect(provider.errorMessage, isNull);
      expect(provider.isLoading, isTrue);

      repository.pendingCourses[1].complete(_courseResult('new-course'));
      await current;
      expect(provider.courses.single.id, 'new-course');
      expect(provider.isLoading, isFalse);
    });

    test('category requests keep course failures independent', () async {
      final repository = _FakeCourseRepository()
        ..courseError = Exception('Kursus gagal dimuat.')
        ..categoryError = Exception('Kategori gagal dimuat.');
      final provider = CourseProvider(repository);
      addTearDown(provider.dispose);

      await provider.loadCourses();
      await provider.loadCategories();
      expect(provider.errorMessage, 'Kursus gagal dimuat.');
      expect(provider.categoryErrorMessage, 'Kategori gagal dimuat.');
      expect(provider.isLoadingCategories, isFalse);

      repository.categoryError = null;
      await provider.loadCategories();

      expect(provider.categories.single['id'], 'category-1');
      expect(provider.categoryErrorMessage, isNull);
      expect(provider.errorMessage, 'Kursus gagal dimuat.');

      repository.courseError = null;
      await provider.loadCourses();
      expect(provider.courses.single.id, 'course-1');
      expect(provider.errorMessage, isNull);
    });

    test('a category failure does not hide loaded courses', () async {
      final repository = _FakeCourseRepository()
        ..categoryError = Exception('Kategori gagal dimuat.');
      final provider = CourseProvider(repository);
      addTearDown(provider.dispose);

      await provider.loadCourses();
      await provider.loadCategories();

      expect(provider.courses.single.id, 'course-1');
      expect(provider.errorMessage, isNull);
      expect(provider.categoryErrorMessage, 'Kategori gagal dimuat.');
    });
  });
}

Map<String, dynamic> _courseResult(String id) => {
  'data': [
    {'id': id, 'title': 'Kursus contoh', 'slug': id, 'status': 'published'},
  ],
  'total': 23,
  'totalPages': 3,
};

typedef _CourseRequest = ({
  String search,
  String status,
  String categoryId,
  int page,
  int pageSize,
});

class _FakeCourseRepository implements CourseRepository {
  final requests = <_CourseRequest>[];
  final pendingCourses = <Completer<Map<String, dynamic>>>[];
  bool deferCourses = false;
  Exception? courseError;
  Exception? categoryError;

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
      pageSize: pageSize,
    ));
    if (courseError != null) throw courseError!;
    if (deferCourses) {
      final completer = Completer<Map<String, dynamic>>();
      pendingCourses.add(completer);
      return completer.future;
    }
    return _courseResult('course-1');
  }

  @override
  Future<List<Map<String, dynamic>>> getCategories() async {
    if (categoryError != null) throw categoryError!;
    return [
      {'id': 'category-1', 'name': 'Pemrograman'},
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
