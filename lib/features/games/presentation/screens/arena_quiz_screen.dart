import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/widgets/student_learning_ui.dart';
import '../widgets/arena_branding.dart';

import '../../data/arena_quiz_repository.dart';
import '../../domain/arena_quiz.dart';

class ArenaQuizScreen extends StatefulWidget {
  const ArenaQuizScreen({required this.category, this.repository, super.key});

  final String category;
  final ArenaQuizRepository? repository;

  @override
  State<ArenaQuizScreen> createState() => _ArenaQuizScreenState();
}

class _QuizFeedback {
  const _QuizFeedback({
    required this.correct,
    required this.explanation,
    required this.awardedXp,
    this.correctIndex,
  });

  final bool correct;
  final String explanation;
  final int awardedXp;
  final int? correctIndex;
}

class _ArenaQuizScreenState extends State<ArenaQuizScreen> {
  late ArenaQuizRepository _repository;
  List<ArenaQuizQuestion> _questions = [];
  Set<String> _completedIds = {};
  bool _loading = true;
  bool _submitting = false;
  String? _loadError;
  String? _submitError;
  int _questionIndex = 0;
  int? _selectedChoice;
  int _totalXp = 0;
  int _loadToken = 0;
  _QuizFeedback? _feedback;

  ArenaQuizCategory? get _category => ArenaQuizCategory.fromId(widget.category);
  ArenaQuizQuestion get _question => _questions[_questionIndex];
  int get _completedCount => _questions
      .where((question) => _completedIds.contains(question.id))
      .length;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant ArenaQuizScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.category != widget.category ||
        oldWidget.repository != widget.repository) {
      _submitting = false;
      _questions = [];
      _completedIds = {};
      _totalXp = 0;
      _load();
    }
  }

  @override
  void dispose() {
    _loadToken++;
    super.dispose();
  }

  Future<void> _load() async {
    if (_submitting) return;
    final token = ++_loadToken;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    if (_category == null) {
      setState(() {
        _loading = false;
        _loadError = 'Kategori permainan tidak ditemukan.';
      });
      return;
    }
    try {
      _repository =
          widget.repository ?? ArenaQuizRepository(Supabase.instance.client);
      final data = await Future.wait<Object>([
        _repository.questions(widget.category),
        _repository.progress(widget.category),
      ]);
      final questions = data[0] as List<ArenaQuizQuestion>;
      final progress = data[1] as List<ArenaQuizProgress>;
      if (questions.any(
        (question) =>
            question.category != widget.category ||
            question.options.length < 2 ||
            question.options.length > 6,
      )) {
        throw const FormatException('Data misi tidak lengkap.');
      }
      if (!mounted || token != _loadToken) return;
      setState(() {
        _questions = questions;
        _completedIds = progress.map((row) => row.questionId).toSet();
        _totalXp = progress.fold(0, (total, row) => total + row.xpAwarded);
        final unfinished = questions.indexWhere(
          (question) => !_completedIds.contains(question.id),
        );
        _questionIndex = unfinished < 0 ? 0 : unfinished;
        _selectedChoice = null;
        _feedback = null;
        _submitError = null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _loading = false;
        _loadError = 'Misi belum dapat dimuat. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  void _selectQuestion(int index) {
    if (_submitting || index == _questionIndex) return;
    setState(() {
      _questionIndex = index;
      _resetAnswer();
    });
  }

  void _resetAnswer() {
    _selectedChoice = null;
    _feedback = null;
    _submitError = null;
  }

  void _choose(int? choice) {
    if (_submitting || _feedback?.correct == true || choice == null) return;
    setState(() {
      _selectedChoice = choice;
      _feedback = null;
      _submitError = null;
    });
  }

  Future<void> _submit() async {
    final choice = _selectedChoice;
    if (_submitting || choice == null || _feedback?.correct == true) return;
    final question = _question;
    final token = _loadToken;
    setState(() {
      _submitting = true;
      _submitError = null;
    });
    try {
      final result = await _repository.submit(question.id, choice);
      if (!mounted || token != _loadToken) return;
      final correct = result['correct'] == true;
      final correctIndex = (result['correct_index'] as num?)?.toInt();
      final awarded = (result['xp_awarded'] as num?)?.toInt() ?? 0;
      setState(() {
        _feedback = _QuizFeedback(
          correct: correct,
          explanation: result['explanation']?.toString() ?? '',
          awardedXp: correct ? awarded : 0,
          correctIndex:
              correctIndex != null &&
                  correctIndex >= 0 &&
                  correctIndex < question.options.length
              ? correctIndex
              : null,
        );
        if (correct) {
          _completedIds.add(question.id);
          final total = result['total_xp'];
          _totalXp = total is num ? total.toInt() : _totalXp + awarded;
        }
      });
    } catch (_) {
      if (!mounted || token != _loadToken) return;
      setState(
        () => _submitError =
            'Jawaban belum terkirim. Pilihanmu tetap tersimpan. Periksa koneksi lalu coba lagi.',
      );
    } finally {
      if (mounted && token == _loadToken) setState(() => _submitting = false);
    }
  }

  int? get _nextQuestionIndex {
    for (var index = _questionIndex + 1; index < _questions.length; index++) {
      if (!_completedIds.contains(_questions[index].id)) return index;
    }
    for (var index = 0; index < _questionIndex; index++) {
      if (!_completedIds.contains(_questions[index].id)) return index;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) =>
      StudentLearningTheme(child: Builder(builder: _buildArena));

  Widget _buildArena(BuildContext context) {
    final category = _category;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: StudentPalette.navy,
        title: Text(category?.title ?? 'Arena Game'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang misi',
            onPressed: _loading || _submitting ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _loadError != null
          ? _message(_loadError!, 'Coba lagi', Icons.cloud_off)
          : _questions.isEmpty
          ? _message(
              'Belum ada misi yang dipublikasikan untuk kategori ini.',
              'Periksa misi baru',
              Icons.sports_esports_outlined,
            )
          : SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: ListView(
                    key: const ValueKey('arena-quiz-list'),
                    padding: const EdgeInsets.all(16),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ArenaGuide(
                                categoryId: widget.category,
                                title: category!.subtitle,
                                description:
                                    'Baca situasi, pilih jawaban, lalu periksa. Belum tepat? Coba lagi.',
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 20,
                                runSpacing: 8,
                                children: [
                                  Text(
                                    'Total XP kategori: $_totalXp',
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  Text(
                                    '$_completedCount dari ${_questions.length} misi selesai',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              LinearProgressIndicator(
                                value: _completedCount / _questions.length,
                                semanticsLabel:
                                    'Progres misi ${category.title}',
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Progres tersimpan di akunmu. XP diberikan sekali untuk setiap misi yang selesai.',
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text('Pilih misi', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (
                            var index = 0;
                            index < _questions.length;
                            index++
                          )
                            ChoiceChip(
                              avatar:
                                  _completedIds.contains(_questions[index].id)
                                  ? const Icon(Icons.check_circle, size: 18)
                                  : null,
                              label: Text(
                                'Level ${_questions[index].level}: ${_questions[index].title} · ${_questions[index].xp} XP',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              selected: _questionIndex == index,
                              onSelected: _submitting
                                  ? null
                                  : (_) => _selectQuestion(index),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                _question.title,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (_completedIds.contains(_question.id))
                                const Padding(
                                  padding: EdgeInsets.only(top: 8),
                                  child: Text(
                                    'Misi sudah selesai. Kamu dapat mengulang untuk berlatih.',
                                  ),
                                ),
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color:
                                      theme.colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: SelectableText(
                                  _question.prompt,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    height: 1.6,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              const Text('Pilih jawaban yang paling tepat.'),
                              const SizedBox(height: 8),
                              RadioGroup<int>(
                                groupValue: _selectedChoice,
                                onChanged: _choose,
                                child: Column(
                                  children: [
                                    for (
                                      var index = 0;
                                      index < _question.options.length;
                                      index++
                                    )
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        child: Material(
                                          color: _selectedChoice == index
                                              ? theme
                                                    .colorScheme
                                                    .primaryContainer
                                              : theme.colorScheme.surface,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                            side: BorderSide(
                                              color: _selectedChoice == index
                                                  ? theme.colorScheme.primary
                                                  : theme
                                                        .colorScheme
                                                        .outlineVariant,
                                            ),
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: RadioListTile<int>(
                                            value: index,
                                            enabled:
                                                !_submitting &&
                                                _feedback?.correct != true,
                                            title: Text(
                                              '${String.fromCharCode(65 + index)}. ${_question.options[index]}',
                                              style: const TextStyle(
                                                height: 1.5,
                                              ),
                                            ),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 8,
                                                ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (_submitError != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      _submitError!,
                                      style: TextStyle(
                                        color: theme.colorScheme.error,
                                      ),
                                    ),
                                  ),
                                ),
                              if (_feedback != null) _buildFeedback(_feedback!),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  if (_feedback?.correct != true)
                                    FilledButton.icon(
                                      onPressed:
                                          _submitting || _selectedChoice == null
                                          ? null
                                          : _submit,
                                      icon: _submitting
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(Icons.task_alt),
                                      label: Text(
                                        _submitting
                                            ? 'Memeriksa...'
                                            : _submitError != null
                                            ? 'Coba kirim lagi'
                                            : 'Periksa jawaban',
                                      ),
                                    ),
                                  OutlinedButton.icon(
                                    onPressed:
                                        _submitting ||
                                            _selectedChoice == null &&
                                                _feedback == null
                                        ? null
                                        : () => setState(_resetAnswer),
                                    icon: Icon(
                                      _feedback?.correct == true
                                          ? Icons.replay
                                          : Icons.restart_alt,
                                    ),
                                    label: Text(
                                      _feedback?.correct == true
                                          ? 'Ulangi misi'
                                          : 'Reset jawaban',
                                    ),
                                  ),
                                  if (_feedback?.correct == true &&
                                      _nextQuestionIndex != null)
                                    FilledButton.icon(
                                      onPressed: () =>
                                          _selectQuestion(_nextQuestionIndex!),
                                      icon: const Icon(Icons.arrow_forward),
                                      label: const Text('Misi berikutnya'),
                                    ),
                                ],
                              ),
                              if (_feedback?.correct == true &&
                                  _nextQuestionIndex == null)
                                const Padding(
                                  padding: EdgeInsets.only(top: 16),
                                  child: Text(
                                    'Semua misi kategori ini selesai! Kamu dapat mengulang untuk memperkuat pemahamanmu.',
                                  ),
                                ),
                              if (_feedback?.correct == true &&
                                  _nextQuestionIndex == null &&
                                  Navigator.of(context).canPop())
                                TextButton.icon(
                                  onPressed: () => Navigator.of(context).pop(),
                                  icon: const Icon(Icons.arrow_back_rounded),
                                  label: const Text('Kembali ke arena'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _message(String message, String action, IconData icon) => Center(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ArenaMascot(categoryId: widget.category, size: 110),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: Text(action),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _buildFeedback(_QuizFeedback feedback) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: feedback.correct
                ? const Color(0xFFE5F6E9)
                : theme.colorScheme.errorContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                feedback.correct
                    ? feedback.awardedXp > 0
                          ? 'Jawaban tepat! +${feedback.awardedXp} XP'
                          : 'Jawaban tepat! Progres tersimpan; XP misi sudah diperoleh sebelumnya.'
                    : 'Belum tepat. Pelajari penjelasan lalu coba lagi.',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: feedback.correct
                      ? const Color(0xFF176B3A)
                      : theme.colorScheme.onErrorContainer,
                ),
              ),
              if (feedback.correctIndex != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Jawaban yang tepat: ${String.fromCharCode(65 + feedback.correctIndex!)}. ${_question.options[feedback.correctIndex!]}',
                  ),
                ),
              if (feedback.explanation.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: SelectableText(
                    feedback.explanation,
                    style: const TextStyle(height: 1.6),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
