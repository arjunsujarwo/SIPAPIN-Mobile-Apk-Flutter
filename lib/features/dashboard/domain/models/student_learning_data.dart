typedef StudentLearningDashboardData = ({
  List<Map<String, dynamic>> enrollments,
  List<Map<String, dynamic>> activities,
});

class StudentCourseEnrollment {
  const StudentCourseEnrollment({
    required this.courseId,
    required this.courseTitle,
    required this.progressPercent,
    required this.enrolledAt,
    this.categoryName,
    this.thumbnailUrl,
  });

  final String courseId;
  final String courseTitle;
  final int progressPercent;
  final DateTime? enrolledAt;
  final String? categoryName;
  final String? thumbnailUrl;

  factory StudentCourseEnrollment.fromMap(Map<String, dynamic> map) {
    final course = map['courses'];
    final categories = course is Map ? course['categories'] : null;

    return StudentCourseEnrollment(
      courseId: map['course_id']?.toString() ?? '',
      courseTitle: course is Map
          ? course['title']?.toString() ?? 'Kursus'
          : 'Kursus',
      progressPercent: (map['progress_percent'] as num?)?.toInt() ?? 0,
      enrolledAt: DateTime.tryParse(map['enrolled_at']?.toString() ?? ''),
      categoryName: categories is Map ? categories['name']?.toString() : null,
      thumbnailUrl: course is Map ? course['thumbnail_url']?.toString() : null,
    );
  }
}

class StudentLearningActivity {
  const StudentLearningActivity({
    required this.id,
    required this.activityType,
    required this.title,
    required this.createdAt,
    this.courseTitle,
  });

  final String id;
  final String activityType;
  final String title;
  final DateTime? createdAt;
  final String? courseTitle;

  factory StudentLearningActivity.fromMap(Map<String, dynamic> map) {
    final course = map['courses'];

    return StudentLearningActivity(
      id: map['id']?.toString() ?? '',
      activityType: map['activity_type']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? ''),
      courseTitle: course is Map ? course['title']?.toString() : null,
    );
  }
}
