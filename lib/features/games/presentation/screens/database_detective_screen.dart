import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';
import 'package:flutter/services.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../../data/database_game_repository.dart';
import '../../domain/database_game_engine.dart';
import '../../domain/database_game_models.dart';
import '../widgets/arena_branding.dart';
import '../widgets/arena_dialog.dart';

const _ink = StudentPalette.navy;
const _blue = StudentPalette.blue;
const _gold = StudentPalette.gold;
const _background = StudentPalette.background;
const _border = Color(0xFFE0E7F5);
const _muted = Color(0xFF66718A);
const _success = Color(0xFF14835D);

class DatabaseDetectiveScreen extends StatefulWidget {
  const DatabaseDetectiveScreen({super.key, this.repository});

  final DatabaseGameRepository? repository;

  @override
  State<DatabaseDetectiveScreen> createState() =>
      _DatabaseDetectiveScreenState();
}

class _DatabaseDetectiveScreenState extends State<DatabaseDetectiveScreen> {
  final _queryController = TextEditingController();

  late final DatabaseGameRepository _repository;

  List<DatabaseMission> _missions = [];

  bool _loading = true;
  String? _loadError;

  int _missionIndex = 0;
  int _hintIndex = -1;

  DatabaseEvaluation? _evaluation;

  Set<String> _completed = {};

  final Map<String, DatabasePlayerProgress> _progressByMission = {};

  int _totalXp = 0;
  bool _savingResult = false;
  bool _hasLoaded = false;
  String? _saveError;
  int _lastAwardedXp = 0;
  ({
    DatabaseMission mission,
    String query,
    DatabaseEvaluation evaluation,
    bool usedHint,
  })?
  _pendingAttempt;

  DatabaseMission get _mission => _missions[_missionIndex];
  bool _isMissionUnlocked(int index) {
    // Mission pertama selalu terbuka.
    if (index == 0) {
      return true;
    }

    // Mission berikutnya hanya terbuka
    // jika mission sebelumnya sudah selesai.
    final previousMission = _missions[index - 1];

    return _completed.contains(previousMission.id);
  }

  bool _isMissionCompleted(int index) {
    if (_savingResult || index < 0 || index >= _missions.length) {
      return false;
    }

    return _completed.contains(_missions[index].id);
  }

  @override
  void initState() {
    super.initState();

    _repository = widget.repository ?? DatabaseGameRepository();

    _loadMissions();
  }

  Future<void> _loadMissions() async {
    if (_savingResult) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });

    try {
      final missions = await _repository.getPublishedMissions();

      final progress = await _repository.getProgress();

      if (!mounted) {
        return;
      }

      final progressMap = {for (final item in progress) item.missionId: item};

      final completed = progress
          .where((item) => item.completed)
          .map((item) => item.missionId)
          .toSet();

      final totalXp = progress.fold<int>(
        0,
        (total, item) => total + item.xpAwarded,
      );

      setState(() {
        _missions = missions;

        _progressByMission
          ..clear()
          ..addAll(progressMap);

        _completed = completed;

        _totalXp = totalXp;

        if (!_hasLoaded || _missionIndex >= _missions.length) {
          final unfinished = _missions.indexWhere(
            (mission) => !_completed.contains(mission.id),
          );
          _missionIndex = unfinished < 0 ? 0 : unfinished;
        }
        _hasLoaded = true;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _loadError = userErrorMessage(error, action: 'Memuat arena');
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _selectMission(int index) {
    if (_savingResult || index < 0 || index >= _missions.length) {
      return;
    }

    if (!_isMissionUnlocked(index)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selesaikan kasus sebelumnya untuk membuka misi ini.'),
        ),
      );

      return;
    }

    setState(() {
      _missionIndex = index;
      _evaluation = null;
      _pendingAttempt = null;
      _saveError = null;
      _lastAwardedXp = 0;
      _hintIndex = -1;
      _queryController.clear();
    });
  }

  Future<void> _runQuery() async {
    if (_savingResult || _missions.isEmpty) return;
    FocusScope.of(context).unfocus();
    final mission = _mission;
    final query = _queryController.text;
    final evaluation = DatabaseGameEngine.evaluate(
      mission: mission,
      query: query,
    );
    final attempt = (
      mission: mission,
      query: query,
      evaluation: evaluation,
      usedHint: _hintIndex >= 0,
    );
    setState(() {
      _evaluation = evaluation;
      _pendingAttempt = evaluation.usedSelect ? attempt : null;
      _saveError = null;
      _lastAwardedXp = 0;
    });
    if (evaluation.usedSelect) await _saveAttempt(attempt);
    if (!mounted) return;
    final result = _evaluation ?? evaluation;
    await showArenaResult(
      context,
      success: result.success && _saveError == null,
      message: _saveError == null
          ? result.feedback
          : '${result.feedback}\n\n$_saveError',
      code: query,
      language: 'SQL',
      codeTitle: 'Query SQL',
      category: 'database',
    );
  }

  Future<void> _saveAttempt(
    ({
      DatabaseMission mission,
      String query,
      DatabaseEvaluation evaluation,
      bool usedHint,
    })
    attempt,
  ) async {
    if (_savingResult) return;
    setState(() {
      _savingResult = true;
      _saveError = null;
    });
    final mission = attempt.mission;
    final evaluation = attempt.evaluation;
    final previousXp = _progressByMission[mission.id]?.xpAwarded ?? 0;
    try {
      final progress = await _repository.submitProgress(
        missionId: mission.id,
        completed: evaluation.success,
        score: evaluation.score,
        stars:
            evaluation.stars ??
            _starsFromScore(evaluation.score, evaluation.success),
        xpAwarded: evaluation.success ? mission.xpReward : 0,
        bestResult: {
          'query': attempt.query,
          'columns': evaluation.queryResult.columns,
          'rows': evaluation.queryResult.rows,
          'used_hint': attempt.usedHint,
        },
      );
      if (!mounted) return;
      setState(() {
        _progressByMission[mission.id] = progress;
        final current = progress.lastResult;
        final rawColumns = current['columns'];
        final rawRows = current['rows'];
        _evaluation = DatabaseEvaluation(
          success: current['correct'] is bool
              ? current['correct'] as bool
              : evaluation.success,
          score: current['score'] is num
              ? (current['score'] as num).toInt()
              : evaluation.score,
          stars: current['stars'] is num
              ? (current['stars'] as num).toInt()
              : evaluation.stars,
          feedback: current['feedback'] is String
              ? current['feedback'] as String
              : evaluation.feedback,
          queryResult: DatabaseQueryResult(
            columns: rawColumns is List
                ? rawColumns.map((value) => value.toString()).toList()
                : evaluation.queryResult.columns,
            rows: rawRows is List
                ? rawRows
                      .whereType<Map>()
                      .map(
                        (row) => row.map<String, Object?>(
                          (key, value) => MapEntry(key.toString(), value),
                        ),
                      )
                      .toList()
                : evaluation.queryResult.rows,
          ),
          usedSelect: evaluation.usedSelect,
          usedWhere: evaluation.usedWhere,
          usedOrderBy: evaluation.usedOrderBy,
        );
        if (progress.completed) _completed = {..._completed, mission.id};
        final awarded = progress.xpAwarded - previousXp;
        _lastAwardedXp = awarded > 0 ? awarded : 0;
        _totalXp = _progressByMission.values.fold<int>(
          0,
          (total, item) => total + item.xpAwarded,
        );
        _pendingAttempt = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _saveError =
            'Hasil sudah diperiksa, tetapi progres belum tersimpan. Coba simpan kembali.',
      );
    } finally {
      if (mounted) setState(() => _savingResult = false);
    }
  }

  int _starsFromScore(int score, bool success) {
    if (!success) {
      return 0;
    }

    if (score >= 90) {
      return 3;
    }

    if (score >= 75) {
      return 2;
    }

    return 1;
  }

  void _showNextHint() {
    if (_missions.isEmpty || _mission.hints.isEmpty) {
      return;
    }

    setState(() {
      if (_hintIndex < _mission.hints.length - 1) {
        _hintIndex++;
      }
    });
  }

  @override
  Widget build(BuildContext context) =>
      StudentLearningTheme(child: Builder(builder: _buildArena));

  Widget _buildArena(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: _background,
        body: Center(child: CircularProgressIndicator(color: _blue)),
      );
    }

    if (_loadError != null) {
      return Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          foregroundColor: _ink,
          title: const Text(
            'Database Detective',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: _blue.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.cloud_off_rounded,
                      size: 36,
                      color: _blue,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Misi belum dapat dimuat',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Periksa koneksi lalu coba lagi untuk memuat kasus dari admin.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted, height: 1.45, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _loadError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _muted, fontSize: 10),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _blue,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _loadMissions,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_missions.isEmpty) {
      return Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          foregroundColor: _ink,
          title: const Text(
            'Database Detective',
            style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: _blue.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.storage_rounded,
                      size: 36,
                      color: _blue,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Belum ada misi',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Misi Database Detective yang diterbitkan admin akan muncul di sini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted, height: 1.45, fontSize: 12),
                  ),
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: _loadMissions,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Periksa misi baru'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        title: const Text(
          'Database Detective',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
        actions: [
          IconButton(
            tooltip: 'Cara bermain',
            onPressed: () => showArenaInstructions(
              context,
              category: 'database',
              title: 'Database Detective',
              steps: const [
                'Baca kasus dan periksa tabel yang tersedia.',
                'Tulis query SELECT sesuai permintaan misi.',
                'Jalankan query dan periksa hasil serta status penyimpanan.',
              ],
            ),
            icon: const Icon(Icons.help_outline_rounded),
          ),
          IconButton(
            tooltip: 'Muat ulang misi',
            onPressed: _loading || _savingResult ? null : _loadMissions,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 10),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _border),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadMissions,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final desktop = constraints.maxWidth >= 950;

            return SingleChildScrollView(
              key: const ValueKey('database-detective-scroll'),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(
                horizontal: desktop ? 28 : 16,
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
                                  _datasetCard(),
                                  const SizedBox(height: 16),
                                  _missionBrief(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              flex: 6,
                              child: Column(
                                children: [
                                  _sqlEditor(),
                                  if (_evaluation != null) ...[
                                    const SizedBox(height: 16),
                                    _resultCard(_evaluation!),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        _missionBrief(),
                        const SizedBox(height: 14),
                        _datasetCard(),
                        const SizedBox(height: 14),
                        _sqlEditor(),
                        if (_evaluation != null) ...[
                          const SizedBox(height: 14),
                          _resultCard(_evaluation!),
                        ],
                      ],
                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _hero() {
    final completed = _missions
        .where((mission) => _completed.contains(mission.id))
        .length;
    final progress = _missions.isEmpty
        ? 0.0
        : (completed / _missions.length).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ArenaGuide(
          categoryId: 'database',
          title: 'Database Detective',
          description:
              'Baca tujuan kasus, amati tabel, lalu tulis SQL untuk menemukan jawabannya. Jalankan query dan gunakan pembahasan untuk mencoba lagi.',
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
              '$completed dari ${_missions.length} kasus selesai',
              style: const TextStyle(color: _muted),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: progress,
          minHeight: 7,
          semanticsLabel: 'Kasus Database Detective selesai',
          semanticsValue: '${(progress * 100).round()}%',
        ),
      ],
    );
  }

  Widget _missionSelector() {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < _missions.length; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Builder(
                  builder: (context) {
                    final unlocked = _isMissionUnlocked(i);

                    final completed = _isMissionCompleted(i);

                    final selected = i == _missionIndex;

                    return Tooltip(
                      message: unlocked
                          ? completed
                                ? 'Misi selesai'
                                : 'Misi terbuka'
                          : 'Selesaikan misi sebelumnya',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _savingResult
                            ? null
                            : () {
                                _selectMission(i);
                              },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? _blue
                                : unlocked
                                ? _background
                                : const Color(0xFFF1F2F6),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected ? _blue : _border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                completed
                                    ? Icons.check_circle_rounded
                                    : unlocked
                                    ? Icons.lock_open_rounded
                                    : Icons.lock_rounded,
                                size: 16,
                                color: selected
                                    ? completed
                                          ? _gold
                                          : Colors.white
                                    : completed
                                    ? _success
                                    : unlocked
                                    ? _blue
                                    : _muted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Kasus ${_missions[i].order}',
                                style: TextStyle(
                                  color: selected
                                      ? Colors.white
                                      : unlocked
                                      ? _ink
                                      : _muted,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _missionBrief() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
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
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _blue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.assignment_outlined, color: _blue),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _mission.title,
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_difficultyLabel(_mission.difficulty)} · ${_mission.xpReward} XP',
                      style: const TextStyle(color: _muted, fontSize: 11),
                    ),
                    if (_progressByMission.containsKey(_mission.id))
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          _progressByMission[_mission.id]!.completed
                              ? 'Terbaik ${_progressByMission[_mission.id]!.score}/100'
                                    ' · ${_progressByMission[_mission.id]!.stars} ★'
                                    ' · ${_progressByMission[_mission.id]!.attempts} percobaan'
                              : '${_progressByMission[_mission.id]!.attempts} percobaan',
                          style: const TextStyle(
                            color: _success,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            _mission.description,
            style: const TextStyle(color: _muted, height: 1.45, fontSize: 12),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: _background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.track_changes_rounded, color: _blue, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _mission.objective,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 12,
                      height: 1.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_mission.allowedConcepts.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final concept in _mission.allowedConcepts)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: _blue.withValues(alpha: 0.06),
                    side: BorderSide(color: _blue.withValues(alpha: 0.12)),
                    label: Text(
                      concept,
                      style: const TextStyle(
                        color: _blue,
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _datasetCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.storage_rounded, color: _blue, size: 21),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Dataset',
                  style: TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Data sandbox khusus untuk misi ini.',
            style: TextStyle(color: _muted, fontSize: 11),
          ),
          const SizedBox(height: 15),
          if (_mission.tables.isEmpty)
            const Text(
              'Misi ini belum memiliki tabel data.',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
          for (final table in _mission.tables) ...[
            Row(
              children: [
                const Icon(Icons.table_chart_rounded, color: _blue, size: 16),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    table.name,
                    style: const TextStyle(
                      color: _blue,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            _dataTable(table.columns, table.rows),
            const SizedBox(height: 16),
          ],
        ],
      ),
    );
  }

  Widget _dataTable(List<String> columns, List<Map<String, Object?>> rows) {
    if (columns.isEmpty) {
      return const Text(
        'Tidak ada kolom.',
        style: TextStyle(color: _muted, fontSize: 11),
      );
    }

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border.all(color: _border),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 40,
          dataRowMinHeight: 38,
          dataRowMaxHeight: 44,
          headingRowColor: WidgetStatePropertyAll(_background),
          columns: [
            for (final column in columns)
              DataColumn(
                label: Text(
                  column,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
          ],
          rows: [
            for (final row in rows)
              DataRow(
                cells: [
                  for (final column in columns)
                    DataCell(
                      Text(
                        row[column]?.toString() ?? 'NULL',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _sqlEditor() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.terminal_rounded, color: _blue),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Editor SQL',
                  style: TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          const Text(
            'Tulis query untuk menjawab tujuan kasus. Data latihan aman untuk dicoba.',
            style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 14),
          Shortcuts(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.enter, control: true):
                  _RunQueryIntent(),
            },
            child: Actions(
              actions: {
                _RunQueryIntent: CallbackAction<_RunQueryIntent>(
                  onInvoke: (intent) {
                    _runQuery();
                    return null;
                  },
                ),
              },
              child: TextField(
                key: const ValueKey('database-query-editor'),
                enabled: !_savingResult,
                controller: _queryController,
                minLines: 7,
                maxLines: 12,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  height: 1.45,
                  color: Colors.white,
                ),
                decoration: InputDecoration(
                  hintText: 'SELECT nama\nFROM pelanggan;',
                  helperText: 'Ctrl + Enter untuk menjalankan query',
                  helperMaxLines: 2,
                  helperStyle: TextStyle(
                    color: _muted.withValues(alpha: 0.8),
                    fontSize: 10,
                  ),
                  hintStyle: TextStyle(
                    color: Colors.white.withValues(alpha: 0.4),
                  ),
                  filled: true,
                  fillColor: _ink,
                  contentPadding: const EdgeInsets.all(16),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _queryActions(),
          if (_hintIndex >= 0 && _hintIndex < _mission.hints.length) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8DF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _gold),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lightbulb_rounded,
                    color: Color(0xFFB77A00),
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Petunjuk ${_hintIndex + 1}: '
                      '${_mission.hints[_hintIndex]}',
                      style: const TextStyle(
                        color: _ink,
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

  Widget _queryActions() => LayoutBuilder(
    builder: (context, constraints) {
      final hint = OutlinedButton.icon(
        onPressed: _savingResult || _mission.hints.isEmpty
            ? null
            : _showNextHint,
        icon: const Icon(Icons.lightbulb_outline_rounded),
        label: const Text('Petunjuk'),
      );
      final run = FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: _blue,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 13),
        ),
        key: const ValueKey('database-run-query'),
        onPressed: _savingResult ? null : _runQuery,
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(_savingResult ? 'Menyimpan...' : 'Jalankan query'),
      );
      if (constraints.maxWidth < 360) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [hint, const SizedBox(height: 8), run],
        );
      }
      return Row(
        children: [
          hint,
          const SizedBox(width: 8),
          Expanded(child: run),
        ],
      );
    },
  );

  Widget _resultCard(DatabaseEvaluation evaluation) {
    final color = evaluation.success ? _success : const Color(0xFFD67A16);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                evaluation.success
                    ? Icons.check_circle_rounded
                    : Icons.manage_search_rounded,
                color: color,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  !evaluation.usedSelect
                      ? 'Perbaiki query'
                      : _pendingAttempt != null
                      ? 'Hasil simulasi'
                      : evaluation.success
                      ? 'Kasus terpecahkan'
                      : 'Hasil belum sesuai',
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (evaluation.usedSelect)
                Flexible(
                  child: Text(
                    _pendingAttempt != null
                        ? 'Pratinjau'
                        : '${evaluation.score}/100',
                    style: TextStyle(
                      color: color,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
            ],
          ),
          if (evaluation.success) ...[
            const SizedBox(height: 5),
            Text(
              evaluation.starText,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            evaluation.feedback,
            style: const TextStyle(color: _muted, height: 1.45, fontSize: 12),
          ),
          if (evaluation.queryResult.columns.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Hasil query',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            _dataTable(
              evaluation.queryResult.columns,
              evaluation.queryResult.rows,
            ),
          ],
          if (evaluation.success) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _success.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _success.withValues(alpha: 0.18)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.school_rounded, color: _success, size: 19),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _savingResult
                          ? 'Menyimpan hasil ke akunmu...'
                          : _saveError != null
                          ? 'Progres dan XP belum tersimpan.'
                          : _lastAwardedXp > 0
                          ? 'Progres tersimpan. +$_lastAwardedXp XP untuk penyelesaian pertama.'
                          : 'Progres tersimpan. Mengulang kasus tidak menambah XP.',
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_savingResult) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(
              semanticsLabel: 'Menyimpan hasil query',
            ),
          ],
          if (_saveError != null) ...[
            const SizedBox(height: 12),
            Text(
              _saveError!,
              style: const TextStyle(color: _muted, height: 1.5),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('database-retry-save'),
              onPressed: _savingResult || _pendingAttempt == null
                  ? null
                  : () => _saveAttempt(_pendingAttempt!),
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('Simpan hasil'),
            ),
          ],
          if (evaluation.success &&
              _completed.contains(_mission.id) &&
              _pendingAttempt == null &&
              !_savingResult &&
              _missionIndex < _missions.length - 1) ...[
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _blue,
                  foregroundColor: Colors.white,
                ),
                onPressed: () {
                  _selectMission(_missionIndex + 1);
                },
                icon: const Icon(Icons.arrow_forward_rounded),
                label: const Text('Kasus berikutnya'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _difficultyLabel(String value) {
    switch (value.trim().toLowerCase()) {
      case 'beginner':
        return 'Pemula';

      case 'intermediate':
        return 'Menengah';

      case 'advanced':
        return 'Lanjutan';

      default:
        return value;
    }
  }
}

class _RunQueryIntent extends Intent {
  const _RunQueryIntent();
}
