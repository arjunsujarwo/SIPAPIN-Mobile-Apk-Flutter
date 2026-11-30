import 'package:flutter/material.dart';
import '../widgets/arena_dialog.dart';

import '../../../../core/errors/user_error_message.dart';
import '../widgets/uiux_invalid_mission_screen.dart';

import '../../../../core/branding/app_brand.dart';
import '../../data/uiux_game_repository.dart';
import '../../domain/uiux_game_models.dart';
import '../../domain/uiux_user_flow_engine.dart';
import '../../domain/uiux_user_flow_models.dart';

class UiUxUserFlowScreen extends StatefulWidget {
  const UiUxUserFlowScreen({
    required this.mission,
    required this.repository,
    super.key,
  });

  final UiUxMission mission;
  final UiUxGameRepository repository;

  @override
  State<UiUxUserFlowScreen> createState() => _UiUxUserFlowScreenState();
}

class _UiUxUserFlowScreenState extends State<UiUxUserFlowScreen> {
  final _engine = const UiUxUserFlowEngine();

  late final UiUxUserFlowConfig _config;
  String? _configurationError;

  final List<String> _flow = [];

  UiUxUserFlowEvaluation? _evaluation;

  bool _saving = false;
  String? _saveError;
  UiUxPlayerProgress? _savedProgress;

  @override
  void initState() {
    super.initState();

    try {
      _config = UiUxUserFlowConfig.fromMap(widget.mission.configuration);
      _configurationError = _config.validationError;
    } on FormatException {
      _config = const UiUxUserFlowConfig(
        instruction: '',
        scenario: '',
        nodes: [],
        correctOrder: [],
      );
      _configurationError = 'Data misi tidak valid.';
    } on TypeError {
      _config = const UiUxUserFlowConfig(
        instruction: '',
        scenario: '',
        nodes: [],
        correctOrder: [],
      );
      _configurationError = 'Data misi tidak valid.';
    }
  }

  void _addNode(UiUxFlowNode node) {
    if (_evaluation != null) {
      return;
    }

    if (_flow.contains(node.id)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('${node.label} sudah ada di flow.'),
          ),
        );

      return;
    }

    setState(() {
      _flow.add(node.id);
    });
  }

  void _removeNode(String id) {
    if (_evaluation != null) {
      return;
    }

    setState(() {
      _flow.remove(id);
    });
  }

  void _reorder(int oldIndex, int newIndex) {
    if (_evaluation != null) {
      return;
    }

    setState(() {
      final item = _flow.removeAt(oldIndex);

      _flow.insert(newIndex, item);
    });
  }

  void _clear() {
    if (_evaluation != null) {
      return;
    }

    setState(() {
      _flow.clear();
    });
  }

  Future<void> _submit() async {
    if (_flow.isEmpty || _saving || _evaluation != null) {
      return;
    }

    final evaluation = _engine.evaluate(
      config: _config,
      userOrder: _flow,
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
          'schema_version': 5,
          'game_type': 'user_flow_builder',
          'flow_order': List<String>.from(_flow),
          'correct_positions': evaluation.correctPositions,
          'correct_connections': evaluation.correctConnections,
          'missing_nodes': evaluation.missingNodes,
          'extra_nodes': evaluation.extraNodes,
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
      _flow.clear();
      _evaluation = null;
      _saveError = null;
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
            'Pilih langkah dan susun alur pengguna dari awal hingga tujuan.',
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
              'UX Master • User Flow Builder',
              style: TextStyle(color: Color(0xFF717B8D), fontSize: 10),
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
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  children: [
                    _MissionHero(mission: widget.mission, config: _config),

                    const SizedBox(height: 18),

                    if (_evaluation == null)
                      desktop
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 4,
                                  child: _NodeLibrary(
                                    config: _config,
                                    flow: _flow,
                                    onAdd: _addNode,
                                  ),
                                ),
                                const SizedBox(width: 18),
                                Expanded(
                                  flex: 6,
                                  child: _FlowCanvas(
                                    config: _config,
                                    flow: _flow,
                                    onAdd: _addNode,
                                    onRemove: _removeNode,
                                    onReorder: _reorder,
                                    onClear: _clear,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              children: [
                                _NodeLibrary(
                                  config: _config,
                                  flow: _flow,
                                  onAdd: _addNode,
                                ),
                                const SizedBox(height: 16),
                                _FlowCanvas(
                                  config: _config,
                                  flow: _flow,
                                  onAdd: _addNode,
                                  onRemove: _removeNode,
                                  onReorder: _reorder,
                                  onClear: _clear,
                                ),
                              ],
                            )
                    else
                      _ResultPanel(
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
                        count: _flow.length,
                        total: _config.correctOrder.length,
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
  const _MissionHero({required this.mission, required this.config});

  final UiUxMission mission;
  final UiUxUserFlowConfig config;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 20, 16, 10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF152C62), Color(0xFF315BB9)],
        ),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFD66D),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'LEVEL ${mission.curriculumOrder} • UX MASTER',
                    style: const TextStyle(
                      color: Color(0xFF152C62),
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  mission.objective,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 7),

                Text(
                  config.scenario,
                  style: const TextStyle(
                    color: Color(0xFFDDE6FA),
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  config.instruction,
                  style: const TextStyle(
                    color: Color(0xFFFFD66D),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 9),

                Text(
                  '${mission.xpReward} XP',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          SizedBox(
            width: 130,
            child: Stack(
              children: [
                Transform.rotate(
                  angle: 0.04,
                  child: Image.asset(AppBrand.mascotAsset, fit: BoxFit.contain),
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFD66D),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.account_tree_rounded,
                      color: Color(0xFF152C62),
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

// ============================================================
// NODE LIBRARY
// ============================================================

class _NodeLibrary extends StatelessWidget {
  const _NodeLibrary({
    required this.config,
    required this.flow,
    required this.onAdd,
  });

  final UiUxUserFlowConfig config;

  final List<String> flow;

  final ValueChanged<UiUxFlowNode> onAdd;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: '01 • Flow Components',
      subtitle: 'Pilih screen atau proses yang dibutuhkan pengguna.',
      icon: Icons.widgets_outlined,
      child: Column(
        children: [
          for (final node in config.nodes) ...[
            _FlowLibraryNode(
              node: node,
              used: flow.contains(node.id),
              onAdd: () => onAdd(node),
            ),

            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _FlowLibraryNode extends StatelessWidget {
  const _FlowLibraryNode({
    required this.node,
    required this.used,
    required this.onAdd,
  });

  final UiUxFlowNode node;

  final bool used;

  final VoidCallback onAdd;

  IconData get _icon {
    return switch (node.type) {
      'start' => Icons.play_circle_outline,
      'screen' => Icons.phone_android_rounded,
      'decision' => Icons.alt_route_rounded,
      'process' => Icons.settings_outlined,
      'payment' => Icons.payments_outlined,
      'success' => Icons.check_circle_outline,
      'error' => Icons.error_outline,
      _ => Icons.rectangle_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: used ? const Color(0xFFF0F2F6) : const Color(0xFFEDF2FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: used ? const Color(0xFFD8DEE8) : const Color(0xFFCEDAF8),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: used ? const Color(0xFFE0E4EA) : const Color(0xFF152C62),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              _icon,
              size: 19,
              color: used ? const Color(0xFF8A93A1) : const Color(0xFFFFD66D),
            ),
          ),

          const SizedBox(width: 9),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  node.label,
                  style: const TextStyle(
                    color: Color(0xFF152C62),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  node.required ? 'Required' : 'Optional',
                  style: const TextStyle(color: Color(0xFF778195), fontSize: 9),
                ),
              ],
            ),
          ),

          Icon(
            used ? Icons.check_rounded : Icons.add_circle_outline,
            color: used ? const Color(0xFF28785A) : const Color(0xFF315BB9),
          ),
        ],
      ),
    );

    if (used) {
      return content;
    }

    return Draggable<UiUxFlowNode>(
      data: node,
      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(width: 260, child: content),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: content),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onAdd,
        child: content,
      ),
    );
  }
}

// ============================================================
// FLOW CANVAS
// ============================================================

class _FlowCanvas extends StatelessWidget {
  const _FlowCanvas({
    required this.config,
    required this.flow,
    required this.onAdd,
    required this.onRemove,
    required this.onReorder,
    required this.onClear,
  });

  final UiUxUserFlowConfig config;

  final List<String> flow;

  final ValueChanged<UiUxFlowNode> onAdd;

  final ValueChanged<String> onRemove;

  final void Function(int, int) onReorder;

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: '02 • User Flow Canvas',
      subtitle: 'Susun perjalanan pengguna dari awal sampai tujuan.',
      icon: Icons.account_tree_rounded,

      trailing: flow.isEmpty
          ? null
          : TextButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.delete_sweep_outlined),
              label: const Text('Bersihkan'),
            ),

      child: DragTarget<UiUxFlowNode>(
        onAcceptWithDetails: (details) {
          onAdd(details.data);
        },

        builder: (context, candidate, rejected) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: candidate.isNotEmpty
                  ? const Color(0xFFEAF0FF)
                  : const Color(0xFFF8FAFD),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: candidate.isNotEmpty
                    ? const Color(0xFF315BB9)
                    : const Color(0xFFDCE3EE),
                width: candidate.isNotEmpty ? 2 : 1,
              ),
            ),
            child: flow.isEmpty
                ? const _EmptyFlow()
                : ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: flow.length,
                    onReorderItem: onReorder,
                    itemBuilder: (context, index) {
                      final id = flow[index];

                      final node = config.nodeById(id);

                      if (node == null) {
                        return SizedBox(key: ValueKey(id));
                      }

                      return _FlowNodeTile(
                        key: ValueKey(id),
                        index: index,
                        node: node,
                        isFirst: index == 0,
                        isLast: index == flow.length - 1,
                        onRemove: () => onRemove(id),
                      );
                    },
                  ),
          );
        },
      ),
    );
  }
}

class _EmptyFlow extends StatelessWidget {
  const _EmptyFlow();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 50, horizontal: 20),
      child: Column(
        children: [
          Icon(Icons.account_tree_outlined, size: 45, color: Color(0xFFA3ACBA)),

          SizedBox(height: 10),

          Text(
            'Flow masih kosong',
            style: TextStyle(
              color: Color(0xFF152C62),
              fontWeight: FontWeight.w900,
            ),
          ),

          SizedBox(height: 5),

          Text(
            'Drag atau klik flow component, lalu susun perjalanan pengguna.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF7E8797), fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _FlowNodeTile extends StatelessWidget {
  const _FlowNodeTile({
    required super.key,
    required this.index,
    required this.node,
    required this.isFirst,
    required this.isLast,
    required this.onRemove,
  });

  final int index;

  final UiUxFlowNode node;

  final bool isFirst;
  final bool isLast;

  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (!isFirst)
          Container(width: 2, height: 22, color: const Color(0xFF9FB3DC)),

        if (!isFirst)
          const Icon(
            Icons.arrow_downward_rounded,
            size: 16,
            color: Color(0xFF315BB9),
          ),

        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: node.type == 'decision'
                ? const Color(0xFFFFF4D2)
                : const Color(0xFFEDF2FF),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: node.type == 'decision'
                  ? const Color(0xFFD29A1B)
                  : const Color(0xFFCCD9F8),
            ),
          ),
          child: Row(
            children: [
              ReorderableDragStartListener(
                index: index,
                child: const Icon(
                  Icons.drag_indicator_rounded,
                  color: Color(0xFF7A8597),
                ),
              ),

              const SizedBox(width: 8),

              CircleAvatar(
                radius: 16,
                backgroundColor: const Color(0xFF152C62),
                foregroundColor: const Color(0xFFFFD66D),
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),

              const SizedBox(width: 9),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      node.label,
                      style: const TextStyle(
                        color: Color(0xFF152C62),
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    Text(
                      node.type.toUpperCase(),
                      style: const TextStyle(
                        color: Color(0xFF768196),
                        fontSize: 8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: 'Hapus',
                onPressed: onRemove,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),

        if (isLast) const SizedBox(height: 4),
      ],
    );
  }
}

// ============================================================
// SUBMIT
// ============================================================

class _SubmitBar extends StatelessWidget {
  const _SubmitBar({
    required this.count,
    required this.total,
    required this.saving,
    required this.onSubmit,
  });

  final int count;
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
                const Text(
                  'Siap mengevaluasi user flow?',
                  style: TextStyle(
                    color: Color(0xFF152C62),
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$count langkah dipilih • target $total langkah.',
                  style: const TextStyle(
                    color: Color(0xFF737E90),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),

          FilledButton.icon(
            onPressed: count == 0 || saving ? null : onSubmit,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF152C62),
              foregroundColor: const Color(0xFFFFD66D),
            ),
            icon: const Icon(Icons.fact_check_outlined),
            label: Text(saving ? 'Menilai' : 'Evaluasi Flow'),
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
    required this.config,
    required this.evaluation,
    required this.savedXp,
    required this.onRetry,
    required this.onFinish,
  });

  final UiUxUserFlowConfig config;

  final UiUxUserFlowEvaluation evaluation;

  final int? savedXp;

  final VoidCallback? onRetry;
  final VoidCallback? onFinish;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: evaluation.success ? 'User Flow Berhasil!' : 'Flow Belum Optimal',
      subtitle: evaluation.feedback,
      icon: evaluation.success
          ? Icons.emoji_events_rounded
          : Icons.tips_and_updates_outlined,
      child: Column(
        children: [
          SizedBox(
            width: 140,
            child: Image.asset(AppBrand.mascotAsset, fit: BoxFit.contain),
          ),

          const SizedBox(height: 10),

          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              _ResultStat(label: 'SCORE', value: '${evaluation.score}/100'),
              _ResultStat(label: 'STARS', value: '${evaluation.stars}/3'),
              _ResultStat(
                label: 'XP',
                value: savedXp == null ? '-' : '+$savedXp',
              ),
              _ResultStat(
                label: 'CONNECTION',
                value:
                    '${evaluation.correctConnections}/${config.correctOrder.length - 1}',
              ),
            ],
          ),

          if (evaluation.missingNodes.isNotEmpty) ...[
            const SizedBox(height: 18),

            _FeedbackBox(
              title: 'Langkah yang belum ada',
              values: evaluation.missingNodes
                  .map((id) => config.nodeById(id)?.label ?? id)
                  .toList(),
            ),
          ],

          const SizedBox(height: 20),

          Wrap(
            spacing: 10,
            runSpacing: 10,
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
}

class _ResultStat extends StatelessWidget {
  const _ResultStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEDF2FF),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFF152C62),
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(color: Color(0xFF717B8D), fontSize: 8),
          ),
        ],
      ),
    );
  }
}

class _FeedbackBox extends StatelessWidget {
  const _FeedbackBox({required this.title, required this.values});

  final String title;

  final List<String> values;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4D2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF152C62),
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          for (final value in values)
            Text('• $value', style: const TextStyle(fontSize: 11)),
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
    this.trailing,
  });

  final String title;
  final String subtitle;

  final IconData icon;

  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE0E6F0)),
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
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    const SizedBox(height: 2),

                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xFF778195),
                        fontSize: 10,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),

              ?trailing,
            ],
          ),

          const SizedBox(height: 16),

          child,
        ],
      ),
    );
  }
}
