class UiUxBuilderComponent {
  const UiUxBuilderComponent({
    required this.id,
    required this.label,
    required this.type,
    required this.required,
  });

  final String id;
  final String label;
  final String type;
  final bool required;

  factory UiUxBuilderComponent.fromMap(Map<String, dynamic> map) {
    for (final field in ['id', 'label', 'type']) {
      if (map[field] != null && map[field] is! String) {
        throw FormatException('Component $field harus berupa teks.');
      }
    }

    if (map['required'] != null && map['required'] is! bool) {
      throw const FormatException('Component required harus true atau false.');
    }

    return UiUxBuilderComponent(
      id: map['id'] as String? ?? '',
      label: map['label'] as String? ?? '',
      type: map['type'] as String? ?? '',
      required: map['required'] != false,
    );
  }

  Map<String, dynamic> toMap() {
    return {'id': id, 'label': label, 'type': type, 'required': required};
  }
}

class UiUxComponentBuilderConfig {
  const UiUxComponentBuilderConfig({
    required this.instruction,
    required this.screenTitle,
    required this.components,
    required this.correctOrder,
  });

  final String instruction;
  final String screenTitle;

  final List<UiUxBuilderComponent> components;

  final List<String> correctOrder;

  factory UiUxComponentBuilderConfig.fromMap(Map<String, dynamic> map) {
    final rawComponents = map['components'];

    if (rawComponents != null && rawComponents is! List) {
      throw const FormatException('Components harus berupa daftar.');
    }

    final components = <UiUxBuilderComponent>[];

    for (final item in rawComponents as List? ?? const []) {
      if (item is! Map || item.keys.any((key) => key is! String)) {
        throw const FormatException('Data component harus berupa objek.');
      }

      components.add(
        UiUxBuilderComponent.fromMap(Map<String, dynamic>.from(item)),
      );
    }

    final rawOrder = map['correct_order'];

    if (rawOrder != null && rawOrder is! List) {
      throw const FormatException('Correct order harus berupa daftar.');
    }

    final order = <String>[];

    for (final item in rawOrder as List? ?? const []) {
      if (item is! String) {
        throw const FormatException('ID correct order harus berupa teks.');
      }

      order.add(item);
    }

    for (final field in ['instruction', 'screen_title']) {
      if (map[field] != null && map[field] is! String) {
        throw FormatException('$field harus berupa teks.');
      }
    }

    return UiUxComponentBuilderConfig(
      instruction:
          map['instruction'] as String? ??
          'Susun komponen menjadi antarmuka yang benar.',
      screenTitle: map['screen_title'] as String? ?? 'Preview',
      components: components,
      correctOrder: order,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'schema_version': 3,
      'instruction': instruction,
      'screen_title': screenTitle,
      'components': [for (final component in components) component.toMap()],
      'correct_order': correctOrder,
    };
  }

  String? get validationError {
    if (instruction.trim().isEmpty) {
      return 'Instruction wajib diisi.';
    }

    if (components.isEmpty) {
      return 'Minimal satu komponen harus tersedia.';
    }

    if (correctOrder.isEmpty) {
      return 'Correct order belum tersedia.';
    }

    for (final component in components) {
      if (component.id.trim().isEmpty) {
        return 'ID component tidak boleh kosong.';
      }

      if (component.label.trim().isEmpty) {
        return 'Label component wajib diisi.';
      }

      if (component.type.trim().isEmpty) {
        return 'Type component wajib diisi.';
      }
    }

    final ids = components.map((component) => component.id).toSet();

    if (ids.length != components.length) {
      return 'ID component tidak boleh duplikat.';
    }

    if (correctOrder.toSet().length != correctOrder.length) {
      return 'Correct order tidak boleh mengandung ID component duplikat.';
    }

    for (final id in correctOrder) {
      if (!ids.contains(id)) {
        return 'Correct order mengandung component tidak dikenal: $id';
      }
    }

    return null;
  }

  UiUxBuilderComponent? componentById(String id) {
    for (final component in components) {
      if (component.id == id) {
        return component;
      }
    }

    return null;
  }
}
