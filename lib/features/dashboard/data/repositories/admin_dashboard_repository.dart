import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/errors/user_error_message.dart';

import '../../../courses/data/repositories/course_repository.dart';
import '../../../courses/domain/models/course.dart';
import '../../../users/data/repositories/student_list_repository.dart';
import '../../../users/domain/models/student.dart';
import '../../domain/models/admin_dashboard_data.dart';

/// Reads existing authenticated admin APIs without changing list-page state.
class AdminDashboardRepository {
  AdminDashboardRepository({
    SupabaseClient? client,
    CourseRepository? courseRepository,
    StudentListRepository? studentListRepository,
  }) : _courses =
           courseRepository ??
           CourseRepository(client ?? Supabase.instance.client),
       _users =
           studentListRepository ??
           StudentListRepository(client ?? Supabase.instance.client);

  final CourseRepository _courses;
  final StudentListRepository _users;

  Future<AdminDashboardData> loadDashboard() async {
    int? totalUsers;
    int? totalCourses;
    int? publishedCourses;
    int? draftCourses;
    int? totalCategories;
    List<Student> recentUsers = const [];
    List<Course> recentCourses = const [];
    final errors = <String, String>{};

    // Every request handles its own failure so successful sections remain useful.
    await Future.wait([
      _capture('users', errors, () async {
        final result = await _users.getStudents(pageSize: 5);
        final rows = _readRows(result['students']);
        final count = _readTotal(result['total'], minimum: rows.length);
        final users = rows.map((row) {
          _requireText(row, [
            'id',
            'nim',
            'full_name',
            'role',
            'account_status',
          ]);
          return Student.fromMap(row);
        }).toList();
        totalUsers = count;
        recentUsers = users;
      }),
      _capture('courses', errors, () async {
        final result = await _courses.getCourses(pageSize: 5);
        final rows = _readRows(result['data']);
        final count = _readTotal(result['total'], minimum: rows.length);
        final courses = rows.map((row) {
          _requireText(row, ['id', 'title', 'slug', 'status']);
          return Course.fromJson(row);
        }).toList();
        totalCourses = count;
        recentCourses = courses;
      }),
      _capture('published', errors, () async {
        final result = await _courses.getCourses(
          status: 'published',
          pageSize: 1,
        );
        final rows = _readRows(result['data']);
        publishedCourses = _readTotal(result['total'], minimum: rows.length);
      }),
      _capture('drafts', errors, () async {
        final result = await _courses.getCourses(status: 'draft', pageSize: 1);
        final rows = _readRows(result['data']);
        draftCourses = _readTotal(result['total'], minimum: rows.length);
      }),
      _capture('categories', errors, () async {
        final categories = await _courses.getCategories();
        for (final category in categories) {
          _requireText(category, ['id', 'name']);
        }
        totalCategories = categories.length;
      }),
    ]);

    return AdminDashboardData(
      totalUsers: totalUsers,
      totalCourses: totalCourses,
      publishedCourses: publishedCourses,
      draftCourses: draftCourses,
      totalCategories: totalCategories,
      recentCourses: recentCourses,
      recentUsers: recentUsers,
      errors: errors,
      loadedAt: DateTime.now(),
    );
  }

  Future<void> _capture(
    String section,
    Map<String, String> errors,
    Future<void> Function() request,
  ) async {
    try {
      await request();
    } catch (error) {
      errors[section] = operationErrorMessage(
        error,
        action: 'Memuat data dashboard',
      );
    }
  }

  List<Map<String, dynamic>> _readRows(Object? value) {
    if (value is! List || value.any((row) => row is! Map)) {
      throw const FormatException('Format daftar dashboard tidak valid.');
    }
    return value.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  int _readTotal(Object? value, {required int minimum}) {
    if (value is! num ||
        !value.isFinite ||
        value < minimum ||
        value != value.truncateToDouble()) {
      throw const FormatException('Jumlah data dashboard tidak valid.');
    }
    return value.toInt();
  }

  void _requireText(Map<String, dynamic> row, List<String> keys) {
    if (keys.any(
      (key) => row[key] is! String || (row[key] as String).isEmpty,
    )) {
      throw const FormatException('Format data dashboard tidak valid.');
    }
  }
}
