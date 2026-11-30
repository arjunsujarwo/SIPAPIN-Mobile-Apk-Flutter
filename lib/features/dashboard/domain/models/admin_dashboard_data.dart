import '../../../courses/domain/models/course.dart';
import '../../../users/domain/models/student.dart';

/// A dashboard snapshot independent of management page filters and pagination.
class AdminDashboardData {
  AdminDashboardData({
    this.totalUsers,
    this.totalCourses,
    this.publishedCourses,
    this.draftCourses,
    this.totalCategories,
    List<Course> recentCourses = const [],
    List<Student> recentUsers = const [],
    Map<String, String> errors = const {},
    required this.loadedAt,
  }) : recentCourses = List.unmodifiable(recentCourses),
       recentUsers = List.unmodifiable(recentUsers),
       errors = Map.unmodifiable(errors);

  /// Missing totals represent unavailable data, rather than a zero count.
  final int? totalUsers;
  final int? totalCourses;
  final int? publishedCourses;
  final int? draftCourses;
  final int? totalCategories;
  final List<Course> recentCourses;
  final List<Student> recentUsers;
  final Map<String, String> errors;
  final DateTime loadedAt;

  bool get hasErrors => errors.isNotEmpty;
}
