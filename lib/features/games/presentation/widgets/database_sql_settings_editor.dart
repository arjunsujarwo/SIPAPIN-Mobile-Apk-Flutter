import 'package:flutter/material.dart';

const _ink = Color(0xFF132958);
const _teal = Color(0xFF0F766E);
const _background = Color(0xFFF3F6FC);
const _border = Color(0xFFE0E7F5);
const _muted = Color(0xFF66718A);
const _gold = Color(0xFFFFD66D);

class DatabaseSqlSettingsEditor extends StatefulWidget {
  const DatabaseSqlSettingsEditor({
    super.key,
    required this.allowedConcepts,
    required this.hints,
    required this.onAllowedConceptsChanged,
    required this.onHintsChanged,
  });

  final List<String> allowedConcepts;
  final List<String> hints;
  final ValueChanged<List<String>> onAllowedConceptsChanged;
  final ValueChanged<List<String>> onHintsChanged;

  @override
  State<DatabaseSqlSettingsEditor> createState() =>
      _DatabaseSqlSettingsEditorState();
}

class _DatabaseSqlSettingsEditorState extends State<DatabaseSqlSettingsEditor> {
  static const _supportedConcepts = <_SqlConcept>[
    _SqlConcept(
      value: 'SELECT',
      label: 'SELECT',
      description: 'Memilih kolom yang akan ditampilkan.',
      icon: Icons.view_column_rounded,
    ),
    _SqlConcept(
      value: 'WHERE',
      label: 'WHERE',
      description: 'Memfilter baris berdasarkan kondisi.',
      icon: Icons.filter_alt_rounded,
    ),
    _SqlConcept(
      value: 'ORDER BY',
      label: 'ORDER BY',
      description: 'Mengurutkan hasil query.',
      icon: Icons.sort_rounded,
    ),
  ];

  late Set<String> _allowedConcepts;
  late List<String> _hints;

  @override
  void initState() {
    super.initState();

    _allowedConcepts = {...widget.allowedConcepts.map(_normalizeConcept)};

    if (_allowedConcepts.isEmpty) {
      _allowedConcepts.add('SELECT');
    }

    _hints = List<String>.from(widget.hints);
  }

  String _normalizeConcept(String value) {
    final normalized = value.trim().toUpperCase();

    if (normalized == 'ORDER_BY') {
      return 'ORDER BY';
    }

    return normalized;
  }

  void _emitConcepts() {
    final ordered = <String>[
      for (final concept in _supportedConcepts)
        if (_allowedConcepts.contains(concept.value)) concept.value,
    ];

    widget.onAllowedConceptsChanged(ordered);
  }

  void _toggleConcept(String concept, bool selected) {
    if (concept == 'SELECT' && !selected) {
      _error(
        'SELECT wajib tersedia karena Database Detective saat ini memakai SQL Query Lab.',
      );
      return;
    }

    setState(() {
      if (selected) {
        _allowedConcepts.add(concept);
      } else {
        _allowedConcepts.remove(concept);
      }
    });

    _emitConcepts();
  }

  Future<String?> _askHint({String initial = '', required String title}) {
    var value = initial;

    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: TextFormField(
            initialValue: initial,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Isi hint',
              hintText:
                  'Contoh: Gunakan WHERE untuk menyaring data berdasarkan kota.',
              border: OutlineInputBorder(),
            ),
            onChanged: (text) {
              value = text;
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final result = value.trim();

                if (result.isEmpty) {
                  return;
                }

                Navigator.pop(dialogContext, result);
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _addHint() async {
    if (_hints.length >= 5) {
      _error('Maksimal 5 progressive hint per mission.');
      return;
    }

    final hint = await _askHint(title: 'Tambah Hint ${_hints.length + 1}');

    if (!mounted || hint == null || hint.trim().isEmpty) {
      return;
    }

    setState(() {
      _hints.add(hint.trim());
    });

    widget.onHintsChanged(List<String>.from(_hints));
  }

  Future<void> _editHint(int index) async {
    final hint = await _askHint(
      title: 'Edit Hint ${index + 1}',
      initial: _hints[index],
    );

    if (!mounted || hint == null || hint.trim().isEmpty) {
      return;
    }

    setState(() {
      _hints[index] = hint.trim();
    });

    widget.onHintsChanged(List<String>.from(_hints));
  }

  void _deleteHint(int index) {
    setState(() {
      _hints.removeAt(index);
    });

    widget.onHintsChanged(List<String>.from(_hints));
  }

  void _moveHint(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= _hints.length ||
        newIndex < 0 ||
        newIndex >= _hints.length) {
      return;
    }

    setState(() {
      final item = _hints.removeAt(oldIndex);
      _hints.insert(newIndex, item);
    });

    widget.onHintsChanged(List<String>.from(_hints));
  }

  void _error(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [_conceptEditor(), const SizedBox(height: 18), _hintEditor()],
    );
  }

  Widget _conceptEditor() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(
            icon: Icons.code_rounded,
            title: 'Allowed SQL Concepts',
            description:
                'Tentukan konsep SQL yang memang diperlukan untuk menyelesaikan mission.',
          ),
          const Divider(height: 1, color: _border),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (final concept in _supportedConcepts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: _background,
                      borderRadius: BorderRadius.circular(12),
                      child: CheckboxListTile(
                        value: _allowedConcepts.contains(concept.value),
                        onChanged: (value) {
                          _toggleConcept(concept.value, value == true);
                        },
                        secondary: Icon(concept.icon, color: _teal),
                        title: Text(
                          concept.label,
                          style: const TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                        subtitle: Text(
                          concept.description,
                          style: const TextStyle(color: _muted, fontSize: 9),
                        ),
                        controlAffinity: ListTileControlAffinity.trailing,
                      ),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFFAF8),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _teal.withValues(alpha: 0.20)),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.info_outline_rounded, color: _teal, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Untuk MVP saat ini gunakan SELECT, WHERE, dan ORDER BY. GROUP BY, aggregate, JOIN, dan subquery ditambahkan setelah engine mendukungnya penuh.',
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
        ],
      ),
    );
  }

  Widget _hintEditor() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(
            icon: Icons.lightbulb_outline_rounded,
            title: 'Progressive Hints',
            description:
                'Hint muncul satu per satu. Jangan langsung memberikan query jawaban.',
            trailing: TextButton.icon(
              onPressed: _addHint,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Hint'),
            ),
          ),
          const Divider(height: 1, color: _border),
          Padding(
            padding: const EdgeInsets.all(16),
            child: _hints.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      children: [
                        Icon(
                          Icons.lightbulb_outline_rounded,
                          color: _muted,
                          size: 36,
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Belum ada hint.',
                          style: TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Tambahkan hint bertahap agar mahasiswa tetap berpikir sendiri.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _muted, fontSize: 10),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < _hints.length; i++) _hintCard(i),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _hintCard(int index) {
    final hint = _hints[index];

    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8DF),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _gold),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.35),
              shape: BoxShape.circle,
            ),
            child: Text(
              '${index + 1}',
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w900,
                fontSize: 10,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              hint,
              style: const TextStyle(color: _ink, fontSize: 10, height: 1.45),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Edit hint',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  _editHint(index);
                },
                icon: const Icon(Icons.edit_outlined, size: 17),
              ),
              if (index > 0)
                IconButton(
                  tooltip: 'Naikkan hint',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    _moveHint(index, index - 1);
                  },
                  icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 18),
                ),
              if (index < _hints.length - 1)
                IconButton(
                  tooltip: 'Turunkan hint',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    _moveHint(index, index + 1);
                  },
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                ),
              IconButton(
                tooltip: 'Hapus hint',
                visualDensity: VisualDensity.compact,
                color: Colors.red.shade700,
                onPressed: () {
                  _deleteHint(index);
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 17),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _header({
    required IconData icon,
    required String title,
    required String description,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _teal.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: _teal, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 10,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _SqlConcept {
  const _SqlConcept({
    required this.value,
    required this.label,
    required this.description,
    required this.icon,
  });

  final String value;
  final String label;
  final String description;
  final IconData icon;
}
