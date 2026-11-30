import 'package:flutter/material.dart';
import '../widgets/arena_dialog.dart';

import '../../../../core/errors/user_error_message.dart';
import '../widgets/uiux_invalid_mission_screen.dart';

import '../../../../core/branding/app_brand.dart';
import '../../data/uiux_game_repository.dart';
import '../../domain/uiux_case_study_engine.dart';
import '../../domain/uiux_case_study_models.dart';
import '../../domain/uiux_game_models.dart';

class UiUxCaseStudyScreen extends StatefulWidget {
  const UiUxCaseStudyScreen({
    required this.mission,
    required this.repository,
    super.key,
  });

  final UiUxMission mission;
  final UiUxGameRepository repository;

  @override
  State<UiUxCaseStudyScreen> createState() => _UiUxCaseStudyScreenState();
}

class _UiUxCaseStudyScreenState extends State<UiUxCaseStudyScreen> {
  static const navy = Color(0xFF152C62);
  static const blue = Color(0xFF315BB9);
  static const gold = Color(0xFFFFD66D);
  static const background = Color(0xFFF5F7FC);

  final _engine = const UiUxCaseStudyEngine();

  late final UiUxCaseStudyConfig _config;
  String? _configurationError;

  final Map<String, List<String>> _answers = {};

  int _stageIndex = 0;

  bool _saving = false;

  UiUxCaseStudyEvaluation? _evaluation;

  @override
  void initState() {
    super.initState();

    try {
      _config = UiUxCaseStudyConfig.fromMap(widget.mission.configuration);
      _configurationError = _config.validationError;
    } on FormatException {
      _config = const UiUxCaseStudyConfig(
        scenario: '',
        instruction: '',
        stages: [],
      );
      _configurationError = 'Data misi tidak valid.';
    } on TypeError {
      _config = const UiUxCaseStudyConfig(
        scenario: '',
        instruction: '',
        stages: [],
      );
      _configurationError = 'Data misi tidak valid.';
    }

    for (final stage in _config.stages) {
      _answers[stage.id] = [];
    }
  }

  UiUxCaseStage get _stage => _config.stages[_stageIndex];

  List<String> get _currentAnswers => _answers[_stage.id] ?? [];

  bool get _currentAnswered => _currentAnswers.isNotEmpty;

  void _toggleSelection(String id) {
    final answers = _answers[_stage.id]!;

    setState(() {
      if (answers.contains(id)) {
        answers.remove(id);
      } else {
        answers.add(id);
      }
    });
  }

  void _addOrder(String id) {
    final answers = _answers[_stage.id]!;

    if (answers.contains(id)) {
      return;
    }

    setState(() {
      answers.add(id);
    });
  }

  void _removeOrder(String id) {
    setState(() {
      _answers[_stage.id]!.remove(id);
    });
  }

  void _reorder(int oldIndex, int newIndex) {
    final answers = _answers[_stage.id]!;

    setState(() {
      final item = answers.removeAt(oldIndex);

      answers.insert(newIndex, item);
    });
  }

  void _nextStage() {
    if (!_currentAnswered) {
      _showMessage('Selesaikan stage ini terlebih dahulu.');

      return;
    }

    if (_stageIndex >= _config.stages.length - 1) {
      return;
    }

    setState(() {
      _stageIndex++;
    });
  }

  void _previousStage() {
    if (_stageIndex <= 0) {
      return;
    }

    setState(() {
      _stageIndex--;
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(behavior: SnackBarBehavior.floating, content: Text(message)),
      );
  }

  Future<void> _submit() async {
    if (_saving) {
      return;
    }

    for (final stage in _config.stages) {
      final answer = _answers[stage.id] ?? [];

      if (answer.isEmpty) {
        _showMessage('Masih ada stage yang belum diselesaikan.');

        return;
      }
    }

    final evaluation = _engine.evaluate(
      config: _config,
      answers: _answers,
      xpReward: widget.mission.xpReward,
    );

    setState(() {
      _saving = true;
    });

    bool? serverCorrect;
    try {
      final progress = await widget.repository.submitProgress(
        missionId: widget.mission.id,

        completed: evaluation.success,

        score: evaluation.score,

        stars: evaluation.stars,

        xpAwarded: evaluation.xpAwarded,

        result: {
          'schema_version': 6,
          'game_type': 'ux_case_study',
          'answers': _answers,
          'stage_scores': evaluation.stageScores,
          'final_score': evaluation.score,
        },
      );
      if (progress.lastResult['correct'] is bool) {
        serverCorrect = progress.lastResult['correct'] as bool;
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _evaluation = evaluation;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      _showMessage(userErrorMessage(error, action: 'Penyimpanan progres'));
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
      success: _evaluation != null && (serverCorrect ?? evaluation.success),
      message: _evaluation == null
          ? 'Progres belum tersimpan. Periksa koneksi dan coba lagi.'
          : 'Hasil diperiksa dan progres tersimpan. Lihat rincian untuk memahami penilaian.',
      category: 'uiux',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_configurationError != null) {
      return UiUxInvalidMissionScreen(title: widget.mission.title);
    }
    return Scaffold(
      backgroundColor: background,

      appBar: AppBar(
        actions: [
          uiUxGuideButton(
            context,
            widget.mission.title,
            'Baca setiap tahap kasus dan pilih jawaban sebelum melanjutkan.',
          ),
        ],
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.mission.title,

              style: const TextStyle(color: navy, fontWeight: FontWeight.w900),
            ),

            Text(
              widget.mission.curriculumOrder == 20
                  ? 'UX Master • Final Challenge'
                  : 'UX Master • Case Study',

              style: const TextStyle(color: Color(0xFF718096), fontSize: 10),
            ),
          ],
        ),
      ),

      body: LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 920;

          return SingleChildScrollView(
            padding: EdgeInsets.all(desktop ? 22 : 14),

            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),

                child: _evaluation == null ? _game(desktop) : _result(),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _game(bool desktop) {
    return Column(
      children: [
        _hero(),

        const SizedBox(height: 16),

        _stageProgress(),

        const SizedBox(height: 16),

        if (desktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: _visualPreview()),

              const SizedBox(width: 16),

              Expanded(flex: 5, child: _decisionPanel()),
            ],
          )
        else
          Column(
            children: [
              _visualPreview(),

              const SizedBox(height: 14),

              _decisionPanel(),
            ],
          ),

        const SizedBox(height: 16),

        _navigation(),
      ],
    );
  }

  // =========================================================
  // HERO
  // =========================================================

  Widget _hero() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [navy, blue]),

        borderRadius: BorderRadius.circular(26),

        boxShadow: const [
          BoxShadow(
            color: Color(0x25152C62),
            blurRadius: 24,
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
                  spacing: 7,
                  runSpacing: 7,

                  children: [
                    _badge('LEVEL ${widget.mission.curriculumOrder}'),

                    _badge(
                      widget.mission.curriculumOrder == 20
                          ? 'FINAL BOSS'
                          : 'CASE STUDY',
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Text(
                  widget.mission.objective,

                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    height: 1.3,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  _config.scenario,

                  style: const TextStyle(
                    color: Color(0xFFDCE6FF),
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 10),

                Row(
                  children: [
                    const Icon(Icons.bolt_rounded, color: gold),

                    const SizedBox(width: 4),

                    Text(
                      '${widget.mission.xpReward} XP',

                      style: const TextStyle(
                        color: gold,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          SizedBox(
            width: 120,

            child: Stack(
              clipBehavior: Clip.none,

              children: [
                Image.asset(AppBrand.mascotAsset),

                Positioned(
                  right: 0,
                  top: 0,

                  child: Container(
                    width: 36,
                    height: 36,

                    decoration: const BoxDecoration(
                      color: gold,
                      shape: BoxShape.circle,
                    ),

                    child: const Icon(
                      Icons.psychology_alt_rounded,
                      color: navy,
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

  Widget _badge(String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),

      decoration: BoxDecoration(
        color: gold,
        borderRadius: BorderRadius.circular(20),
      ),

      child: Text(
        value,

        style: const TextStyle(
          color: navy,
          fontSize: 8,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  // =========================================================
  // PROGRESS
  // =========================================================

  Widget _stageProgress() {
    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(18),

        border: Border.all(color: const Color(0xFFE0E6F0)),
      ),

      child: Row(
        children: [
          for (var index = 0; index < _config.stages.length; index++) ...[
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),

                onTap: () {
                  if (index <= _stageIndex) {
                    setState(() {
                      _stageIndex = index;
                    });
                  }
                },

                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),

                      width: 34,
                      height: 34,

                      decoration: BoxDecoration(
                        color: index < _stageIndex
                            ? const Color(0xFF28785A)
                            : index == _stageIndex
                            ? navy
                            : const Color(0xFFE6EAF1),

                        shape: BoxShape.circle,

                        border: Border.all(
                          color: index == _stageIndex
                              ? gold
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),

                      child: Center(
                        child: index < _stageIndex
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 17,
                              )
                            : Text(
                                '${index + 1}',
                                style: TextStyle(
                                  color: index == _stageIndex
                                      ? gold
                                      : const Color(0xFF7B8595),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      _config.stages[index].title,

                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,

                      textAlign: TextAlign.center,

                      style: TextStyle(
                        color: index == _stageIndex
                            ? navy
                            : const Color(0xFF7B8595),
                        fontSize: 8,
                        fontWeight: index == _stageIndex
                            ? FontWeight.w900
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (index < _config.stages.length - 1)
              Container(width: 15, height: 2, color: const Color(0xFFD6DDE8)),
          ],
        ],
      ),
    );
  }

  // =========================================================
  // VISUAL PREVIEW
  // =========================================================

  Widget _visualPreview() {
    return _Panel(
      title: '01 • Case Preview',

      subtitle: 'Pelajari kondisi produk sebelum mengambil keputusan.',

      icon: Icons.phone_android_rounded,

      child: Column(
        children: [
          _stageScenario(),

          const SizedBox(height: 14),

          _mockup(),

          const SizedBox(height: 14),

          _mentor(),
        ],
      ),
    );
  }

  Widget _stageScenario() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(13),

      decoration: BoxDecoration(
        color: const Color(0xFFEDF2FF),

        borderRadius: BorderRadius.circular(14),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Text(
            'STAGE ${_stageIndex + 1}',

            style: const TextStyle(
              color: blue,
              fontSize: 8,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            _stage.title,

            style: const TextStyle(
              color: navy,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            _stage.description,

            style: const TextStyle(
              color: Color(0xFF667386),
              fontSize: 10,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _mockup() {
    switch (_stage.id) {
      case 'ux_audit':
      case 'usability':
        return _auditMockup();

      case 'design_structure':
      case 'information_architecture':
        return _structureMockup();

      case 'accessibility':
        return _accessibilityMockup();

      case 'user_flow':
      case 'checkout_flow':
        return _flowMockup();

      case 'release_decision':
        return _releaseMockup();

      default:
        return _genericMockup();
    }
  }

  Widget _auditMockup() {
    final selected = _currentAnswers;

    return _phone(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          const Text(
            'Flutter Development',

            style: TextStyle(
              color: navy,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            selected.contains('poor_hierarchy')
                ? 'Informasi course belum terstruktur dengan baik.'
                : 'Belajar Flutter untuk membangun aplikasi Android dan Windows.',

            style: const TextStyle(color: Color(0xFF7A8495), fontSize: 10),
          ),

          const SizedBox(height: 14),

          Container(
            height: 95,

            decoration: BoxDecoration(
              color: const Color(0xFFEDF2FF),
              borderRadius: BorderRadius.circular(14),
            ),

            child: const Icon(Icons.image_outlined, color: blue, size: 38),
          ),

          const SizedBox(height: 14),

          _mockText('12 Modul'),

          _mockText('Intermediate'),

          _mockText('Durasi 8 Jam'),

          const SizedBox(height: 14),

          SizedBox(
            height: 42,

            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: navy,
                foregroundColor: gold,
              ),

              onPressed: () {},

              child: Text(
                selected.contains('unclear_cta') ? 'Lanjut' : 'Daftar Kursus',
              ),
            ),
          ),

          const SizedBox(height: 8),

          if (selected.contains('no_feedback'))
            const Text(
              '⚠ Sistem belum memberikan feedback setelah tindakan pengguna.',

              style: TextStyle(color: Color(0xFFB45A3C), fontSize: 9),
            ),
        ],
      ),
    );
  }

  Widget _structureMockup() {
    return _phone(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          const Text(
            'Course Detail',

            style: TextStyle(color: navy, fontWeight: FontWeight.w900),
          ),

          const SizedBox(height: 14),

          for (var index = 0; index < _currentAnswers.length; index++)
            Container(
              margin: const EdgeInsets.only(bottom: 8),

              padding: const EdgeInsets.all(10),

              decoration: BoxDecoration(
                color: const Color(0xFFEDF2FF),

                borderRadius: BorderRadius.circular(10),
              ),

              child: Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: navy,
                    foregroundColor: gold,
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(fontSize: 8),
                    ),
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      _optionLabel(_currentAnswers[index]),

                      style: const TextStyle(
                        color: navy,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (_currentAnswers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),

              child: Text(
                'Susun elemen halaman pada panel keputusan.',

                textAlign: TextAlign.center,

                style: TextStyle(color: Color(0xFF8A94A5), fontSize: 10),
              ),
            ),
        ],
      ),
    );
  }

  Widget _accessibilityMockup() {
    final selected = _currentAnswers;

    return _phone(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          const Text(
            'Accessibility Preview',

            style: TextStyle(color: navy, fontWeight: FontWeight.w900),
          ),

          const SizedBox(height: 15),

          Container(
            padding: const EdgeInsets.all(12),

            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFD),

              borderRadius: BorderRadius.circular(12),
            ),

            child: Text(
              'Deskripsi kursus untuk mahasiswa.',

              style: TextStyle(
                color: selected.contains('contrast')
                    ? navy
                    : navy.withValues(alpha: 0.30),
                fontSize: 11,
              ),
            ),
          ),

          const SizedBox(height: 12),

          SizedBox(
            height:
                selected.contains('touch_target') || selected.contains('touch')
                ? 48
                : 28,

            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: navy),

              onPressed: () {},

              child: const Text('Daftar'),
            ),
          ),

          const SizedBox(height: 12),

          _accessItem(
            'Semantic Label',
            selected.contains('semantic') ? true : false,
          ),

          _accessItem('Keyboard Navigation', selected.contains('keyboard')),

          _accessItem(
            'Touch Target',
            selected.contains('touch_target') || selected.contains('touch'),
          ),
        ],
      ),
    );
  }

  Widget _flowMockup() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(15),

      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),

        borderRadius: BorderRadius.circular(16),
      ),

      child: Column(
        children: [
          if (_currentAnswers.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 35),

              child: Text(
                'Pilih dan susun langkah perjalanan pengguna.',

                style: TextStyle(color: Color(0xFF7B8595)),
              ),
            ),

          for (var index = 0; index < _currentAnswers.length; index++) ...[
            Container(
              width: double.infinity,

              padding: const EdgeInsets.all(12),

              decoration: BoxDecoration(
                color: Colors.white,

                borderRadius: BorderRadius.circular(12),

                border: Border.all(color: const Color(0xFFCEDAF8)),
              ),

              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: navy,
                    foregroundColor: gold,

                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),

                  const SizedBox(width: 8),

                  Expanded(
                    child: Text(
                      _optionLabel(_currentAnswers[index]),

                      style: const TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (index < _currentAnswers.length - 1)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),

                child: Icon(
                  Icons.arrow_downward_rounded,
                  color: blue,
                  size: 18,
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _releaseMockup() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),

        borderRadius: BorderRadius.circular(16),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Text(
            'Release Checklist',

            style: TextStyle(
              color: navy,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 12),

          for (final option in _stage.options)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),

              child: Row(
                children: [
                  Icon(
                    _currentAnswers.contains(option.id)
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,

                    color: _currentAnswers.contains(option.id)
                        ? const Color(0xFF28785A)
                        : const Color(0xFFA1A9B6),
                  ),

                  const SizedBox(width: 7),

                  Expanded(
                    child: Text(
                      option.label,

                      style: const TextStyle(fontSize: 10, color: navy),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _genericMockup() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(30),

      alignment: Alignment.center,

      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),

        borderRadius: BorderRadius.circular(16),
      ),

      child: const Icon(Icons.design_services_outlined, size: 45, color: blue),
    );
  }

  Widget _phone({required Widget child}) {
    return Center(
      child: Container(
        width: 330,

        padding: const EdgeInsets.all(16),

        decoration: BoxDecoration(
          color: Colors.white,

          borderRadius: BorderRadius.circular(28),

          border: Border.all(color: navy, width: 4),

          boxShadow: const [
            BoxShadow(
              color: Color(0x17152C62),
              blurRadius: 18,
              offset: Offset(0, 8),
            ),
          ],
        ),

        child: Column(
          children: [
            Container(
              width: 45,
              height: 5,

              decoration: BoxDecoration(
                color: const Color(0xFFDCE1E8),
                borderRadius: BorderRadius.circular(10),
              ),
            ),

            const SizedBox(height: 16),

            child,
          ],
        ),
      ),
    );
  }

  Widget _mockText(String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),

      padding: const EdgeInsets.all(9),

      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FB),

        borderRadius: BorderRadius.circular(9),
      ),

      child: Text(value, style: const TextStyle(color: navy, fontSize: 10)),
    );
  }

  Widget _accessItem(String label, bool enabled) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),

      child: Row(
        children: [
          Icon(
            enabled ? Icons.check_circle : Icons.cancel_outlined,

            color: enabled ? const Color(0xFF28785A) : const Color(0xFFC54B4B),

            size: 18,
          ),

          const SizedBox(width: 6),

          Text(label, style: const TextStyle(color: navy, fontSize: 9)),
        ],
      ),
    );
  }

  // =========================================================
  // DECISION PANEL
  // =========================================================

  Widget _decisionPanel() {
    return _Panel(
      title: '02 • UX Decision',

      subtitle: _stage.type == 'order'
          ? 'Pilih elemen lalu susun dalam urutan yang paling tepat.'
          : 'Pilih keputusan UX yang menurutmu benar.',

      icon: Icons.psychology_alt_rounded,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          if (_stage.type == 'order')
            _orderDecision()
          else
            _selectionDecision(),

          const SizedBox(height: 15),

          _mentorDecision(),
        ],
      ),
    );
  }

  Widget _selectionDecision() {
    return Column(
      children: [
        for (final option in _stage.options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),

            child: InkWell(
              borderRadius: BorderRadius.circular(14),

              onTap: () => _toggleSelection(option.id),

              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),

                padding: const EdgeInsets.all(12),

                decoration: BoxDecoration(
                  color: _currentAnswers.contains(option.id)
                      ? const Color(0xFFEDF2FF)
                      : Colors.white,

                  borderRadius: BorderRadius.circular(14),

                  border: Border.all(
                    color: _currentAnswers.contains(option.id)
                        ? blue
                        : const Color(0xFFDCE3EE),
                    width: _currentAnswers.contains(option.id) ? 2 : 1,
                  ),
                ),

                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,

                      decoration: BoxDecoration(
                        color: _currentAnswers.contains(option.id)
                            ? navy
                            : const Color(0xFFF0F3F8),

                        borderRadius: BorderRadius.circular(10),
                      ),

                      child: Icon(
                        _currentAnswers.contains(option.id)
                            ? Icons.check_rounded
                            : Icons.lightbulb_outline,

                        color: _currentAnswers.contains(option.id)
                            ? gold
                            : const Color(0xFF748094),
                      ),
                    ),

                    const SizedBox(width: 10),

                    Expanded(
                      child: Text(
                        option.label,

                        style: const TextStyle(
                          color: navy,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _orderDecision() {
    return Column(
      children: [
        Wrap(
          spacing: 7,
          runSpacing: 7,

          children: [
            for (final option in _stage.options)
              ActionChip(
                avatar: _currentAnswers.contains(option.id)
                    ? const Icon(Icons.check_rounded, size: 15)
                    : const Icon(Icons.add_rounded, size: 15),

                label: Text(option.label),

                onPressed: _currentAnswers.contains(option.id)
                    ? null
                    : () => _addOrder(option.id),
              ),
          ],
        ),

        const SizedBox(height: 14),

        if (_currentAnswers.isEmpty)
          Container(
            width: double.infinity,

            padding: const EdgeInsets.all(25),

            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFD),

              borderRadius: BorderRadius.circular(14),
            ),

            child: const Text(
              'Klik elemen di atas untuk mulai menyusun.',

              textAlign: TextAlign.center,

              style: TextStyle(color: Color(0xFF7B8595), fontSize: 10),
            ),
          )
        else
          ReorderableListView.builder(
            shrinkWrap: true,

            physics: const NeverScrollableScrollPhysics(),

            itemCount: _currentAnswers.length,

            onReorderItem: _reorder,

            itemBuilder: (context, index) {
              final id = _currentAnswers[index];

              return Container(
                key: ValueKey(id),

                margin: const EdgeInsets.only(bottom: 7),

                child: ListTile(
                  tileColor: const Color(0xFFEDF2FF),

                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),

                  leading: CircleAvatar(
                    backgroundColor: navy,
                    foregroundColor: gold,

                    child: Text('${index + 1}'),
                  ),

                  title: Text(
                    _optionLabel(id),

                    style: const TextStyle(
                      color: navy,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  trailing: IconButton(
                    onPressed: () => _removeOrder(id),

                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  String _optionLabel(String id) {
    for (final option in _stage.options) {
      if (option.id == id) {
        return option.label;
      }
    }

    return id;
  }

  Widget _mentor() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,

      children: [
        SizedBox(width: 65, child: Image.asset(AppBrand.mascotAsset)),

        const SizedBox(width: 7),

        Expanded(
          child: Container(
            padding: const EdgeInsets.all(11),

            decoration: const BoxDecoration(
              color: Color(0xFFFFF4D2),

              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(14),
                topRight: Radius.circular(14),
                bottomRight: Radius.circular(14),
              ),
            ),

            child: const Text(
              'Baca konteks kasusnya dulu. Jangan hanya mencari jawaban yang terlihat paling teknis.',

              style: TextStyle(
                color: navy,
                fontSize: 9,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _mentorDecision() {
    String text;

    if (_currentAnswers.isEmpty) {
      text = 'Belum ada keputusan. Perhatikan preview dan tujuan stage ini.';
    } else if (_stage.type == 'order') {
      text =
          'Urutan sangat penting. Pikirkan apa yang pertama kali dibutuhkan pengguna.';
    } else {
      text =
          '${_currentAnswers.length} keputusan dipilih. Pastikan semuanya benar-benar menyelesaikan masalah pengguna.';
    }

    return Container(
      padding: const EdgeInsets.all(11),

      decoration: BoxDecoration(
        color: const Color(0xFFFFF4D2),

        borderRadius: BorderRadius.circular(13),
      ),

      child: Row(
        children: [
          const Icon(Icons.tips_and_updates_rounded, color: Color(0xFFB67A00)),

          const SizedBox(width: 8),

          Expanded(
            child: Text(
              text,

              style: const TextStyle(color: navy, fontSize: 9, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // NAVIGATION
  // =========================================================

  Widget _navigation() {
    final last = _stageIndex == _config.stages.length - 1;

    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: const Color(0xFFE0E6F0)),
      ),

      child: Row(
        children: [
          OutlinedButton.icon(
            onPressed: _stageIndex > 0 ? _previousStage : null,

            icon: const Icon(Icons.arrow_back_rounded),

            label: const Text('Sebelumnya'),
          ),

          const Spacer(),

          Text(
            '${_stageIndex + 1}/${_config.stages.length}',

            style: const TextStyle(
              color: Color(0xFF737E90),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(width: 12),

          if (!last)
            FilledButton.icon(
              onPressed: _nextStage,

              style: FilledButton.styleFrom(
                backgroundColor: navy,
                foregroundColor: gold,
              ),

              icon: const Icon(Icons.arrow_forward_rounded),

              label: const Text('Stage Berikutnya'),
            )
          else
            FilledButton.icon(
              onPressed: _saving ? null : _submit,

              style: FilledButton.styleFrom(
                backgroundColor: navy,
                foregroundColor: gold,
              ),

              icon: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.fact_check_outlined),

              label: Text(_saving ? 'Menilai...' : 'Final Evaluation'),
            ),
        ],
      ),
    );
  }

  // =========================================================
  // RESULT
  // =========================================================

  Widget _result() {
    final result = _evaluation!;

    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(24),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(26),

        border: Border.all(color: const Color(0xFFE0E6F0)),
      ),

      child: Column(
        children: [
          SizedBox(width: 150, child: Image.asset(AppBrand.mascotAsset)),

          const SizedBox(height: 8),

          Text(
            result.success ? 'UX Case Study Passed!' : 'Case Study Belum Lulus',

            textAlign: TextAlign.center,

            style: const TextStyle(
              color: navy,
              fontSize: 24,
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            result.feedback,

            textAlign: TextAlign.center,

            style: const TextStyle(color: Color(0xFF6E798B)),
          ),

          const SizedBox(height: 20),

          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,

            children: [
              _stat('SCORE', '${result.score}/100'),

              _stat('STARS', '${result.stars}/3'),

              _stat('XP', '+${result.xpAwarded}'),
            ],
          ),

          const SizedBox(height: 22),

          Container(
            width: double.infinity,

            padding: const EdgeInsets.all(15),

            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFD),

              borderRadius: BorderRadius.circular(16),
            ),

            child: Column(
              children: [
                for (var index = 0; index < _config.stages.length; index++)
                  ListTile(
                    leading: CircleAvatar(
                      backgroundColor: navy,
                      foregroundColor: gold,

                      child: Text('${index + 1}'),
                    ),

                    title: Text(
                      _config.stages[index].title,

                      style: const TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    trailing: Text(
                      '${result.stageScores[_config.stages[index].id] ?? 0}/100',

                      style: const TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          FilledButton.icon(
            onPressed: () => Navigator.pop(context),

            style: FilledButton.styleFrom(
              backgroundColor: navy,
              foregroundColor: gold,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            ),

            icon: const Icon(Icons.arrow_forward_rounded),

            label: const Text('Selesai'),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Container(
      width: 125,

      padding: const EdgeInsets.all(13),

      decoration: BoxDecoration(
        color: const Color(0xFFEDF2FF),

        borderRadius: BorderRadius.circular(14),
      ),

      child: Column(
        children: [
          Text(
            value,

            style: const TextStyle(
              color: navy,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),

          Text(
            label,

            style: const TextStyle(color: Color(0xFF717B8D), fontSize: 8),
          ),
        ],
      ),
    );
  }
}

// ===========================================================
// PANEL
// ===========================================================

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
      padding: const EdgeInsets.all(17),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(22),

        border: Border.all(color: const Color(0xFFE0E6F0)),

        boxShadow: const [
          BoxShadow(
            color: Color(0x0C152C62),
            blurRadius: 15,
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
                width: 40,
                height: 40,

                decoration: BoxDecoration(
                  color: _UiColors.navy,

                  borderRadius: BorderRadius.circular(12),
                ),

                child: Icon(icon, color: _UiColors.gold),
              ),

              const SizedBox(width: 9),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      title,

                      style: const TextStyle(
                        color: _UiColors.navy,
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    Text(
                      subtitle,

                      style: const TextStyle(
                        color: Color(0xFF768196),
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          child,
        ],
      ),
    );
  }
}

class _UiColors {
  static const navy = Color(0xFF152C62);

  static const gold = Color(0xFFFFD66D);
}
