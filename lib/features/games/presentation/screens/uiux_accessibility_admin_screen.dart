import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';

import '../widgets/uiux_admin_form_widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/uiux_game_repository.dart';
import '../../domain/uiux_accessibility_models.dart';
import '../../domain/uiux_game_models.dart';

class UiUxAccessibilityAdminScreen extends StatefulWidget {
  const UiUxAccessibilityAdminScreen({this.repository, super.key});

  final UiUxGameRepository? repository;

  @override
  State<UiUxAccessibilityAdminScreen> createState() =>
      _UiUxAccessibilityAdminScreenState();
}

class _UiUxAccessibilityAdminScreenState
    extends State<UiUxAccessibilityAdminScreen> {
  late final _repository = widget.repository ?? UiUxGameRepository();

  late Future<List<UiUxMission>> _future = _load();

  Future<List<UiUxMission>> _load() async {
    final missions = await _repository.getAdminMissions();

    return missions
        .where((mission) => mission.gameType == 'accessibility_audit')
        .toList()
      ..sort((a, b) => a.curriculumOrder.compareTo(b.curriculumOrder));
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _edit([UiUxMission? mission]) async {
    if (mission != null) {
      try {
        UiUxAccessibilityConfig.fromMap(mission.configuration);
      } on FormatException catch (error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Konfigurasi mission tidak valid: ${error.message}'),
          ),
        );
        return;
      }
    }

    final suggestedOrder =
        mission?.curriculumOrder ?? await _repository.nextCurriculumOrder();

    if (!mounted) {
      return;
    }

    final result = await showDialog<UiUxMission>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AccessibilityEditor(
        initial: mission,
        suggestedOrder: suggestedOrder < 11 ? 11 : suggestedOrder,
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
                ? 'Accessibility mission berhasil dibuat.'
                : 'Accessibility mission berhasil diperbarui.',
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
                ? 'Level tersebut sudah digunakan.'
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
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus mission?'),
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

    if (result != true) {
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
      appBar: AppBar(title: const Text('Accessibility Hero Admin')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah misi'),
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
              child: Text('Belum ada mission Accessibility.'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(18),
            itemCount: missions.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final mission = missions[index];

              UiUxAccessibilityConfig? config;
              String? configurationError;
              try {
                config = UiUxAccessibilityConfig.fromMap(mission.configuration);
                configurationError = config.validationError;
              } on FormatException catch (error) {
                configurationError = error.message;
              }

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
                    configurationError != null
                        ? 'Konfigurasi mission tidak valid: $configurationError'
                        : '${config!.tasks.length} task'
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

class _AccessibilityEditor extends StatefulWidget {
  const _AccessibilityEditor({
    required this.initial,
    required this.suggestedOrder,
  });

  final UiUxMission? initial;
  final int suggestedOrder;

  @override
  State<_AccessibilityEditor> createState() => _AccessibilityEditorState();
}

class _AccessibilityEditorState extends State<_AccessibilityEditor> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _title;

  late final TextEditingController _description;

  late final TextEditingController _objective;

  late final TextEditingController _instruction;

  late final TextEditingController _screenTitle;

  late final TextEditingController _level;

  late final TextEditingController _xp;

  late final TextEditingController _tasks;

  String _difficulty = 'intermediate';

  bool _published = false;

  @override
  void initState() {
    super.initState();

    final mission = widget.initial;

    final config = mission == null
        ? null
        : UiUxAccessibilityConfig.fromMap(mission.configuration);

    _title = TextEditingController(text: mission?.title ?? '');

    _description = TextEditingController(text: mission?.description ?? '');

    _objective = TextEditingController(text: mission?.objective ?? '');

    _instruction = TextEditingController(text: config?.instruction ?? '');

    _screenTitle = TextEditingController(
      text: config?.screenTitle ?? 'Accessibility Audit',
    );

    _level = TextEditingController(
      text: '${mission?.curriculumOrder ?? widget.suggestedOrder}',
    );

    _xp = TextEditingController(text: '${mission?.xpReward ?? 50}');

    _tasks = TextEditingController(
      text: config == null
          ? ''
          : config.tasks
                .map(
                  (task) =>
                      '${task.id}|'
                      '${task.title}|'
                      '${task.description}|'
                      '${task.type}|'
                      '${task.currentValue}|'
                      '${task.targetValue}|'
                      '${task.minValue}|'
                      '${task.maxValue}|'
                      '${task.unit}|'
                      '${task.enabled}|'
                      '${task.expectedEnabled}',
                )
                .join('\n'),
    );

    _difficulty = mission?.difficulty ?? 'intermediate';

    _published = mission?.published ?? false;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _objective.dispose();
    _instruction.dispose();
    _screenTitle.dispose();
    _level.dispose();
    _xp.dispose();
    _tasks.dispose();

    super.dispose();
  }

  List<UiUxAccessibilityTask> _parseTasks() {
    final result = <UiUxAccessibilityTask>[];

    for (final line in _tasks.text.split('\n')) {
      final clean = line.trim();

      if (clean.isEmpty) {
        continue;
      }

      final parts = clean.split('|');

      if (parts.length != 11) {
        throw const FormatException('Format task harus mempunyai 11 bagian.');
      }

      final type = parts[3].trim();

      if (type != 'slider' && type != 'toggle') {
        throw FormatException('Type harus slider atau toggle: ${parts[0]}');
      }

      final currentValue = double.tryParse(parts[4].trim());

      final targetValue = double.tryParse(parts[5].trim());

      final minValue = double.tryParse(parts[6].trim());

      final maxValue = double.tryParse(parts[7].trim());

      if (currentValue == null ||
          targetValue == null ||
          minValue == null ||
          maxValue == null) {
        throw FormatException('Nilai numeric tidak valid pada ${parts[0]}');
      }

      final enabledText = parts[9].trim().toLowerCase();

      final expectedText = parts[10].trim().toLowerCase();

      if (!const {'true', 'false'}.contains(enabledText)) {
        throw FormatException('Enabled harus true atau false pada ${parts[0]}');
      }

      if (!const {'true', 'false'}.contains(expectedText)) {
        throw FormatException(
          'Expected enabled harus true atau false pada ${parts[0]}',
        );
      }

      result.add(
        UiUxAccessibilityTask(
          id: parts[0].trim(),
          title: parts[1].trim(),
          description: parts[2].trim(),
          type: type,
          currentValue: currentValue,
          targetValue: targetValue,
          minValue: minValue,
          maxValue: maxValue,
          unit: parts[8].trim(),
          enabled: enabledText == 'true',
          expectedEnabled: expectedText == 'true',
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

      if (level == null || level < 11 || level > 15) {
        throw const FormatException(
          'Accessibility Hero harus Level 11 sampai 15.',
        );
      }

      final xp = int.tryParse(_xp.text.trim());

      if (xp == null || xp < 0 || xp > 1000) {
        throw const FormatException('XP harus 0 sampai 1000.');
      }

      final tasks = _parseTasks();

      final config = UiUxAccessibilityConfig(
        instruction: _instruction.text.trim(),
        screenTitle: _screenTitle.text.trim(),
        tasks: tasks,
      );

      final configError = config.validationError;

      if (configError != null) {
        throw FormatException(configError);
      }

      final mission = UiUxMission(
        id: widget.initial?.id ?? '',

        gameType: 'accessibility_audit',

        configuration: {
          'schema_version': 4,
          'instruction': config.instruction,
          'screen_title': config.screenTitle,
          'tasks': [for (final task in config.tasks) task.toMap()],
        },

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
        widget.initial == null
            ? 'Tambah Accessibility Mission'
            : 'Edit Accessibility Mission',
      ),

      content: SizedBox(
        width: 820,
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

                _field(_instruction, 'Instruksi permainan', lines: 3),

                _field(_screenTitle, 'Judul layar'),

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

                const SizedBox(height: 24),

                _section('Tugas aksesibilitas'),

                UiUxStructuredRows(
                  controller: _tasks,
                  title: 'tugas',
                  labels: const [
                    'ID',
                    'Judul',
                    'Deskripsi',
                    'Jenis',
                    'Nilai awal',
                    'Nilai target',
                    'Minimum',
                    'Maksimum',
                    'Satuan',
                    'Status awal',
                    'Status jawaban',
                  ],
                  choices: const {
                    3: ['slider', 'toggle'],
                    9: ['true', 'false'],
                    10: ['true', 'false'],
                  },
                ),
                const Text(
                  'Isi semua nilai angka serta status awal dan jawaban. Slider menggunakan nilai angka; toggle menggunakan status.',
                ),
                const SizedBox(height: 10),

                UiUxMissionSummary(
                  title: _title,
                  instruction: _instruction,
                  items: _tasks,
                ),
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
                    style: TextStyle(fontWeight: FontWeight.w800),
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
