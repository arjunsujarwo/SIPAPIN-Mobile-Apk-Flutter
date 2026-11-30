import 'package:flutter/material.dart';

const _ink = Color(0xFF132958);
const _teal = Color(0xFF0F766E);
const _background = Color(0xFFF3F6FC);
const _border = Color(0xFFE0E7F5);
const _muted = Color(0xFF66718A);

class DatabaseDatasetEditor extends StatefulWidget {
  const DatabaseDatasetEditor({
    super.key,
    required this.tables,
    required this.onChanged,
  });

  final List<Map<String, dynamic>> tables;
  final ValueChanged<List<Map<String, dynamic>>> onChanged;

  @override
  State<DatabaseDatasetEditor> createState() => _DatabaseDatasetEditorState();
}

class _DatabaseDatasetEditorState extends State<DatabaseDatasetEditor> {
  late List<Map<String, dynamic>> _tables;

  @override
  void initState() {
    super.initState();

    _tables = _cloneTables(widget.tables);
  }

  List<Map<String, dynamic>> _cloneTables(List<Map<String, dynamic>> source) {
    return source.map((table) {
      final columns = (table['columns'] as List? ?? [])
          .map((e) => e.toString())
          .toList();

      final rows = (table['rows'] as List? ?? []).map((row) {
        if (row is Map) {
          return Map<String, dynamic>.from(row);
        }

        return <String, dynamic>{};
      }).toList();

      return <String, dynamic>{
        'name': table['name']?.toString() ?? '',
        'columns': columns,
        'rows': rows,
      };
    }).toList();
  }

  void _emit() {
    widget.onChanged(_cloneTables(_tables));
  }

  Future<String?> _askText({
    required String title,
    required String label,
    String initial = '',
  }) async {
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

            // Enter aman untuk Windows/Desktop.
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

  Future<void> _addTable() async {
    final name = await _askText(
      title: 'Tambah tabel',
      label: 'Nama tabel',
      initial: 'tabel_baru',
    );

    if (!mounted || name == null || name.trim().isEmpty) {
      return;
    }

    final normalized = _normalizeIdentifier(name);

    if (!_validIdentifier(normalized)) {
      _error('Nama tabel hanya boleh berisi huruf, angka, dan underscore.');
      return;
    }

    if (_tables.any((table) => table['name'] == normalized)) {
      _error('Nama tabel "$normalized" sudah digunakan.');
      return;
    }

    setState(() {
      _tables.add({
        'name': normalized,
        'columns': <String>[],
        'rows': <Map<String, dynamic>>[],
      });
    });

    _emit();
  }

  Future<void> _renameTable(int tableIndex) async {
    final oldName = _tables[tableIndex]['name']?.toString() ?? '';

    final name = await _askText(
      title: 'Ubah nama tabel',
      label: 'Nama tabel',
      initial: oldName,
    );

    if (!mounted || name == null || name.trim().isEmpty) {
      return;
    }

    final normalized = _normalizeIdentifier(name);

    if (!_validIdentifier(normalized)) {
      _error('Nama tabel tidak valid.');
      return;
    }

    final duplicate = _tables.asMap().entries.any(
      (entry) => entry.key != tableIndex && entry.value['name'] == normalized,
    );

    if (duplicate) {
      _error('Nama tabel "$normalized" sudah digunakan.');
      return;
    }

    setState(() {
      _tables[tableIndex]['name'] = normalized;
    });

    _emit();
  }

  Future<void> _addColumn(int tableIndex) async {
    final result = await _askText(
      title: 'Tambah kolom',
      label: 'Nama kolom',
      initial: 'kolom_baru',
    );

    if (!mounted || result == null || result.trim().isEmpty) {
      return;
    }

    final column = _normalizeIdentifier(result);

    if (!_validIdentifier(column)) {
      _error(
        'Nama kolom hanya boleh menggunakan huruf, angka, dan underscore.',
      );
      return;
    }

    final columns = _columns(tableIndex);

    if (columns.contains(column)) {
      _error('Kolom "$column" sudah ada.');
      return;
    }

    setState(() {
      columns.add(column);

      for (final row in _rows(tableIndex)) {
        row[column] = null;
      }
    });

    _emit();
  }

  Future<void> _renameColumn(int tableIndex, String oldColumn) async {
    final result = await _askText(
      title: 'Ubah nama kolom',
      label: 'Nama kolom',
      initial: oldColumn,
    );

    if (!mounted || result == null || result.trim().isEmpty) {
      return;
    }

    final newColumn = _normalizeIdentifier(result);

    if (!_validIdentifier(newColumn)) {
      _error('Nama kolom tidak valid.');
      return;
    }

    final columns = _columns(tableIndex);

    if (newColumn != oldColumn && columns.contains(newColumn)) {
      _error('Kolom "$newColumn" sudah ada.');
      return;
    }

    final index = columns.indexOf(oldColumn);

    if (index < 0) {
      return;
    }

    setState(() {
      columns[index] = newColumn;

      for (final row in _rows(tableIndex)) {
        final value = row.remove(oldColumn);

        row[newColumn] = value;
      }
    });

    _emit();
  }

  void _deleteColumn(int tableIndex, String column) {
    setState(() {
      _columns(tableIndex).remove(column);

      for (final row in _rows(tableIndex)) {
        row.remove(column);
      }
    });

    _emit();
  }

  void _addRow(int tableIndex) {
    final columns = _columns(tableIndex);

    if (columns.isEmpty) {
      _error('Tambahkan minimal satu kolom terlebih dahulu.');
      return;
    }

    final row = <String, dynamic>{for (final column in columns) column: null};

    setState(() {
      _rows(tableIndex).add(row);
    });

    _emit();
  }

  void _deleteRow(int tableIndex, int rowIndex) {
    setState(() {
      _rows(tableIndex).removeAt(rowIndex);
    });

    _emit();
  }

  Future<void> _deleteTable(int tableIndex) async {
    final name = _tables[tableIndex]['name'];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus tabel?'),
          content: Text('Tabel "$name" beserta seluruh datanya akan dihapus.'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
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

    setState(() {
      _tables.removeAt(tableIndex);
    });

    _emit();
  }

  List<String> _columns(int tableIndex) {
    return (_tables[tableIndex]['columns'] as List).cast<String>();
  }

  List<Map<String, dynamic>> _rows(int tableIndex) {
    return (_tables[tableIndex]['rows'] as List).cast<Map<String, dynamic>>();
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
                  child: const Icon(
                    Icons.table_chart_rounded,
                    color: _teal,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dataset Builder',
                        style: TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Buat tabel sandbox yang akan digunakan mahasiswa.',
                        style: TextStyle(color: _muted, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _teal),
                  onPressed: _addTable,
                  icon: const Icon(Icons.add, size: 17),
                  label: const Text('Tabel'),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: _border),
          if (_tables.isEmpty)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Column(
                children: [
                  Icon(Icons.dataset_outlined, color: _muted, size: 42),
                  SizedBox(height: 10),
                  Text(
                    'Belum ada tabel',
                    style: TextStyle(color: _ink, fontWeight: FontWeight.w800),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Tambahkan tabel untuk membuat dataset mission.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _muted, fontSize: 10),
                  ),
                ],
              ),
            )
          else
            for (var i = 0; i < _tables.length; i++) _tableCard(i),
        ],
      ),
    );
  }

  Widget _tableCard(int tableIndex) {
    final table = _tables[tableIndex];

    final name = table['name']?.toString() ?? 'table';

    final columns = _columns(tableIndex);

    final rows = _rows(tableIndex);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      child: Material(
        color: _background,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
          ),
          child: ExpansionTile(
            key: PageStorageKey<String>('database-table-$tableIndex-$name'),
            initiallyExpanded: true,
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 4,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            leading: const Icon(Icons.storage_rounded, color: _teal),
            title: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _ink, fontWeight: FontWeight.w900),
            ),
            subtitle: Text(
              '${columns.length} kolom · ${rows.length} baris',
              style: const TextStyle(color: _muted, fontSize: 10),
            ),

            // Jangan gunakan PopupMenuButton sebagai
            // trailing ExpansionTile karena pada ukuran
            // sempit bisa memakan seluruh lebar tile.
            trailing: const Icon(Icons.expand_more_rounded, color: _muted),

            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        _renameTable(tableIndex);
                      },
                      icon: const Icon(Icons.edit_rounded, size: 16),
                      label: const Text('Ubah Nama'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Hapus tabel',
                    color: Colors.red.shade700,
                    onPressed: () {
                      _deleteTable(tableIndex);
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Kolom',
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      _addColumn(tableIndex);
                    },
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Kolom'),
                  ),
                ],
              ),

              if (columns.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'Belum ada kolom.',
                    style: TextStyle(color: _muted, fontSize: 10),
                  ),
                )
              else
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final column in columns)
                      InputChip(
                        label: Text(column),
                        onPressed: () {
                          _renameColumn(tableIndex, column);
                        },
                        onDeleted: () {
                          _deleteColumn(tableIndex, column);
                        },
                      ),
                  ],
                ),

              const SizedBox(height: 14),

              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Data',
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      _addRow(tableIndex);
                    },
                    icon: const Icon(Icons.add, size: 16),
                    label: const Text('Baris'),
                  ),
                ],
              ),

              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    'Belum ada data.',
                    style: TextStyle(color: _muted, fontSize: 10),
                  ),
                )
              else
                for (var rowIndex = 0; rowIndex < rows.length; rowIndex++)
                  _rowEditor(tableIndex, rowIndex),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rowEditor(int tableIndex, int rowIndex) {
    final columns = _columns(tableIndex);

    final row = _rows(tableIndex)[rowIndex];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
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
                  fontWeight: FontWeight.w800,
                  fontSize: 10,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Hapus baris',
                visualDensity: VisualDensity.compact,
                color: Colors.red.shade700,
                onPressed: () {
                  _deleteRow(tableIndex, rowIndex);
                },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final fieldWidth = constraints.maxWidth > 600
                  ? (constraints.maxWidth - 12) / 2
                  : constraints.maxWidth;

              return Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  for (final column in columns)
                    SizedBox(
                      width: fieldWidth,
                      child: TextFormField(
                        initialValue: row[column]?.toString() ?? 'NULL',
                        decoration: InputDecoration(
                          labelText: column,
                          isDense: true,
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (value) {
                          row[column] = _parseValue(value);

                          widget.onChanged(_cloneTables(_tables));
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
