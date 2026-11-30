import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../dashboard/domain/models/student_learning_data.dart';
import '../../../dashboard/presentation/providers/student_learning_provider.dart';
import '../../domain/models/course_learning_content.dart';
import '../providers/course_learning_provider.dart';
import 'block_challenge_screen.dart';

class CourseGamesScreen extends StatelessWidget {
  const CourseGamesScreen({required this.enrollment, super.key});

  final StudentCourseEnrollment enrollment;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => context.read<CourseLearningProvider>().createScoped(),
      child: _CourseGamesContent(enrollment: enrollment),
    );
  }
}

class _CourseGamesContent extends StatefulWidget {
  const _CourseGamesContent({required this.enrollment});

  final StudentCourseEnrollment enrollment;

  @override
  State<_CourseGamesContent> createState() => _CourseGamesContentState();
}

class _CourseGamesContentState extends State<_CourseGamesContent> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          context.read<StudentLearningProvider>().isEnrolled(
            widget.enrollment.courseId,
          )) {
        context.read<CourseLearningProvider>().load(widget.enrollment.courseId);
      }
    });
  }

  Future<void> _openChallenge(BlockChallenge challenge) async {
    final learning = context.read<CourseLearningProvider>();
    final dashboard = context.read<StudentLearningProvider>();
    if (!dashboard.isEnrolled(widget.enrollment.courseId)) return;
    // Routes pushed onto the navigator do not inherit the course route's scope.
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ChangeNotifierProvider.value(
          value: learning,
          child: BlockChallengeScreen(
            courseId: widget.enrollment.courseId,
            challenge: challenge,
          ),
        ),
      ),
    );
    if (!mounted) return;
    // Reload even after the system back button, so persisted wins stay visible.
    await learning.load(widget.enrollment.courseId);
    if (!mounted) return;
    await dashboard.loadDashboard();
  }

  @override
  Widget build(BuildContext context) {
    final learning = context.watch<CourseLearningProvider>();
    final isEnrolled = context.watch<StudentLearningProvider>().isEnrolled(
      widget.enrollment.courseId,
    );
    final content = learning.content;
    final theme = Theme.of(context);
    final challenges =
        content?.challenges
            .where((challenge) => challenge.isPublished)
            .toList() ??
        <BlockChallenge>[];
    final solved = challenges
        .where(
          (challenge) => content!.solvedChallengeIds.contains(challenge.id),
        )
        .length;

    return Scaffold(
      appBar: AppBar(title: const Text('Arena Game')),
      body: !isEnrolled
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Ikuti kursus ini di Jelajah Ilmu untuk membuka game.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : learning.isLoading && content == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => learning.load(widget.enrollment.courseId),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(24),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1050),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            widget.enrollment.courseTitle,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Pilih misi dan susun blok untuk menguji logikamu.',
                          ),
                          const SizedBox(height: 20),
                          if (learning.errorMessage != null)
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  children: [
                                    Text(learning.errorMessage!),
                                    const SizedBox(height: 12),
                                    OutlinedButton.icon(
                                      onPressed: () => learning.load(
                                        widget.enrollment.courseId,
                                      ),
                                      icon: const Icon(Icons.refresh),
                                      label: const Text('Coba lagi'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (content != null) ...[
                            Text(
                              '$solved dari ${challenges.length} misi selesai',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (challenges.isEmpty)
                              const Card(
                                child: Padding(
                                  padding: EdgeInsets.all(24),
                                  child: Text(
                                    'Game untuk kursus ini belum tersedia. '
                                    'Kembali lagi setelah misi ditambahkan.',
                                  ),
                                ),
                              )
                            else
                              for (
                                var index = 0;
                                index < challenges.length;
                                index++
                              )
                                _GameMissionCard(
                                  challenge: challenges[index],
                                  number: index + 1,
                                  isSolved: content.solvedChallengeIds.contains(
                                    challenges[index].id,
                                  ),
                                  onOpen: () =>
                                      _openChallenge(challenges[index]),
                                ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _GameMissionCard extends StatelessWidget {
  const _GameMissionCard({
    required this.challenge,
    required this.number,
    required this.isSolved,
    required this.onOpen,
  });

  final BlockChallenge challenge;
  final int number;
  final bool isSolved;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  child: Icon(
                    isSolved ? Icons.check : Icons.sports_esports_outlined,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Misi $number: ${challenge.title}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            if (challenge.description.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(challenge.description),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (isSolved)
                  const Chip(
                    avatar: Icon(Icons.check_circle_outline, size: 18),
                    label: Text('Misi selesai'),
                  ),
                FilledButton.icon(
                  onPressed: onOpen,
                  icon: Icon(isSolved ? Icons.replay : Icons.play_arrow),
                  label: Text(isSolved ? 'Main lagi' : 'Mainkan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
