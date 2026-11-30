import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../widgets/arena_branding.dart';
import '../widgets/database_dataset_editor.dart';
import '../widgets/database_expected_result_editor.dart';
import '../widgets/database_sql_settings_editor.dart';

const _ink = StudentPalette.navy;
const _teal = StudentPalette.blue;
const _background = Color(0xFFF3F6FC);
const _border = Color(0xFFE0E7F5);
const _muted = Color(0xFF66718A);
const _success = Color(0xFF14835D);

class DatabaseAdminMission {
  const DatabaseAdminMission({
    required this.id,
    required this.title,
    required this.description,
    required this.objective,
    required this.difficulty,
    required this.curriculumOrder,
    required this.xpReward,
    required this.configuration,
    required this.published,
  });

  final String id;
  final String title;
  final String description;
  final String objective;
  final String difficulty;
  final int curriculumOrder;
  final int xpReward;
  final Map<String, dynamic> configuration;
  final bool published;

  factory DatabaseAdminMission.fromMap(Map<String, dynamic> map) {
    return DatabaseAdminMission(
      id: map['id'].toString(),
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      objective: map['objective']?.toString() ?? '',
      difficulty: map['difficulty']?.toString() ?? 'beginner',
      curriculumOrder: (map['curriculum_order'] as num?)?.toInt() ?? 1,
      xpReward: (map['xp_reward'] as num?)?.toInt() ?? 20,
      configuration: map['configuration'] is Map
          ? Map<String, dynamic>.from(map['configuration'] as Map)
          : <String, dynamic>{},
      published: map['is_published'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'category': 'database',
      'game_type': 'sql_query',
      'title': title.trim(),
      'description': description.trim(),
      'objective': objective.trim(),
      'difficulty': difficulty,
      'curriculum_order': curriculumOrder,
      'xp_reward': xpReward,
      'configuration': configuration,
      'is_published': published,
    };
  }
}

class DatabaseMissionAdminScreen extends StatefulWidget {
  const DatabaseMissionAdminScreen({super.key});

  @override
  State<DatabaseMissionAdminScreen> createState() =>
      _DatabaseMissionAdminScreenState();
}

class _DatabaseMissionAdminScreenState
    extends State<DatabaseMissionAdminScreen> {
  final Map<String, DatabaseAdminMission> _failedDrafts = {};
  SupabaseClient get _client => Supabase.instance.client;

  late Future<List<DatabaseAdminMission>> _future = _loadMissions();

  Future<List<DatabaseAdminMission>> _loadMissions() async {
    final rows = await _client
        .from('arena_game_missions')
        .select()
        .eq('category', 'database')
        .eq('game_type', 'sql_query')
        .order('curriculum_order')
        .order('created_at');

    return [
      for (final row in rows)
        DatabaseAdminMission.fromMap(Map<String, dynamic>.from(row)),
    ];
  }

  void _refresh() {
    if (!mounted) return;

    setState(() {
      _future = _loadMissions();
    });
  }

  Future<void> _edit([DatabaseAdminMission? mission]) async {
    final draftKey = mission?.id ?? '';
    final draft = _failedDrafts[draftKey];
    var suggestedOrder = draft?.curriculumOrder ?? 1;

    // Kalau membuat mission baru,
    // cari curriculum_order terbesar lalu +1.
    if (mission == null && draft == null) {
      try {
        final rows = await _client
            .from('arena_game_missions')
            .select('curriculum_order')
            .eq('category', 'database')
            .order('curriculum_order', ascending: false)
            .limit(1);

        if (rows.isNotEmpty) {
          final lastOrder =
              (rows.first['curriculum_order'] as num?)?.toInt() ?? 0;

          suggestedOrder = lastOrder + 1;
        }
      } catch (error) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(userErrorMessage(error, action: 'Menyiapkan misi')),
          ),
        );

        return;
      }
    }

    if (!mounted) return;

    final result = await showDialog<DatabaseAdminMission>(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return _DatabaseMissionEditor(
          initial: draft ?? mission,
          creating: mission == null,
          suggestedOrder: suggestedOrder,
        );
      },
    );

    if (result == null) {
      return;
    }

    if (!_failedDrafts.containsKey(draftKey) && _failedDrafts.length >= 8) {
      _failedDrafts.remove(_failedDrafts.keys.first);
    }
    _failedDrafts[draftKey] = result;

    try {
      if (mission == null) {
        await _client
            .from('arena_game_missions')
            .insert(result.toMap())
            .select('id')
            .single();
      } else {
        await _client
            .from('arena_game_missions')
            .update({
              ...result.toMap(),
              'updated_at': DateTime.now().toUtc().toIso8601String(),
            })
            .eq('id', mission.id)
            .select('id')
            .single();
      }

      if (!mounted) return;

      _failedDrafts.remove(draftKey);
      _refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mission == null
                ? 'Mission Database berhasil dibuat.'
                : 'Mission Database berhasil diperbarui.',
          ),
        ),
      );
    } on PostgrestException catch (error) {
      if (!mounted) return;

      if (error.code == '23505') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Urutan mission sudah digunakan. Gunakan nomor urutan lain.',
            ),
          ),
        );

        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userErrorMessage(error, action: 'Menyimpan misi')),
          action: SnackBarAction(
            label: 'Coba lagi',
            onPressed: () => _edit(mission),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userErrorMessage(error, action: 'Menyimpan misi')),
          action: SnackBarAction(
            label: 'Coba lagi',
            onPressed: () => _edit(mission),
          ),
        ),
      );
    }
  }

  Future<void> _delete(DatabaseAdminMission mission) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Hapus mission?'),
          content: Text('Mission "${mission.title}" akan dihapus.'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700,
              ),
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) {
      return;
    }

    try {
      await _client
          .from('arena_game_missions')
          .delete()
          .eq('id', mission.id)
          .select('id')
          .single();

      if (!mounted) return;

      _refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mission berhasil dihapus.')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userErrorMessage(error, action: 'Menghapus misi')),
        ),
      );
    }
  }

  Future<void> _togglePublish(DatabaseAdminMission mission) async {
    try {
      await _client
          .from('arena_game_missions')
          .update({
            'is_published': !mission.published,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', mission.id)
          .select('id')
          .single();

      if (!mounted) return;

      _refresh();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            userErrorMessage(error, action: 'Mengubah status misi'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) =>
      StudentLearningTheme(child: Builder(builder: _buildAdmin));

  Widget _buildAdmin(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Database Detective',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
            ),
            Text(
              'Kelola SQL Mission',
              style: TextStyle(color: _muted, fontSize: 10),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 8),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: _border),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        onPressed: () => _edit(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Mission'),
      ),
      body: FutureBuilder<List<DatabaseAdminMission>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _ErrorView(
              error: userErrorMessage(snapshot.error!, action: 'Memuat misi'),
              onRetry: _refresh,
            );
          }

          final missions = snapshot.data ?? [];

          final published = missions.where((m) => m.published).length;

          return RefreshIndicator(
            onRefresh: () async {
              _refresh();
              await _future;
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _hero(total: missions.length, published: published),
                      const SizedBox(height: 24),
                      const Text(
                        'SQL Query Missions',
                        style: TextStyle(
                          color: _ink,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Kelola mission SQL yang digunakan pada Database Detective.',
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                      const SizedBox(height: 16),
                      if (missions.isEmpty)
                        _empty()
                      else
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final columns = constraints.maxWidth >= 900
                                ? 3
                                : constraints.maxWidth >= 600
                                ? 2
                                : 1;

                            final width =
                                (constraints.maxWidth - (columns - 1) * 14) /
                                columns;
                            return Wrap(
                              spacing: 14,
                              runSpacing: 14,
                              children: [
                                for (final mission in missions)
                                  SizedBox(
                                    width: width,
                                    child: _missionCard(mission),
                                  ),
                              ],
                            );
                          },
                        ),
                      const SizedBox(height: 90),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _hero({required int total, required int published}) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [StudentPalette.navy, StudentPalette.blue],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.storage_rounded, color: Color(0xFFFFD66D), size: 42),
              Spacer(),
              ArenaMascot(categoryId: 'database', size: 76),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Database Mission Manager',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 25,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            'Kelola mission SQL yang akan digunakan mahasiswa pada Database Detective.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _heroBadge(Icons.dataset_rounded, '$total Mission'),
              _heroBadge(Icons.public_rounded, '$published Published'),
              _heroBadge(Icons.edit_note_rounded, '${total - published} Draft'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroBadge(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 15),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _missionCard(DatabaseAdminMission mission) {
    return Container(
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
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: _teal.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.terminal_rounded, color: _teal),
              ),
              const Spacer(),
              _statusBadge(mission.published),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Mission ${mission.curriculumOrder}',
            style: const TextStyle(
              color: _teal,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            mission.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _ink,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            mission.objective.trim().isNotEmpty
                ? mission.objective
                : mission.description,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _chip(Icons.signal_cellular_alt_rounded, mission.difficulty),
              _chip(Icons.stars_rounded, '${mission.xpReward} XP'),
              _chip(
                Icons.table_chart_rounded,
                '${_tableCount(mission.configuration)} tabel',
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: _border),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () {
                    _edit(mission);
                  },
                  icon: const Icon(Icons.edit_rounded, size: 17),
                  label: const Text('Edit'),
                ),
              ),
              IconButton(
                tooltip: mission.published ? 'Jadikan Draft' : 'Publish',
                onPressed: () {
                  _togglePublish(mission);
                },
                icon: Icon(
                  mission.published
                      ? Icons.visibility_off_outlined
                      : Icons.public_rounded,
                ),
              ),
              IconButton(
                tooltip: 'Hapus',
                color: Colors.red.shade700,
                onPressed: () {
                  _delete(mission);
                },
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }

  int _tableCount(Map<String, dynamic> config) {
    final tables = config['tables'];

    return tables is List ? tables.length : 0;
  }

  Widget _statusBadge(bool published) {
    final color = published ? _success : _muted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        published ? 'Published' : 'Draft',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 9,
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: _muted),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: _muted,
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty() {
    return Container(
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          const Icon(Icons.storage_outlined, color: _muted, size: 50),
          const SizedBox(height: 12),
          const Text(
            'Belum ada Database Mission',
            style: TextStyle(
              color: _ink,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Buat mission SQL pertama.',
            style: TextStyle(color: _muted),
          ),
          const SizedBox(height: 15),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _teal),
            onPressed: () {
              _edit();
            },
            icon: const Icon(Icons.add),
            label: const Text('Tambah Mission'),
          ),
        ],
      ),
    );
  }
}

class _DatabaseMissionEditor extends StatefulWidget {
  const _DatabaseMissionEditor({
    this.initial,
    required this.suggestedOrder,
    required this.creating,
  });
  final bool creating;

  final DatabaseAdminMission? initial;
  final int suggestedOrder;

  @override
  State<_DatabaseMissionEditor> createState() => _DatabaseMissionEditorState();
}

class _DatabaseMissionEditorState extends State<_DatabaseMissionEditor> {
  final _formKey = GlobalKey<FormState>();
  late Map<String, dynamic> _configuration;
  late final TextEditingController _title;

  late final TextEditingController _description;

  late final TextEditingController _objective;

  late final TextEditingController _order;

  late final TextEditingController _xp;

  late String _difficulty;

  late bool _published;

  @override
  void initState() {
    super.initState();

    _title = TextEditingController(text: widget.initial?.title ?? '');

    _description = TextEditingController(
      text: widget.initial?.description ?? '',
    );

    _objective = TextEditingController(text: widget.initial?.objective ?? '');

    _order = TextEditingController(
      text: '${widget.initial?.curriculumOrder ?? widget.suggestedOrder}',
    );

    _xp = TextEditingController(text: '${widget.initial?.xpReward ?? 30}');

    _difficulty = widget.initial?.difficulty ?? 'beginner';

    _published = widget.initial?.published ?? false;

    _configuration = Map<String, dynamic>.from(
      widget.initial?.configuration ??
          <String, dynamic>{
            'allowed_concepts': ['SELECT'],
            'tables': [],
            'expected_result': {
              'columns': [],
              'rows': [],
              'order_matters': false,
            },
            'hints': [],
          },
    );
  }

  List<Map<String, dynamic>> get _tables {
    final raw = _configuration['tables'];

    if (raw is! List) {
      return [];
    }

    return raw
        .whereType<Map>()
        .map((table) => Map<String, dynamic>.from(table))
        .toList();
  }

  Map<String, dynamic> get _expectedResult {
    final raw = _configuration['expected_result'];

    if (raw is Map) {
      return Map<String, dynamic>.from(raw);
    }

    return <String, dynamic>{
      'columns': <String>[],
      'rows': <Map<String, dynamic>>[],
      'order_matters': false,
    };
  }

  List<String> get _allowedConcepts {
    final raw = _configuration['allowed_concepts'];

    if (raw is! List) {
      return const <String>['SELECT'];
    }

    final result = raw
        .map((item) => item.toString())
        .where((item) => item.trim().isNotEmpty)
        .toList();

    return result.isEmpty ? const <String>['SELECT'] : result;
  }

  List<String> get _hints {
    final raw = _configuration['hints'];

    if (raw is! List) {
      return const <String>[];
    }

    return raw
        .map((item) => item.toString())
        .where((item) => item.trim().isNotEmpty)
        .toList();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _objective.dispose();
    _order.dispose();
    _xp.dispose();

    super.dispose();
  }

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final order = int.parse(_order.text);

    final xp = int.parse(_xp.text);

    if (order < 1 || order > 9999) {
      _error('Urutan kurikulum harus 1–9999.');
      return;
    }

    if (xp < 0 || xp > 1000) {
      _error('XP harus antara 0–1000.');
      return;
    }

    Navigator.pop(
      context,
      DatabaseAdminMission(
        id: widget.initial?.id ?? '',
        title: _title.text.trim(),
        description: _description.text.trim(),
        objective: _objective.text.trim(),
        difficulty: _difficulty,
        curriculumOrder: order,
        xpReward: xp,

        // Untuk tahap awal jangan sentuh
        // configuration existing agar dataset
        // mission lama tidak hilang.
        configuration: _configuration,

        published: _published,
      ),
    );
  }

  void _error(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 760),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _teal.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.storage_rounded, color: _teal),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.creating
                              ? 'Buat Database Mission'
                              : 'Edit Database Mission',
                          style: const TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                          ),
                        ),
                        const Text(
                          'SQL Query Lab',
                          style: TextStyle(color: _muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: _border),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _field(
                        controller: _title,
                        label: 'Judul Mission',
                        hint: 'Contoh: Pelanggan Jakarta',
                        icon: Icons.title,
                      ),
                      _field(
                        controller: _description,
                        label: 'Deskripsi',
                        hint: 'Berikan konteks kasus...',
                        icon: Icons.description_outlined,
                        lines: 3,
                      ),
                      _field(
                        controller: _objective,
                        label: 'Objective',
                        hint: 'Contoh: Tampilkan nama pelanggan dari Jakarta.',
                        icon: Icons.flag_outlined,
                        lines: 3,
                      ),
                      const SizedBox(height: 6),

                      DatabaseDatasetEditor(
                        tables: _tables,
                        onChanged: (tables) {
                          setState(() {
                            _configuration = {
                              ..._configuration,
                              'tables': tables,
                            };
                          });
                        },
                      ),

                      const SizedBox(height: 18),
                      DatabaseExpectedResultEditor(
                        value: _expectedResult,
                        onChanged: (value) {
                          setState(() {
                            _configuration = {
                              ..._configuration,
                              'expected_result': value,
                            };
                          });
                        },
                      ),

                      const SizedBox(height: 18),
                      DatabaseSqlSettingsEditor(
                        allowedConcepts: _allowedConcepts,
                        hints: _hints,
                        onAllowedConceptsChanged: (values) {
                          setState(() {
                            _configuration = {
                              ..._configuration,
                              'allowed_concepts': values,
                            };
                          });
                        },
                        onHintsChanged: (values) {
                          setState(() {
                            _configuration = {
                              ..._configuration,
                              'hints': values,
                            };
                          });
                        },
                      ),

                      const SizedBox(height: 18),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: _field(
                              controller: _order,
                              label: 'Urutan',
                              hint: '1',
                              icon: Icons.format_list_numbered,
                              number: true,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _field(
                              controller: _xp,
                              label: 'XP',
                              hint: '30',
                              icon: Icons.stars_rounded,
                              number: true,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      DropdownButtonFormField<String>(
                        initialValue: _difficulty,
                        decoration: const InputDecoration(
                          labelText: 'Difficulty',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.signal_cellular_alt_rounded),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'beginner',
                            child: Text('Beginner'),
                          ),
                          DropdownMenuItem(
                            value: 'intermediate',
                            child: Text('Intermediate'),
                          ),
                          DropdownMenuItem(
                            value: 'advanced',
                            child: Text('Advanced'),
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
                      const SizedBox(height: 14),
                      Container(
                        decoration: BoxDecoration(
                          color: _background,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: SwitchListTile(
                          value: _published,
                          title: const Text(
                            'Published',
                            style: TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          subtitle: Text(
                            _published
                                ? 'Mission dapat dimainkan mahasiswa.'
                                : 'Mission disimpan sebagai draft.',
                          ),
                          onChanged: (value) {
                            setState(() {
                              _published = value;
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFFAF8),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: _teal.withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              color: _teal,
                              size: 19,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Dataset, expected result, allowed SQL concept, dan progressive hint sudah dapat diedit secara visual. Mission existing tetap mempertahankan configuration yang sudah ada.',
                                style: TextStyle(
                                  color: _ink,
                                  fontSize: 10,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1, color: _border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(context);
                    },
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(backgroundColor: _teal),
                    onPressed: _save,
                    icon: const Icon(Icons.save_rounded),
                    label: Text(widget.creating ? 'Buat Mission' : 'Simpan'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool number = false,
    int lines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        minLines: lines,
        maxLines: lines > 1 ? 5 : 1,
        keyboardType: number
            ? TextInputType.number
            : lines > 1
            ? TextInputType.multiline
            : TextInputType.text,
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return 'Wajib diisi.';
          }

          if (number && int.tryParse(value) == null) {
            return 'Harus berupa angka.';
          }

          return null;
        },
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error, required this.onRetry});

  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 48, color: _muted),
            const SizedBox(height: 12),
            const Text(
              'Gagal memuat Database Mission',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w900,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, fontSize: 11),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
