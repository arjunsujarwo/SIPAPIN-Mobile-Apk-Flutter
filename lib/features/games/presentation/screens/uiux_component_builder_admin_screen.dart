import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';

import '../widgets/uiux_admin_form_widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/uiux_game_repository.dart';
import '../../domain/uiux_component_builder_models.dart';
import '../../domain/uiux_game_models.dart';

class UiUxComponentBuilderAdminScreen extends StatefulWidget {
  const UiUxComponentBuilderAdminScreen({super.key, this.repository});

  final UiUxGameRepository? repository;

  @override
  State<UiUxComponentBuilderAdminScreen> createState() =>
      _UiUxComponentBuilderAdminScreenState();
}

class _UiUxComponentBuilderAdminScreenState
    extends State<UiUxComponentBuilderAdminScreen> {
  late final _repository = widget.repository ?? UiUxGameRepository();

  late Future<List<UiUxMission>> _future = _load();

  Future<List<UiUxMission>> _load() async {
    final missions = await _repository.getAdminMissions();

    return missions
        .where((mission) => mission.gameType == 'component_builder')
        .toList()
      ..sort((a, b) => a.curriculumOrder.compareTo(b.curriculumOrder));
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _edit([UiUxMission? mission]) async {
    try {
      final suggestedOrder =
          mission?.curriculumOrder ?? await _repository.nextCurriculumOrder();

      if (!mounted) {
        return;
      }

      if (mission != null) {
        UiUxComponentBuilderConfig.fromMap(mission.configuration);
      }

      final result = await showDialog<UiUxMission>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _ComponentBuilderEditor(
          initial: mission,
          suggestedOrder: suggestedOrder < 6 ? 6 : suggestedOrder,
        ),
      );

      if (!mounted || result == null) {
        return;
      }

      await _repository.saveMission(result, creating: mission == null);

      if (!mounted) {
        return;
      }

      _refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mission == null
                ? 'Mission Component Builder berhasil dibuat.'
                : 'Mission berhasil diperbarui.',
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

      if (!mounted) {
        return;
      }

      _refresh();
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

      appBar: AppBar(title: const Text('Design Builder Admin')),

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
              child: Text('Belum ada mission Component Builder.'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(18),
            itemCount: missions.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final mission = missions[index];

              final components = mission.configuration['components'];
              final componentCount = components is List ? components.length : 0;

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
                    '$componentCount komponen'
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

class _ComponentBuilderEditor extends StatefulWidget {
  const _ComponentBuilderEditor({
    required this.initial,
    required this.suggestedOrder,
  });

  final UiUxMission? initial;
  final int suggestedOrder;

  @override
  State<_ComponentBuilderEditor> createState() =>
      _ComponentBuilderEditorState();
}

class _ComponentBuilderEditorState extends State<_ComponentBuilderEditor> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _title;

  late final TextEditingController _description;

  late final TextEditingController _objective;

  late final TextEditingController _instruction;

  late final TextEditingController _screenTitle;

  late final TextEditingController _order;

  late final TextEditingController _xp;

  late final TextEditingController _components;

  late final TextEditingController _correctOrder;

  String _difficulty = 'intermediate';

  bool _published = false;

  @override
  void initState() {
    super.initState();

    final mission = widget.initial;

    final config = mission == null
        ? null
        : UiUxComponentBuilderConfig.fromMap(mission.configuration);

    _title = TextEditingController(text: mission?.title ?? '');

    _description = TextEditingController(text: mission?.description ?? '');

    _objective = TextEditingController(text: mission?.objective ?? '');

    _instruction = TextEditingController(text: config?.instruction ?? '');

    _screenTitle = TextEditingController(
      text: config?.screenTitle ?? 'Preview',
    );

    _order = TextEditingController(
      text: '${mission?.curriculumOrder ?? widget.suggestedOrder}',
    );

    _xp = TextEditingController(text: '${mission?.xpReward ?? 40}');

    _components = TextEditingController(
      text: config == null
          ? ''
          : config.components
                .map(
                  (item) =>
                      '${item.id}|'
                      '${item.label}|'
                      '${item.type}|'
                      '${item.required ? 'true' : 'false'}',
                )
                .join('\n'),
    );

    _correctOrder = TextEditingController(
      text: config == null ? '' : config.correctOrder.join('\n'),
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
    _order.dispose();
    _xp.dispose();
    _components.dispose();
    _correctOrder.dispose();

    super.dispose();
  }

  List<UiUxBuilderComponent> _parseComponents() {
    final result = <UiUxBuilderComponent>[];

    for (final line in _components.text.split('\n')) {
      final clean = line.trim();

      if (clean.isEmpty) {
        continue;
      }

      final parts = clean.split('|');

      if (parts.length != 4) {
        throw const FormatException(
          'Format component harus ID|Label|Type|Required',
        );
      }

      final requiredValue = parts[3].trim().toLowerCase();

      if (requiredValue != 'true' && requiredValue != 'false') {
        throw FormatException('Required harus true atau false: ${parts[0]}');
      }

      result.add(
        UiUxBuilderComponent(
          id: parts[0].trim(),
          label: parts[1].trim(),
          type: parts[2].trim(),
          required: requiredValue == 'true',
        ),
      );
    }

    return result;
  }

  List<String> _parseOrder() {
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
      final level = int.tryParse(_order.text.trim());

      if (level == null || level < 6 || level > 10) {
        throw const FormatException('Design Builder harus Level 6 sampai 10.');
      }

      final xp = int.tryParse(_xp.text.trim());

      if (xp == null || xp < 0 || xp > 1000) {
        throw const FormatException('XP harus 0 sampai 1000.');
      }

      final components = _parseComponents();

      final correctOrder = _parseOrder();

      final config = UiUxComponentBuilderConfig(
        instruction: _instruction.text.trim(),
        screenTitle: _screenTitle.text.trim(),
        components: components,
        correctOrder: correctOrder,
      );

      final configError = config.validationError;

      if (configError != null) {
        throw FormatException(configError);
      }

      final mission = UiUxMission(
        id: widget.initial?.id ?? '',

        gameType: 'component_builder',

        configuration: config.toMap(),

        title: _title.text.trim(),

        description: _description.text.trim(),

        objective: _objective.text.trim(),

        difficulty: _difficulty,

        curriculumOrder: level,

        xpReward: xp,

        //
        // Tidak digunakan oleh
        // Component Builder.
        //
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
            ? 'Tambah Design Builder'
            : 'Edit Design Builder',
      ),

      content: SizedBox(
        width: 760,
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

                _field(_screenTitle, 'Judul pratinjau'),

                Row(
                  children: [
                    Expanded(child: _field(_order, 'Level', number: true)),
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
                    if (value != null) {
                      setState(() {
                        _difficulty = value;
                      });
                    }
                  },
                ),

                const SizedBox(height: 24),

                _section('Daftar komponen'),

                UiUxStructuredRows(
                  controller: _components,
                  title: 'komponen',
                  labels: const ['ID', 'Nama komponen', 'Jenis', 'Wajib'],
                  choices: const {
                    2: [
                      'logo',
                      'title',
                      'text',
                      'email',
                      'password',
                      'button',
                      'link',
                      'checkbox',
                      'image',
                      'divider',
                    ],
                    3: ['true', 'false'],
                  },
                ),
                const SizedBox(height: 24),
                _section('Urutan Jawaban'),

                UiUxOrderEditor(controller: _correctOrder, source: _components),

                const SizedBox(height: 10),

                UiUxMissionSummary(
                  title: _title,
                  instruction: _instruction,
                  items: _components,
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _published,
                  onChanged: (value) => setState(() {
                    _published = value;
                  }),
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
