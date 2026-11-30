class UiUxCaseOption {
  const UiUxCaseOption({required this.id, required this.label});

  final String id;
  final String label;

  factory UiUxCaseOption.fromMap(Map<String, dynamic> map) {
    return UiUxCaseOption(
      id: map['id']?.toString() ?? '',
      label: map['label']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {'id': id, 'label': label};
  }
}

class UiUxCaseStage {
  const UiUxCaseStage({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.options,
    required this.correctAnswers,
  });

  final String id;
  final String title;
  final String description;

  /// selection / order / toggle
  final String type;

  final List<UiUxCaseOption> options;
  final List<String> correctAnswers;

  factory UiUxCaseStage.fromMap(Map<String, dynamic> map) {
    final rawOptions = map['options'] as List? ?? const [];

    return UiUxCaseStage(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      type: map['type']?.toString() ?? 'selection',
      options: [
        for (final item in rawOptions)
          if (item is Map)
            UiUxCaseOption.fromMap(Map<String, dynamic>.from(item)),
      ],
      correctAnswers: (map['correct_answers'] as List? ?? const [])
          .map((item) => item.toString())
          .toList(),
    );
  }
}

class UiUxCaseStudyConfig {
  const UiUxCaseStudyConfig({
    required this.scenario,
    required this.instruction,
    required this.stages,
  });

  final String scenario;
  final String instruction;

  final List<UiUxCaseStage> stages;

  factory UiUxCaseStudyConfig.fromMap(Map<String, dynamic> map) {
    final rawStages = map['stages'] as List? ?? const [];

    return UiUxCaseStudyConfig(
      scenario: map['scenario']?.toString() ?? '',
      instruction: map['instruction']?.toString() ?? '',
      stages: [
        for (final item in rawStages)
          if (item is Map)
            UiUxCaseStage.fromMap(Map<String, dynamic>.from(item)),
      ],
    );
  }

  String? get validationError {
    if (scenario.trim().isEmpty) {
      return 'Scenario wajib diisi.';
    }

    if (stages.isEmpty) {
      return 'Minimal satu stage diperlukan.';
    }

    for (final stage in stages) {
      if (stage.options.isEmpty) {
        return '${stage.title} tidak mempunyai opsi.';
      }

      if (stage.correctAnswers.isEmpty) {
        return '${stage.title} belum mempunyai jawaban.';
      }
    }

    return null;
  }
}
