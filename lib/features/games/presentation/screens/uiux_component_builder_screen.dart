import 'package:flutter/material.dart';
import '../widgets/arena_dialog.dart';

import '../../../../core/errors/user_error_message.dart';

import '../../../../core/branding/app_brand.dart';
import '../../data/uiux_game_repository.dart';
import '../../domain/uiux_component_builder_engine.dart';
import '../../domain/uiux_component_builder_models.dart';
import '../../domain/uiux_game_models.dart';

class UiUxComponentBuilderScreen extends StatefulWidget {
  const UiUxComponentBuilderScreen({
    required this.mission,
    required this.repository,
    super.key,
  });

  final UiUxMission mission;

  final UiUxGameRepository repository;

  @override
  State<UiUxComponentBuilderScreen> createState() =>
      _UiUxComponentBuilderScreenState();
}

class _UiUxComponentBuilderScreenState
    extends State<UiUxComponentBuilderScreen> {
  final _engine = const UiUxComponentBuilderEngine();

  late final UiUxComponentBuilderConfig _config;

  final List<String> _canvas = [];

  bool _saving = false;

  bool _saveFailed = false;
  String? _saveError;

  String? _configurationError;

  List<String>? _submittedOrder;

  UiUxPlayerProgress? _savedProgress;

  UiUxBuilderEvaluation? _evaluation;

  @override
  void initState() {
    super.initState();

    try {
      _config = UiUxComponentBuilderConfig.fromMap(
        widget.mission.configuration,
      );
    } on FormatException catch (error) {
      _configurationError = error.message;
      _config = const UiUxComponentBuilderConfig(
        instruction: '',
        screenTitle: '',
        components: [],
        correctOrder: [],
      );
    }

    _configurationError ??= _config.validationError;
  }

  void _addComponent(UiUxBuilderComponent component) {
    if (_evaluation != null) {
      return;
    }

    if (_canvas.contains(component.id)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text('${component.label} sudah ada di canvas.'),
          ),
        );

      return;
    }

    setState(() {
      _canvas.add(component.id);
    });
  }

  void _removeComponent(String id) {
    if (_evaluation != null) {
      return;
    }

    setState(() {
      _canvas.remove(id);
    });
  }

  void _clearCanvas() {
    if (_evaluation != null) {
      return;
    }

    setState(() {
      _canvas.clear();
    });
  }

  void _reorder(int oldIndex, int newIndex) {
    if (_evaluation != null ||
        oldIndex < 0 ||
        oldIndex >= _canvas.length ||
        newIndex < 0 ||
        newIndex >= _canvas.length ||
        oldIndex == newIndex) {
      return;
    }

    setState(() {
      final item = _canvas.removeAt(oldIndex);

      _canvas.insert(newIndex, item);
    });
  }

  Future<void> _submit() async {
    if (_configurationError != null ||
        _canvas.isEmpty ||
        _saving ||
        _evaluation != null) {
      return;
    }

    final evaluation = _engine.evaluate(
      config: _config,
      userOrder: _canvas,
      xpReward: widget.mission.xpReward,
    );

    setState(() {
      _evaluation = evaluation;
      _submittedOrder = List<String>.unmodifiable(_canvas);
    });

    await _saveProgress();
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

  Future<void> _saveProgress() async {
    final evaluation = _evaluation;
    final order = _submittedOrder;
    if (_saving ||
        evaluation == null ||
        order == null ||
        _savedProgress != null) {
      return;
    }

    setState(() {
      _saving = true;
      _saveFailed = false;
      _saveError = null;
    });

    try {
      final progress = await widget.repository.submitProgress(
        missionId: widget.mission.id,

        completed: evaluation.success,

        score: evaluation.score,

        stars: evaluation.stars,

        xpAwarded: evaluation.xpAwarded,

        result: {
          'schema_version': 3,

          'game_type': 'component_builder',

          'component_order': List<String>.from(order),

          'missing_components': evaluation.missingComponents,

          'extra_components': evaluation.extraComponents,

          'correct_positions': evaluation.correctPositions,
        },
      );
      if (mounted) {
        setState(() {
          _savedProgress = progress;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _saveFailed = true;
          _saveError = userErrorMessage(error, action: 'Menyimpan progres');
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  void _retry() {
    if (_saving) {
      return;
    }

    setState(() {
      _canvas.clear();
      _evaluation = null;
      _submittedOrder = null;
      _savedProgress = null;
      _saveFailed = false;
      _saveError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),

      appBar: AppBar(
        actions: [
          uiUxGuideButton(
            context,
            widget.mission.title,
            'Pilih komponen dan susun urutannya pada kanvas.',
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
              'Design Builder',
              style: TextStyle(color: Color(0xFF667085), fontSize: 10),
            ),
          ],
        ),
      ),

      body: _configurationError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Misi belum dapat dimainkan. $_configurationError',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Builder(
              builder: (context) {
                // Reorderable rows must be rebuilt before the layout phase.
                final desktop = MediaQuery.sizeOf(context).width >= 900;

                return SingleChildScrollView(
                  padding: EdgeInsets.all(desktop ? 24 : 16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1150),
                      child: Column(
                        children: [
                          _MissionHeader(
                            mission: widget.mission,
                            config: _config,
                          ),

                          const SizedBox(height: 18),

                          if (_evaluation == null)
                            desktop
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 4,
                                        child: _ComponentLibrary(
                                          config: _config,
                                          canvas: _canvas,
                                          onAdd: _addComponent,
                                        ),
                                      ),

                                      const SizedBox(width: 18),

                                      Expanded(
                                        flex: 6,
                                        child: _DesignCanvas(
                                          config: _config,
                                          canvas: _canvas,
                                          onAdd: _addComponent,
                                          onRemove: _removeComponent,
                                          onClear: _clearCanvas,
                                          onReorder: _reorder,
                                        ),
                                      ),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      _ComponentLibrary(
                                        config: _config,
                                        canvas: _canvas,
                                        onAdd: _addComponent,
                                      ),

                                      const SizedBox(height: 16),

                                      _DesignCanvas(
                                        config: _config,
                                        canvas: _canvas,
                                        onAdd: _addComponent,
                                        onRemove: _removeComponent,
                                        onClear: _clearCanvas,
                                        onReorder: _reorder,
                                      ),
                                    ],
                                  )
                          else
                            _ResultPanel(
                              evaluation: _evaluation!,
                              config: _config,
                              saving: _saving,
                              saveFailed: _saveFailed,
                              saveError: _saveError,
                              savedXp: _savedProgress?.xpAwarded,
                              onSave: _saveProgress,
                              onRetry: _retry,
                              onFinish: () => Navigator.of(context).pop(),
                            ),

                          if (_evaluation == null) ...[
                            const SizedBox(height: 18),

                            _SubmitPanel(
                              count: _canvas.length,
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

class _MissionHeader extends StatelessWidget {
  const _MissionHeader({required this.mission, required this.config});

  final UiUxMission mission;

  final UiUxComponentBuilderConfig config;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 18, 16, 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF152C62), Color(0xFF315BB9)],
        ),
        borderRadius: BorderRadius.circular(24),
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
                    'LEVEL ${mission.curriculumOrder} • DESIGN BUILDER',
                    style: const TextStyle(
                      color: Color(0xFF152C62),
                      fontSize: 9,
                      letterSpacing: 0.8,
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
                  config.instruction,
                  style: const TextStyle(
                    color: Color(0xFFDDE6FA),
                    height: 1.5,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  '${mission.xpReward} XP',
                  style: const TextStyle(
                    color: Color(0xFFFFD66D),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          SizedBox(
            width: 115,
            child: Transform.rotate(
              angle: 0.04,
              child: Image.asset(AppBrand.mascotAsset, fit: BoxFit.contain),
            ),
          ),
        ],
      ),
    );
  }
}

class _ComponentLibrary extends StatelessWidget {
  const _ComponentLibrary({
    required this.config,
    required this.canvas,
    required this.onAdd,
  });

  final UiUxComponentBuilderConfig config;

  final List<String> canvas;

  final ValueChanged<UiUxBuilderComponent> onAdd;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: '01 • Component Library',
      subtitle: 'Drag atau klik komponen untuk menambahkannya ke desain.',
      icon: Icons.widgets_outlined,

      child: Column(
        children: [
          for (final component in config.components) ...[
            _LibraryComponent(
              component: component,

              used: canvas.contains(component.id),

              onAdd: () => onAdd(component),
            ),

            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _LibraryComponent extends StatelessWidget {
  const _LibraryComponent({
    required this.component,
    required this.used,
    required this.onAdd,
  });

  final UiUxBuilderComponent component;

  final bool used;

  final VoidCallback onAdd;

  IconData get _icon {
    return switch (component.type) {
      'logo' => Icons.image_outlined,

      'title' => Icons.title_rounded,

      'text' => Icons.notes_rounded,

      'email' => Icons.email_outlined,

      'password' => Icons.lock_outline,

      'button' => Icons.smart_button_outlined,

      'link' => Icons.link_rounded,

      'checkbox' => Icons.check_box_outlined,

      'image' => Icons.image_outlined,

      'divider' => Icons.horizontal_rule,

      _ => Icons.widgets_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: used ? const Color(0xFFF0F2F6) : const Color(0xFFEDF2FF),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: used ? const Color(0xFFD9DEE7) : const Color(0xFFCCD9F8),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 35,
            height: 35,
            decoration: BoxDecoration(
              color: used ? const Color(0xFFE2E5EA) : const Color(0xFF152C62),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _icon,
              size: 18,
              color: used ? const Color(0xFF8B93A0) : const Color(0xFFFFD66D),
            ),
          ),

          const SizedBox(width: 9),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  component.label,
                  style: const TextStyle(
                    color: Color(0xFF152C62),
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),

                Text(
                  component.required ? 'Required' : 'Optional',
                  style: const TextStyle(color: Color(0xFF7B8595), fontSize: 9),
                ),
              ],
            ),
          ),

          Icon(
            used ? Icons.check_rounded : Icons.add_circle_outline,
            size: 19,
            color: used ? const Color(0xFF2F8A65) : const Color(0xFF315BB9),
          ),
        ],
      ),
    );

    if (used) {
      return content;
    }

    return Draggable<UiUxBuilderComponent>(
      data: component,

      feedback: Material(
        color: Colors.transparent,
        child: SizedBox(width: 260, child: content),
      ),

      childWhenDragging: Opacity(opacity: 0.35, child: content),

      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onAdd,
        child: content,
      ),
    );
  }
}

class _DesignCanvas extends StatelessWidget {
  const _DesignCanvas({
    required this.config,
    required this.canvas,
    required this.onAdd,
    required this.onRemove,
    required this.onClear,
    required this.onReorder,
  });

  final UiUxComponentBuilderConfig config;

  final List<String> canvas;

  final ValueChanged<UiUxBuilderComponent> onAdd;

  final ValueChanged<String> onRemove;

  final VoidCallback onClear;

  final void Function(int, int) onReorder;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: '02 • Design Canvas',

      subtitle: 'Susun komponen ke dalam urutan antarmuka yang paling logis.',

      icon: Icons.phone_android_rounded,

      trailing: canvas.isEmpty
          ? null
          : TextButton.icon(
              onPressed: onClear,
              icon: const Icon(Icons.delete_sweep_outlined),
              label: const Text('Bersihkan'),
            ),

      child: DragTarget<UiUxBuilderComponent>(
        onAcceptWithDetails: (details) {
          onAdd(details.data);
        },

        builder: (context, candidate, rejected) {
          return AnimatedContainer(
            duration: const Duration(milliseconds: 180),

            padding: const EdgeInsets.all(14),

            decoration: BoxDecoration(
              color: candidate.isNotEmpty
                  ? const Color(0xFFEAF0FF)
                  : const Color(0xFFF8FAFD),

              borderRadius: BorderRadius.circular(20),

              border: Border.all(
                color: candidate.isNotEmpty
                    ? const Color(0xFF315BB9)
                    : const Color(0xFFDCE3EE),
                width: candidate.isNotEmpty ? 2 : 1,
              ),
            ),

            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 360),

                padding: const EdgeInsets.fromLTRB(15, 12, 15, 20),

                decoration: BoxDecoration(
                  color: Colors.white,

                  borderRadius: BorderRadius.circular(30),

                  border: Border.all(color: const Color(0xFF152C62), width: 5),

                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x16152C62),
                      blurRadius: 20,
                      offset: Offset(0, 9),
                    ),
                  ],
                ),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [
                    Center(
                      child: Container(
                        width: 50,
                        height: 5,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD7DBE3),
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),

                    const SizedBox(height: 15),

                    Text(
                      config.screenTitle,
                      style: const TextStyle(
                        color: Color(0xFF152C62),
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                      ),
                    ),

                    const SizedBox(height: 12),

                    if (canvas.isEmpty)
                      const _EmptyCanvas()
                    else
                      ReorderableListView.builder(
                        shrinkWrap: true,

                        buildDefaultDragHandles: false,

                        physics: const NeverScrollableScrollPhysics(),

                        itemCount: canvas.length,

                        onReorderItem: onReorder,

                        itemBuilder: (context, index) {
                          final id = canvas[index];

                          final component = config.componentById(id);

                          if (component == null) {
                            return SizedBox(key: ValueKey(id));
                          }

                          return _CanvasComponent(
                            key: ValueKey(id),
                            index: index,
                            component: component,
                            onRemove: () => onRemove(id),
                          );
                        },
                      ),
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

class _EmptyCanvas extends StatelessWidget {
  const _EmptyCanvas();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F7FB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFD7DEE9),
          style: BorderStyle.solid,
        ),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.drag_indicator_rounded,
            size: 34,
            color: Color(0xFFA3ACBA),
          ),

          SizedBox(height: 8),

          Text(
            'Canvas masih kosong',
            style: TextStyle(
              color: Color(0xFF152C62),
              fontWeight: FontWeight.w800,
            ),
          ),

          SizedBox(height: 4),

          Text(
            'Drag atau klik komponen dari Component Library.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF7E8797), fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _CanvasComponent extends StatelessWidget {
  const _CanvasComponent({
    required super.key,
    required this.index,
    required this.component,
    required this.onRemove,
  });

  final int index;

  final UiUxBuilderComponent component;

  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),

      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),

      decoration: BoxDecoration(
        color: const Color(0xFFF6F8FC),

        borderRadius: BorderRadius.circular(12),

        border: Border.all(color: const Color(0xFFDDE3EE)),
      ),

      child: Row(
        children: [
          ReorderableDragStartListener(
            index: index,

            child: const Icon(
              Icons.drag_indicator_rounded,

              color: Color(0xFF8791A1),
            ),
          ),

          const SizedBox(width: 7),

          Expanded(child: _ComponentPreview(component: component)),

          IconButton(
            tooltip: 'Hapus',
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _ComponentPreview extends StatelessWidget {
  const _ComponentPreview({required this.component});

  final UiUxBuilderComponent component;

  @override
  Widget build(BuildContext context) {
    switch (component.type) {
      case 'logo':
        return Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: const BoxDecoration(
                color: Color(0xFF152C62),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.school,
                size: 16,
                color: Color(0xFFFFD66D),
              ),
            ),

            const SizedBox(width: 7),

            Expanded(
              child: Text(
                component.label,
                style: const TextStyle(
                  color: Color(0xFF152C62),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        );

      case 'title':
        return Text(
          component.label,
          style: const TextStyle(
            color: Color(0xFF152C62),
            fontSize: 16,
            fontWeight: FontWeight.w900,
          ),
        );

      case 'text':
        return Text(
          component.label,
          style: const TextStyle(color: Color(0xFF6C7687), fontSize: 10),
        );

      case 'email':
        return TextField(
          enabled: false,
          decoration: InputDecoration(
            labelText: component.label,
            prefixIcon: const Icon(Icons.email_outlined),
            isDense: true,
            border: const OutlineInputBorder(),
          ),
        );

      case 'password':
        return TextField(
          enabled: false,
          obscureText: true,
          decoration: InputDecoration(
            labelText: component.label,
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: const Icon(Icons.visibility_outlined),
            isDense: true,
            border: const OutlineInputBorder(),
          ),
        );

      case 'button':
        return SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: null,
            style: FilledButton.styleFrom(
              disabledBackgroundColor: const Color(0xFF152C62),
              disabledForegroundColor: const Color(0xFFFFD66D),
            ),
            child: Text(component.label),
          ),
        );

      case 'link':
        return Text(
          component.label,
          textAlign: TextAlign.right,
          style: const TextStyle(
            color: Color(0xFF315BB9),
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        );

      case 'checkbox':
        return Row(
          children: [
            const Icon(Icons.check_box_outline_blank, size: 17),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                component.label,
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ],
        );

      case 'divider':
        return const Divider();

      default:
        return Text(component.label);
    }
  }
}

class _SubmitPanel extends StatelessWidget {
  const _SubmitPanel({
    required this.count,
    required this.saving,
    required this.onSubmit,
  });

  final int count;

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
                  'Selesai menyusun desain?',
                  style: TextStyle(
                    color: Color(0xFF152C62),
                    fontWeight: FontWeight.w900,
                  ),
                ),

                const SizedBox(height: 3),

                Text(
                  '$count komponen sudah ditempatkan.',
                  style: const TextStyle(
                    color: Color(0xFF778195),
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

            icon: saving
                ? const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.fact_check_outlined),

            label: Text(saving ? 'Menilai' : 'Periksa Desain'),
          ),
        ],
      ),
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({
    required this.evaluation,
    required this.config,
    required this.saving,
    required this.saveFailed,
    required this.saveError,
    required this.savedXp,
    required this.onSave,
    required this.onRetry,
    required this.onFinish,
  });

  final UiUxBuilderEvaluation evaluation;

  final UiUxComponentBuilderConfig config;

  final bool saving;

  final bool saveFailed;
  final String? saveError;

  final int? savedXp;

  final VoidCallback onSave;

  final VoidCallback onRetry;

  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: evaluation.success ? 'Design Berhasil!' : 'Design Belum Tepat',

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

              _ResultStat(label: 'XP MISI', value: savedXp?.toString() ?? '—'),

              _ResultStat(
                label: 'POSISI BENAR',
                value:
                    '${evaluation.correctPositions}/${config.correctOrder.length}',
              ),
            ],
          ),

          const SizedBox(height: 16),

          if (saving)
            const Text('Menyimpan progres...')
          else if (saveFailed) ...[
            Text(
              saveError ?? 'Progres dan XP belum tersimpan. Coba simpan ulang.',
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: onSave,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Simpan ulang'),
            ),
          ] else
            const Text('Progres tersimpan.'),

          if (evaluation.missingComponents.isNotEmpty) ...[
            const SizedBox(height: 18),

            _FeedbackBox(
              title: 'Komponen yang belum ada',

              values: evaluation.missingComponents
                  .map((id) => config.componentById(id)?.label ?? id)
                  .toList(),
            ),
          ],

          const SizedBox(height: 20),

          Wrap(
            spacing: 10,
            runSpacing: 10,

            children: [
              OutlinedButton.icon(
                onPressed: saving ? null : onRetry,

                icon: const Icon(Icons.refresh_rounded),

                label: const Text('Coba Lagi'),
              ),

              FilledButton.icon(
                onPressed: saving || saveFailed ? null : onFinish,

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
              fontWeight: FontWeight.w900,
              fontSize: 16,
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
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Container(
                width: 40,
                height: 40,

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
