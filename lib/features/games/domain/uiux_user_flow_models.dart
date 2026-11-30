class UiUxFlowNode {
  const UiUxFlowNode({
    required this.id,
    required this.label,
    required this.type,
    required this.required,
  });

  final String id;
  final String label;
  final String type;
  final bool required;

  factory UiUxFlowNode.fromMap(Map<String, dynamic> map) {
    return UiUxFlowNode(
      id: map['id']?.toString() ?? '',
      label: map['label']?.toString() ?? '',
      type: map['type']?.toString() ?? 'screen',
      required: map['required'] != false,
    );
  }

  Map<String, dynamic> toMap() {
    return {'id': id, 'label': label, 'type': type, 'required': required};
  }
}

class UiUxUserFlowConfig {
  const UiUxUserFlowConfig({
    required this.instruction,
    required this.scenario,
    required this.nodes,
    required this.correctOrder,
  });

  final String instruction;
  final String scenario;

  final List<UiUxFlowNode> nodes;
  final List<String> correctOrder;

  factory UiUxUserFlowConfig.fromMap(Map<String, dynamic> map) {
    final rawNodes = map['nodes'] as List? ?? const [];

    final nodes = <UiUxFlowNode>[];

    for (final item in rawNodes) {
      if (item is Map) {
        nodes.add(UiUxFlowNode.fromMap(Map<String, dynamic>.from(item)));
      }
    }

    final correctOrder = (map['correct_order'] as List? ?? const [])
        .map((item) => item.toString())
        .where((item) => item.isNotEmpty)
        .toList();

    return UiUxUserFlowConfig(
      instruction:
          map['instruction']?.toString() ?? 'Susun user flow yang benar.',
      scenario: map['scenario']?.toString() ?? '',
      nodes: nodes,
      correctOrder: correctOrder,
    );
  }

  UiUxFlowNode? nodeById(String id) {
    for (final node in nodes) {
      if (node.id == id) {
        return node;
      }
    }

    return null;
  }

  String? get validationError {
    if (instruction.trim().isEmpty) {
      return 'Instruction wajib diisi.';
    }

    if (scenario.trim().isEmpty) {
      return 'Scenario wajib diisi.';
    }

    if (nodes.length < 2) {
      return 'Minimal dua node diperlukan.';
    }

    if (correctOrder.length < 2) {
      return 'Correct order belum lengkap.';
    }

    final ids = <String>{};

    for (final node in nodes) {
      if (node.id.trim().isEmpty) {
        return 'Node ID tidak boleh kosong.';
      }

      if (!ids.add(node.id)) {
        return 'Node ID ${node.id} duplikat.';
      }

      if (node.label.trim().isEmpty) {
        return 'Label node tidak boleh kosong.';
      }
    }

    for (final id in correctOrder) {
      if (!ids.contains(id)) {
        return 'Correct order mengandung node tidak dikenal: $id';
      }
    }

    return null;
  }
}
