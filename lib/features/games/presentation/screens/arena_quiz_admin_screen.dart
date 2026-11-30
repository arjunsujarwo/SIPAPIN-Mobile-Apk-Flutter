import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/widgets/student_learning_ui.dart';
import '../../data/arena_quiz_repository.dart';
import '../../domain/arena_quiz.dart';
import '../widgets/arena_branding.dart';

/// Authoring and completion reports for the five topic-based arenas.
class ArenaQuizAdminScreen extends StatefulWidget {
  const ArenaQuizAdminScreen({
    super.key,
    this.repository,
    this.initialCategory = 'database',
  });
  final ArenaQuizRepository? repository;
  final String initialCategory;

  @override
  State<ArenaQuizAdminScreen> createState() => _ArenaQuizAdminScreenState();
}

class _ArenaQuizAdminScreenState extends State<ArenaQuizAdminScreen> {
  late final _repo =
      widget.repository ?? ArenaQuizRepository(Supabase.instance.client);
  late Future<List<ArenaQuizQuestion>> _questions;
  late Future<List<ArenaQuizProgress>> _progress;
  late String _category;
  String _status = 'all';
  int _tab = 0;
  final _search = TextEditingController();
  final _busy = <String>{};
  bool _editorOpen = false;

  @override
  void initState() {
    super.initState();
    _category =
        ArenaQuizCategory.fromId(widget.initialCategory)?.id ??
        ArenaQuizCategory.values.first.id;
    _load();
  }

  void _load() {
    _questions = _repo.questions(_category, admin: true);
    _progress = _repo.progress(_category, admin: true);
    // Both requests can fail before their respective tab is mounted.
    unawaited(
      _questions.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
    );
    unawaited(
      _progress.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
    );
  }

  Future<void> _refresh() async {
    setState(_load);
    await Future.wait([
      _questions.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      _progress.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
    ]);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit({
    ArenaQuizQuestion? question,
    bool duplicate = false,
    BuildContext? themedContext,
  }) async {
    if (_editorOpen) return;
    _editorOpen = true;
    final category = _category;
    final dialogContext = themedContext ?? context;
    try {
      final rows = await _questions.catchError(
        (Object _) => <ArenaQuizQuestion>[],
      );
      if (!mounted || !dialogContext.mounted || category != _category) return;
      final next = rows.fold<int>(0, (n, q) => q.level > n ? q.level : n) + 1;
      final creating = question == null || duplicate;
      final initial = duplicate && question != null
          ? _copyQuestion(
              question,
              id: '',
              title: 'Salinan ${question.title}',
              level: next,
              published: false,
            )
          : question;
      final saved = await showDialog<bool>(
        context: dialogContext,
        barrierDismissible: false,
        builder: (_) => _QuestionEditor(
          initial: initial,
          category: category,
          nextLevel: next,
          creating: creating,
          onSave: (value) => _repo.saveQuestion(value, creating: creating),
        ),
      );
      if (saved == true && mounted) {
        _notify(
          creating
              ? 'Tantangan berhasil ditambahkan.'
              : 'Perubahan tantangan disimpan.',
        );
        await _refresh();
      }
    } finally {
      _editorOpen = false;
    }
  }

  Future<void> _publish(ArenaQuizQuestion question) async {
    if (_busy.contains(question.id)) return;
    setState(() => _busy.add(question.id));
    try {
      await _repo.setPublished(question.id, !question.published);
      if (!mounted) return;
      _notify(
        question.published
            ? 'Tantangan dipindahkan ke draf.'
            : 'Tantangan dipublikasikan.',
      );
      await _refresh();
    } catch (error) {
      _notify(_quizError(error));
    } finally {
      if (mounted) {
        setState(() => _busy.remove(question.id));
      }
    }
  }

  Future<void> _delete(
    ArenaQuizQuestion question, {
    BuildContext? themedContext,
  }) async {
    if (_busy.contains(question.id)) return;
    final confirmed = await showDialog<bool>(
      context: themedContext ?? context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus tantangan?'),
        content: Text(
          'Tantangan "${question.title}" beserta progres siswa akan dihapus permanen. '
          'Jadikan draf untuk menyembunyikan tantangan sambil mempertahankan progres.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus permanen'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy.add(question.id));
    try {
      await _repo.deleteQuestion(question.id);
      if (!mounted) return;
      _notify('Tantangan berhasil dihapus.');
      await _refresh();
    } catch (error) {
      _notify(_quizError(error));
    } finally {
      if (mounted) {
        setState(() => _busy.remove(question.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) => StudentLearningTheme(
    child: Builder(
      builder: (context) => Scaffold(
        backgroundColor: StudentPalette.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: StudentPalette.navy,
          title: const Text('Kelola tantangan topik'),
          actions: [
            IconButton(
              tooltip: 'Muat ulang tantangan',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        floatingActionButton: _tab == 0
            ? FloatingActionButton.extended(
                backgroundColor: StudentPalette.gold,
                foregroundColor: StudentPalette.navy,
                onPressed: () => _edit(themedContext: context),
                icon: const Icon(Icons.add),
                label: const Text('Tambah tantangan'),
              )
            : null,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: NestedScrollView(
                headerSliverBuilder: (context, _) => [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _categoryHeader(),
                          const SizedBox(height: 18),
                          DropdownButtonFormField<String>(
                            initialValue: _category,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Kategori arena',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final category in ArenaQuizCategory.values)
                                DropdownMenuItem(
                                  value: category.id,
                                  child: Text(
                                    category.title,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (value) {
                              if (value == null || value == _category) return;
                              setState(() {
                                _category = value;
                                _search.clear();
                                _load();
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth < 420 ||
                                  MediaQuery.textScalerOf(context).scale(14) >
                                      18) {
                                return Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final option in const [
                                      (0, 'Tantangan'),
                                      (1, 'Progres siswa'),
                                    ])
                                      ChoiceChip(
                                        label: Text(option.$2),
                                        selected: _tab == option.$1,
                                        onSelected: (_) => setState(() {
                                          _tab = option.$1;
                                          _search.clear();
                                        }),
                                      ),
                                  ],
                                );
                              }
                              return SegmentedButton<int>(
                                showSelectedIcon: constraints.maxWidth >= 420,
                                style: constraints.maxWidth < 420
                                    ? const ButtonStyle(
                                        padding: WidgetStatePropertyAll(
                                          EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 10,
                                          ),
                                        ),
                                      )
                                    : null,
                                segments: [
                                  ButtonSegment(
                                    value: 0,
                                    icon: constraints.maxWidth < 420
                                        ? null
                                        : const Icon(Icons.quiz_outlined),
                                    label: const Text('Tantangan'),
                                  ),
                                  ButtonSegment(
                                    value: 1,
                                    icon: constraints.maxWidth < 420
                                        ? null
                                        : const Icon(Icons.insights),
                                    label: const Text('Progres siswa'),
                                  ),
                                ],
                                selected: {_tab},
                                onSelectionChanged: (value) => setState(() {
                                  _tab = value.first;
                                  _search.clear();
                                }),
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _search,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: _tab == 0
                                  ? 'Cari tantangan atau skenario'
                                  : 'Cari siswa atau tantangan',
                              prefixIcon: const Icon(Icons.search),
                              border: const OutlineInputBorder(),
                              suffixIcon: _search.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Hapus pencarian',
                                      onPressed: () => setState(_search.clear),
                                      icon: const Icon(Icons.clear),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                body: _tab == 0 ? _questionList() : _progressList(),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _categoryHeader() {
    final category = ArenaQuizCategory.fromId(_category)!;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [StudentPalette.navy, StudentPalette.blue],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'STUDIO TANTANGAN',
                  style: TextStyle(
                    fontSize: 10,
                    color: StudentPalette.gold,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  category.title,
                  style: const TextStyle(
                    fontSize: 23,
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Kelola skenario, jawaban, publikasi, dan progres siswa.',
                  style: TextStyle(
                    color: Color(0xFFDCE6FF),
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          ArenaMascot(categoryId: _category, size: 80),
        ],
      ),
    );
  }

  Widget _questionList() => FutureBuilder<List<ArenaQuizQuestion>>(
    future: _questions,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return _QuizLoadError(
          message: _quizError(snapshot.error!),
          onRetry: _refresh,
        );
      }
      final all = snapshot.data ?? [];
      final query = _search.text.trim().toLowerCase();
      final filtered =
          all
              .where(
                (q) =>
                    (_status == 'all' ||
                        (_status == 'published' && q.published) ||
                        (_status == 'draft' && !q.published)) &&
                    '${q.title} ${q.prompt} ${q.level}'.toLowerCase().contains(
                      query,
                    ),
              )
              .toList()
            ..sort((a, b) => a.level.compareTo(b.level));
      return RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          children: [
            Text(
              '${all.length} tantangan • ${all.where((q) => q.published).length} dipublikasikan • '
              '${all.where((q) => !q.published).length} draf',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final entry in const {
                  'all': 'Semua',
                  'published': 'Dipublikasikan',
                  'draft': 'Draf',
                }.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _status == entry.key,
                    onSelected: (_) => setState(() => _status = entry.key),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Text(
                  all.isEmpty
                      ? 'Belum ada tantangan pada kategori ini. Tambahkan tantangan pertama.'
                      : 'Tidak ada tantangan yang sesuai dengan pencarian atau filter.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final question in filtered) _questionCard(context, question),
          ],
        ),
      );
    },
  );

  Widget _questionCard(BuildContext context, ArenaQuizQuestion q) {
    final busy = _busy.contains(q.id);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Level ${q.level}: ${q.title}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (busy)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  PopupMenuButton<String>(
                    tooltip: 'Opsi tantangan ${q.title}',
                    onSelected: (value) {
                      if (value == 'duplicate') {
                        _edit(
                          question: q,
                          duplicate: true,
                          themedContext: context,
                        );
                      }
                      if (value == 'delete') {
                        _delete(q, themedContext: context);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'duplicate',
                        child: Text('Duplikasi sebagai draf'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Hapus tantangan'),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(q.prompt, maxLines: 4, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Chip(label: Text(q.published ? 'Dipublikasikan' : 'Draf')),
                Chip(label: Text('${q.xp} XP')),
                Chip(label: Text('${q.options.length} pilihan')),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () => _edit(question: q, themedContext: context),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit tantangan'),
                ),
                TextButton.icon(
                  onPressed: busy ? null : () => _publish(q),
                  icon: Icon(
                    q.published ? Icons.visibility_off_outlined : Icons.public,
                  ),
                  label: Text(q.published ? 'Jadikan draf' : 'Publikasikan'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _progressList() => FutureBuilder<List<ArenaQuizProgress>>(
    future: _progress,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return _QuizLoadError(
          message: _quizError(snapshot.error!),
          onRetry: _refresh,
        );
      }
      final all = snapshot.data ?? [];
      final query = _search.text.trim().toLowerCase();
      final filtered =
          all
              .where(
                (p) => '${p.playerName} ${p.questionTitle}'
                    .toLowerCase()
                    .contains(query),
              )
              .toList()
            ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
      return RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _QuizMetric(
                  label: 'Siswa aktif',
                  value: '${all.map((p) => p.userId).toSet().length}',
                ),
                _QuizMetric(label: 'Tantangan selesai', value: '${all.length}'),
                _QuizMetric(
                  label: 'XP diperoleh',
                  value: '${all.fold<int>(0, (n, p) => n + p.xpAwarded)}',
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              '${filtered.length} hasil penyelesaian',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (filtered.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Text(
                  'Belum ada progres siswa yang sesuai pada kategori ini.',
                  textAlign: TextAlign.center,
                ),
              ),
            for (final p in filtered)
              Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.check)),
                  title: Text(p.playerName.isEmpty ? 'Siswa' : p.playerName),
                  subtitle: Text(
                    '${p.questionTitle.isEmpty ? 'Tantangan topik' : p.questionTitle}\n'
                    '${p.xpAwarded} XP • Selesai ${_formatDate(p.completedAt)}',
                  ),
                  isThreeLine: true,
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _QuestionEditor extends StatefulWidget {
  const _QuestionEditor({
    this.initial,
    required this.category,
    required this.nextLevel,
    required this.creating,
    required this.onSave,
  });
  final ArenaQuizQuestion? initial;
  final String category;
  final int nextLevel;
  final bool creating;
  final Future<void> Function(ArenaQuizQuestion) onSave;
  @override
  State<_QuestionEditor> createState() => _QuestionEditorState();
}

class _QuestionEditorState extends State<_QuestionEditor> {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final _title = TextEditingController(text: widget.initial?.title ?? '');
  late final _prompt = TextEditingController(
    text: widget.initial?.prompt ?? '',
  );
  late final _explanation = TextEditingController(
    text: widget.initial?.explanation ?? '',
  );
  late final _level = TextEditingController(
    text: '${widget.initial?.level ?? widget.nextLevel}',
  );
  late final _xp = TextEditingController(text: '${widget.initial?.xp ?? 20}');
  late final List<TextEditingController> _options =
      (widget.initial?.options ?? ['', '', '', ''])
          .map((value) => TextEditingController(text: value))
          .toList();
  late int? _answer = widget.initial?.correctIndex;
  late bool _published = widget.initial?.published ?? false;
  final List<TextEditingController> _retiredOptions = [];
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _scroll.dispose();
    for (final controller in [
      _title,
      _prompt,
      _explanation,
      _level,
      _xp,
      ..._options,
      ..._retiredOptions,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _feedback(String error) {
    setState(() => _error = error);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_form.currentState!.validate()) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
      return;
    }
    final question = ArenaQuizQuestion(
      id: widget.initial?.id ?? '',
      category: widget.category,
      title: _title.text.trim(),
      prompt: _prompt.text.trim(),
      options: _options.map((c) => c.text.trim()).toList(),
      correctIndex: _answer,
      explanation: _explanation.text.trim(),
      level: int.parse(_level.text.trim()),
      xp: int.parse(_xp.text.trim()),
      published: _published,
    );
    final error = question.validationError;
    if (error != null) {
      _feedback(error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(question);
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) {
        _feedback(_quizError(error));
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    int minLength = 1,
    int? maxLength,
    int? min,
    int? max,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: controller,
      enabled: !_saving,
      maxLines: maxLines,
      maxLength: maxLength,
      keyboardType: min == null ? TextInputType.text : TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      onChanged: (_) {
        if (_error != null) {
          setState(() => _error = null);
        }
      },
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text.length < minLength) {
          return 'Isi minimal $minLength karakter.';
        }
        if (maxLength != null && text.length > maxLength) {
          return 'Isi maksimal $maxLength karakter.';
        }
        if (min != null) {
          final number = int.tryParse(text);
          if (number == null) {
            return 'Masukkan angka bulat.';
          }
          if (number < min || (max != null && number > max)) {
            return 'Gunakan nilai $min sampai $max.';
          }
        }
        return null;
      },
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(
        widget.creating ? 'Tambah tantangan topik' : 'Edit tantangan topik',
      ),
      content: SizedBox(
        width: 680,
        child: SingleChildScrollView(
          controller: _scroll,
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  ArenaQuizCategory.values
                      .firstWhere((c) => c.id == widget.category)
                      .title,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 16),
                _field('Judul tantangan', _title, minLength: 3, maxLength: 120),
                _field(
                  'Skenario dan pertanyaan',
                  _prompt,
                  minLength: 3,
                  maxLength: 4000,
                  maxLines: 5,
                ),
                Row(
                  children: [
                    Expanded(
                      child: _field('Nomor level', _level, min: 1, max: 9999),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _field('Hadiah XP', _xp, min: 0, max: 1000),
                    ),
                  ],
                ),
                Text(
                  'Pilihan jawaban',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Isi 2 sampai 6 pilihan. Tandai satu jawaban yang benar.',
                ),
                const SizedBox(height: 12),
                for (var index = 0; index < _options.length; index++)
                  Padding(
                    key: ObjectKey(_options[index]),
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Checkbox(
                            value: _answer == index,
                            semanticLabel: 'Jawaban benar pilihan ${index + 1}',
                            onChanged: _saving
                                ? null
                                : (_) => setState(() {
                                    _answer = index;
                                    _error = null;
                                  }),
                          ),
                        ),
                        Expanded(
                          child: _field(
                            'Pilihan ${index + 1}',
                            _options[index],
                            maxLength: 500,
                            maxLines: 2,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: IconButton(
                            tooltip: 'Hapus pilihan ${index + 1}',
                            onPressed: _saving || _options.length <= 2
                                ? null
                                : () => setState(() {
                                    _retiredOptions.add(
                                      _options.removeAt(index),
                                    );
                                    if (_answer == index) {
                                      _answer = null;
                                    } else if (_answer != null &&
                                        _answer! > index) {
                                      _answer = _answer! - 1;
                                    }
                                    _error = null;
                                  }),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                        ),
                      ],
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _saving || _options.length >= 6
                        ? null
                        : () => setState(
                            () => _options.add(TextEditingController()),
                          ),
                    icon: const Icon(Icons.add),
                    label: const Text('Tambah pilihan'),
                  ),
                ),
                const SizedBox(height: 8),
                _field(
                  'Pembahasan jawaban',
                  _explanation,
                  minLength: 0,
                  maxLength: 2000,
                  maxLines: 4,
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Publikasikan tantangan'),
                  subtitle: const Text(
                    'Tantangan yang dipublikasikan tersedia untuk siswa pada kategori ini.',
                  ),
                  value: _published,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _published = value),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save_outlined),
          label: Text(_saving ? 'Menyimpan...' : 'Simpan tantangan'),
        ),
      ],
    ),
  );
}

class _QuizMetric extends StatelessWidget {
  const _QuizMetric({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: Theme.of(context).textTheme.titleLarge),
          Text(label),
        ],
      ),
    ),
  );
}

class _QuizLoadError extends StatelessWidget {
  const _QuizLoadError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off, size: 48),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );
}

ArenaQuizQuestion _copyQuestion(
  ArenaQuizQuestion q, {
  String? id,
  String? title,
  int? level,
  bool? published,
}) => ArenaQuizQuestion(
  id: id ?? q.id,
  category: q.category,
  title: title ?? q.title,
  prompt: q.prompt,
  options: List.of(q.options),
  correctIndex: q.correctIndex,
  explanation: q.explanation,
  level: level ?? q.level,
  xp: q.xp,
  published: published ?? q.published,
);

String _formatDate(DateTime value) {
  final local = value.toLocal();
  String two(int n) => '$n'.padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} ${two(local.hour)}:${two(local.minute)}';
}

String _quizError(Object error) {
  if (error is ArgumentError && error.message != null) {
    return error.message.toString();
  }
  if (error is PostgrestException) {
    if (error.code == '23505') {
      return 'Nomor level sudah digunakan pada kategori ini. Pilih nomor lain.';
    }
    if (error.code == '42501') {
      return 'Masuk dengan akun admin untuk mengelola tantangan.';
    }
    if (error.code == '42P01' ||
        error.code == '42883' ||
        error.code == 'PGRST205' ||
        error.code == 'PGRST202') {
      return 'Layanan tantangan belum tersedia. Pastikan konfigurasi database telah diterapkan.';
    }
  }
  return 'Operasi gagal. Periksa koneksi dan coba lagi. Isian Anda tetap tersedia.';
}
