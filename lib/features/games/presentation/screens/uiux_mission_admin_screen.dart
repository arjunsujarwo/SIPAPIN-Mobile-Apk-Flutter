import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';

import '../widgets/uiux_admin_form_widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/uiux_game_repository.dart';
import '../../domain/uiux_game_models.dart';
import 'uiux_component_builder_admin_screen.dart';
import 'uiux_accessibility_admin_screen.dart';
import 'uiux_user_flow_admin_screen.dart';
import 'uiux_case_study_admin_screen.dart';

class UiUxMissionAdminScreen extends StatefulWidget {
  const UiUxMissionAdminScreen({super.key, this.repository});

  final UiUxGameRepository? repository;

  @override
  State<UiUxMissionAdminScreen> createState() => _UiUxMissionAdminScreenState();
}

class _UiUxMissionAdminScreenState extends State<UiUxMissionAdminScreen> {
  late final _repository = widget.repository ?? UiUxGameRepository();

  late Future<List<UiUxMission>> _future = _load();

  Future<List<UiUxMission>> _load() async =>
      (await _repository.getAdminMissions())
          .where(
            (mission) =>
                mission.gameType == 'design_review' ||
                mission.gameType == 'visual_hotspot',
          )
          .toList();

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  Future<void> _edit([UiUxMission? mission]) async {
    var order = mission?.curriculumOrder;

    try {
      order ??= await _repository.nextCurriculumOrder();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(userErrorMessage(error, action: 'Menyiapkan misi')),
          ),
        );
      }
      return;
    }

    if (!mounted) {
      return;
    }

    final result = await showDialog<UiUxMission>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _UiUxMissionEditor(initial: mission, suggestedOrder: order!),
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
                ? 'Mission UI/UX berhasil dibuat.'
                : 'Mission UI/UX berhasil diperbarui.',
          ),
        ),
      );
    } on PostgrestException catch (error) {
      if (!mounted) {
        return;
      }

      final message = error.code == '23505'
          ? 'Urutan mission sudah digunakan.'
          : userErrorMessage(error, action: 'Penyimpanan misi');

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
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
    final confirmation = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Hapus mission?'),
        content: Text('"${mission.title}" akan dihapus permanen.'),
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

    if (confirmation != true) {
      return;
    }

    try {
      await _repository.deleteMission(mission.id);

      if (!mounted) {
        return;
      }

      _refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mission berhasil dihapus.')),
      );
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

  Future<void> _publish(UiUxMission mission) async {
    try {
      await _repository.setPublished(mission.id, !mission.published);

      if (!mounted) {
        return;
      }

      _refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !mission.published
                ? 'Mission dipublikasikan.'
                : 'Mission diubah menjadi draft.',
          ),
        ),
      );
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
      appBar: AppBar(title: const Text('Kelola UI/UX Design')),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah misi'),
      ),

      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                _categoryButton(
                  context,
                  'Design Builder',
                  'Level 6?10',
                  Icons.dashboard_customize_outlined,
                  const UiUxComponentBuilderAdminScreen(),
                ),
                _categoryButton(
                  context,
                  'Aksesibilitas',
                  'Level 11?15',
                  Icons.accessibility_new_rounded,
                  const UiUxAccessibilityAdminScreen(),
                ),
                _categoryButton(
                  context,
                  'Alur pengguna',
                  'Level 16?18',
                  Icons.account_tree_rounded,
                  const UiUxUserFlowAdminScreen(),
                ),
                _categoryButton(
                  context,
                  'Studi kasus',
                  'Level 19?20',
                  Icons.workspace_premium_rounded,
                  const UiUxCaseStudyAdminScreen(),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Misi tinjauan desain - Level 1-5',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<UiUxMission>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline, size: 42),
                          const SizedBox(height: 12),
                          Text(
                            userErrorMessage(
                              snapshot.error!,
                              action: 'Memuat misi',
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: _refresh,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Coba lagi'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final missions = snapshot.data ?? const [];

                if (missions.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.design_services_outlined, size: 48),
                          SizedBox(height: 12),
                          Text(
                            'Belum ada mission UI/UX.',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Gunakan tombol Tambah Mission untuk membuat tantangan pertama.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    _refresh();
                    await _future;
                  },
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(18),
                    itemCount: missions.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final mission = missions[index];

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: const Color(0xFF9333EA),
                              foregroundColor: Colors.white,
                              child: Text('${mission.curriculumOrder}'),
                            ),
                            title: Text(
                              mission.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 5,
                                children: [
                                  _AdminBadge(
                                    icon: Icons.search,
                                    text: '${mission.issues.length} hotspot',
                                  ),
                                  _AdminBadge(
                                    icon: Icons.bolt,
                                    text: '${mission.xpReward} XP',
                                  ),
                                  _AdminBadge(
                                    icon: Icons.speed,
                                    text: mission.difficulty,
                                  ),
                                  _AdminBadge(
                                    icon: mission.published
                                        ? Icons.visibility
                                        : Icons.visibility_off,
                                    text: mission.published
                                        ? 'Terbit'
                                        : 'Draft',
                                  ),
                                ],
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Switch(
                                  value: mission.published,
                                  onChanged: (_) => _publish(mission),
                                ),
                                IconButton(
                                  tooltip: 'Edit mission',
                                  onPressed: () => _edit(mission),
                                  icon: const Icon(Icons.edit_outlined),
                                ),
                                IconButton(
                                  tooltip: 'Hapus mission',
                                  onPressed: () => _delete(mission),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _categoryButton(
    BuildContext context,
    String title,
    String levels,
    IconData icon,
    Widget destination,
  ) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: OutlinedButton.icon(
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => destination)),
      icon: Icon(icon),
      label: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title),
          Text(levels, style: const TextStyle(fontSize: 11)),
        ],
      ),
    ),
  );
}

class _AdminBadge extends StatelessWidget {
  const _AdminBadge({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _UiUxMissionEditor extends StatefulWidget {
  const _UiUxMissionEditor({
    required this.initial,
    required this.suggestedOrder,
  });

  final UiUxMission? initial;

  final int suggestedOrder;

  @override
  State<_UiUxMissionEditor> createState() => _UiUxMissionEditorState();
}

class _UiUxMissionEditorState extends State<_UiUxMissionEditor> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _title;

  late final TextEditingController _description;

  late final TextEditingController _objective;

  late final TextEditingController _scenario;

  late final TextEditingController _order;

  late final TextEditingController _xp;

  late final TextEditingController _previewTitle;

  late final TextEditingController _previewSubtitle;

  late final TextEditingController _emailLabel;

  late final TextEditingController _passwordLabel;

  late final TextEditingController _primaryCta;

  late final TextEditingController _helperText;

  late final TextEditingController _issues;

  String _difficulty = 'beginner';

  bool _published = false;

  bool _forgotPassword = false;

  bool _passwordToggle = false;

  bool _rememberMe = false;

  static const _targets = [
    'title',
    'subtitle',
    'email_field',
    'password_field',
    'forgot_password',
    'remember_me',
    'primary_cta',
    'helper_text',
  ];

  @override
  void initState() {
    super.initState();

    final mission = widget.initial;

    _title = TextEditingController(text: mission?.title ?? '');

    _description = TextEditingController(text: mission?.description ?? '');

    _objective = TextEditingController(text: mission?.objective ?? '');

    _scenario = TextEditingController(text: mission?.scenario ?? '');

    _order = TextEditingController(
      text: '${mission?.curriculumOrder ?? widget.suggestedOrder}',
    );

    _xp = TextEditingController(text: '${mission?.xpReward ?? 40}');

    _previewTitle = TextEditingController(
      text: mission?.preview.title ?? 'Masuk',
    );

    _previewSubtitle = TextEditingController(
      text: mission?.preview.subtitle ?? 'Masuk menggunakan akun mahasiswa.',
    );

    _emailLabel = TextEditingController(
      text: mission?.preview.emailLabel ?? 'Email',
    );

    _passwordLabel = TextEditingController(
      text: mission?.preview.passwordLabel ?? 'Password',
    );

    _primaryCta = TextEditingController(
      text: mission?.preview.primaryCta ?? 'Masuk',
    );

    _helperText = TextEditingController(
      text: mission?.preview.helperText ?? '',
    );

    _difficulty = mission?.difficulty ?? 'beginner';

    _published = mission?.published ?? false;

    _forgotPassword = mission?.preview.showForgotPassword ?? false;

    _passwordToggle = mission?.preview.showPasswordToggle ?? false;

    _rememberMe = mission?.preview.showRememberMe ?? false;

    _issues = TextEditingController(
      text: mission == null
          ? ''
          : mission.issues
                .map(
                  (issue) =>
                      '${issue.id}|'
                      '${issue.target}|'
                      '${issue.label}|'
                      '${issue.category}|'
                      '${issue.severity}|'
                      '${issue.explanation}',
                )
                .join('\n'),
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _objective.dispose();
    _scenario.dispose();
    _order.dispose();
    _xp.dispose();

    _previewTitle.dispose();
    _previewSubtitle.dispose();
    _emailLabel.dispose();
    _passwordLabel.dispose();
    _primaryCta.dispose();
    _helperText.dispose();

    _issues.dispose();

    super.dispose();
  }

  List<UiUxIssue> _parseIssues() {
    final result = <UiUxIssue>[];

    for (final line in _issues.text.split('\n')) {
      final clean = line.trim();

      if (clean.isEmpty) {
        continue;
      }

      final parts = clean.split('|');

      if (parts.length < 6) {
        throw const FormatException(
          'Format hotspot harus: '
          'ID|Target|Label|Kategori|Severity|Penjelasan',
        );
      }

      final id = parts[0].trim();

      final target = parts[1].trim();

      final label = parts[2].trim();

      final category = parts[3].trim();

      final severity = int.tryParse(parts[4].trim());

      final explanation = parts.sublist(5).join('|').trim();

      if (id.isEmpty) {
        throw const FormatException('ID hotspot tidak boleh kosong.');
      }

      if (!_targets.contains(target)) {
        throw FormatException('Target "$target" tidak valid.');
      }

      if (label.isEmpty) {
        throw const FormatException('Label hotspot tidak boleh kosong.');
      }

      if (category.isEmpty) {
        throw const FormatException('Kategori hotspot tidak boleh kosong.');
      }

      if (severity == null || severity < 1 || severity > 3) {
        throw FormatException('Severity "${parts[4]}" harus 1, 2, atau 3.');
      }

      if (explanation.isEmpty) {
        throw const FormatException('Penjelasan hotspot tidak boleh kosong.');
      }

      result.add(
        UiUxIssue(
          id: id,
          target: target,
          label: label,
          category: category,
          severity: severity,
          explanation: explanation,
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
      final order = int.tryParse(_order.text.trim());

      if (order == null || order < 1) {
        throw const FormatException(
          'Urutan mission harus berupa angka minimal 1.',
        );
      }

      final xp = int.tryParse(_xp.text.trim());

      if (xp == null || xp < 0 || xp > 1000) {
        throw const FormatException(
          'XP harus berupa angka antara 0 sampai 1000.',
        );
      }

      final issues = _parseIssues();

      if (issues.isEmpty) {
        throw const FormatException('Minimal satu hotspot harus dibuat.');
      }

      final priority = [...issues]
        ..sort((a, b) => b.severity.compareTo(a.severity));

      final mission = UiUxMission(
        id: widget.initial?.id ?? '',
        gameType: widget.initial?.gameType ?? 'design_review',

        configuration: widget.initial?.configuration ?? const {},
        title: _title.text.trim(),

        description: _description.text.trim(),

        objective: _objective.text.trim(),

        difficulty: _difficulty,

        curriculumOrder: order,

        xpReward: xp,

        scenario: _scenario.text.trim(),

        preview: UiUxPreview(
          title: _previewTitle.text.trim(),

          subtitle: _previewSubtitle.text.trim(),

          primaryCta: _primaryCta.text.trim(),

          emailLabel: _emailLabel.text.trim(),

          passwordLabel: _passwordLabel.text.trim(),

          showForgotPassword: _forgotPassword,

          showPasswordToggle: _passwordToggle,

          showRememberMe: _rememberMe,

          helperText: _helperText.text.trim(),
        ),

        issues: issues,

        distractors: widget.initial?.distractors ?? const [],

        priorityOrder: priority.map((item) => item.id).toList(),

        published: _published,
      );

      final error = mission.validationError;

      if (error != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error)));

        return;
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
        widget.initial == null ? 'Tambah Mission UI/UX' : 'Edit Mission UI/UX',
      ),

      content: SizedBox(
        width: 760,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionTitle('Informasi misi'),

                _field(_title, 'Judul misi'),

                _field(_description, 'Deskripsi', lines: 2),

                _field(_objective, 'Tujuan', lines: 2),

                _field(_scenario, 'Skenario', lines: 3),

                const SizedBox(height: 6),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _field(_order, 'Urutan misi', number: true),
                    ),

                    const SizedBox(width: 12),

                    Expanded(child: _field(_xp, 'XP Reward', number: true)),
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

                _sectionTitle('Mockup Login'),

                _field(_previewTitle, 'Judul Mockup'),

                _field(_previewSubtitle, 'Subtitle', required: false),

                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _field(_emailLabel, 'Label Email')),

                    const SizedBox(width: 12),

                    Expanded(child: _field(_passwordLabel, 'Label Password')),
                  ],
                ),

                _field(_primaryCta, 'Teks tombol utama'),

                _field(_helperText, 'Teks bantuan', required: false, lines: 2),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _forgotPassword,
                  onChanged: (value) => setState(() => _forgotPassword = value),
                  title: const Text('Tampilkan Lupa Password'),
                ),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _passwordToggle,
                  onChanged: (value) => setState(() => _passwordToggle = value),
                  title: const Text('Tampilkan Show Password'),
                ),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _rememberMe,
                  onChanged: (value) => setState(() => _rememberMe = value),
                  title: const Text('Tampilkan Remember Me'),
                ),

                const SizedBox(height: 24),

                _sectionTitle('Visual Hotspot'),

                const Text(
                  'Setiap baris mewakili satu masalah UI/UX '
                  'yang harus ditemukan mahasiswa dengan '
                  'mengklik area mockup.',
                  style: TextStyle(height: 1.5),
                ),

                const SizedBox(height: 12),

                UiUxStructuredRows(
                  controller: _issues,
                  title: 'hotspot',
                  labels: const [
                    'ID',
                    'Area mockup',
                    'Nama masalah',
                    'Kategori',
                    'Tingkat keparahan',
                    'Penjelasan',
                  ],
                  choices: const {
                    1: _targets,
                    4: ['1', '2', '3'],
                  },
                ),
                const Text('Tingkat keparahan: 1 rendah, 2 sedang, 3 kritis.'),
                const SizedBox(height: 12),
                ListenableBuilder(
                  listenable: Listenable.merge([
                    _previewTitle,
                    _previewSubtitle,
                    _emailLabel,
                    _passwordLabel,
                    _primaryCta,
                    _helperText,
                  ]),
                  builder: (context, _) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Pratinjau mockup',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _previewTitle.text,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(_previewSubtitle.text),
                          const SizedBox(height: 8),
                          TextField(
                            enabled: false,
                            decoration: InputDecoration(
                              labelText: _emailLabel.text,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            enabled: false,
                            decoration: InputDecoration(
                              labelText: _passwordLabel.text,
                            ),
                          ),
                          if (_forgotPassword) const Text('Lupa password?'),
                          if (_rememberMe) const Text('Ingat saya'),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: null,
                            child: Text(_primaryCta.text),
                          ),
                          Text(_helperText.text),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _published,
                  onChanged: (value) => setState(() => _published = value),
                  title: const Text(
                    'Terbitkan misi',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const Text(
                    'Mission yang dipublikasikan akan muncul di aplikasi mahasiswa.',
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

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int lines = 1,
    bool number = false,
    bool required = true,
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
          if (!required) {
            return null;
          }

          if (value == null || value.trim().isEmpty) {
            return '$label wajib diisi.';
          }

          return null;
        },
      ),
    );
  }
}
