import 'package:flutter/material.dart';
import '../widgets/arena_dialog.dart';

import '../../../../core/errors/user_error_message.dart';
import '../widgets/uiux_invalid_mission_screen.dart';

import '../../../../core/branding/app_brand.dart';
import '../../data/uiux_game_repository.dart';
import '../../domain/uiux_accessibility_engine.dart';
import '../../domain/uiux_accessibility_models.dart';
import '../../domain/uiux_game_models.dart';

class UiUxAccessibilityScreen extends StatefulWidget {
  const UiUxAccessibilityScreen({
    required this.mission,
    required this.repository,
    super.key,
  });

  final UiUxMission mission;
  final UiUxGameRepository repository;

  @override
  State<UiUxAccessibilityScreen> createState() =>
      _UiUxAccessibilityScreenState();
}

class _UiUxAccessibilityScreenState extends State<UiUxAccessibilityScreen> {
  final _engine = const UiUxAccessibilityEngine();

  late final UiUxAccessibilityConfig _config;
  String? _configurationError;

  final Map<String, double> _sliderValues = {};
  final Map<String, bool> _toggleValues = {};

  UiUxAccessibilityEvaluation? _evaluation;

  bool _saving = false;
  String? _saveError;
  UiUxPlayerProgress? _savedProgress;

  int _selectedTaskIndex = 0;

  @override
  void initState() {
    super.initState();

    try {
      _config = UiUxAccessibilityConfig.fromMap(widget.mission.configuration);
      _configurationError = _config.validationError;
    } on FormatException {
      _config = const UiUxAccessibilityConfig(
        instruction: '',
        screenTitle: '',
        tasks: [],
      );
      _configurationError = 'Data misi belum sesuai.';
    }

    for (final task in _config.tasks) {
      if (task.type == 'slider') {
        _sliderValues[task.id] = task.currentValue;
      }

      if (task.type == 'toggle') {
        _toggleValues[task.id] = task.enabled;
      }
    }
  }

  UiUxAccessibilityTask get _selectedTask {
    return _config.tasks[_selectedTaskIndex];
  }

  bool _isTaskSolved(UiUxAccessibilityTask task) {
    if (task.type == 'slider') {
      final value = _sliderValues[task.id] ?? task.currentValue;

      return value >= task.targetValue;
    }

    if (task.type == 'toggle') {
      final value = _toggleValues[task.id] ?? task.enabled;

      return value == task.expectedEnabled;
    }

    return false;
  }

  int get _solvedCount {
    var solved = 0;

    for (final task in _config.tasks) {
      if (_isTaskSolved(task)) {
        solved++;
      }
    }

    return solved;
  }

  double get _progress {
    if (_config.tasks.isEmpty) {
      return 0;
    }

    return _solvedCount / _config.tasks.length;
  }

  Future<void> _submit() async {
    if (_saving || _evaluation != null) {
      return;
    }

    final evaluation = _engine.evaluate(
      config: _config,
      sliderValues: _sliderValues,
      toggleValues: _toggleValues,
      xpReward: widget.mission.xpReward,
    );

    setState(() {
      _evaluation = evaluation;
      _saving = true;
      _saveError = null;
      _savedProgress = null;
    });

    try {
      final progress = await widget.repository.submitProgress(
        missionId: widget.mission.id,
        completed: evaluation.success,
        score: evaluation.score,
        stars: evaluation.stars,
        xpAwarded: evaluation.xpAwarded,
        result: {
          'schema_version': 4,
          'game_type': 'accessibility_audit',
          'slider_values': Map<String, double>.of(_sliderValues),
          'toggle_values': Map<String, bool>.of(_toggleValues),
          'correct_tasks': evaluation.correctTasks,
          'failed_tasks': evaluation.failedTasks,
        },
      );
      if (mounted) setState(() => _savedProgress = progress);
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(
        () =>
            _saveError = userErrorMessage(error, action: 'Penyimpanan progres'),
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userErrorMessage(error, action: 'Penyimpanan progres')),
          duration: const Duration(seconds: 10),
          action: SnackBarAction(
            label: 'Coba lagi',
            onPressed: () {
              if (!mounted || _saving) return;
              setState(() => _evaluation = null);
              _submit();
            },
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
    if (!mounted) {
      return;
    }
    await showArenaResult(
      context,
      success:
          _savedProgress != null &&
          (_savedProgress!.lastResult['correct'] is bool
              ? _savedProgress!.lastResult['correct'] == true
              : evaluation.success),
      message:
          _saveError ??
          'Hasil diperiksa dan progres tersimpan. Lihat rincian untuk memahami penilaian.',
      category: 'uiux',
    );
  }

  void _retry() {
    setState(() {
      _evaluation = null;
      _saveError = null;
      _selectedTaskIndex = 0;

      for (final task in _config.tasks) {
        if (task.type == 'slider') {
          _sliderValues[task.id] = task.currentValue;
        }

        if (task.type == 'toggle') {
          _toggleValues[task.id] = task.enabled;
        }
      }
    });
  }

  void _nextTask() {
    if (_selectedTaskIndex >= _config.tasks.length - 1) {
      return;
    }

    setState(() {
      _selectedTaskIndex++;
    });
  }

  void _previousTask() {
    if (_selectedTaskIndex <= 0) {
      return;
    }

    setState(() {
      _selectedTaskIndex--;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_configurationError != null) {
      return UiUxInvalidMissionScreen(title: widget.mission.title);
    }
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(
        actions: [
          uiUxGuideButton(
            context,
            widget.mission.title,
            'Periksa tugas, lalu atur pilihan atau penggeser sesuai kebutuhan aksesibilitas.',
          ),
        ],
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.mission.title,
              style: const TextStyle(
                color: Color(0xFF152C62),
                fontWeight: FontWeight.w900,
              ),
            ),
            const Text(
              'Accessibility Lab',
              style: TextStyle(color: Color(0xFF718096), fontSize: 10),
            ),
          ],
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 950;

          return SingleChildScrollView(
            padding: EdgeInsets.all(desktop ? 24 : 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Column(
                  children: [
                    _MissionHero(
                      mission: widget.mission,
                      config: _config,
                      solved: _solvedCount,
                      total: _config.tasks.length,
                      progress: _progress,
                    ),

                    const SizedBox(height: 18),

                    if (_evaluation == null)
                      desktop
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 6,
                                  child: _PreviewPanel(
                                    mission: widget.mission,
                                    config: _config,
                                    selectedTask: _selectedTask,
                                    sliderValues: _sliderValues,
                                    toggleValues: _toggleValues,
                                    isSolved: _isTaskSolved,
                                  ),
                                ),
                                const SizedBox(width: 18),
                                Expanded(
                                  flex: 5,
                                  child: _InspectorPanel(
                                    config: _config,
                                    selectedTaskIndex: _selectedTaskIndex,
                                    sliderValues: _sliderValues,
                                    toggleValues: _toggleValues,
                                    isSolved: _isTaskSolved,
                                    onTaskSelected: (index) {
                                      setState(() {
                                        _selectedTaskIndex = index;
                                      });
                                    },
                                    onSliderChanged: (id, value) {
                                      setState(() {
                                        _sliderValues[id] = value;
                                      });
                                    },
                                    onToggleChanged: (id, value) {
                                      setState(() {
                                        _toggleValues[id] = value;
                                      });
                                    },
                                    onPrevious: _previousTask,
                                    onNext: _nextTask,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              children: [
                                _PreviewPanel(
                                  mission: widget.mission,
                                  config: _config,
                                  selectedTask: _selectedTask,
                                  sliderValues: _sliderValues,
                                  toggleValues: _toggleValues,
                                  isSolved: _isTaskSolved,
                                ),
                                const SizedBox(height: 16),
                                _InspectorPanel(
                                  config: _config,
                                  selectedTaskIndex: _selectedTaskIndex,
                                  sliderValues: _sliderValues,
                                  toggleValues: _toggleValues,
                                  isSolved: _isTaskSolved,
                                  onTaskSelected: (index) {
                                    setState(() {
                                      _selectedTaskIndex = index;
                                    });
                                  },
                                  onSliderChanged: (id, value) {
                                    setState(() {
                                      _sliderValues[id] = value;
                                    });
                                  },
                                  onToggleChanged: (id, value) {
                                    setState(() {
                                      _toggleValues[id] = value;
                                    });
                                  },
                                  onPrevious: _previousTask,
                                  onNext: _nextTask,
                                ),
                              ],
                            )
                    else
                      _ResultPanel(
                        mission: widget.mission,
                        config: _config,
                        evaluation: _evaluation!,
                        savedXp: _savedProgress?.xpAwarded,
                        onRetry: _saving ? null : _retry,
                        onFinish: _saving
                            ? null
                            : () => Navigator.of(context).pop(),
                      ),

                    if (_saveError != null) ...[
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _saveError!,
                                key: const ValueKey('progress-save-error'),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                key: const ValueKey('retry-progress-save'),
                                onPressed: _saving
                                    ? null
                                    : () {
                                        setState(() => _evaluation = null);
                                        _submit();
                                      },
                                icon: const Icon(Icons.refresh),
                                label: const Text('Simpan ulang progres'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    if (_evaluation == null) ...[
                      const SizedBox(height: 18),

                      _SubmitBar(
                        solved: _solvedCount,
                        total: _config.tasks.length,
                        saving: _saving,
                        onSubmit: _submit,
                      ),
                    ],

                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ============================================================
// HERO
// ============================================================

class _MissionHero extends StatelessWidget {
  const _MissionHero({
    required this.mission,
    required this.config,
    required this.solved,
    required this.total,
    required this.progress,
  });

  final UiUxMission mission;
  final UiUxAccessibilityConfig config;

  final int solved;
  final int total;

  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 18, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF152C62), Color(0xFF315BB9)],
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22152C62),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _HeroBadge(text: 'LEVEL ${mission.curriculumOrder}'),
                    const _HeroBadge(text: 'ACCESSIBILITY LAB'),
                  ],
                ),

                const SizedBox(height: 12),

                Text(
                  mission.objective,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    height: 1.25,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  config.instruction,
                  style: const TextStyle(
                    color: Color(0xFFDCE6FF),
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 14),

                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: Colors.white24,
                          color: const Color(0xFFFFD66D),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '$solved/$total selesai',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                Row(
                  children: [
                    const Icon(
                      Icons.bolt_rounded,
                      color: Color(0xFFFFD66D),
                      size: 18,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${mission.xpReward} XP',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          SizedBox(
            width: 130,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Transform.rotate(
                  angle: -0.04,
                  child: Image.asset(AppBrand.mascotAsset, fit: BoxFit.contain),
                ),
                Positioned(
                  right: 0,
                  top: 5,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFD66D),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(
                      Icons.accessibility_new_rounded,
                      color: Color(0xFF152C62),
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFFFD66D),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF152C62),
          fontSize: 8,
          letterSpacing: 0.8,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

// ============================================================
// PREVIEW
// ============================================================

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({
    required this.mission,
    required this.config,
    required this.selectedTask,
    required this.sliderValues,
    required this.toggleValues,
    required this.isSolved,
  });

  final UiUxMission mission;
  final UiUxAccessibilityConfig config;
  final UiUxAccessibilityTask selectedTask;

  final Map<String, double> sliderValues;

  final Map<String, bool> toggleValues;

  final bool Function(UiUxAccessibilityTask) isSolved;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: '01 • App Preview',
      subtitle: 'Lihat dampak perubahan accessibility secara langsung.',
      icon: Icons.phone_android_rounded,
      child: Column(
        children: [
          _PreviewHint(
            selectedTask: selectedTask,
            solved: isSolved(selectedTask),
          ),

          const SizedBox(height: 14),

          Center(
            child: _AccessibilityPhone(
              mission: mission,
              sliderValues: sliderValues,
              toggleValues: toggleValues,
              selectedTask: selectedTask,
            ),
          ),

          const SizedBox(height: 16),

          const _PreviewLegend(),
        ],
      ),
    );
  }
}

class _PreviewHint extends StatelessWidget {
  const _PreviewHint({required this.selectedTask, required this.solved});

  final UiUxAccessibilityTask selectedTask;

  final bool solved;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: solved ? const Color(0xFFEAF7F0) : const Color(0xFFFFF4D2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            solved ? Icons.check_circle_rounded : Icons.visibility_outlined,
            color: solved ? const Color(0xFF28785A) : const Color(0xFFB67A00),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  solved
                      ? 'Masalah berhasil diperbaiki'
                      : 'Sedang mengaudit: ${selectedTask.title}',
                  style: const TextStyle(
                    color: Color(0xFF152C62),
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  selectedTask.description,
                  style: const TextStyle(
                    color: Color(0xFF687386),
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccessibilityPhone extends StatelessWidget {
  const _AccessibilityPhone({
    required this.mission,
    required this.sliderValues,
    required this.toggleValues,
    required this.selectedTask,
  });

  final UiUxMission mission;

  final Map<String, double> sliderValues;

  final Map<String, bool> toggleValues;

  final UiUxAccessibilityTask selectedTask;

  double _value(String id, double fallback) {
    return sliderValues[id] ?? fallback;
  }

  bool _enabled(String id, bool fallback) {
    return toggleValues[id] ?? fallback;
  }

  bool _selected(List<String> ids) {
    return ids.contains(selectedTask.id);
  }

  @override
  Widget build(BuildContext context) {
    final textContrast = _value(
      'contrast',
      _value('text_contrast', _value('label_contrast', 2.2)),
    );

    final bodyContrast = textContrast.clamp(1.0, 7.0).toDouble();

    final secondaryOpacity = (bodyContrast / 7).clamp(0.25, 1.0).toDouble();

    final buttonSize = _value(
      'touch_target',
      _value('main_button', _value('button_target', 34)),
    );

    final inputHeight = _value('input_height', 42);

    final iconTarget = _value('icon_button', _value('navigation_target', 30));

    final spacing = _value('spacing', 4);

    final semanticEnabled = _enabled(
      'semantic_label',
      _enabled('semantic_input', _enabled('screen_reader', false)),
    );

    final keyboardEnabled = _enabled(
      'keyboard_navigation',
      _enabled('keyboard_form', _enabled('keyboard_support', false)),
    );

    final focusEnabled = _enabled('focus_indicator', false);

    final imageAlt = _enabled(
      'image_alt',
      _enabled('image_description', false),
    );

    final buttonSemantic = _enabled(
      'button_semantic',
      _enabled('semantic_navigation', false),
    );

    return Container(
      width: 350,
      padding: const EdgeInsets.fromLTRB(15, 12, 15, 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: const Color(0xFF152C62), width: 5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18152C62),
            blurRadius: 22,
            offset: Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 52,
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xFFD7DBE3),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),

          const SizedBox(height: 18),

          Row(
            children: [
              _PreviewIconButton(
                icon: Icons.arrow_back,
                size: iconTarget,
                highlighted: _selected(const [
                  'icon_button',
                  'navigation_target',
                ]),
                solved: iconTarget >= 44,
              ),

              const Spacer(),

              const Text(
                'SIPAPIN',
                style: TextStyle(
                  color: Color(0xFF152C62),
                  fontWeight: FontWeight.w900,
                ),
              ),

              const Spacer(),

              _PreviewIconButton(
                icon: Icons.favorite_border,
                size: iconTarget,
                highlighted: _selected(const [
                  'icon_button',
                  'navigation_target',
                ]),
                solved: iconTarget >= 44,
              ),
            ],
          ),

          const SizedBox(height: 18),

          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 112,
            decoration: BoxDecoration(
              color: const Color(0xFFEDF2FF),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _selected(const ['image_alt', 'image_description'])
                    ? imageAlt
                          ? const Color(0xFF2F8A65)
                          : const Color(0xFFC54B4B)
                    : Colors.transparent,
                width: 2,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Icon(
                  Icons.image_outlined,
                  size: 42,
                  color: Color(0xFF315BB9),
                ),
                if (imageAlt)
                  const Positioned(
                    right: 8,
                    top: 8,
                    child: _PreviewStatus(success: true, text: 'Alt'),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          const Text(
            'Flutter Mobile Development',
            style: TextStyle(
              color: Color(0xFF152C62),
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 5),

          AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 180),
            style: TextStyle(
              color: const Color(
                0xFF152C62,
              ).withValues(alpha: secondaryOpacity),
              fontSize: 11,
              height: 1.5,
            ),
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color:
                      _selected(const [
                        'contrast',
                        'text_contrast',
                        'label_contrast',
                      ])
                      ? bodyContrast >= 4.5
                            ? const Color(0xFF2F8A65)
                            : const Color(0xFFC54B4B)
                      : Colors.transparent,
                ),
              ),
              child: const Text(
                'Pelajari Flutter dari fundamental '
                'hingga membangun aplikasi Android '
                'dan Windows.',
              ),
            ),
          ),

          const SizedBox(height: 16),

          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: inputHeight.clamp(28.0, 64.0).toDouble(),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFD),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _selected(const ['input_height'])
                    ? inputHeight >= 48
                          ? const Color(0xFF2F8A65)
                          : const Color(0xFFC54B4B)
                    : const Color(0xFFDCE3EE),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Icon(Icons.email_outlined, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    semanticEnabled ? 'Email mahasiswa' : 'Text field',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF687386),
                    ),
                  ),
                ),
                if (semanticEnabled)
                  const _PreviewStatus(success: true, text: 'Semantic'),
              ],
            ),
          ),

          SizedBox(height: spacing.clamp(2.0, 20.0).toDouble()),

          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: inputHeight.clamp(28.0, 64.0).toDouble(),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFD),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFDCE3EE)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: const Row(
              children: [
                Icon(Icons.lock_outline, size: 18),
                SizedBox(width: 8),
                Text('Password', style: TextStyle(fontSize: 10)),
              ],
            ),
          ),

          const SizedBox(height: 14),

          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: buttonSize.clamp(28.0, 72.0).toDouble(),
            decoration: BoxDecoration(
              color: const Color(0xFF152C62),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color:
                    _selected(const [
                      'touch_target',
                      'main_button',
                      'button_target',
                    ])
                    ? buttonSize >= 48
                          ? const Color(0xFF2F8A65)
                          : const Color(0xFFC54B4B)
                    : Colors.transparent,
                width: 2,
              ),
              boxShadow: focusEnabled
                  ? const [
                      BoxShadow(
                        color: Color(0x66315BB9),
                        spreadRadius: 3,
                        blurRadius: 0,
                      ),
                    ]
                  : null,
            ),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    buttonSemantic ? 'Daftar Kursus' : 'Lanjut',
                    style: const TextStyle(
                      color: Color(0xFFFFD66D),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (keyboardEnabled) ...[
                    const SizedBox(width: 7),
                    const Icon(
                      Icons.keyboard_alt_outlined,
                      size: 15,
                      color: Color(0xFFFFD66D),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewIconButton extends StatelessWidget {
  const _PreviewIconButton({
    required this.icon,
    required this.size,
    required this.highlighted,
    required this.solved,
  });

  final IconData icon;

  final double size;
  final bool highlighted;
  final bool solved;

  @override
  Widget build(BuildContext context) {
    final actualSize = size.clamp(24.0, 64.0).toDouble();

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: actualSize,
      height: actualSize,
      decoration: BoxDecoration(
        color: const Color(0xFFF3F6FB),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highlighted
              ? solved
                    ? const Color(0xFF2F8A65)
                    : const Color(0xFFC54B4B)
              : Colors.transparent,
          width: 2,
        ),
      ),
      child: Icon(icon, size: 18, color: const Color(0xFF152C62)),
    );
  }
}

class _PreviewStatus extends StatelessWidget {
  const _PreviewStatus({required this.success, required this.text});

  final bool success;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: success ? const Color(0xFFEAF7F0) : const Color(0xFFFFEEEE),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: success ? const Color(0xFF28785A) : const Color(0xFF9B2C2C),
          fontSize: 7,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _PreviewLegend extends StatelessWidget {
  const _PreviewLegend();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _LegendDot(color: Color(0xFFC54B4B), text: 'Belum sesuai'),
        SizedBox(width: 14),
        _LegendDot(color: Color(0xFF2F8A65), text: 'Sudah sesuai'),
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(color: Color(0xFF717B8D), fontSize: 9),
        ),
      ],
    );
  }
}

// ============================================================
// INSPECTOR
// ============================================================

class _InspectorPanel extends StatelessWidget {
  const _InspectorPanel({
    required this.config,
    required this.selectedTaskIndex,
    required this.sliderValues,
    required this.toggleValues,
    required this.isSolved,
    required this.onTaskSelected,
    required this.onSliderChanged,
    required this.onToggleChanged,
    required this.onPrevious,
    required this.onNext,
  });

  final UiUxAccessibilityConfig config;

  final int selectedTaskIndex;

  final Map<String, double> sliderValues;

  final Map<String, bool> toggleValues;

  final bool Function(UiUxAccessibilityTask) isSolved;

  final ValueChanged<int> onTaskSelected;

  final void Function(String, double) onSliderChanged;

  final void Function(String, bool) onToggleChanged;

  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final task = config.tasks[selectedTaskIndex];

    final solved = isSolved(task);

    return _Panel(
      title: '02 • Accessibility Inspector',
      subtitle: 'Pilih masalah, pahami dampaknya, lalu perbaiki.',
      icon: Icons.accessibility_new_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TaskNavigator(
            tasks: config.tasks,
            selectedIndex: selectedTaskIndex,
            isSolved: isSolved,
            onSelected: onTaskSelected,
          ),

          const SizedBox(height: 16),

          _InspectorTaskCard(
            task: task,
            solved: solved,
            sliderValue: sliderValues[task.id],
            toggleValue: toggleValues[task.id],
            onSliderChanged: (value) => onSliderChanged(task.id, value),
            onToggleChanged: (value) => onToggleChanged(task.id, value),
          ),

          const SizedBox(height: 14),

          _MascotCoach(task: task, solved: solved),

          const SizedBox(height: 14),

          Row(
            children: [
              OutlinedButton.icon(
                onPressed: selectedTaskIndex > 0 ? onPrevious : null,
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Sebelumnya'),
              ),

              const Spacer(),

              FilledButton.icon(
                onPressed: selectedTaskIndex < config.tasks.length - 1
                    ? onNext
                    : null,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF152C62),
                  foregroundColor: const Color(0xFFFFD66D),
                ),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Berikutnya'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TaskNavigator extends StatelessWidget {
  const _TaskNavigator({
    required this.tasks,
    required this.selectedIndex,
    required this.isSolved,
    required this.onSelected,
  });

  final List<UiUxAccessibilityTask> tasks;

  final int selectedIndex;

  final bool Function(UiUxAccessibilityTask) isSolved;

  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (var index = 0; index < tasks.length; index++)
          InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: () => onSelected(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isSolved(tasks[index])
                    ? const Color(0xFF28785A)
                    : index == selectedIndex
                    ? const Color(0xFF152C62)
                    : const Color(0xFFE9EDF4),
                shape: BoxShape.circle,
                border: Border.all(
                  color: index == selectedIndex
                      ? const Color(0xFFFFD66D)
                      : Colors.transparent,
                  width: 2,
                ),
              ),
              child: Center(
                child: isSolved(tasks[index])
                    ? const Icon(
                        Icons.check_rounded,
                        size: 17,
                        color: Colors.white,
                      )
                    : Text(
                        '${index + 1}',
                        style: TextStyle(
                          color: index == selectedIndex
                              ? const Color(0xFFFFD66D)
                              : const Color(0xFF788294),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

class _InspectorTaskCard extends StatelessWidget {
  const _InspectorTaskCard({
    required this.task,
    required this.solved,
    required this.sliderValue,
    required this.toggleValue,
    required this.onSliderChanged,
    required this.onToggleChanged,
  });

  final UiUxAccessibilityTask task;

  final bool solved;

  final double? sliderValue;
  final bool? toggleValue;

  final ValueChanged<double> onSliderChanged;

  final ValueChanged<bool> onToggleChanged;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: solved ? const Color(0xFFF0FAF5) : const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: solved ? const Color(0xFFB7DFCA) : const Color(0xFFE0E6F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  task.title,
                  style: const TextStyle(
                    color: Color(0xFF152C62),
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              _TaskStatusBadge(solved: solved),
            ],
          ),

          const SizedBox(height: 6),

          Text(
            task.description,
            style: const TextStyle(
              color: Color(0xFF697487),
              fontSize: 11,
              height: 1.5,
            ),
          ),

          const SizedBox(height: 18),

          if (task.type == 'slider')
            _SliderControl(
              task: task,
              value: sliderValue ?? task.currentValue,
              solved: solved,
              onChanged: onSliderChanged,
            ),

          if (task.type == 'toggle')
            _ToggleControl(
              task: task,
              value: toggleValue ?? task.enabled,
              solved: solved,
              onChanged: onToggleChanged,
            ),
        ],
      ),
    );
  }
}

class _TaskStatusBadge extends StatelessWidget {
  const _TaskStatusBadge({required this.solved});

  final bool solved;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: solved ? const Color(0xFFEAF7F0) : const Color(0xFFFFEEEE),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            solved ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            size: 14,
            color: solved ? const Color(0xFF28785A) : const Color(0xFFB23A3A),
          ),
          const SizedBox(width: 4),
          Text(
            solved ? 'PASS' : 'ISSUE',
            style: TextStyle(
              color: solved ? const Color(0xFF28785A) : const Color(0xFFB23A3A),
              fontSize: 8,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _SliderControl extends StatelessWidget {
  const _SliderControl({
    required this.task,
    required this.value,
    required this.solved,
    required this.onChanged,
  });

  final UiUxAccessibilityTask task;

  final double value;
  final bool solved;

  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            _MetricBox(
              label: 'CURRENT',
              value: '${value.toStringAsFixed(1)} ${task.unit}',
              success: solved,
            ),

            const SizedBox(width: 10),

            _MetricBox(
              label: 'TARGET',
              value: '≥ ${task.targetValue.toStringAsFixed(1)} ${task.unit}',
              success: true,
            ),
          ],
        ),

        const SizedBox(height: 14),

        Slider(
          min: task.minValue,
          max: task.maxValue,
          value: value.clamp(task.minValue, task.maxValue).toDouble(),
          divisions: ((task.maxValue - task.minValue) * 2).round().clamp(
            1,
            100,
          ),
          label: '${value.toStringAsFixed(1)} ${task.unit}',
          activeColor: const Color(0xFF315BB9),
          onChanged: onChanged,
        ),

        Row(
          children: [
            Text(
              '${task.minValue.toStringAsFixed(0)} ${task.unit}',
              style: const TextStyle(color: Color(0xFF8A94A5), fontSize: 9),
            ),
            const Spacer(),
            Text(
              '${task.maxValue.toStringAsFixed(0)} ${task.unit}',
              style: const TextStyle(color: Color(0xFF8A94A5), fontSize: 9),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricBox extends StatelessWidget {
  const _MetricBox({
    required this.label,
    required this.value,
    required this.success,
  });

  final String label;
  final String value;

  final bool success;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: success ? const Color(0xFFEAF7F0) : const Color(0xFFFFEEEE),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF7B8595),
                fontSize: 8,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              style: const TextStyle(
                color: Color(0xFF152C62),
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToggleControl extends StatelessWidget {
  const _ToggleControl({
    required this.task,
    required this.value,
    required this.solved,
    required this.onChanged,
  });

  final UiUxAccessibilityTask task;
  final bool value;
  final bool solved;

  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFEDF2FF),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: solved ? const Color(0xFF28785A) : const Color(0xFF152C62),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(_toggleIcon(task.id), color: const Color(0xFFFFD66D)),
          ),

          const SizedBox(width: 11),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value ? 'Fitur aktif' : 'Fitur tidak aktif',
                  style: const TextStyle(
                    color: Color(0xFF152C62),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  task.expectedEnabled
                      ? 'Aktifkan fitur ini untuk memenuhi accessibility requirement.'
                      : 'Fitur ini seharusnya tidak aktif.',
                  style: const TextStyle(
                    color: Color(0xFF687386),
                    fontSize: 9,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }

  static IconData _toggleIcon(String id) {
    if (id.contains('screen_reader')) {
      return Icons.record_voice_over;
    }

    if (id.contains('semantic') || id.contains('label')) {
      return Icons.text_fields_rounded;
    }

    if (id.contains('keyboard')) {
      return Icons.keyboard_alt_outlined;
    }

    if (id.contains('focus')) {
      return Icons.center_focus_strong;
    }

    if (id.contains('image') || id.contains('alt')) {
      return Icons.image_outlined;
    }

    if (id.contains('error')) {
      return Icons.error_outline_rounded;
    }

    return Icons.accessibility_new_rounded;
  }
}

// ============================================================
// MASCOT COACH
// ============================================================

class _MascotCoach extends StatelessWidget {
  const _MascotCoach({required this.task, required this.solved});

  final UiUxAccessibilityTask task;

  final bool solved;

  String get _message {
    if (solved) {
      if (task.type == 'slider') {
        return 'Bagus! Nilai ini sudah memenuhi target mission. Perhatikan juga perubahan langsung pada preview.';
      }

      return 'Bagus! Fitur accessibility ini sekarang berada pada kondisi yang tepat.';
    }

    if (task.id.contains('contrast')) {
      return 'Coba tingkatkan nilainya sampai teks lebih mudah dibaca. Perhatikan perubahan warna pada preview.';
    }

    if (task.id.contains('touch') ||
        task.id.contains('target') ||
        task.id.contains('size')) {
      return 'Elemen yang terlalu kecil lebih sulit disentuh. Naikkan ukurannya dan lihat area target pada preview.';
    }

    if (task.id.contains('keyboard')) {
      return 'Pengguna keyboard perlu berpindah antar elemen tanpa mouse. Aktifkan dukungan keyboard.';
    }

    if (task.id.contains('focus')) {
      return 'Pengguna harus dapat melihat elemen mana yang sedang fokus.';
    }

    if (task.id.contains('semantic') || task.id.contains('screen_reader')) {
      return 'Screen reader membutuhkan informasi yang tidak terlihat secara visual. Aktifkan semantic information.';
    }

    if (task.id.contains('image') || task.id.contains('alt')) {
      return 'Gambar penting perlu memiliki deskripsi agar pengguna screen reader memahami isinya.';
    }

    return 'Amati preview di sebelah kiri lalu ubah pengaturan sampai status berubah menjadi PASS.';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          width: 68,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Transform.rotate(
                angle: solved ? 0.05 : -0.05,
                child: Image.asset(AppBrand.mascotAsset, fit: BoxFit.contain),
              ),
              Positioned(
                right: -2,
                top: 0,
                child: Container(
                  width: 25,
                  height: 25,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFD66D),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white),
                  ),
                  child: Icon(
                    solved
                        ? Icons.thumb_up_alt_rounded
                        : Icons.lightbulb_rounded,
                    size: 14,
                    color: const Color(0xFF152C62),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 8),

        Expanded(
          child: Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4D2),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
                bottomRight: Radius.circular(14),
              ),
            ),
            child: Text(
              _message,
              style: const TextStyle(
                color: Color(0xFF152C62),
                fontSize: 10,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// SUBMIT
// ============================================================

class _SubmitBar extends StatelessWidget {
  const _SubmitBar({
    required this.solved,
    required this.total,
    required this.saving,
    required this.onSubmit,
  });

  final int solved;
  final int total;

  final bool saving;

  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE0E6F0)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  solved == total
                      ? 'Semua audit sudah PASS!'
                      : 'Audit belum selesai',
                  style: const TextStyle(
                    color: Color(0xFF152C62),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$solved dari $total accessibility issue sudah diperbaiki.',
                  style: const TextStyle(
                    color: Color(0xFF737E90),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),

          FilledButton.icon(
            onPressed: saving ? null : onSubmit,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF152C62),
              foregroundColor: const Color(0xFFFFD66D),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            ),
            icon: saving
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.fact_check_outlined),
            label: Text(saving ? 'Memeriksa' : 'Final Audit'),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// RESULT
// ============================================================

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.mission,
    required this.config,
    required this.evaluation,
    required this.savedXp,
    required this.onRetry,
    required this.onFinish,
  });

  final UiUxMission mission;

  final UiUxAccessibilityConfig config;

  final UiUxAccessibilityEvaluation evaluation;

  final int? savedXp;

  final VoidCallback? onRetry;
  final VoidCallback? onFinish;

  @override
  Widget build(BuildContext context) {
    final success = evaluation.success;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE0E6F0)),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 145,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Transform.rotate(
                  angle: success ? 0.05 : -0.04,
                  child: Image.asset(AppBrand.mascotAsset, fit: BoxFit.contain),
                ),
                Positioned(
                  right: 0,
                  top: 4,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFD66D),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      success
                          ? Icons.emoji_events_rounded
                          : Icons.school_rounded,
                      color: const Color(0xFF152C62),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          Text(
            success ? 'Accessibility Audit Passed!' : 'Audit Belum Lulus',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF152C62),
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            evaluation.feedback,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF6E798B), height: 1.5),
          ),

          const SizedBox(height: 20),

          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              _ResultStat(
                icon: Icons.analytics_outlined,
                label: 'Score',
                value: '${evaluation.score}/100',
              ),
              _ResultStat(
                icon: Icons.star_rounded,
                label: 'Stars',
                value: '${evaluation.stars}/3',
              ),
              _ResultStat(
                icon: Icons.bolt_rounded,
                label: 'XP',
                value: savedXp == null ? '-' : '+$savedXp',
              ),
              _ResultStat(
                icon: Icons.accessibility_new_rounded,
                label: 'Passed',
                value:
                    '${evaluation.correctTasks.length}/${config.tasks.length}',
              ),
            ],
          ),

          const SizedBox(height: 18),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 3; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Icon(
                    i < evaluation.stars
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 36,
                    color: i < evaluation.stars
                        ? const Color(0xFFD29A1B)
                        : const Color(0xFFD5DAE3),
                  ),
                ),
            ],
          ),

          if (evaluation.failedTasks.isNotEmpty) ...[
            const SizedBox(height: 20),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4D2),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Perlu dipelajari lagi',
                    style: TextStyle(
                      color: Color(0xFF152C62),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final id in evaluation.failedTasks)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text(
                        '• ${_taskLabel(config, id)}',
                        style: const TextStyle(
                          color: Color(0xFF6E5A25),
                          fontSize: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 22),

          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba Lagi'),
              ),

              FilledButton.icon(
                onPressed: onFinish,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF152C62),
                  foregroundColor: const Color(0xFFFFD66D),
                ),
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Selesai'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  static String _taskLabel(UiUxAccessibilityConfig config, String id) {
    for (final task in config.tasks) {
      if (task.id == id) {
        return task.title;
      }
    }

    return id;
  }
}

class _ResultStat extends StatelessWidget {
  const _ResultStat({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 115,
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFEDF2FF),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Icon(icon, color: const Color(0xFF315BB9), size: 20),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF152C62),
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: Color(0xFF707B8F), fontSize: 9),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// COMMON PANEL
// ============================================================

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE0E6F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D152C62),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 41,
                height: 41,
                decoration: BoxDecoration(
                  color: const Color(0xFF152C62),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: const Color(0xFFFFD66D)),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Color(0xFF152C62),
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xFF758094),
                        fontSize: 10,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          child,
        ],
      ),
    );
  }
}
