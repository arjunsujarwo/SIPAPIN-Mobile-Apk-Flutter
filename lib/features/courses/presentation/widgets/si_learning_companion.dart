import 'dart:async';
import 'package:flutter/material.dart';

import '../../domain/models/course_learning_content.dart';

class SiLearningCompanion extends StatefulWidget {
  const SiLearningCompanion({
    required this.courseTitle,
    required this.lessonTitle,
    this.now,
    this.lessonId,
    this.reflectionPrompts = const [],
    this.focusDurationMinutes = 10,
    super.key,
  });

  final String courseTitle;
  final String lessonTitle;
  final String? lessonId;
  final List<LessonReflection> reflectionPrompts;
  final int focusDurationMinutes;

  @visibleForTesting
  final DateTime Function()? now;

  @override
  State<SiLearningCompanion> createState() => _SiLearningCompanionState();
}

class _SiLearningCompanionState extends State<SiLearningCompanion> {
  Duration get _configuredDuration => Duration(
    minutes:
        widget.focusDurationMinutes >= 5 && widget.focusDurationMinutes <= 60
        ? widget.focusDurationMinutes
        : 10,
  );
  List<LessonReflection> get _roles => widget.reflectionPrompts.isEmpty
      ? LessonReflection.defaults
      : widget.reflectionPrompts;
  late Duration _sessionDuration;
  late Duration _remaining;
  List<LessonReflection> _lastPrompts = [];

  @override
  void initState() {
    super.initState();
    _sessionDuration = _configuredDuration;
    _remaining = _sessionDuration;
    _lastPrompts = List.of(_roles);
  }

  Timer? _timer;
  DateTime? _deadline;
  int _selectedRole = 0;
  bool _showInspiration = false;

  bool get _isRunning => _timer?.isActive ?? false;
  int get _remainingSeconds => (_remaining.inMilliseconds / 1000).ceil();
  DateTime _now() => widget.now?.call() ?? DateTime.now();

  void _toggleTimer() {
    if (_isRunning) {
      setState(() {
        _updateRemaining();
        _timer?.cancel();
        _timer = null;
        _deadline = null;
      });
      return;
    }
    setState(() {
      if (_remaining == Duration.zero) {
        _sessionDuration = _configuredDuration;
        _remaining = _sessionDuration;
      }
      _deadline = _now().add(_remaining);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(_updateRemaining);
      });
    });
  }

  void _updateRemaining() {
    final remaining = _deadline?.difference(_now());
    if (remaining == null) return;
    _remaining = remaining.isNegative ? Duration.zero : remaining;
    if (_remaining == Duration.zero) {
      _timer?.cancel();
      _timer = null;
      _deadline = null;
    }
  }

  void _resetTimer() {
    setState(() {
      _timer?.cancel();
      _timer = null;
      _deadline = null;
      _sessionDuration = _configuredDuration;
      _remaining = _sessionDuration;
    });
  }

  @override
  void didUpdateWidget(covariant SiLearningCompanion oldWidget) {
    super.didUpdateWidget(oldWidget);
    final prompts = _roles;
    var promptsChanged = _lastPrompts.length != prompts.length;
    if (!promptsChanged) {
      for (var index = 0; index < prompts.length; index++) {
        final before = _lastPrompts[index];
        final after = prompts[index];
        if (before.role != after.role ||
            before.prompt != after.prompt ||
            before.inspiration != after.inspiration) {
          promptsChanged = true;
          break;
        }
      }
    }
    if (promptsChanged) _selectedRole = 0;
    _lastPrompts = List.of(prompts);
    if (promptsChanged ||
        oldWidget.courseTitle != widget.courseTitle ||
        oldWidget.lessonTitle != widget.lessonTitle ||
        oldWidget.lessonId != widget.lessonId) {
      _showInspiration = false;
    }
    if (!_isRunning && _remaining == _sessionDuration) {
      _sessionDuration = _configuredDuration;
      _remaining = _sessionDuration;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final minutes = (_remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (_remainingSeconds % 60).toString().padLeft(2, '0');
    final role = _roles[_selectedRole];
    final timerLabel = _isRunning
        ? 'Jeda'
        : _remainingSeconds == 0
        ? 'Mulai sesi baru'
        : _remaining == _sessionDuration
        ? 'Mulai fokus'
        : 'Lanjutkan';
    final inspiration = _showInspiration
        ? Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF5D9),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              role.inspiration,
              style: const TextStyle(color: Color(0xFF132958), height: 1.6),
            ),
          )
        : const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CompanionCard(
          title: 'Satu sesi, satu langkah',
          icon: Icons.timer_outlined,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sisihkan ${_sessionDuration.inMinutes} menit untuk memahami materi ini.',
              ),
              if (_sessionDuration != _configuredDuration)
                Text(
                  'Sesi berikutnya: ${_configuredDuration.inMinutes} menit.',
                  style: theme.textTheme.bodySmall,
                ),
              const SizedBox(height: 14),
              Semantics(
                label: 'Sisa waktu fokus: $minutes menit $seconds detik',
                excludeSemantics: true,
                child: Text(
                  '$minutes:$seconds',
                  key: const ValueKey('focus-timer-display'),
                  style: theme.textTheme.displaySmall?.copyWith(
                    color: const Color(0xFF132958),
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _remainingSeconds == 0
                    ? 'Sesi fokus selesai. Ambil jeda singkat sebelum lanjut.'
                    : _isRunning
                    ? 'Fokus pada pemahaman. Kamu bisa jeda kapan saja.'
                    : 'Timer untuk sesi ini; tidak memengaruhi progres kursus.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _toggleTimer,
                    icon: Icon(_isRunning ? Icons.pause : Icons.play_arrow),
                    label: Text(timerLabel),
                  ),
                  TextButton.icon(
                    onPressed: _remaining == _sessionDuration && !_isRunning
                        ? null
                        : _resetTimer,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Atur ulang'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _CompanionCard(
          title: 'Latihan refleksi',
          icon: Icons.lightbulb_outline_rounded,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.reflectionPrompts.isEmpty
                    ? 'Coba terapkan pada sistem kampus'
                    : 'Hubungkan konsep dengan kasus nyata',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Hubungkan pemahamanmu dari â€œ${widget.lessonTitle}â€ '
                'di ${widget.courseTitle} dengan '
                '${widget.reflectionPrompts.isEmpty ? 'kasus KRS' : 'kasus'} berikut.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var index = 0; index < _roles.length; index++)
                    ChoiceChip(
                      avatar: Icon(_roleIcon(_roles[index].role), size: 17),
                      label: Text(_roles[index].role),
                      selected: _selectedRole == index,
                      onSelected: (_) => setState(() {
                        _selectedRole = index;
                        _showInspiration = false;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(role.prompt, style: const TextStyle(height: 1.6)),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () =>
                    setState(() => _showInspiration = !_showInspiration),
                icon: Icon(
                  _showInspiration
                      ? Icons.expand_less
                      : Icons.auto_awesome_outlined,
                ),
                label: Text(
                  _showInspiration ? 'Tutup inspirasi' : 'Lihat inspirasi',
                ),
              ),
              if (MediaQuery.disableAnimationsOf(context))
                inspiration
              else
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  alignment: Alignment.topLeft,
                  child: inspiration,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CompanionCard extends StatelessWidget {
  const _CompanionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFDFE7F5)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF244CC2)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF132958),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

IconData _roleIcon(String role) => switch (role.trim().toLowerCase()) {
  'analis sistem' => Icons.account_tree_outlined,
  'perancang data' => Icons.storage_rounded,
  'pengembang' => Icons.code_rounded,
  _ => Icons.lightbulb_outline_rounded,
};
