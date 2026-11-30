class UiUxAccessibilityTask {
  const UiUxAccessibilityTask({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.currentValue,
    required this.targetValue,
    required this.minValue,
    required this.maxValue,
    required this.unit,
    required this.enabled,
    required this.expectedEnabled,
  });

  final String id;

  final String title;

  final String description;

  /// slider / toggle
  final String type;

  final double currentValue;
  final double targetValue;

  final double minValue;
  final double maxValue;

  final String unit;

  final bool enabled;
  final bool expectedEnabled;

  factory UiUxAccessibilityTask.fromMap(Map<String, dynamic> map) {
    for (final field in ['id', 'title', 'description', 'type', 'unit']) {
      if (map[field] != null && map[field] is! String) {
        throw FormatException('Task $field harus berupa teks.');
      }
    }

    for (final field in [
      'current_value',
      'target_value',
      'min_value',
      'max_value',
    ]) {
      if (map[field] != null && map[field] is! num) {
        throw FormatException('Task $field harus berupa angka.');
      }
    }

    for (final field in ['enabled', 'expected_enabled']) {
      if (map[field] != null && map[field] is! bool) {
        throw FormatException('Task $field harus true atau false.');
      }
    }

    return UiUxAccessibilityTask(
      id: map['id'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      type: map['type'] as String? ?? '',
      currentValue: (map['current_value'] as num?)?.toDouble() ?? 0,
      targetValue: (map['target_value'] as num?)?.toDouble() ?? 0,
      minValue: (map['min_value'] as num?)?.toDouble() ?? 0,
      maxValue: (map['max_value'] as num?)?.toDouble() ?? 100,
      unit: map['unit'] as String? ?? '',
      enabled: map['enabled'] == true,
      expectedEnabled: map['expected_enabled'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'type': type,
      'current_value': currentValue,
      'target_value': targetValue,
      'min_value': minValue,
      'max_value': maxValue,
      'unit': unit,
      'enabled': enabled,
      'expected_enabled': expectedEnabled,
    };
  }
}

class UiUxAccessibilityConfig {
  const UiUxAccessibilityConfig({
    required this.instruction,
    required this.screenTitle,
    required this.tasks,
  });

  final String instruction;

  final String screenTitle;

  final List<UiUxAccessibilityTask> tasks;

  factory UiUxAccessibilityConfig.fromMap(Map<String, dynamic> map) {
    final rawTasks = map['tasks'];

    if (rawTasks != null && rawTasks is! List) {
      throw const FormatException('Tasks harus berupa daftar.');
    }

    final tasks = <UiUxAccessibilityTask>[];

    for (final raw in rawTasks as List? ?? const []) {
      if (raw is! Map || raw.keys.any((key) => key is! String)) {
        throw const FormatException('Data task harus berupa objek.');
      }

      tasks.add(UiUxAccessibilityTask.fromMap(Map<String, dynamic>.from(raw)));
    }

    for (final field in ['instruction', 'screen_title']) {
      if (map[field] != null && map[field] is! String) {
        throw FormatException('$field harus berupa teks.');
      }
    }

    return UiUxAccessibilityConfig(
      instruction:
          map['instruction'] as String? ?? 'Perbaiki masalah accessibility.',
      screenTitle: map['screen_title'] as String? ?? 'Accessibility Audit',
      tasks: tasks,
    );
  }

  String? get validationError {
    if (instruction.trim().isEmpty) {
      return 'Instruction wajib diisi.';
    }

    if (tasks.isEmpty) {
      return 'Minimal satu accessibility task diperlukan.';
    }

    final ids = <String>{};

    for (final task in tasks) {
      if (task.id.trim().isEmpty) {
        return 'Task ID tidak boleh kosong.';
      }

      if (!ids.add(task.id)) {
        return 'Task ID ${task.id} duplikat.';
      }

      if (!const {'slider', 'toggle'}.contains(task.type)) {
        return 'Task type ${task.type} tidak valid.';
      }

      if (task.title.trim().isEmpty) {
        return 'Task title wajib diisi.';
      }

      if (task.type == 'slider') {
        if (!task.currentValue.isFinite ||
            !task.targetValue.isFinite ||
            !task.minValue.isFinite ||
            !task.maxValue.isFinite) {
          return 'Nilai slider ${task.id} harus berupa angka finite.';
        }

        if (task.maxValue <= task.minValue ||
            !(task.maxValue - task.minValue).isFinite) {
          return 'Range slider ${task.id} harus finite dengan max lebih besar dari min.';
        }

        if (task.currentValue < task.minValue ||
            task.currentValue > task.maxValue) {
          return 'Nilai awal slider ${task.id} harus berada dalam range.';
        }

        if (task.targetValue < task.minValue ||
            task.targetValue > task.maxValue) {
          return 'Target slider ${task.id} harus berada dalam range.';
        }
      }
    }

    return null;
  }
}
