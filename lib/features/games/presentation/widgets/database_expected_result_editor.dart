import 'package:flutter/material.dart';

const _ink = Color(0xFF132958);
const _teal = Color(0xFF0F766E);
const _background = Color(0xFFF3F6FC);
const _border = Color(0xFFE0E7F5);
const _muted = Color(0xFF66718A);

class DatabaseExpectedResultEditor extends StatefulWidget {
  const DatabaseExpectedResultEditor({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final Map<String, dynamic> value;
  final ValueChanged<Map<String, dynamic>> onChanged;

  @override
  State<DatabaseExpectedResultEditor> createState() =>
      _DatabaseExpectedResultEditorState();
}

class _DatabaseExpectedResultEditorState
    extends State<DatabaseExpectedResultEditor> {
  late List<String> _columns;
  late List<Map<String, dynamic>> _rows;
  late bool _orderMatters;

  @override
  void initState() {
    super.initState();

    final rawColumns = widget.value['columns'];

    _columns = rawColumns is List
        ? rawColumns.map((e) => e.toString()).toList()
        : <String>[];

    final rawRows = widget.value['rows'];

    _rows = rawRows is List
        ? rawRows
              .whereType<Map>()
              .map((row) => Map<String, dynamic>.from(row))
              .toList()
        : <Map<String, dynamic>>[];

    _orderMatters = widget.value['order_matters'] == true;
  }

  void _emit() {
    widget.onChanged({
      'columns': List<String>.from(_columns),
      'rows': [for (final row in _rows) Map<String, dynamic>.from(row)],
      'order_matters': _orderMatters,
    });
  }

  Future<String?> _askText({
    required String title,
    required String label,
    String initial = '',
  }) {
    var value = initial;

    return showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: TextFormField(
            initialValue: initial,
            autofocus: true,
            decoration: InputDecoration(
              labelText: label,
              border: const OutlineInputBorder(),
            ),
            onChanged: (text) {
              value = text;
            },
            onFieldSubmitted: (text) {
              final result = text.trim();

              if (result.isEmpty) {
                return;
              }

              Navigator.of(dialogContext).pop(result);
            },
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final result = value.trim();

                if (result.isEmpty) {
                  return;
                }

                Navigator.of(dialogContext).pop(result);
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
  }

  String _normalizeIdentifier(String value) {
    return value.trim().toLowerCase().replaceAll(' ', '_');
  }

  bool _validIdentifier(String value) {
    return RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$').hasMatch(value);
  }

  dynamic _parseValue(String input) {
    final text = input.trim();

    if (text.isEmpty || text.toUpperCase() == 'NULL') {
      return null;
    }

    final integer = int.tryParse(text);

    if (integer != null) {
      return integer;
    }

    final decimal = double.tryParse(text);

    if (decimal != null) {
      return decimal;
    }

    if (text.toLowerCase() == 'true') {
      return true;
    }

    if (text.toLowerCase() == 'false') {
      return false;
    }

    return text;
  }

  Future<void> _addColumn() async {
    final result = await _askText(
      title: 'Tambah kolom hasil',
      label: 'Nama kolom',
      initial: 'nama',
    );

    if (!mounted || result == null) {
      return;
    }

    final column = _normalizeIdentifier(result);

    if (!_validIdentifier(column)) {
      _error('Nama kolom tidak valid.');
      return;
    }

    if (_columns.contains(column)) {
      _error('Kolom "$column" sudah ada.');
      return;
    }

    setState(() {
      _columns.add(column);

      for (final row in _rows) {
        row[column] = null;
      }
    });

    _emit();
  }

  Future<void> _renameColumn(String oldColumn) async {
    final result = await _askText(
      title: 'Ubah nama kolom',
      label: 'Nama kolom',
      initial: oldColumn,
    );

    if (!mounted || result == null) {
      return;
    }

    final newColumn = _normalizeIdentifier(result);

    if (!_validIdentifier(newColumn)) {
      _error('Nama kolom tidak valid.');
      return;
    }

    if (newColumn != oldColumn && _columns.contains(newColumn)) {
      _error('Kolom "$newColumn" sudah ada.');
      return;
    }

    final index = _columns.indexOf(oldColumn);

    if (index < 0) {
      return;
    }

    setState(() {
      _columns[index] = newColumn;

      for (final row in _rows) {
        final value = row.remove(oldColumn);

        row[newColumn] = value;
      }
    });

    _emit();
  }

  void _deleteColumn(String column) {
    setState(() {
      _columns.remove(column);

      for (final row in _rows) {
        row.remove(column);
      }
    });

    _emit();
  }

  void _addRow() {
    if (_columns.isEmpty) {
      _error('Tambahkan minimal satu kolom hasil terlebih dahulu.');
      return;
    }

    setState(() {
      _rows.add({for (final column in _columns) column: null});
    });

    _emit();
  }

  void _deleteRow(int index) {
    setState(() {
      _rows.removeAt(index);
    });

    _emit();
  }

  void _error(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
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
                  child: const Icon(Icons.fact_check_rounded, color: _teal),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Expected Result',
                        style: TextStyle(
                          color: _ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Tentukan hasil query yang dianggap benar.',
                        style: TextStyle(color: _muted, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _border),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Kolom Hasil',
                        style: TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _addColumn,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Kolom'),
                    ),
                  ],
                ),
                if (_columns.isEmpty)
                  const Text(
                    'Belum ada kolom hasil.',
                    style: TextStyle(color: _muted, fontSize: 10),
                  )
                else
                  Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: [
                      for (final column in _columns)
                        InputChip(
                          label: Text(column),
                          onPressed: () {
                            _renameColumn(column);
                          },
                          onDeleted: () {
                            _deleteColumn(column);
                          },
                        ),
                    ],
                  ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Baris Hasil',
                        style: TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _addRow,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Baris'),
                    ),
                  ],
                ),
                if (_rows.isEmpty)
                  const Text(
                    'Belum ada expected row.',
                    style: TextStyle(color: _muted, fontSize: 10),
                  )
                else
                  for (var i = 0; i < _rows.length; i++) _rowEditor(i),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: _background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SwitchListTile(
                    value: _orderMatters,
                    title: const Text(
                      'Urutan baris harus sama',
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                    subtitle: const Text(
                      'Aktifkan jika ORDER BY menjadi bagian penting dari jawaban.',
                      style: TextStyle(color: _muted, fontSize: 9),
                    ),
                    onChanged: (value) {
                      setState(() {
                        _orderMatters = value;
                      });

                      _emit();
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowEditor(int rowIndex) {
    final row = _rows[rowIndex];

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Baris ${rowIndex + 1}',
                style: const TextStyle(
                  color: _ink,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Hapus baris',
                onPressed: () {
                  _deleteRow(rowIndex);
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth > 600
                  ? (constraints.maxWidth - 12) / 2
                  : constraints.maxWidth;

              return Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  for (final column in _columns)
                    SizedBox(
                      width: width,
                      child: TextFormField(
                        initialValue: row[column]?.toString() ?? 'NULL',
                        decoration: InputDecoration(
                          labelText: column,
                          isDense: true,
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (value) {
                          row[column] = _parseValue(value);

                          _emit();
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
