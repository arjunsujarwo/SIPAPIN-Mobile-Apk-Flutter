import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../../domain/programming_engine.dart';
import '../../domain/programming_program.dart';
import '../widgets/programming_workspace.dart';
import '../widgets/arena_branding.dart';
import '../widgets/arena_dialog.dart';
import 'arena_repository.dart';

const _ink = StudentPalette.navy;
const _blue = StudentPalette.blue;
const _gold = StudentPalette.gold;
const _background = StudentPalette.background;
const _border = Color(0xFFE0E7F5);
const _muted = Color(0xFF66718A);

enum ProgrammingLanguage { python, dart, php }

class ProgrammingLabScreen extends StatefulWidget {
  const ProgrammingLabScreen({this.repository, this.previewMission, super.key});

  final ArenaRepository? repository;
  final ArenaMission? previewMission;

  @override
  State<ProgrammingLabScreen> createState() => _ProgrammingLabScreenState();
}

class _ProgrammingLabScreenState extends State<ProgrammingLabScreen> {
  static const _characters = [
    ('robot', 'Robot', Icons.smart_toy_rounded),
    ('fox', 'Rubah', Icons.pets_rounded),
    ('owl', 'Burung Hantu', Icons.school_rounded),
    ('cat', 'Kucing', Icons.cruelty_free_rounded),
  ];

  static const _directions = ['utara', 'timur', 'selatan', 'barat'];

  static const _initialStatus = 'Program belum dijalankan.';

  late ArenaRepository _repo;

  ProgrammingLanguage _language = ProgrammingLanguage.python;

  List<ArenaMission> _missions = [];

  Set<String> _completedMissionIds = {};

  Map<String, int> _bestBlockCounts = {};

  Map<String, List<ProgrammingBlock>> _savedPrograms = {};

  int _totalXp = 0;

  bool _loading = true;
  String? _loadError;

  String _characterId = 'robot';
  bool _savingCharacter = false;

  int _missionIndex = 0;

  final List<ProgrammingBlock> _blocks = [];

  Set<GridPoint> _collected = {};

  String? _activeBlockId;

  int _traceLength = 0;

  int _x = 0;
  int _y = 0;
  int _direction = 0;

  int _executedSteps = 0;

  int _runToken = 0;

  bool _running = false;
  bool _savingResult = false;
  bool _success = false;
  bool _crashed = false;

  bool _showHint = false;
  bool _hintUsed = false;

  ProgrammingEvaluation? _evaluation;

  int _lastXpAwarded = 0;

  List<ProgrammingBlock>? _pendingSubmission;

  String _status = _initialStatus;

  ArenaMission get _mission => _missions[_missionIndex];

  ProgrammingBoard get _board => _mission.toProgrammingBoard();

  @override
  void initState() {
    super.initState();
    _loadArena();
  }

  @override
  void dispose() {
    _runToken++;
    super.dispose();
  }

  Future<void> _loadArena() async {
    if (_running) {
      return;
    }

    setState(() {
      _loading = true;
      _loadError = null;
    });

    final preview = widget.previewMission;

    if (preview != null) {
      setState(() {
        _loadError = preview.validationError;

        _missions = _loadError == null ? [preview] : [];

        _completedMissionIds = {};
        _bestBlockCounts = {};
        _savedPrograms = {};
        _totalXp = 0;
        _missionIndex = 0;

        _blocks.clear();

        _evaluation = null;
        _lastXpAwarded = 0;
        _hintUsed = false;
        _showHint = false;

        _loading = false;

        if (_missions.isNotEmpty) {
          _resetPosition();
        }

        _status = _initialStatus;
      });

      return;
    }

    try {
      _repo = widget.repository ?? ArenaRepository(Supabase.instance.client);

      final result = await Future.wait<Object>([
        _repo.missions(),
        _repo.progress(),
        _repo.character(),
      ]);

      final missions = List<ArenaMission>.of(result[0] as List<ArenaMission>);

      missions.sort((a, b) {
        final curriculumFirst = (a.curriculumOrder == null ? 1 : 0).compareTo(
          b.curriculumOrder == null ? 1 : 0,
        );
        if (curriculumFirst != 0) return curriculumFirst;
        final aOrder = a.curriculumOrder ?? a.level;

        final bOrder = b.curriculumOrder ?? b.level;

        final compare = aOrder.compareTo(bOrder);

        if (compare != 0) {
          return compare;
        }

        return a.id.compareTo(b.id);
      });

      if (missions.any((mission) => mission.validationError != null)) {
        throw const FormatException('Konfigurasi misi tidak valid.');
      }

      final progress = result[1] as List<ArenaPlayerProgress>;

      final character = result[2] as String;

      if (!mounted) {
        return;
      }

      setState(() {
        _missions = missions;

        _completedMissionIds = progress.map((row) => row.missionId).toSet();

        _bestBlockCounts = {
          for (final row in progress)
            if (row.bestBlockCount > 0) row.missionId: row.bestBlockCount,
        };

        _savedPrograms = {
          for (final row in progress)
            if (row.solutionProgram.isNotEmpty)
              row.missionId: row.solutionProgram,
        };

        _totalXp = progress.fold(0, (total, row) => total + row.xpAwarded);

        _characterId = _characters.any((item) => item.$1 == character)
            ? character
            : 'robot';

        final unfinished = missions.indexWhere(
          (mission) => !_completedMissionIds.contains(mission.id),
        );

        _missionIndex = unfinished < 0 ? 0 : unfinished;

        _blocks.clear();

        _evaluation = null;
        _lastXpAwarded = 0;

        _hintUsed = false;
        _showHint = false;

        _loading = false;

        if (_missions.isNotEmpty) {
          _resetPosition();
        }

        _status = _initialStatus;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;

        _loadError = userErrorMessage(error, action: 'Memuat arena');
      });
    }
  }

  Future<void> _chooseCharacter(String id) async {
    if (_running || _savingCharacter || _characterId == id) {
      return;
    }

    if (widget.previewMission != null) {
      setState(() {
        _characterId = id;
      });

      return;
    }

    setState(() {
      _savingCharacter = true;
    });

    try {
      await _repo.selectCharacter(id);

      if (!mounted) {
        return;
      }

      setState(() {
        _characterId = id;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Karakter gagal disimpan. Silakan pilih kembali.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _savingCharacter = false;
        });
      }
    }
  }

  void _resetPosition() {
    _x = _mission.startX;
    _y = _mission.startY;
    _direction = _mission.direction;

    _executedSteps = 0;
    _traceLength = 0;

    _activeBlockId = null;

    _collected = {};

    _success = false;
    _crashed = false;
  }

  void _selectMission(int index) {
    if (_running || index == _missionIndex) {
      return;
    }

    setState(() {
      _missionIndex = index;

      _blocks.clear();

      _pendingSubmission = null;

      _showHint = false;
      _hintUsed = false;

      _evaluation = null;
      _lastXpAwarded = 0;

      _resetPosition();

      _status = _initialStatus;
    });
  }

  void _editProgram(VoidCallback callback) {
    if (_running) {
      return;
    }

    setState(() {
      callback();

      _pendingSubmission = null;
      _evaluation = null;
      _lastXpAwarded = 0;

      _resetPosition();

      _status = 'Program diperbarui.';
    });
  }

  void _stop() {
    if (_savingResult) {
      return;
    }

    _runToken++;

    setState(() {
      _running = false;

      _pendingSubmission = null;
      _evaluation = null;
      _lastXpAwarded = 0;

      _resetPosition();

      _status = 'Arena kembali ke posisi awal.';
    });
  }

  void _pause() {
    if (!_running || _savingResult) {
      return;
    }

    _runToken++;

    setState(() {
      _running = false;

      _status = 'Program dijeda.';
    });
  }

  Future<void> _run({bool singleStep = false}) async {
    if (_running || _blocks.isEmpty || _missions.isEmpty) {
      return;
    }

    final mission = _mission;

    final program = List<ProgrammingBlock>.of(_blocks);

    final result = ProgrammingEngine.run(board: _board, program: program);

    if (result.steps.isEmpty) {
      setState(() {
        _status = result.error ?? 'Program belum dapat dijalankan.';
      });

      return;
    }

    final token = ++_runToken;

    setState(() {
      if (_executedSteps >= result.steps.length || _crashed || _success) {
        _resetPosition();
      }

      _traceLength = result.steps.length;

      _pendingSubmission = null;

      _evaluation = null;
      _lastXpAwarded = 0;

      _running = true;

      _status = 'Menjalankan program...';
    });

    final lastStep = singleStep
        ? (_executedSteps + 1).clamp(0, result.steps.length)
        : result.steps.length;

    for (var index = _executedSteps; index < lastStep; index++) {
      if (!singleStep) {
        await Future<void>.delayed(Duration(milliseconds: _board.stepDelayMs));
      }

      if (!mounted || token != _runToken) {
        return;
      }

      final step = result.steps[index];

      setState(() {
        _x = step.x;
        _y = step.y;

        _direction = step.direction;

        _executedSteps = index + 1;

        _activeBlockId = step.blockId;

        _collected = Set.of(step.collected);

        _crashed = step.hitBoundary || step.hitObstacle;

        final label = programmingBlockLabels[step.command] ?? step.command;

        if (step.hitBoundary) {
          _status = 'Oops, karakter keluar dari arena.';
        } else if (step.hitObstacle) {
          _status = 'Karakter menabrak rintangan.';
        } else if (step.command == 'hello') {
          _status = 'Halo! Maskot menyapa.';
        } else if (step.conditionResult != null) {
          _status =
              '$label · kondisi '
              '${step.conditionResult! ? 'benar' : 'salah'}';
        } else {
          _status = 'Langkah ${index + 1}: $label';
        }
      });
    }

    if (!mounted || token != _runToken) {
      return;
    }

    if (_executedSteps < result.steps.length) {
      setState(() {
        _running = false;

        _status = 'Satu langkah selesai.';
      });

      return;
    }

    final evaluation = ProgrammingEngine.evaluateSolution(
      board: _board,
      program: program,
      result: result,
      usedHint: _hintUsed,
      bestKnownBlockCount: _bestBlockCounts[mission.id],
    );

    setState(() {
      _evaluation = evaluation;
    });

    if (result.reachedGoal && result.error == null) {
      await _saveCompletion(mission.id, program, token);
    } else {
      setState(() {
        _running = false;

        _status = evaluation.feedback;
      });
    }
    if (!mounted || token != _runToken) return;
    await showArenaResult(
      context,
      success: _success,
      message: _status,
      code: _generatedCode,
      language: _language.name.toUpperCase(),
      category: 'programming',
    );
  }

  Future<void> _saveCompletion(
    String missionId,
    List<ProgrammingBlock> commands,
    int token,
  ) async {
    if (widget.previewMission != null) {
      setState(() {
        _running = false;
        _success = true;

        _status = 'Pratinjau berhasil. Progres siswa tidak diubah.';
      });

      return;
    }

    setState(() {
      _savingResult = true;

      _status = 'Menyimpan progres...';
    });

    try {
      final result = await _repo.submitProgram(missionId, commands);

      if (!mounted || token != _runToken) {
        return;
      }

      setState(() {
        _pendingSubmission = null;
        _success = result['correct'] == true;

        if (_success) {
          _completedMissionIds.add(missionId);

          _savedPrograms[missionId] = List.of(commands);

          final best = result['best_block_count'];

          if (best is num && best > 0) {
            _bestBlockCounts[missionId] = best.toInt();
          }

          final awarded = (result['xp_awarded'] as num?)?.toInt() ?? 0;

          _lastXpAwarded = awarded;

          final total = result['total_xp'];

          _totalXp = total is num ? total.toInt() : _totalXp + awarded;

          _status = awarded > 0
              ? 'Misi selesai · +$awarded XP'
              : 'Misi selesai.';
        } else {
          _evaluation = null;
          final feedback = result['feedback'] ?? result['error'];
          _status = feedback is String && feedback.trim().isNotEmpty
              ? feedback
              : 'Hasil belum sesuai pemeriksaan server. Muat ulang misi lalu coba lagi.';
        }
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _pendingSubmission = List.of(commands);

        _status = userErrorMessage(error, action: 'Menyimpan progres');
      });
    } finally {
      if (mounted && token == _runToken) {
        setState(() {
          _savingResult = false;
          _running = false;
        });
      }
    }
  }

  Future<void> _retrySave() async {
    final commands = _pendingSubmission;

    if (commands == null || _running) {
      return;
    }

    final token = ++_runToken;

    setState(() {
      _running = true;
    });

    await _saveCompletion(_mission.id, commands, token);
  }

  int? get _nextMissionIndex {
    for (var i = _missionIndex + 1; i < _missions.length; i++) {
      if (!_completedMissionIds.contains(_missions[i].id)) {
        return i;
      }
    }

    for (var i = 0; i < _missionIndex; i++) {
      if (!_completedMissionIds.contains(_missions[i].id)) {
        return i;
      }
    }

    return null;
  }

  String get _generatedCode =>
      ProgrammingCodeGenerator.generate(_blocks, _language.name);

  void _restoreSavedProgram() {
    final saved = _savedPrograms[_mission.id];

    if (saved == null || _running) {
      return;
    }

    var nextId = 0;

    List<ProgrammingBlock> identify(List<ProgrammingBlock> blocks) {
      return blocks.map((block) {
        final id = 'restored-${nextId++}';

        return block.copyWith(
          id: id,
          body: identify(block.body),
          elseBody: identify(block.elseBody),
        );
      }).toList();
    }

    _editProgram(() {
      _blocks
        ..clear()
        ..addAll(identify(saved));
    });
  }

  @override
  Widget build(BuildContext context) =>
      StudentLearningTheme(child: Builder(builder: _buildArena));

  Widget _buildArena(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: _background,
        appBar: _appBar(),
        body: const Center(
          child: CircularProgressIndicator(
            semanticsLabel: 'Memuat misi Programming Lab',
          ),
        ),
      );
    }

    if (_loadError != null) {
      return Scaffold(
        backgroundColor: _background,
        appBar: _appBar(),
        body: _messageState(Icons.cloud_off_outlined, _loadError!),
      );
    }

    if (_missions.isEmpty) {
      return Scaffold(
        backgroundColor: _background,
        appBar: _appBar(),
        body: _messageState(
          Icons.sports_esports_outlined,
          'Belum ada misi yang dipublikasikan admin.',
        ),
      );
    }

    return Scaffold(
      backgroundColor: _background,
      appBar: _appBar(),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final desktop = constraints.maxWidth >= 900;
            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    key: const ValueKey('programming-lab-scroll'),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: EdgeInsets.symmetric(
                      horizontal: desktop ? 30 : 16,
                      vertical: 20,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1250),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _hero(),

                            const SizedBox(height: 18),

                            _missionSelector(),

                            const SizedBox(height: 18),

                            if (desktop)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 5,
                                    child: Column(
                                      children: [
                                        _boardCard(),
                                        const SizedBox(height: 16),
                                        _controlsCard(),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 18),
                                  Expanded(
                                    flex: 7,
                                    child: ProgrammingWorkspace(
                                      program: _blocks,
                                      allowedBlocks: _mission.allowedBlocks,
                                      enabled: !_running,
                                      activeBlockId: _activeBlockId,
                                      maxBlocks: _board.maxBlocks,
                                      maxNestingDepth: _board.maxNestingDepth,
                                      maxRepeatCount:
                                          _board.maxLoopIterations < 20
                                          ? _board.maxLoopIterations
                                          : 20,
                                      onChanged: (program) {
                                        _editProgram(() {
                                          _blocks
                                            ..clear()
                                            ..addAll(program);
                                        });
                                      },
                                    ),
                                  ),
                                ],
                              )
                            else ...[
                              _boardCard(),
                              const SizedBox(height: 14),
                              ProgrammingWorkspace(
                                program: _blocks,
                                allowedBlocks: _mission.allowedBlocks,
                                enabled: !_running,
                                activeBlockId: _activeBlockId,
                                maxBlocks: _board.maxBlocks,
                                maxNestingDepth: _board.maxNestingDepth,
                                maxRepeatCount: _board.maxLoopIterations < 20
                                    ? _board.maxLoopIterations
                                    : 20,
                                onChanged: (program) {
                                  _editProgram(() {
                                    _blocks
                                      ..clear()
                                      ..addAll(program);
                                  });
                                },
                              ),
                            ],

                            if (_evaluation != null) ...[
                              const SizedBox(height: 18),
                              _evaluationCard(_evaluation!),
                            ],

                            if (!desktop) ...[
                              const SizedBox(height: 14),
                              _controlsCard(showExecutionButtons: false),
                            ],

                            const SizedBox(height: 18),

                            _codePreview(),

                            const SizedBox(height: 28),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (!desktop)
                  SafeArea(
                    top: false,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border: Border(top: BorderSide(color: _border)),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 700),
                          child: _executionButtons(),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  PreferredSizeWidget _appBar() => AppBar(
    elevation: 0,
    backgroundColor: Colors.white,
    surfaceTintColor: Colors.white,
    foregroundColor: _ink,
    title: Text(
      widget.previewMission == null
          ? 'Programming Lab'
          : 'Pratinjau Programming Lab',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
    ),
    actions: [
      IconButton(
        tooltip: 'Cara bermain',
        onPressed: () => showArenaInstructions(
          context,
          category: 'programming',
          title: 'Programming Lab',
          steps: const [
            'Baca tujuan dan amati papan, karakter, serta rintangan.',
            'Tambahkan dan susun blok perintah untuk mencapai tujuan.',
            'Pilih Jalankan, lalu periksa hasil dan kode program.',
          ],
        ),
        icon: const Icon(Icons.help_outline_rounded),
      ),
      IconButton(
        tooltip: 'Muat ulang misi',
        onPressed: _loading || _running || _savingResult ? null : _loadArena,
        icon: const Icon(Icons.refresh_rounded),
      ),
    ],
    bottom: const PreferredSize(
      preferredSize: Size.fromHeight(1),
      child: Divider(height: 1, color: _border),
    ),
  );

  Widget _hero() {
    final completed = _completedMissionIds.length;
    final progress = _missions.isEmpty ? 0.0 : completed / _missions.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ArenaGuide(
          categoryId: 'programming',
          title: _mission.title,
          description:
              '${_mission.description}\n\nAmati papan, susun blok, lalu pilih Jalankan. Gunakan Satu langkah untuk memeriksa gerakan dan baca hasilnya untuk memperbaiki program.',
          compact: MediaQuery.sizeOf(context).width < 600,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            Text(
              'Total XP: $_totalXp',
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w800),
            ),
            Text(
              '$completed dari ${_missions.length} misi selesai',
              style: const TextStyle(color: _muted),
            ),
            if (_bestBlockCounts.containsKey(_mission.id))
              Text(
                'Rekor tersingkatmu: ${_bestBlockCounts[_mission.id]} blok',
                style: const TextStyle(color: _muted),
              ),
          ],
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: progress.clamp(0.0, 1.0),
          minHeight: 7,
          semanticsLabel: 'Misi Programming Lab selesai',
          semanticsValue: '${(progress * 100).round()}%',
        ),
      ],
    );
  }

  Widget _missionSelector() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Pilih misi',
                  style: TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
              Text(
                '${_mission.xp} XP',
                style: const TextStyle(
                  color: _blue,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _missions.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _missionChip(i),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _missionChip(int index) {
    final mission = _missions[index];
    final complete = _completedMissionIds.contains(mission.id);
    final label = mission.curriculumOrder == null
        ? 'Level ${mission.level}: ${mission.title} · ${mission.xp} XP'
        : 'Misi ${mission.curriculumOrder}: ${mission.title} · ${mission.xp} XP';
    return ChoiceChip(
      key: ValueKey('programming-mission-${mission.id}'),
      label: Text(label),
      avatar: complete
          ? const Icon(Icons.check_circle_rounded, size: 18)
          : null,
      selected: index == _missionIndex,
      onSelected: _running || _savingResult
          ? null
          : (_) => _selectMission(index),
    );
  }

  Widget _boardCard() {
    final character = _characters.firstWhere((item) => item.$1 == _characterId);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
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
                  color: _blue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.grid_view_rounded, color: _blue),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Arena',
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      'Bawa karakter menuju bendera.',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Pilih karakter',
                enabled: !_running && !_savingCharacter,
                onSelected: _chooseCharacter,
                itemBuilder: (context) => [
                  for (final item in _characters)
                    PopupMenuItem(
                      value: item.$1,
                      child: Row(
                        children: [
                          Icon(item.$3),
                          const SizedBox(width: 8),
                          Text(item.$2),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(character.$3, color: _blue, size: 17),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 78),
                        child: Text(
                          character.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      const Icon(Icons.expand_more_rounded, size: 16),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: AspectRatio(
                aspectRatio: _board.width / _board.height,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final cell = constraints.maxWidth / _board.width;

                    return Stack(
                      children: [
                        GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _board.width * _board.height,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: _board.width,
                              ),
                          itemBuilder: (context, index) {
                            final x = index % _board.width;

                            final y = index ~/ _board.width;

                            final point = GridPoint(x: x, y: y);

                            final obstacle = _board.obstacles.contains(point);

                            final goal =
                                x == _mission.goalX && y == _mission.goalY;

                            final start =
                                x == _mission.startX && y == _mission.startY;

                            final collectible =
                                _board.collectibles.contains(point) &&
                                !_collected.contains(point);

                            return Container(
                              decoration: BoxDecoration(
                                color: obstacle
                                    ? const Color(0xFF34466F)
                                    : goal
                                    ? const Color(0xFFFFF2BF)
                                    : (x + y).isEven
                                    ? const Color(0xFFF6F8FC)
                                    : Colors.white,
                                border: Border.all(color: _border, width: 0.7),
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  if (obstacle)
                                    Icon(
                                      Icons.lock_rounded,
                                      color: Colors.white.withValues(
                                        alpha: 0.88,
                                      ),
                                      size: cell * 0.38,
                                    ),

                                  if (goal)
                                    Icon(
                                      Icons.flag_rounded,
                                      color: const Color(0xFFB77A00),
                                      size: cell * 0.42,
                                    ),

                                  if (collectible)
                                    Icon(
                                      Icons.diamond_rounded,
                                      color: const Color(0xFFF2B323),
                                      size: cell * 0.34,
                                    ),

                                  if (start)
                                    Positioned(
                                      left: 4,
                                      bottom: 4,
                                      child: Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          color: _blue,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            );
                          },
                        ),

                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 420),
                          left: _x * cell,
                          top: _y * cell,
                          width: cell,
                          height: cell,
                          child: Center(
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Container(
                                  width: cell * 0.62,
                                  height: cell * 0.62,
                                  decoration: BoxDecoration(
                                    color: _crashed
                                        ? const Color(0xFFFFE6E6)
                                        : const Color(0xFFE9EEFF),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: _crashed
                                          ? Colors.red.shade400
                                          : _blue,
                                      width: 2,
                                    ),
                                  ),
                                  child: Icon(
                                    character.$3,
                                    color: _crashed
                                        ? Colors.red.shade600
                                        : _blue,
                                    size: cell * 0.35,
                                  ),
                                ),
                                Positioned(
                                  top: 1,
                                  right: 1,
                                  child: AnimatedRotation(
                                    turns: _direction / 4,
                                    duration: const Duration(milliseconds: 320),
                                    child: const Icon(
                                      Icons.navigation_rounded,
                                      color: _gold,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _smallInfo(Icons.navigation_outlined, _directions[_direction]),
              _smallInfo(
                Icons.format_list_numbered_rounded,
                '$_executedSteps dari ${_traceLength == 0 ? _blocks.length : _traceLength} blok dijalankan',
              ),
              _smallInfo(
                Icons.location_on_outlined,
                'Kolom ${_x + 1}, baris ${_y + 1}',
              ),
              if (_board.collectibles.isNotEmpty)
                _smallInfo(
                  Icons.diamond_outlined,
                  'Permata: ${_collected.length}/${_board.collectibles.length} dikumpulkan',
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _smallInfo(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _blue),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                color: _ink,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _executionButtons() => LayoutBuilder(
    builder: (context, space) {
      final step = OutlinedButton.icon(
        key: const ValueKey('programming-step'),
        onPressed: _running || _savingResult || _blocks.isEmpty
            ? null
            : () => _run(singleStep: true),
        icon: const Icon(Icons.skip_next_rounded),
        label: const Text('Satu langkah'),
      );
      final run = FilledButton.icon(
        key: const ValueKey('programming-run'),
        onPressed: _running || _savingResult || _blocks.isEmpty
            ? null
            : () => _run(),
        icon: Icon(
          _running ? Icons.hourglass_top_rounded : Icons.play_arrow_rounded,
        ),
        label: Text(
          _running
              ? 'Berjalan'
              : (_executedSteps > 0 && !_success && !_crashed
                    ? 'Lanjutkan'
                    : 'Jalankan'),
        ),
      );
      if (space.maxWidth < 350 ||
          MediaQuery.textScalerOf(context).scale(16) > 23) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [step, const SizedBox(height: 8), run],
        );
      }
      return Row(
        children: [
          Expanded(child: step),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: run),
        ],
      );
    },
  );

  Widget _controlsCard({bool showExecutionButtons = true}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  _crashed
                      ? Icons.error_outline_rounded
                      : _success
                      ? Icons.check_circle_outline_rounded
                      : Icons.terminal_rounded,
                  color: _crashed
                      ? Colors.red.shade600
                      : _success
                      ? Colors.green.shade600
                      : _blue,
                  size: 19,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _status,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 12,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (showExecutionButtons) ...[
            const SizedBox(height: 12),
            _executionButtons(),
            const SizedBox(height: 8),
          ],

          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (_running)
                TextButton.icon(
                  onPressed: _pause,
                  icon: const Icon(Icons.pause_rounded),
                  label: const Text('Jeda'),
                ),

              TextButton.icon(
                onPressed: _savingResult ? null : _stop,
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('Hentikan'),
              ),

              TextButton.icon(
                onPressed: _running
                    ? null
                    : () {
                        setState(() {
                          final open = !_showHint;

                          _showHint = open;

                          if (open) {
                            _hintUsed = true;
                          }
                        });
                      },
                icon: const Icon(Icons.lightbulb_outline_rounded),
                label: Text(_showHint ? 'Tutup hint' : 'Hint'),
              ),

              if (_savedPrograms.containsKey(_mission.id))
                TextButton.icon(
                  onPressed: _running ? null : _restoreSavedProgram,
                  icon: const Icon(Icons.history_rounded),
                  label: const Text('Muat program tersimpan'),
                ),

              if (_pendingSubmission != null)
                TextButton.icon(
                  onPressed: _retrySave,
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text('Simpan hasil'),
                ),

              if (_success && _nextMissionIndex != null)
                TextButton.icon(
                  onPressed: () {
                    _selectMission(_nextMissionIndex!);
                  },
                  icon: const Icon(Icons.arrow_forward_rounded),
                  label: const Text('Misi berikutnya'),
                ),
            ],
          ),

          if (_showHint) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8DF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _gold),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.tips_and_updates_rounded,
                    color: Color(0xFFB77A00),
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _hintText(),
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _hintText() {
    if (_board.requiredBlocks.contains('repeat')) {
      return 'Cari bagian gerakan yang berulang. '
          'Daripada menambah blok Maju berkali-kali, '
          'gunakan Ulangi.';
    }

    if (_board.requiredBlocks.contains('if')) {
      return 'Gunakan sensor jalan untuk membuat '
          'karakter mengambil keputusan sebelum bergerak.';
    }

    if (_board.requiredBlocks.contains('while')) {
      return 'Selama akan menjalankan isi blok '
          'selama kondisi masih benar.';
    }

    if (_board.requiredBlocks.contains('repeat_until')) {
      return 'Ulangi sampai cocok ketika kamu ingin '
          'menjalankan blok hingga sebuah kondisi tercapai.';
    }

    return 'Perhatikan arah karakter, posisi bendera, '
        'dan rintangan. Susun langkah dari yang paling '
        'sederhana terlebih dahulu.';
  }

  Widget _evaluationCard(ProgrammingEvaluation evaluation) {
    final success = evaluation.success;

    final accent = success ? const Color(0xFF138A63) : const Color(0xFFD67A16);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  success
                      ? Icons.emoji_events_rounded
                      : Icons.psychology_alt_outlined,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      success ? 'Misi selesai' : 'Belum berhasil',
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      success
                          ? evaluation.starText
                          : 'Pelajari feedback lalu coba lagi.',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w800,
                        letterSpacing: success ? 2 : null,
                      ),
                    ),
                  ],
                ),
              ),
              if (success)
                Column(
                  children: [
                    Text(
                      '${evaluation.totalScore}',
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w900,
                        fontSize: 28,
                      ),
                    ),
                    const Text(
                      '/ 100',
                      style: TextStyle(color: _muted, fontSize: 10),
                    ),
                  ],
                ),
            ],
          ),

          const SizedBox(height: 18),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _scoreTile('Benar', '${evaluation.correctnessScore}/50'),
              _scoreTile('Efisiensi', '${evaluation.efficiencyScore}/30'),
              _scoreTile('Permata', '${evaluation.collectibleScore}/10'),
              _scoreTile('Tanpa Hint', '${evaluation.noHintBonus}/10'),
              if (_lastXpAwarded > 0) _scoreTile('XP', '+$_lastXpAwarded'),
            ],
          ),

          const SizedBox(height: 18),

          const Text(
            'Feedback',
            style: TextStyle(
              color: _ink,
              fontWeight: FontWeight.w900,
              fontSize: 14,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            evaluation.feedback,
            style: const TextStyle(color: _muted, height: 1.5, fontSize: 12),
          ),

          if (evaluation.learningPoints.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Yang kamu pelajari',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w900,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            for (final point in evaluation.learningPoints)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF138A63),
                      size: 17,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        point,
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _scoreTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: _muted, fontSize: 10)),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              color: _ink,
              fontWeight: FontWeight.w900,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _codePreview() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lihat sebagai kode',
                        style: TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Blokmu diterjemahkan menjadi source code.',
                        style: TextStyle(color: _muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Salin kode',
                  onPressed: _blocks.isEmpty
                      ? null
                      : () async {
                          await Clipboard.setData(
                            ClipboardData(text: _generatedCode),
                          );

                          if (!mounted) {
                            return;
                          }

                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Kode disalin.')),
                          );
                        },
                  icon: const Icon(Icons.copy_rounded),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<ProgrammingLanguage>(
                segments: const [
                  ButtonSegment(
                    value: ProgrammingLanguage.python,
                    label: Text('Python'),
                  ),
                  ButtonSegment(
                    value: ProgrammingLanguage.dart,
                    label: Text('Dart'),
                  ),
                  ButtonSegment(
                    value: ProgrammingLanguage.php,
                    label: Text('PHP'),
                  ),
                ],
                selected: {_language},
                showSelectedIcon: false,
                onSelectionChanged: (selection) =>
                    setState(() => _language = selection.first),
              ),
            ),
          ),

          const SizedBox(height: 12),

          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            padding: const EdgeInsets.all(16),
            constraints: const BoxConstraints(minHeight: 140),
            decoration: BoxDecoration(
              color: _ink,
              borderRadius: BorderRadius.circular(15),
            ),
            child: SelectableText(
              _blocks.isEmpty
                  ? '// Tambahkan blok untuk melihat kode.'
                  : _generatedCode,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontFamily: 'monospace',
                height: 1.55,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageState(IconData icon, String message) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: _blue, size: 48),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _loadArena,
              icon: const Icon(Icons.refresh),
              label: Text(
                _loadError == null ? 'Periksa misi baru' : 'Coba lagi',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
