import 'package:flutter/material.dart';

import '../../domain/programming_program.dart';

const _ink = Color(0xFF132958);
const _blue = Color(0xFF244CC2);
const _background = Color(0xFFF3F6FC);
const _border = Color(0xFFE0E7F5);

const programmingBlockLabels = <String, String>{
  'forward': 'Maju',
  'backward': 'Mundur',
  'left': 'Belok kiri',
  'right': 'Belok kanan',
  'turn_around': 'Putar balik',
  'hello': 'Katakan Halo',
  'repeat': 'Ulangi',
  'repeat_until': 'Ulangi sampai',
  'if': 'Jika',
  'if_else': 'Jika / jika tidak',
  'while': 'Selama',
};

const programmingConditionLabels = <String, String>{
  'path_ahead': 'Jalan depan bebas',
  'path_left': 'Jalan kiri bebas',
  'path_right': 'Jalan kanan bebas',
  'goal_reached': 'Sudah di tujuan',
  'item_here': 'Ada permata di sini',
  'items_remaining': 'Masih ada permata',
};

enum _BlockCategory { motion, looks, control, sensor }

String _categoryTitle(_BlockCategory category) {
  switch (category) {
    case _BlockCategory.motion:
      return 'Gerak';
    case _BlockCategory.looks:
      return 'Tampilan';
    case _BlockCategory.control:
      return 'Kontrol';
    case _BlockCategory.sensor:
      return 'Sensor';
  }
}

String _categorySubtitle(_BlockCategory category) {
  switch (category) {
    case _BlockCategory.motion:
      return 'Gerakkan karakter di arena';
    case _BlockCategory.looks:
      return 'Aksi dan ekspresi karakter';
    case _BlockCategory.control:
      return 'Atur alur dan pengulangan';
    case _BlockCategory.sensor:
      return 'Kondisi yang dibaca program';
  }
}

IconData _categoryIcon(_BlockCategory category) {
  switch (category) {
    case _BlockCategory.motion:
      return Icons.open_with_rounded;
    case _BlockCategory.looks:
      return Icons.chat_bubble_outline_rounded;
    case _BlockCategory.control:
      return Icons.account_tree_outlined;
    case _BlockCategory.sensor:
      return Icons.sensors_outlined;
  }
}

Color _categoryColor(_BlockCategory category) {
  switch (category) {
    case _BlockCategory.motion:
      return const Color(0xFF3F6DE0);
    case _BlockCategory.looks:
      return const Color(0xFF8A5BD7);
    case _BlockCategory.control:
      return const Color(0xFFE39B28);
    case _BlockCategory.sensor:
      return const Color(0xFF20A39E);
  }
}

_BlockCategory _categoryFor(String type) {
  if (const {
    'forward',
    'backward',
    'left',
    'right',
    'turn_around',
  }.contains(type)) {
    return _BlockCategory.motion;
  }

  if (type == 'hello') {
    return _BlockCategory.looks;
  }

  if (const {
    'repeat',
    'repeat_until',
    'if',
    'if_else',
    'while',
  }.contains(type)) {
    return _BlockCategory.control;
  }

  return _BlockCategory.sensor;
}

IconData programmingBlockIcon(String type) {
  switch (type) {
    case 'forward':
      return Icons.arrow_upward_rounded;
    case 'backward':
      return Icons.arrow_downward_rounded;
    case 'left':
      return Icons.turn_left_rounded;
    case 'right':
      return Icons.turn_right_rounded;
    case 'turn_around':
      return Icons.u_turn_left_rounded;
    case 'hello':
      return Icons.chat_bubble_outline_rounded;
    case 'repeat':
      return Icons.repeat_rounded;
    case 'repeat_until':
      return Icons.replay_circle_filled_outlined;
    case 'if':
      return Icons.alt_route_rounded;
    case 'if_else':
      return Icons.call_split_rounded;
    case 'while':
      return Icons.loop_rounded;
    default:
      return Icons.extension_outlined;
  }
}

class _Destination {
  const _Destination([this.ownerId, this.isElse = false]);

  final String? ownerId;
  final bool isElse;

  @override
  bool operator ==(Object other) {
    return other is _Destination &&
        other.ownerId == ownerId &&
        other.isElse == isElse;
  }

  @override
  int get hashCode => Object.hash(ownerId, isElse);
}

class _BlockDrag {
  const _BlockDrag(this.block, {this.existing = false});

  final ProgrammingBlock block;
  final bool existing;
}

class ProgrammingWorkspace extends StatefulWidget {
  const ProgrammingWorkspace({
    required this.program,
    required this.allowedBlocks,
    required this.onChanged,
    this.enabled = true,
    this.activeBlockId,
    this.maxBlocks = 100,
    this.maxNestingDepth = 6,
    this.maxRepeatCount = 20,
    super.key,
  });

  final List<ProgrammingBlock> program;
  final List<String> allowedBlocks;
  final ValueChanged<List<ProgrammingBlock>> onChanged;

  final bool enabled;
  final String? activeBlockId;

  final int maxBlocks;
  final int maxNestingDepth;
  final int maxRepeatCount;

  @override
  State<ProgrammingWorkspace> createState() => _ProgrammingWorkspaceState();
}

class _ProgrammingWorkspaceState extends State<ProgrammingWorkspace> {
  _Destination _selected = const _Destination();

  int _nextId = 0;

  @override
  void didUpdateWidget(ProgrammingWorkspace oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (_selected.ownerId != null &&
        !_containsId(widget.program, _selected.ownerId!)) {
      _selected = const _Destination();
    }
  }

  bool _containsId(List<ProgrammingBlock> blocks, String id) {
    for (final block in blocks) {
      if (block.id == id) {
        return true;
      }

      if (_containsId(block.body, id)) {
        return true;
      }

      if (_containsId(block.elseBody, id)) {
        return true;
      }
    }

    return false;
  }

  int _count(List<ProgrammingBlock> blocks) {
    var total = 0;

    for (final block in blocks) {
      total += 1;
      total += _count(block.body);
      total += _count(block.elseBody);
    }

    return total;
  }

  int _depth(List<ProgrammingBlock> blocks) {
    var depth = 0;

    for (final block in blocks) {
      final bodyDepth = _depth(block.body);

      final elseDepth = _depth(block.elseBody);

      final childDepth = bodyDepth > elseDepth ? bodyDepth : elseDepth;

      final value = 1 + childDepth;

      if (value > depth) {
        depth = value;
      }
    }

    return depth;
  }

  void _message(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _commit(List<ProgrammingBlock> next) {
    if (!widget.enabled) {
      return;
    }

    if (_count(next) > widget.maxBlocks) {
      _message('Maksimal ${widget.maxBlocks} blok untuk misi ini.');

      return;
    }

    if (_depth(next) > widget.maxNestingDepth) {
      _message(
        'Blok bersarang maksimal '
        '${widget.maxNestingDepth} tingkat.',
      );

      return;
    }

    widget.onChanged(next);
  }

  List<ProgrammingBlock> _changeList(
    List<ProgrammingBlock> blocks,
    _Destination destination,
    List<ProgrammingBlock> Function(List<ProgrammingBlock>) edit,
  ) {
    if (destination.ownerId == null) {
      return edit(List.of(blocks));
    }

    return blocks.map((block) {
      if (block.id == destination.ownerId) {
        if (destination.isElse) {
          return block.copyWith(elseBody: edit(List.of(block.elseBody)));
        }

        return block.copyWith(body: edit(List.of(block.body)));
      }

      return block.copyWith(
        body: _changeList(block.body, destination, edit),
        elseBody: _changeList(block.elseBody, destination, edit),
      );
    }).toList();
  }

  List<ProgrammingBlock> _remove(List<ProgrammingBlock> blocks, String id) {
    return blocks
        .where((block) => block.id != id)
        .map(
          (block) => block.copyWith(
            body: _remove(block.body, id),
            elseBody: _remove(block.elseBody, id),
          ),
        )
        .toList();
  }

  ProgrammingBlock _newBlock(String type) {
    String id;

    do {
      id = 'workspace-${_nextId++}';
    } while (_containsId(widget.program, id));

    return ProgrammingBlock(type: type, id: id);
  }

  bool _canDrop(_BlockDrag drag, _Destination destination) {
    if (!widget.enabled) {
      return false;
    }

    if (destination.ownerId == null) {
      return true;
    }

    if (drag.block.id == destination.ownerId) {
      return false;
    }

    return !_containsId([
      ...drag.block.body,
      ...drag.block.elseBody,
    ], destination.ownerId!);
  }

  void _insert(_BlockDrag drag, _Destination destination, {String? beforeId}) {
    if (!_canDrop(drag, destination)) {
      _message('Blok tidak dapat dimasukkan ke dalam dirinya sendiri.');

      return;
    }

    final block = drag.existing ? drag.block : _newBlock(drag.block.type);

    if (block.id == beforeId) {
      return;
    }

    final next = drag.existing
        ? _remove(widget.program, block.id!)
        : widget.program;

    _commit(
      _changeList(next, destination, (siblings) {
        final index = beforeId == null
            ? siblings.length
            : siblings.indexWhere((entry) => entry.id == beforeId);

        siblings.insert(index < 0 ? siblings.length : index, block);

        return siblings;
      }),
    );
  }

  void _updateBlock(ProgrammingBlock replacement) {
    List<ProgrammingBlock> update(List<ProgrammingBlock> blocks) {
      return blocks.map((block) {
        if (block.id == replacement.id) {
          return replacement;
        }

        return block.copyWith(
          body: update(block.body),
          elseBody: update(block.elseBody),
        );
      }).toList();
    }

    _commit(update(widget.program));
  }

  Widget _dragFeedback(ProgrammingBlock block) {
    final category = _categoryFor(block.type);

    final color = _categoryColor(category);

    return Material(
      color: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 220),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(13),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              programmingBlockIcon(block.type),
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                programmingBlockLabels[block.type] ?? block.type,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.none,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dropLine(_Destination destination, {String? beforeId}) {
    return DragTarget<_BlockDrag>(
      onWillAcceptWithDetails: (details) => _canDrop(details.data, destination),
      onAcceptWithDetails: (details) =>
          _insert(details.data, destination, beforeId: beforeId),
      builder: (context, candidates, rejected) {
        final active = candidates.isNotEmpty;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: active ? 32 : 8,
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: active ? _blue.withValues(alpha: 0.08) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: active ? Border.all(color: _blue) : null,
          ),
          alignment: Alignment.center,
          child: active
              ? const Text(
                  'Letakkan di sini',
                  style: TextStyle(
                    color: _blue,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                )
              : null,
        );
      },
    );
  }

  Widget _programContainer(
    List<ProgrammingBlock> blocks,
    _Destination destination,
    String label,
    String path,
  ) {
    final selected = _selected == destination;

    return DragTarget<_BlockDrag>(
      onWillAcceptWithDetails: (details) => _canDrop(details.data, destination),
      onAcceptWithDetails: (details) => _insert(details.data, destination),
      builder: (context, candidates, rejected) {
        final hovering = candidates.isNotEmpty;

        final invalid = rejected.isNotEmpty;

        return AnimatedContainer(
          key: ValueKey('workspace-$path'),
          duration: const Duration(milliseconds: 140),
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: invalid
                ? const Color(0xFFFFEFEF)
                : hovering
                ? const Color(0xFFF2F6FF)
                : selected
                ? const Color(0xFFF7F9FF)
                : Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected || hovering ? _blue : _border,
              width: selected ? 1.7 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: !widget.enabled
                    ? null
                    : () {
                        setState(() {
                          _selected = destination;
                        });
                      },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        selected
                            ? Icons.radio_button_checked_rounded
                            : Icons.add_circle_outline_rounded,
                        size: 18,
                        color: selected ? _blue : _ink.withValues(alpha: 0.55),
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            color: selected ? _blue : _ink,
                            fontSize: 12,
                            fontWeight: selected
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      if (selected)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _blue.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'Aktif',
                            style: TextStyle(
                              color: _blue,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              if (blocks.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Column(
                    children: [
                      Icon(
                        Icons.south_rounded,
                        size: 20,
                        color: _ink.withValues(alpha: 0.28),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'Ketuk blok di palet atau seret ke area ini.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: _ink.withValues(alpha: 0.55),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

              for (var i = 0; i < blocks.length; i++) ...[
                _dropLine(destination, beforeId: blocks[i].id),
                _block(blocks[i], blocks, i, destination, '$path.${i + 1}'),
              ],

              _dropLine(destination),
            ],
          ),
        );
      },
    );
  }

  Widget _block(
    ProgrammingBlock block,
    List<ProgrammingBlock> siblings,
    int index,
    _Destination parent,
    String path,
  ) {
    final category = _categoryFor(block.type);

    final color = _categoryColor(category);

    final active = widget.activeBlockId == block.id;

    final control = const {
      'repeat',
      'repeat_until',
      'if',
      'if_else',
      'while',
    }.contains(block.type);

    final label = programmingBlockLabels[block.type] ?? block.type;

    final rawNumber = path.startsWith('root.') ? path.substring(5) : path;

    final visibleNumber = rawNumber
        .replaceAll('.body', '')
        .replaceAll('.else', 'B');

    return AnimatedContainer(
      key: ValueKey('block-${block.id}'),
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: active ? color.withValues(alpha: 0.13) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? color : color.withValues(alpha: 0.28),
          width: active ? 2 : 1,
        ),
        boxShadow: [
          if (active)
            BoxShadow(
              color: color.withValues(alpha: 0.12),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: active ? 0.11 : 0.06),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(13),
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final heading = Row(
                  children: [
                    Draggable<_BlockDrag>(
                      data: _BlockDrag(block, existing: true),
                      maxSimultaneousDrags: widget.enabled ? 1 : 0,
                      feedback: _dragFeedback(block),
                      child: MouseRegion(
                        cursor: SystemMouseCursors.grab,
                        child: Padding(
                          padding: const EdgeInsets.all(5),
                          child: Icon(
                            active
                                ? Icons.play_arrow_rounded
                                : Icons.drag_indicator_rounded,
                            color: color,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        programmingBlockIcon(block.type),
                        color: Colors.white,
                        size: 17,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            label,
                            style: const TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            '${_categoryTitle(category)} · Blok $visibleNumber',
                            style: TextStyle(
                              color: _ink.withValues(alpha: 0.5),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
                final actions = <Widget>[
                  IconButton(
                    tooltip: 'Naikkan blok',
                    visualDensity: VisualDensity.compact,
                    onPressed: !widget.enabled || index == 0
                        ? null
                        : () {
                            _commit(
                              _changeList(widget.program, parent, (items) {
                                items.insert(index - 1, items.removeAt(index));

                                return items;
                              }),
                            );
                          },
                    icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 19),
                  ),
                  IconButton(
                    tooltip: 'Turunkan blok',
                    visualDensity: VisualDensity.compact,
                    onPressed: !widget.enabled || index == siblings.length - 1
                        ? null
                        : () {
                            _commit(
                              _changeList(widget.program, parent, (items) {
                                items.insert(index + 1, items.removeAt(index));

                                return items;
                              }),
                            );
                          },
                    icon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 19,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Hapus blok',
                    visualDensity: VisualDensity.compact,
                    onPressed: !widget.enabled
                        ? null
                        : () {
                            _commit(_remove(widget.program, block.id!));
                          },
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ];
                if (constraints.maxWidth < 320) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      heading,
                      Align(
                        alignment: Alignment.centerRight,
                        child: Wrap(children: actions),
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: heading),
                    ...actions,
                  ],
                );
              },
            ),
          ),

          if (block.type == 'repeat')
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Ulangi sebanyak',
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Kurangi pengulangan',
                    onPressed: !widget.enabled || block.count <= 1
                        ? null
                        : () {
                            _updateBlock(
                              block.copyWith(count: block.count - 1),
                            );
                          },
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                  ),
                  Container(
                    width: 42,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _background,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '${block.count}',
                      key: ValueKey('repeat-${block.id}'),
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tambah pengulangan',
                    onPressed:
                        !widget.enabled || block.count >= widget.maxRepeatCount
                        ? null
                        : () {
                            _updateBlock(
                              block.copyWith(count: block.count + 1),
                            );
                          },
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                ],
              ),
            ),

          if (block.usesCondition)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: DropdownButtonFormField<String>(
                key: ValueKey('condition-${block.id}'),
                initialValue: block.condition,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Kondisi',
                  prefixIcon: const Icon(Icons.sensors_outlined, size: 18),
                  filled: true,
                  fillColor: _background,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: [
                  for (final entry in programmingConditionLabels.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: !widget.enabled
                    ? null
                    : (value) {
                        if (value != null) {
                          _updateBlock(block.copyWith(condition: value));
                        }
                      },
              ),
            ),

          if (control)
            Padding(
              padding: const EdgeInsets.all(12),
              child: _programContainer(
                block.body,
                _Destination(block.id),
                _bodyLabel(block.type, visibleNumber),
                '$rawNumber.body',
              ),
            ),

          if (block.type == 'if_else')
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: _programContainer(
                block.elseBody,
                _Destination(block.id, true),
                'Jika tidak',
                '$rawNumber.else',
              ),
            ),
        ],
      ),
    );
  }

  String _bodyLabel(String type, String number) {
    switch (type) {
      case 'repeat':
        return 'Blok yang diulang';
      case 'repeat_until':
        return 'Ulangi blok ini sampai kondisi benar';
      case 'while':
        return 'Jalankan selama kondisi benar';
      case 'if':
      case 'if_else':
        return 'Jika kondisi benar';
      default:
        return 'Isi blok $number';
    }
  }

  List<String> _blocksForCategory(_BlockCategory category) {
    return widget.allowedBlocks
        .where(
          (type) =>
              programmingBlockLabels.containsKey(type) &&
              _categoryFor(type) == category,
        )
        .toList();
  }

  Widget _paletteBlock(String type) {
    final category = _categoryFor(type);

    final color = _categoryColor(category);

    final block = ProgrammingBlock(type: type);

    final item = InkWell(
      key: ValueKey('palette-$type'),
      borderRadius: BorderRadius.circular(12),
      onTap: !widget.enabled
          ? null
          : () {
              _insert(_BlockDrag(block), _selected);
            },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                programmingBlockIcon(type),
                color: Colors.white,
                size: 17,
              ),
            ),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                programmingBlockLabels[type]!,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.add_rounded, size: 17, color: color),
          ],
        ),
      ),
    );

    return Draggable<_BlockDrag>(
      data: _BlockDrag(block),
      maxSimultaneousDrags: widget.enabled ? 1 : 0,
      feedback: _dragFeedback(block),
      childWhenDragging: Opacity(opacity: 0.45, child: item),
      child: item,
    );
  }

  Widget _paletteCategory(_BlockCategory category) {
    final blocks = _blocksForCategory(category);

    if (blocks.isEmpty) {
      return const SizedBox.shrink();
    }

    final color = _categoryColor(category);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(_categoryIcon(category), color: color, size: 18),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _categoryTitle(category),
                      style: const TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      _categorySubtitle(category),
                      style: TextStyle(
                        color: _ink.withValues(alpha: 0.5),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final type in blocks) _paletteBlock(type)],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final blockCount = _count(widget.program);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _blue.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.extension_rounded, color: _blue),
                ),
                const SizedBox(width: 11),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Blok perintah',
                        style: TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Ketuk atau seret blok ke program.',
                        style: TextStyle(
                          color: Color(0xFF66718A),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: _border),

          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                _paletteCategory(_BlockCategory.motion),
                _paletteCategory(_BlockCategory.looks),
                _paletteCategory(_BlockCategory.control),
              ],
            ),
          ),

          Container(height: 8, color: _background),

          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Program kamu',
                            style: TextStyle(
                              color: _ink,
                              fontWeight: FontWeight.w900,
                              fontSize: 16,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Susun urutan instruksi dari atas ke bawah.',
                            style: TextStyle(
                              color: Color(0xFF66718A),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: blockCount >= widget.maxBlocks
                            ? const Color(0xFFFFEEEE)
                            : _background,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$blockCount/${widget.maxBlocks} blok',
                        style: TextStyle(
                          color: blockCount >= widget.maxBlocks
                              ? Colors.red.shade700
                              : _ink,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      tooltip: 'Bersihkan program',
                      onPressed: !widget.enabled || widget.program.isEmpty
                          ? null
                          : () {
                              _commit([]);
                            },
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                ),

                const SizedBox(height: 13),

                LayoutBuilder(
                  builder: (context, constraints) {
                    final requiredWidth = 230.0 + _depth(widget.program) * 34;

                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: constraints.maxWidth > requiredWidth
                            ? constraints.maxWidth
                            : requiredWidth,
                        child: _programContainer(
                          widget.program,
                          const _Destination(),
                          'Program utama',
                          'root',
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
