import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';

import '../widgets/uiux_admin_form_widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/uiux_game_repository.dart';
import '../../domain/uiux_case_study_models.dart';
import '../../domain/uiux_game_models.dart';

class UiUxCaseStudyAdminScreen extends StatefulWidget {
  const UiUxCaseStudyAdminScreen({super.key});

  @override
  State<UiUxCaseStudyAdminScreen> createState() =>
      _UiUxCaseStudyAdminScreenState();
}

class _UiUxCaseStudyAdminScreenState extends State<UiUxCaseStudyAdminScreen> {
  final _repository = UiUxGameRepository();

  late Future<List<UiUxMission>> _future = _load();

  Future<List<UiUxMission>> _load() async {
    final missions = await _repository.getAdminMissions();

    return missions
        .where((mission) => mission.gameType == 'ux_case_study')
        .toList()
      ..sort((a, b) => a.curriculumOrder.compareTo(b.curriculumOrder));
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _edit([UiUxMission? mission]) async {
    final suggestedOrder =
        mission?.curriculumOrder ?? await _repository.nextCurriculumOrder();

    if (!mounted) {
      return;
    }

    final result = await showDialog<UiUxMission>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CaseStudyEditor(
        initial: mission,
        suggestedOrder: suggestedOrder < 19 ? 19 : suggestedOrder,
      ),
    );

    if (result == null) {
      return;
    }

    try {
      await _repository.saveMission(result, creating: mission == null);

      if (!mounted) {
        return;
      }

      _refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mission == null
                ? 'UX Case Study berhasil dibuat.'
                : 'UX Case Study berhasil diperbarui.',
          ),
        ),
      );
    } on PostgrestException catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.code == '23505'
                ? 'Level 19 atau 20 sudah digunakan.'
                : userErrorMessage(error, action: 'Penyimpanan misi'),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userErrorMessage(error, action: 'Penyimpanan misi')),
        ),
      );
    }
  }

  Future<void> _delete(UiUxMission mission) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus Case Study?'),
        content: Text('"${mission.title}" akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    try {
      await _repository.deleteMission(mission.id);

      if (mounted) {
        _refresh();
      }
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userErrorMessage(error, action: 'Penghapusan misi')),
        ),
      );
    }
  }

  Future<void> _togglePublish(UiUxMission mission) async {
    try {
      await _repository.setPublished(mission.id, !mission.published);

      if (mounted) {
        _refresh();
      }
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            userErrorMessage(error, action: 'Perubahan status misi'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FC),
      appBar: AppBar(title: const Text('UX Case Study Admin')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Case Study'),
      ),
      body: FutureBuilder<List<UiUxMission>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return UiUxLoadError(error: snapshot.error!, onRetry: _refresh);
          }

          final missions = snapshot.data ?? const [];

          if (missions.isEmpty) {
            return const Center(
              child: Text('Belum ada UX Case Study Level 19–20.'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(18),
            itemCount: missions.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final mission = missions[index];

              final config = UiUxCaseStudyConfig.fromMap(mission.configuration);

              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFF152C62),
                    foregroundColor: const Color(0xFFFFD66D),
                    child: Text('${mission.curriculumOrder}'),
                  ),
                  title: Text(
                    mission.title,
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  subtitle: Text(
                    '${config.stages.length} stage'
                    ' • ${mission.xpReward} XP'
                    ' • ${mission.difficulty} ? ${mission.published ? 'Terbit' : 'Draft'}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        label: mission.published
                            ? 'Status: terbit'
                            : 'Status: draft',
                        child: Switch(
                          value: mission.published,
                          onChanged: (_) => _togglePublish(mission),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit',
                        onPressed: () => _edit(mission),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: 'Hapus',
                        onPressed: () => _delete(mission),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _CaseStudyEditor extends StatefulWidget {
  const _CaseStudyEditor({required this.initial, required this.suggestedOrder});

  final UiUxMission? initial;
  final int suggestedOrder;

  @override
  State<_CaseStudyEditor> createState() => _CaseStudyEditorState();
}

class _CaseStudyEditorState extends State<_CaseStudyEditor> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _title;

  late final TextEditingController _description;

  late final TextEditingController _objective;

  late final TextEditingController _scenario;

  late final TextEditingController _instruction;

  late final TextEditingController _level;

  late final TextEditingController _xp;

  final List<_StageDraft> _stages = [];

  String _difficulty = 'advanced';

  bool _published = false;

  @override
  void initState() {
    super.initState();

    final mission = widget.initial;

    final config = mission == null
        ? null
        : UiUxCaseStudyConfig.fromMap(mission.configuration);

    _title = TextEditingController(text: mission?.title ?? '');

    _description = TextEditingController(text: mission?.description ?? '');

    _objective = TextEditingController(text: mission?.objective ?? '');

    _scenario = TextEditingController(text: config?.scenario ?? '');

    _instruction = TextEditingController(text: config?.instruction ?? '');

    _level = TextEditingController(
      text: '${mission?.curriculumOrder ?? widget.suggestedOrder}',
    );

    _xp = TextEditingController(text: '${mission?.xpReward ?? 110}');

    _difficulty = mission?.difficulty ?? 'advanced';

    _published = mission?.published ?? false;

    if (config != null) {
      for (final stage in config.stages) {
        _stages.add(_StageDraft.fromStage(stage));
      }
    }

    if (_stages.isEmpty) {
      _stages.add(_StageDraft.empty());
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _objective.dispose();
    _scenario.dispose();
    _instruction.dispose();
    _level.dispose();
    _xp.dispose();

    for (final stage in _stages) {
      stage.dispose();
    }

    super.dispose();
  }

  void _addStage() {
    setState(() {
      _stages.add(_StageDraft.empty());
    });
  }

  void _removeStage(int index) {
    if (_stages.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Minimal satu stage diperlukan.')),
      );

      return;
    }

    final stage = _stages.removeAt(index);

    stage.dispose();

    setState(() {});
  }

  List<UiUxCaseStage> _buildStages() {
    final result = <UiUxCaseStage>[];

    final stageIds = <String>{};

    for (var index = 0; index < _stages.length; index++) {
      final draft = _stages[index];

      final id = draft.id.text.trim();

      final title = draft.title.text.trim();

      final description = draft.description.text.trim();

      if (id.isEmpty) {
        throw FormatException('Stage ${index + 1}: ID wajib diisi.');
      }

      if (!stageIds.add(id)) {
        throw FormatException('Stage ID "$id" duplikat.');
      }

      if (title.isEmpty) {
        throw FormatException('Stage ${index + 1}: Judul wajib diisi.');
      }

      if (description.isEmpty) {
        throw FormatException('Stage ${index + 1}: Deskripsi wajib diisi.');
      }

      if (!const {'selection', 'order'}.contains(draft.type)) {
        throw FormatException('Stage ${index + 1}: Type tidak valid.');
      }

      final options = <UiUxCaseOption>[];

      final optionIds = <String>{};

      for (final line in draft.options.text.split('\n')) {
        final clean = line.trim();

        if (clean.isEmpty) {
          continue;
        }

        final parts = clean.split('|');

        if (parts.length != 2) {
          throw FormatException(
            'Stage ${index + 1}: '
            'Format option harus ID|Label.',
          );
        }

        final optionId = parts[0].trim();

        final optionLabel = parts[1].trim();

        if (optionId.isEmpty || optionLabel.isEmpty) {
          throw FormatException(
            'Stage ${index + 1}: '
            'ID dan label option wajib diisi.',
          );
        }

        if (!optionIds.add(optionId)) {
          throw FormatException(
            'Stage ${index + 1}: '
            'Option ID "$optionId" duplikat.',
          );
        }

        options.add(UiUxCaseOption(id: optionId, label: optionLabel));
      }

      if (options.isEmpty) {
        throw FormatException(
          'Stage ${index + 1}: '
          'Minimal satu option diperlukan.',
        );
      }

      final correctAnswers = draft.correctAnswers.text
          .split(RegExp(r'[\n,]'))
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList();

      if (correctAnswers.isEmpty) {
        throw FormatException(
          'Stage ${index + 1}: '
          'Correct answer wajib diisi.',
        );
      }

      for (final answer in correctAnswers) {
        if (!optionIds.contains(answer)) {
          throw FormatException(
            'Stage ${index + 1}: '
            'Correct answer "$answer" '
            'tidak ditemukan di options.',
          );
        }
      }

      result.add(
        UiUxCaseStage(
          id: id,
          title: title,
          description: description,
          type: draft.type,
          options: options,
          correctAnswers: correctAnswers,
        ),
      );
    }

    return result;
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    try {
      final level = int.tryParse(_level.text.trim());

      if (level == null || level < 19 || level > 20) {
        throw const FormatException(
          'UX Case Study hanya untuk Level 19 dan 20.',
        );
      }

      final xp = int.tryParse(_xp.text.trim());

      if (xp == null || xp < 0 || xp > 1000) {
        throw const FormatException('XP harus antara 0 sampai 1000.');
      }

      final stages = _buildStages();

      final config = UiUxCaseStudyConfig(
        scenario: _scenario.text.trim(),
        instruction: _instruction.text.trim(),
        stages: stages,
      );

      final configError = config.validationError;

      if (configError != null) {
        throw FormatException(configError);
      }

      final configuration = {
        'schema_version': 6,
        'scenario': config.scenario,
        'instruction': config.instruction,
        'stages': [
          for (final stage in config.stages)
            {
              'id': stage.id,
              'title': stage.title,
              'description': stage.description,
              'type': stage.type,
              'options': [for (final option in stage.options) option.toMap()],
              'correct_answers': stage.correctAnswers,
            },
        ],
      };

      final mission = UiUxMission(
        id: widget.initial?.id ?? '',
        gameType: 'ux_case_study',
        configuration: configuration,
        title: _title.text.trim(),
        description: _description.text.trim(),
        objective: _objective.text.trim(),
        difficulty: _difficulty,
        curriculumOrder: level,
        xpReward: xp,
        scenario: '',
        preview: const UiUxPreview(
          title: '',
          subtitle: '',
          primaryCta: '',
          emailLabel: '',
          passwordLabel: '',
          showForgotPassword: false,
          showPasswordToggle: false,
          showRememberMe: false,
          helperText: '',
        ),
        issues: const [],
        distractors: const [],
        priorityOrder: const [],
        published: _published,
      );

      final error = mission.validationError;

      if (error != null) {
        throw FormatException(error);
      }

      Navigator.pop(context, mission);
    } catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is FormatException
                ? '${error.message} Periksa isian dan coba lagi.'
                : userErrorMessage(error, action: 'Memeriksa misi'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.initial == null ? 'Tambah UX Case Study' : 'Edit UX Case Study',
      ),
      content: SizedBox(
        width: 900,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _section('Informasi misi'),

                _field(_title, 'Judul'),

                _field(_description, 'Deskripsi', lines: 2),

                _field(_objective, 'Tujuan', lines: 2),

                _field(_scenario, 'Skenario', lines: 3),

                _field(_instruction, 'Instruksi', lines: 3),

                Row(
                  children: [
                    Expanded(child: _field(_level, 'Level', number: true)),
                    const SizedBox(width: 10),
                    Expanded(child: _field(_xp, 'XP', number: true)),
                  ],
                ),

                const SizedBox(height: 6),

                DropdownButtonFormField<String>(
                  initialValue: _difficulty,
                  decoration: const InputDecoration(
                    labelText: 'Tingkat kesulitan',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'beginner', child: Text('Pemula')),
                    DropdownMenuItem(
                      value: 'intermediate',
                      child: Text('Menengah'),
                    ),
                    DropdownMenuItem(
                      value: 'advanced',
                      child: Text('Lanjutan'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value == null) {
                      return;
                    }

                    setState(() {
                      _difficulty = value;
                    });
                  },
                ),

                const SizedBox(height: 26),

                Row(
                  children: [
                    Expanded(child: _section('Tahapan studi kasus')),
                    OutlinedButton.icon(
                      onPressed: _addStage,
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah Stage'),
                    ),
                  ],
                ),

                const SizedBox(height: 6),

                for (var index = 0; index < _stages.length; index++) ...[
                  _StageEditorCard(
                    number: index + 1,
                    draft: _stages[index],
                    onRemove: () => _removeStage(index),
                  ),

                  const SizedBox(height: 14),
                ],

                UiUxMissionSummary(title: _title, instruction: _instruction),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _published,
                  onChanged: (value) {
                    setState(() {
                      _published = value;
                    });
                  },
                  title: const Text(
                    'Terbitkan misi',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.save),
          label: const Text('Simpan'),
        ),
      ],
    );
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int lines = 1,
    bool number = false,
    String? hint,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextFormField(
        controller: controller,
        maxLines: lines,
        keyboardType: number ? TextInputType.number : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          alignLabelWithHint: lines > 1,
          border: const OutlineInputBorder(),
        ),
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return '$label wajib diisi.';
          }

          return null;
        },
      ),
    );
  }
}

class _StageEditorCard extends StatefulWidget {
  const _StageEditorCard({
    required this.number,
    required this.draft,
    required this.onRemove,
  });

  final int number;

  final _StageDraft draft;

  final VoidCallback onRemove;

  @override
  State<_StageEditorCard> createState() => _StageEditorCardState();
}

class _StageEditorCardState extends State<_StageEditorCard> {
  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDCE3EE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: const Color(0xFF152C62),
                foregroundColor: const Color(0xFFFFD66D),
                child: Text('${widget.number}'),
              ),

              const SizedBox(width: 10),

              const Expanded(
                child: Text(
                  'Stage',
                  style: TextStyle(
                    color: Color(0xFF152C62),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),

              IconButton(
                tooltip: 'Hapus Stage',
                onPressed: widget.onRemove,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),

          const SizedBox(height: 12),

          TextFormField(
            controller: draft.id,
            decoration: const InputDecoration(
              labelText: 'Stage ID',
              border: OutlineInputBorder(),
              hintText: 'usability',
            ),
          ),

          const SizedBox(height: 10),

          TextFormField(
            controller: draft.title,
            decoration: const InputDecoration(
              labelText: 'Stage Title',
              border: OutlineInputBorder(),
              hintText: 'Usability Audit',
            ),
          ),

          const SizedBox(height: 10),

          TextFormField(
            controller: draft.description,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Description',
              border: OutlineInputBorder(),
            ),
          ),

          const SizedBox(height: 10),

          DropdownButtonFormField<String>(
            initialValue: draft.type,
            decoration: const InputDecoration(
              labelText: 'Stage Type',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'selection', child: Text('Selection')),
              DropdownMenuItem(value: 'order', child: Text('Order')),
            ],
            onChanged: (value) {
              if (value == null) {
                return;
              }

              setState(() {
                draft.type = value;
              });
            },
          ),

          const SizedBox(height: 16),

          const Text(
            'Options',
            style: TextStyle(
              color: Color(0xFF152C62),
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 4),

          const Text(
            'Format: ID|Label',
            style: TextStyle(fontSize: 9, color: Color(0xFF778195)),
          ),

          const SizedBox(height: 7),

          TextFormField(
            controller: draft.options,
            maxLines: 8,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText:
                  'contrast|Tingkatkan Contrast\n'
                  'semantic|Tambahkan Semantic Label',
            ),
          ),

          const SizedBox(height: 14),

          const Text(
            'Correct Answers',
            style: TextStyle(
              color: Color(0xFF152C62),
              fontWeight: FontWeight.w900,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            draft.type == 'order'
                ? 'Satu ID per baris sesuai urutan yang benar.'
                : 'Satu ID per baris untuk semua jawaban yang benar.',
            style: const TextStyle(fontSize: 9, color: Color(0xFF778195)),
          ),

          const SizedBox(height: 7),

          TextFormField(
            controller: draft.correctAnswers,
            maxLines: 6,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'contrast\nsemantic',
            ),
          ),
        ],
      ),
    );
  }
}

class _StageDraft {
  _StageDraft({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.options,
    required this.correctAnswers,
  });

  final TextEditingController id;
  final TextEditingController title;
  final TextEditingController description;

  String type;

  final TextEditingController options;
  final TextEditingController correctAnswers;

  factory _StageDraft.empty() {
    return _StageDraft(
      id: TextEditingController(),
      title: TextEditingController(),
      description: TextEditingController(),
      type: 'selection',
      options: TextEditingController(),
      correctAnswers: TextEditingController(),
    );
  }

  factory _StageDraft.fromStage(UiUxCaseStage stage) {
    return _StageDraft(
      id: TextEditingController(text: stage.id),
      title: TextEditingController(text: stage.title),
      description: TextEditingController(text: stage.description),
      type: stage.type,
      options: TextEditingController(
        text: stage.options
            .map((option) => '${option.id}|${option.label}')
            .join('\n'),
      ),
      correctAnswers: TextEditingController(
        text: stage.correctAnswers.join('\n'),
      ),
    );
  }

  void dispose() {
    id.dispose();
    title.dispose();
    description.dispose();
    options.dispose();
    correctAnswers.dispose();
  }
}
