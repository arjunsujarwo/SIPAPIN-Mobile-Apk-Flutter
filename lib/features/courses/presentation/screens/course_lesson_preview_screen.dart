import 'package:flutter/material.dart';

import '../../../../core/widgets/student_learning_ui.dart';

import '../../domain/models/course.dart';
import '../../domain/models/course_learning_content.dart';
import '../widgets/learning_journey_header.dart';
import '../widgets/lesson_reader.dart';
import '../widgets/si_learning_companion.dart';

/// Renders supplied editor content without loading or saving student progress.
class CourseLessonPreviewScreen extends StatefulWidget {
  const CourseLessonPreviewScreen({
    required this.course,
    required this.lesson,
    this.focusDurationMinutes = 10,
    super.key,
  });

  final Course course;
  final CourseLesson lesson;
  final int focusDurationMinutes;

  @override
  State<CourseLessonPreviewScreen> createState() =>
      _CourseLessonPreviewScreenState();
}

class _CourseLessonPreviewScreenState extends State<CourseLessonPreviewScreen> {
  double _fontSize = 16;

  @override
  Widget build(BuildContext context) {
    return StudentLearningTheme(
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F6FC),
        appBar: AppBar(
          title: const Text('Pratinjau Ruang Belajar'),
          backgroundColor: const Color(0xFFF3F6FC),
        ),
        body: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1220),
              child: Padding(
                padding: EdgeInsets.all(
                  MediaQuery.sizeOf(context).width < 600 ? 14 : 28,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LearningJourneyHeader(
                      title: widget.course.title,
                      category: widget.course.categoryName,
                      description: widget.course.description,
                      completed: 0,
                      total: 1,
                      onContinue: null,
                      preview: true,
                    ),
                    const SizedBox(height: 26),
                    LessonReader(
                      key: const ValueKey('lesson-reader'),
                      lesson: widget.lesson,
                      index: 0,
                      total: 1,
                      fontSize: _fontSize,
                      isSaving: false,
                      justCompleted: false,
                      preview: true,
                      onDecreaseText: _fontSize > 14
                          ? () => setState(() => _fontSize--)
                          : null,
                      onIncreaseText: _fontSize < 22
                          ? () => setState(() => _fontSize++)
                          : null,
                      onComplete: () {},
                      onPrevious: null,
                      onNext: null,
                    ),
                    const SizedBox(height: 20),
                    SiLearningCompanion(
                      key: const ValueKey('si-companion'),
                      courseTitle: widget.course.title,
                      lessonTitle: widget.lesson.title,
                      lessonId: widget.lesson.id,
                      reflectionPrompts: widget.lesson.reflectionPrompts,
                      focusDurationMinutes: widget.focusDurationMinutes,
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
