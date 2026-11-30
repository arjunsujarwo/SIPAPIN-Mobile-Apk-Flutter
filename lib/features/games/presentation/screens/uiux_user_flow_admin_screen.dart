import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';

import '../widgets/uiux_admin_form_widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/uiux_game_repository.dart';
import '../../domain/uiux_game_models.dart';
import '../../domain/uiux_user_flow_models.dart';

class UiUxUserFlowAdminScreen extends StatefulWidget {
  const UiUxUserFlowAdminScreen({super.key});

  @override
  State<UiUxUserFlowAdminScreen> createState() =>
      _UiUxUserFlowAdminScreenState();
}

class _UiUxUserFlowAdminScreenState extends State<UiUxUserFlowAdminScreen> {
  final _repository = UiUxGameRepository();

  late Future<List<UiUxMission>> _future = _load();

  Future<List<UiUxMission>> _load() async {
    final missions = await _repository.getAdminMissions();

    return missions
        .where((mission) => mission.gameType == 'user_flow_builder')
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
      builder: (_) => _UserFlowEditor(
        initial: mission,
        suggestedOrder: suggestedOrder < 16 ? 16 : suggestedOrder,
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
                ? 'User Flow mission berhasil dibuat.'
                : 'User Flow mission berhasil diperbarui.',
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
    final confirmed = await showDialog<bool>(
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
      appBar: AppBar(title: const Text('UX Master Admin')),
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
            return const Center(child: Text('Belum ada User Flow mission.'));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(18),
            itemCount: missions.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final mission = missions[index];

              final config = UiUxUserFlowConfig.fromMap(mission.configuration);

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
                    '${config.nodes.length} node'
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

class _UserFlowEditor extends StatefulWidget {
  const _UserFlowEditor({required this.initial, required this.suggestedOrder});

  final UiUxMission? initial;
  final int suggestedOrder;

  @override
  State<_UserFlowEditor> createState() => _UserFlowEditorState();
}

class _UserFlowEditorState extends State<_UserFlowEditor> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _title;
  late final TextEditingController _description;
  late final TextEditingController _objective;
  late final TextEditingController _instruction;
  late final TextEditingController _scenario;
  late final TextEditingController _level;
  late final TextEditingController _xp;
  late final TextEditingController _nodes;
  late final TextEditingController _correctOrder;

  String _difficulty = 'advanced';
  bool _published = false;

  @override
  void initState() {
    super.initState();

    final mission = widget.initial;

    final config = mission == null
        ? null
        : UiUxUserFlowConfig.fromMap(mission.configuration);

    _title = TextEditingController(text: mission?.title ?? '');

    _description = TextEditingController(text: mission?.description ?? '');

    _objective = TextEditingController(text: mission?.objective ?? '');

    _instruction = TextEditingController(text: config?.instruction ?? '');

    _scenario = TextEditingController(text: config?.scenario ?? '');

    _level = TextEditingController(
      text: '${mission?.curriculumOrder ?? widget.suggestedOrder}',
    );

    _xp = TextEditingController(text: '${mission?.xpReward ?? 70}');

    _nodes = TextEditingController(
      text: config == null
          ? ''
          : config.nodes
                .map(
                  (node) =>
                      '${node.id}|'
                      '${node.label}|'
                      '${node.type}|'
                      '${node.required}',
                )
                .join('\n'),
    );

    _correctOrder = TextEditingController(
      text: config == null ? '' : config.correctOrder.join('\n'),
    );

    _difficulty = mission?.difficulty ?? 'advanced';

    _published = mission?.published ?? false;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _objective.dispose();
    _instruction.dispose();
    _scenario.dispose();
    _level.dispose();
    _xp.dispose();
    _nodes.dispose();
    _correctOrder.dispose();

    super.dispose();
  }

  List<UiUxFlowNode> _parseNodes() {
    final result = <UiUxFlowNode>[];

    for (final line in _nodes.text.split('\n')) {
      final clean = line.trim();

      if (clean.isEmpty) {
        continue;
      }

      final parts = clean.split('|');

      if (parts.length != 4) {
        throw const FormatException('Format node harus ID|Label|Type|Required');
      }

      final requiredText = parts[3].trim().toLowerCase();

      if (!const {'true', 'false'}.contains(requiredText)) {
        throw FormatException(
          'Required harus true atau false pada ${parts[0]}',
        );
      }

      result.add(
        UiUxFlowNode(
          id: parts[0].trim(),
          label: parts[1].trim(),
          type: parts[2].trim(),
          required: requiredText == 'true',
        ),
      );
    }

    return result;
  }

  List<String> _parseCorrectOrder() {
    return _correctOrder.text
        .split(RegExp(r'[\n,]'))
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    try {
      final level = int.tryParse(_level.text.trim());

      if (level == null || level < 16 || level > 18) {
        throw const FormatException(
          'User Flow Builder harus Level 16 sampai 18.',
        );
      }

      final xp = int.tryParse(_xp.text.trim());

      if (xp == null || xp < 0 || xp > 1000) {
        throw const FormatException('XP harus 0 sampai 1000.');
      }

      final config = UiUxUserFlowConfig(
        instruction: _instruction.text.trim(),
        scenario: _scenario.text.trim(),
        nodes: _parseNodes(),
        correctOrder: _parseCorrectOrder(),
      );

      final configError = config.validationError;

      if (configError != null) {
        throw FormatException(configError);
      }

      final mission = UiUxMission(
        id: widget.initial?.id ?? '',
        gameType: 'user_flow_builder',
        configuration: {
          'schema_version': 5,
          'instruction': config.instruction,
          'scenario': config.scenario,
          'nodes': [for (final node in config.nodes) node.toMap()],
          'correct_order': config.correctOrder,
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
        widget.initial == null ? 'Tambah User Flow' : 'Edit User Flow',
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

                const SizedBox(height: 24),

                _section('Langkah alur pengguna'),

                UiUxStructuredRows(
                  controller: _nodes,
                  title: 'langkah',
                  labels: const ['ID', 'Nama langkah', 'Jenis', 'Wajib'],
                  choices: const {
                    2: [
                      'start',
                      'screen',
                      'process',
                      'decision',
                      'payment',
                      'success',
                      'error',
                    ],
                    3: ['true', 'false'],
                  },
                ),
                const SizedBox(height: 24),
                _section('Urutan alur yang benar'),

                UiUxOrderEditor(controller: _correctOrder, source: _nodes),

                const SizedBox(height: 8),

                UiUxMissionSummary(
                  title: _title,
                  instruction: _instruction,
                  items: _nodes,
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
