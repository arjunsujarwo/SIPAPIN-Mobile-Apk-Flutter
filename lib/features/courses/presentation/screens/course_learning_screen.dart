import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/widgets/student_learning_ui.dart';

import '../../../dashboard/presentation/providers/student_learning_provider.dart';
import '../../domain/models/course.dart';
import '../../domain/models/course_learning_content.dart';
import '../providers/course_learning_provider.dart';
import '../widgets/learning_journey_header.dart';
import '../widgets/lesson_path.dart';
import '../widgets/lesson_reader.dart';
import '../widgets/si_learning_companion.dart';

class CourseLearningScreen extends StatelessWidget {
  const CourseLearningScreen({required this.course, super.key});
  final Course course;

  @override
  Widget build(BuildContext context) => StudentLearningTheme(
    child: ChangeNotifierProvider(
      create: (_) => context.read<CourseLearningProvider>().createScoped(),
      child: _CourseLearningView(course: course),
    ),
  );
}

class _CourseLearningView extends StatefulWidget {
  const _CourseLearningView({required this.course});
  final Course course;

  @override
  State<_CourseLearningView> createState() => _CourseLearningViewState();
}

class _CourseLearningViewState extends State<_CourseLearningView> {
  final _readerAnchor = GlobalKey();
  String? _selectedLessonId;
  String? _justCompletedId;
  bool _focusMode = false;
  double _readingFontSize = 16;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CourseLearningProvider>().load(widget.course.id);
      }
    });
  }

  CourseLesson _resumeLesson(List<CourseLesson> lessons) => lessons.firstWhere(
    (lesson) => !lesson.isCompleted,
    orElse: () => lessons.first,
  );

  void _selectLesson(String id, {bool scrollToReader = false}) {
    setState(() {
      _selectedLessonId = id;
      _justCompletedId = null;
    });
    if (scrollToReader) _revealReader();
  }

  void _revealReader() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _readerAnchor.currentContext == null) return;
      Scrollable.ensureVisible(
        _readerAnchor.currentContext!,
        alignment: 0.03,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _completeLesson(CourseLesson lesson) async {
    final learning = context.read<CourseLearningProvider>();
    if (learning.isSaving || lesson.isCompleted) return;
    final saved = await learning.completeLesson(lesson.id, widget.course.id);
    if (!mounted || !saved) return;
    setState(() => _justCompletedId = lesson.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Progres tersimpan. ${lesson.title} selesai!'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    await context.read<StudentLearningProvider>().loadDashboard();
  }

  Future<void> _reloadLearning() async {
    final learning = context.read<CourseLearningProvider>();
    await learning.load(widget.course.id);
    if (!mounted || learning.errorMessage != null) return;
    await context.read<StudentLearningProvider>().loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final learning = context.watch<CourseLearningProvider>();
    final content = learning.content;
    final lessons = content?.lessons ?? <CourseLesson>[];
    final completed = lessons.where((lesson) => lesson.isCompleted).length;
    CourseLesson? selected;
    if (lessons.isNotEmpty) {
      selected = lessons.firstWhere(
        (lesson) => lesson.id == _selectedLessonId,
        orElse: () => _resumeLesson(lessons),
      );
      // Preserve selection when progress is refreshed or materials are reordered.
      _selectedLessonId = selected.id;
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FC),
      appBar: AppBar(
        title: const Text('Ruang Belajar'),
        backgroundColor: const Color(0xFFF3F6FC),
        actions: [
          if (lessons.isNotEmpty)
            IconButton.filledTonal(
              key: const ValueKey('focus-mode'),
              tooltip: _focusMode ? 'Keluar mode fokus' : 'Mode fokus',
              isSelected: _focusMode,
              onPressed: () => setState(() => _focusMode = !_focusMode),
              icon: const Icon(Icons.center_focus_strong_outlined),
              selectedIcon: const Icon(Icons.fullscreen_exit_rounded),
            ),
          const SizedBox(width: 12),
        ],
      ),
      body: learning.isLoading && content == null
          ? const _LearningLoading()
          : learning.errorMessage != null && content == null
          ? _LearningError(
              message: learning.errorMessage!,
              onRetry: _reloadLearning,
            )
          : content == null
          ? const SizedBox.shrink()
          : RefreshIndicator(
              onRefresh: _reloadLearning,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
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
                          if (!_focusMode) ...[
                            LearningJourneyHeader(
                              title: widget.course.title,
                              category: widget.course.categoryName,
                              description: widget.course.description,
                              completed: completed,
                              total: lessons.length,
                              onContinue: lessons.isEmpty
                                  ? null
                                  : () => _selectLesson(
                                      _resumeLesson(lessons).id,
                                      scrollToReader: true,
                                    ),
                            ),
                            const SizedBox(height: 26),
                          ],
                          if (learning.isLoading)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 14),
                              child: LinearProgressIndicator(minHeight: 3),
                            ),
                          if (learning.errorMessage != null) ...[
                            _LearningError(
                              message: learning.errorMessage!,
                              onRetry: learning.isLoading || learning.isSaving
                                  ? null
                                  : _reloadLearning,
                              inline: true,
                            ),
                            const SizedBox(height: 18),
                          ],
                          if (selected == null)
                            const _LearningEmpty()
                          else
                            LayoutBuilder(
                              key: const ValueKey('learning-workspace'),
                              builder: (context, constraints) {
                                final wide = constraints.maxWidth >= 920;
                                final current = selected!;
                                final index = lessons.indexWhere(
                                  (lesson) => lesson.id == current.id,
                                );
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (wide && !_focusMode) ...[
                                      SizedBox(
                                        width: 265,
                                        child: LessonPath(
                                          lessons: lessons,
                                          selectedId: current.id,
                                          onSelect: (id) => _selectLesson(id),
                                        ),
                                      ),
                                      const SizedBox(width: 22),
                                    ],
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (!wide && !_focusMode) ...[
                                            LessonPath(
                                              lessons: lessons,
                                              selectedId: current.id,
                                              compact: true,
                                              onSelect: (id) => _selectLesson(
                                                id,
                                                scrollToReader: true,
                                              ),
                                            ),
                                            const SizedBox(height: 18),
                                          ],
                                          KeyedSubtree(
                                            key: _readerAnchor,
                                            child: LessonReader(
                                              key: const ValueKey(
                                                'lesson-reader',
                                              ),
                                              lesson: current,
                                              index: index,
                                              total: lessons.length,
                                              fontSize: _readingFontSize,
                                              isSaving: learning.isSaving,
                                              justCompleted:
                                                  _justCompletedId ==
                                                  current.id,
                                              onDecreaseText:
                                                  _readingFontSize > 14
                                                  ? () => setState(
                                                      () => _readingFontSize--,
                                                    )
                                                  : null,
                                              onIncreaseText:
                                                  _readingFontSize < 22
                                                  ? () => setState(
                                                      () => _readingFontSize++,
                                                    )
                                                  : null,
                                              onComplete: () =>
                                                  _completeLesson(current),
                                              onPrevious: index > 0
                                                  ? () => _selectLesson(
                                                      lessons[index - 1].id,
                                                      scrollToReader: true,
                                                    )
                                                  : null,
                                              onNext: index + 1 < lessons.length
                                                  ? () => _selectLesson(
                                                      lessons[index + 1].id,
                                                      scrollToReader: true,
                                                    )
                                                  : null,
                                            ),
                                          ),
                                          const SizedBox(height: 20),
                                          SiLearningCompanion(
                                            key: const ValueKey('si-companion'),
                                            courseTitle: widget.course.title,
                                            lessonTitle: current.title,
                                            lessonId: current.id,
                                            reflectionPrompts:
                                                current.reflectionPrompts,
                                            focusDurationMinutes:
                                                content.focusDurationMinutes,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              },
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

class _LearningLoading extends StatelessWidget {
  const _LearningLoading();

  @override
  Widget build(BuildContext context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(),
        SizedBox(height: 18),
        Text('Menyiapkan ruang eksplorasimu...'),
      ],
    ),
  );
}

class _LearningEmpty extends StatelessWidget {
  const _LearningEmpty();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('learning-empty'),
    padding: const EdgeInsets.all(30),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
    ),
    child: const Column(
      children: [
        Icon(Icons.auto_stories_outlined, size: 48, color: Color(0xFF244CC2)),
        SizedBox(height: 16),
        Text(
          'Perjalananmu segera dimulai.',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
          textAlign: TextAlign.center,
        ),
        SizedBox(height: 8),
        Text(
          'Materi untuk kursus ini belum tersedia. Kembali lagi setelah materi ditambahkan.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF596C91), height: 1.6),
        ),
      ],
    ),
  );
}

class _LearningError extends StatelessWidget {
  const _LearningError({
    required this.message,
    required this.onRetry,
    this.inline = false,
  });
  final String message;
  final VoidCallback? onRetry;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final panel = Container(
      key: const ValueKey('learning-error'),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: inline
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 30),
          const SizedBox(height: 12),
          Text(message, textAlign: inline ? TextAlign.start : TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const ValueKey('retry-learning'),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Muat ulang materi'),
          ),
        ],
      ),
    );
    return inline
        ? panel
        : Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: panel,
            ),
          );
  }
}
