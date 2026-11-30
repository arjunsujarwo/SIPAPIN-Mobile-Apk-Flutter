import 'package:flutter/material.dart';

import '../../../../core/errors/user_error_message.dart';

/// Edits the existing line-based format through individual, labelled fields.
class UiUxStructuredRows extends StatefulWidget {
  const UiUxStructuredRows({
    super.key,
    required this.controller,
    required this.labels,
    required this.title,
    this.choices = const {},
  });
  final TextEditingController controller;
  final List<String> labels;
  final String title;
  final Map<int, List<String>> choices;

  @override
  State<UiUxStructuredRows> createState() => _UiUxStructuredRowsState();
}

class _UiUxStructuredRowsState extends State<UiUxStructuredRows> {
  late List<List<String>> rows;
  @override
  void initState() {
    super.initState();
    rows = widget.controller.text
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .map((line) {
          final values = line.split('|');
          if (values.length > widget.labels.length) {
            return [
              ...values.take(widget.labels.length - 1),
              values.skip(widget.labels.length - 1).join('|'),
            ];
          }
          return [
            ...values,
            ...List.filled(widget.labels.length - values.length, ''),
          ];
        })
        .toList();
  }

  void sync() =>
      widget.controller.text = rows.map((row) => row.join('|')).join('\n');
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < rows.length; i++)
        Card(
          key: ObjectKey(rows[i]),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${widget.title} ${i + 1}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Hapus ${widget.title}',
                      onPressed: () => setState(() {
                        rows.removeAt(i);
                        sync();
                      }),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
                for (var j = 0; j < widget.labels.length; j++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: widget.choices.containsKey(j)
                        ? DropdownButtonFormField<String>(
                            key: ValueKey(
                              'choice-$j-${identityHashCode(rows[i])}',
                            ),
                            initialValue: rows[i][j].isEmpty
                                ? null
                                : rows[i][j],
                            decoration: InputDecoration(
                              labelText: widget.labels[j],
                              border: const OutlineInputBorder(),
                            ),
                            items:
                                {
                                      ...widget.choices[j]!,
                                      if (rows[i][j].isNotEmpty) rows[i][j],
                                    }
                                    .map(
                                      (v) => DropdownMenuItem(
                                        value: v,
                                        child: Text(
                                          v == 'true'
                                              ? 'Ya'
                                              : v == 'false'
                                              ? 'Tidak'
                                              : v,
                                        ),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (value) {
                              rows[i][j] = value ?? '';
                              sync();
                            },
                          )
                        : TextFormField(
                            key: ValueKey(
                              'field-$j-${identityHashCode(rows[i])}',
                            ),
                            initialValue: rows[i][j],
                            decoration: InputDecoration(
                              labelText: widget.labels[j],
                              border: const OutlineInputBorder(),
                            ),
                            onChanged: (value) {
                              rows[i][j] = value;
                              sync();
                            },
                          ),
                  ),
              ],
            ),
          ),
        ),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          onPressed: () => setState(() {
            rows.add(List.filled(widget.labels.length, ''));
            sync();
          }),
          icon: const Icon(Icons.add),
          label: Text('Tambah ${widget.title}'),
        ),
      ),
    ],
  );
}

class UiUxLoadError extends StatelessWidget {
  const UiUxLoadError({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 40),
          const SizedBox(height: 12),
          Text(
            userErrorMessage(error, action: 'Memuat misi'),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );
}

/// Lets authors choose and reorder IDs while retaining the stored line format.
class UiUxOrderEditor extends StatefulWidget {
  const UiUxOrderEditor({
    super.key,
    required this.controller,
    required this.source,
  });
  final TextEditingController controller;
  final TextEditingController source;
  @override
  State<UiUxOrderEditor> createState() => _UiUxOrderEditorState();
}

class _UiUxOrderEditorState extends State<UiUxOrderEditor> {
  late List<String> order;
  @override
  void initState() {
    super.initState();
    order = widget.controller.text
        .split(RegExp(r'[\n,]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    widget.source.addListener(refresh);
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.source.removeListener(refresh);
    super.dispose();
  }

  void sync() => widget.controller.text = order.join('\n');
  @override
  Widget build(BuildContext context) {
    final available = widget.source.text
        .split('\n')
        .map((s) => s.split('|').first.trim())
        .where((s) => s.isNotEmpty && !order.contains(s))
        .toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Pilih item, lalu gunakan panah untuk mengatur urutan jawaban.',
        ),
        for (var i = 0; i < order.length; i++)
          ListTile(
            key: ValueKey('order-$i'),
            title: Text('${i + 1}. ${order[i]}'),
            trailing: Wrap(
              children: [
                IconButton(
                  tooltip: 'Pindah ke atas',
                  onPressed: i == 0
                      ? null
                      : () => setState(() {
                          final item = order.removeAt(i);
                          order.insert(i - 1, item);
                          sync();
                        }),
                  icon: const Icon(Icons.arrow_upward),
                ),
                IconButton(
                  tooltip: 'Pindah ke bawah',
                  onPressed: i == order.length - 1
                      ? null
                      : () => setState(() {
                          final item = order.removeAt(i);
                          order.insert(i + 1, item);
                          sync();
                        }),
                  icon: const Icon(Icons.arrow_downward),
                ),
                IconButton(
                  tooltip: 'Hapus dari urutan',
                  onPressed: () => setState(() {
                    order.removeAt(i);
                    sync();
                  }),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
        if (available.isNotEmpty)
          DropdownButtonFormField<String>(
            key: ValueKey(available.join('|')),
            decoration: const InputDecoration(
              labelText: 'Tambahkan ke urutan',
              border: OutlineInputBorder(),
            ),
            items: available
                .map((id) => DropdownMenuItem(value: id, child: Text(id)))
                .toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  order.add(value);
                  sync();
                });
              }
            },
          ),
      ],
    );
  }
}

/// A live summary of the authoring fields, without publishing the mission.
class UiUxMissionSummary extends StatelessWidget {
  const UiUxMissionSummary({
    super.key,
    required this.title,
    required this.instruction,
    this.items,
  });
  final TextEditingController title;
  final TextEditingController instruction;
  final TextEditingController? items;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([title, instruction, ?items]),
    builder: (context, _) => Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pratinjau ringkasan',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              title.text.isEmpty ? 'Judul misi' : title.text,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              instruction.text.isEmpty
                  ? 'Instruksi belum diisi.'
                  : instruction.text,
            ),
            if (items != null) ...[
              const SizedBox(height: 8),
              for (final row
                  in items!.text
                      .split('\n')
                      .where((row) => row.trim().isNotEmpty))
                Text(
                  '? ${row.split('|').length > 1 && row.split('|')[1].trim().isNotEmpty ? row.split('|')[1] : row.split('|').first}',
                ),
            ],
          ],
        ),
      ),
    ),
  );
}
