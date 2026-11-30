import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:si_learning/features/courses/data/repositories/course_repository.dart';
import 'package:si_learning/features/courses/domain/models/course.dart';
import 'package:si_learning/features/dashboard/data/repositories/admin_dashboard_repository.dart';
import 'package:si_learning/features/dashboard/domain/models/admin_dashboard_data.dart';
import 'package:si_learning/features/users/data/repositories/student_list_repository.dart';
import 'package:si_learning/features/users/domain/models/student.dart';

void main() {
  group('AdminDashboardRepository', () {
    test(
      'reads exact global totals independently from recent page sizes',
      () async {
        final courses = _FakeCourseRepository();
        final users = _FakeStudentListRepository();
        final repository = AdminDashboardRepository(
          courseRepository: courses,
          studentListRepository: users,
        );

        final data = await repository.loadDashboard();

        expect(data.totalUsers, 127);
        expect(data.totalCourses, 43);
        expect(data.publishedCourses, 31);
        expect(data.draftCourses, 12);
        expect(data.totalCategories, 2);
        expect(data.recentCourses.single.title, 'Analisis Sistem');
        expect(data.recentUsers.map((user) => user.role), ['admin', 'user']);
        expect(data.hasErrors, isFalse);
        expect(courses.calls, [
          (search: '', status: '', categoryId: '', page: 1, pageSize: 5),
          (
            search: '',
            status: 'published',
            categoryId: '',
            page: 1,
            pageSize: 1,
          ),
          (search: '', status: 'draft', categoryId: '', page: 1, pageSize: 1),
        ]);
        expect(users.calls.single, (search: '', page: 1, pageSize: 5));
      },
    );

    test(
      'starts independent requests concurrently and preserves successes',
      () async {
        final courseResults = {
          '': Completer<Map<String, dynamic>>(),
          'published': Completer<Map<String, dynamic>>(),
          'draft': Completer<Map<String, dynamic>>(),
        };
        final userResult = Completer<Map<String, dynamic>>();
        final categoryResult = Completer<List<Map<String, dynamic>>>();
        final courses = _FakeCourseRepository();
        courses.onCourses = (status) => courseResults[status]!.future;
        courses.onCategories = () => categoryResult.future;
        final users = _FakeStudentListRepository()
          ..onStudents = () => userResult.future;
        final repository = AdminDashboardRepository(
          courseRepository: courses,
          studentListRepository: users,
        );

        final loading = repository.loadDashboard();

        expect(courses.calls, hasLength(3));
        expect(courses.categoryCalls, 1);
        expect(users.calls, hasLength(1));
        userResult.completeError(Exception('Koneksi pengguna gagal.'));
        courseResults['published']!.completeError(
          Exception('Publikasi gagal.'),
        );
        courseResults['']!.complete({
          'data': [_courseRow()],
          'total': 6,
        });
        courseResults['draft']!.complete({'data': [], 'total': 2});
        categoryResult.complete([
          {'id': 'category-1', 'name': 'Sistem Informasi'},
        ]);
        final data = await loading;

        expect(data.totalUsers, isNull);
        expect(data.publishedCourses, isNull);
        expect(data.totalCourses, 6);
        expect(data.draftCourses, 2);
        expect(data.totalCategories, 1);
        expect(data.recentUsers, isEmpty);
        expect(data.recentCourses, hasLength(1));
        expect(data.errors, {
          'users': 'Koneksi pengguna gagal.',
          'published': 'Publikasi gagal.',
        });
        expect(data.hasErrors, isTrue);
      },
    );

    test('empty valid responses produce real zero totals', () async {
      final courses = _FakeCourseRepository();
      courses.onCourses = (_) async => {'data': [], 'total': 0};
      courses.onCategories = () async => [];
      final users = _FakeStudentListRepository()
        ..onStudents = () async => {'students': [], 'total': 0};

      final data = await AdminDashboardRepository(
        courseRepository: courses,
        studentListRepository: users,
      ).loadDashboard();

      expect(data.totalUsers, 0);
      expect(data.totalCourses, 0);
      expect(data.publishedCourses, 0);
      expect(data.draftCourses, 0);
      expect(data.totalCategories, 0);
      expect(data.recentUsers, isEmpty);
      expect(data.recentCourses, isEmpty);
      expect(data.hasErrors, isFalse);
    });

    for (final total in [null, '12', -1, 0.5, double.nan, double.infinity]) {
      test(
        'an invalid total ($total) is unavailable rather than zero',
        () async {
          final courses = _FakeCourseRepository()
            ..onCourses = (status) async => status == ''
                ? {'data': [], 'total': total}
                : {'data': [], 'total': 0};

          final data = await AdminDashboardRepository(
            courseRepository: courses,
            studentListRepository: _FakeStudentListRepository(),
          ).loadDashboard();

          expect(data.totalCourses, isNull);
          expect(data.errors.keys, ['courses']);
          expect(data.totalUsers, 127);
        },
      );
    }

    test(
      'invalid rows do not silently produce incomplete recent lists',
      () async {
        final courses = _FakeCourseRepository();
        courses.onCourses = (status) async => status == ''
            ? {
                'data': [
                  {'id': 'course-1'},
                ],
                'total': 1,
              }
            : {'data': [], 'total': 0};
        courses.onCategories = () async => [
          {'id': 'category-1'},
        ];
        final users = _FakeStudentListRepository()
          ..onStudents = () async => {
            'students': [null],
            'total': 1,
          };

        final data = await AdminDashboardRepository(
          courseRepository: courses,
          studentListRepository: users,
        ).loadDashboard();

        expect(data.totalUsers, isNull);
        expect(data.totalCourses, isNull);
        expect(data.totalCategories, isNull);
        expect(data.publishedCourses, 0);
        expect(data.draftCourses, 0);
        expect(data.recentUsers, isEmpty);
        expect(data.recentCourses, isEmpty);
        expect(data.errors.keys.toSet(), {'users', 'courses', 'categories'});
      },
    );

    test('rejects totals smaller than the returned recent list', () async {
      final users = _FakeStudentListRepository()
        ..onStudents = () async => {
          'students': [_userRow()],
          'total': 0,
        };

      final data = await AdminDashboardRepository(
        courseRepository: _FakeCourseRepository(),
        studentListRepository: users,
      ).loadDashboard();

      expect(data.totalUsers, isNull);
      expect(data.recentUsers, isEmpty);
      expect(data.errors.keys, ['users']);
    });
  });

  test('dashboard snapshots own immutable copies of their collections', () {
    final courses = <Course>[Course.fromJson(_courseRow())];
    final users = <Student>[Student.fromMap(_userRow())];
    final errors = <String, String>{'drafts': 'Belum tersedia.'};
    final data = AdminDashboardData(
      recentCourses: courses,
      recentUsers: users,
      errors: errors,
      loadedAt: DateTime(2026, 11, 4),
    );
    courses.clear();
    users.clear();
    errors.clear();

    expect(data.recentCourses, hasLength(1));
    expect(data.recentUsers, hasLength(1));
    expect(data.hasErrors, isTrue);
    expect(() => data.recentCourses.clear(), throwsUnsupportedError);
    expect(() => data.recentUsers.clear(), throwsUnsupportedError);
    expect(() => data.errors.clear(), throwsUnsupportedError);
  });
}

Map<String, dynamic> _courseRow() => {
  'id': 'course-1',
  'title': 'Analisis Sistem',
  'slug': 'analisis-sistem',
  'status': 'draft',
  'created_at': '2026-11-04T08:00:00Z',
};

Map<String, dynamic> _userRow({String role = 'user'}) => {
  'id': 'user-$role',
  'nim': role == 'admin' ? 'ADMIN01' : '20260001',
  'full_name': role == 'admin' ? 'Admin SIPAPIN' : 'Alya Putri',
  'role': role,
  'account_status': 'active',
  'created_at': '2026-11-04T08:00:00Z',
};

class _FakeCourseRepository implements CourseRepository {
  final calls =
      <
        ({
          String search,
          String status,
          String categoryId,
          int page,
          int pageSize,
        })
      >[];
  int categoryCalls = 0;
  Future<Map<String, dynamic>> Function(String status)? onCourses;
  Future<List<Map<String, dynamic>>> Function()? onCategories;

  @override
  Future<Map<String, dynamic>> getCourses({
    String search = '',
    String status = '',
    String categoryId = '',
    int page = 1,
    int pageSize = 10,
  }) async {
    calls.add((
      search: search,
      status: status,
      categoryId: categoryId,
      page: page,
      pageSize: pageSize,
    ));
    if (onCourses != null) return onCourses!(status);
    return {
      'data': status.isEmpty ? [_courseRow()] : [],
      'total': switch (status) {
        'published' => 31,
        'draft' => 12,
        _ => 43,
      },
    };
  }

  @override
  Future<List<Map<String, dynamic>>> getCategories() async {
    categoryCalls++;
    if (onCategories != null) return onCategories!();
    return [
      {'id': 'category-1', 'name': 'Sistem Informasi'},
      {'id': 'category-2', 'name': 'Pemrograman'},
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStudentListRepository implements StudentListRepository {
  final calls = <({String search, int page, int pageSize})>[];
  Future<Map<String, dynamic>> Function()? onStudents;

  @override
  Future<Map<String, dynamic>> getStudents({
    String search = '',
    int page = 1,
    int pageSize = 20,
  }) async {
    calls.add((search: search, page: page, pageSize: pageSize));
    if (onStudents != null) return onStudents!();
    return {
      'students': [_userRow(role: 'admin'), _userRow()],
      'total': 127,
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
