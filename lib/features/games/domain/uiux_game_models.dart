class UiUxIssue {
  const UiUxIssue({
    required this.id,
    required this.target,
    required this.label,
    required this.category,
    required this.severity,
    required this.explanation,
  });

  final String id;

  /// Area mockup yang harus diklik mahasiswa.
  ///
  /// Target yang didukung:
  /// title
  /// subtitle
  /// email_field
  /// password_field
  /// forgot_password
  /// remember_me
  /// primary_cta
  /// helper_text
  final String target;

  final String label;
  final String category;

  /// 1 = low
  /// 2 = medium
  /// 3 = critical
  final int severity;

  final String explanation;

  factory UiUxIssue.fromMap(Map<String, dynamic> map) {
    return UiUxIssue(
      id: map['id']?.toString() ?? '',
      target: map['target']?.toString() ?? '',
      label: map['label']?.toString() ?? '',
      category: map['category']?.toString() ?? 'Usability',
      severity: (map['severity'] as num?)?.toInt() ?? 1,
      explanation: map['explanation']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'target': target,
      'label': label,
      'category': category,
      'severity': severity,
      'explanation': explanation,
    };
  }
}

class UiUxDistractor {
  const UiUxDistractor({
    required this.id,
    required this.label,
    required this.category,
  });

  final String id;
  final String label;
  final String category;

  factory UiUxDistractor.fromMap(Map<String, dynamic> map) {
    return UiUxDistractor(
      id: map['id']?.toString() ?? '',
      label: map['label']?.toString() ?? '',
      category: map['category']?.toString() ?? 'Visual',
    );
  }

  Map<String, dynamic> toMap() {
    return {'id': id, 'label': label, 'category': category};
  }
}

class UiUxPreview {
  const UiUxPreview({
    required this.title,
    required this.subtitle,
    required this.primaryCta,
    required this.emailLabel,
    required this.passwordLabel,
    required this.showForgotPassword,
    required this.showPasswordToggle,
    required this.showRememberMe,
    required this.helperText,
  });

  final String title;
  final String subtitle;
  final String primaryCta;

  final String emailLabel;
  final String passwordLabel;

  final bool showForgotPassword;
  final bool showPasswordToggle;
  final bool showRememberMe;

  final String helperText;

  factory UiUxPreview.fromMap(Map<String, dynamic> map) {
    return UiUxPreview(
      title: map['title']?.toString() ?? 'Masuk',
      subtitle: map['subtitle']?.toString() ?? '',
      primaryCta: map['primary_cta']?.toString() ?? 'Masuk',
      emailLabel: map['email_label']?.toString() ?? 'Email',
      passwordLabel: map['password_label']?.toString() ?? 'Password',
      showForgotPassword: map['show_forgot_password'] == true,
      showPasswordToggle: map['show_password_toggle'] == true,
      showRememberMe: map['show_remember_me'] == true,
      helperText: map['helper_text']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'subtitle': subtitle,
      'primary_cta': primaryCta,
      'email_label': emailLabel,
      'password_label': passwordLabel,
      'show_forgot_password': showForgotPassword,
      'show_password_toggle': showPasswordToggle,
      'show_remember_me': showRememberMe,
      'helper_text': helperText,
    };
  }
}

class UiUxMission {
  const UiUxMission({
    required this.id,
    required this.title,
    required this.description,
    required this.objective,
    required this.difficulty,
    required this.curriculumOrder,
    required this.xpReward,
    required this.scenario,
    required this.preview,
    required this.issues,
    required this.distractors,
    required this.priorityOrder,
    required this.published,
    required this.gameType,
    required this.configuration,
  });

  static const supportedTargets = <String>{
    'title',
    'subtitle',
    'email_field',
    'password_field',
    'forgot_password',
    'remember_me',
    'primary_cta',
    'helper_text',
  };
  final String gameType;

  final Map<String, dynamic> configuration;
  final String id;

  final String title;
  final String description;
  final String objective;

  final String difficulty;

  final int curriculumOrder;
  final int xpReward;

  final String scenario;

  final UiUxPreview preview;

  final List<UiUxIssue> issues;

  /// Dipertahankan untuk kompatibilitas mission versi lama.
  final List<UiUxDistractor> distractors;

  final List<String> priorityOrder;

  final bool published;

  factory UiUxMission.fromMap(Map<String, dynamic> map) {
    final config = map['configuration'] is Map
        ? Map<String, dynamic>.from(map['configuration'] as Map)
        : <String, dynamic>{};

    final previewMap = config['preview'] is Map
        ? Map<String, dynamic>.from(config['preview'] as Map)
        : <String, dynamic>{};

    final issues = <UiUxIssue>[];

    final rawIssues = config['issues'];

    if (rawIssues is List) {
      for (final item in rawIssues) {
        if (item is Map) {
          issues.add(UiUxIssue.fromMap(Map<String, dynamic>.from(item)));
        }
      }
    }

    final distractors = <UiUxDistractor>[];

    final rawDistractors = config['distractors'];

    if (rawDistractors is List) {
      for (final item in rawDistractors) {
        if (item is Map) {
          distractors.add(
            UiUxDistractor.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final priorityOrder = (config['priority_order'] as List? ?? const [])
        .map((item) => item.toString())
        .where((item) => item.trim().isNotEmpty)
        .toList();

    return UiUxMission(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      objective: map['objective']?.toString() ?? '',
      difficulty: map['difficulty']?.toString() ?? 'beginner',
      curriculumOrder: (map['curriculum_order'] as num?)?.toInt() ?? 1,
      xpReward: (map['xp_reward'] as num?)?.toInt() ?? 20,
      scenario: config['scenario']?.toString() ?? '',
      preview: UiUxPreview.fromMap(previewMap),
      issues: issues,
      distractors: distractors,
      priorityOrder: priorityOrder,
      published: map['is_published'] == true,
      gameType: map['game_type']?.toString() ?? 'design_review',

      configuration: config,
    );
  }

  Map<String, dynamic> toMap() {
    final base = <String, dynamic>{
      'category': 'uiux',
      'game_type': gameType,
      'title': title.trim(),
      'description': description.trim(),
      'objective': objective.trim(),
      'difficulty': difficulty,
      'curriculum_order': curriculumOrder,
      'xp_reward': xpReward,
      'is_published': published,
    };

    if (gameType == 'component_builder' ||
        gameType == 'accessibility_audit' ||
        gameType == 'user_flow_builder' ||
        gameType == 'ux_case_study') {
      return {...base, 'configuration': configuration};
    }

    return {
      ...base,
      'configuration': {
        'schema_version': 2,
        'scenario': scenario.trim(),
        'preview': preview.toMap(),
        'issues': [for (final issue in issues) issue.toMap()],
        'distractors': [
          for (final distractor in distractors) distractor.toMap(),
        ],
        'priority_order': priorityOrder,
      },
    };
  }

  UiUxIssue? issueForTarget(String target) {
    for (final issue in issues) {
      if (issue.target == target) {
        return issue;
      }
    }

    return null;
  }

  String? get validationError {
    if (title.trim().length < 3) {
      return 'Judul mission minimal 3 karakter.';
    }

    if (description.trim().isEmpty) {
      return 'Deskripsi mission wajib diisi.';
    }

    if (objective.trim().isEmpty) {
      return 'Objective mission wajib diisi.';
    }

    if (curriculumOrder < 1 || curriculumOrder > 20) {
      return 'Level mission harus antara 1 sampai 20.';
    }

    if (xpReward < 0 || xpReward > 1000) {
      return 'XP harus antara 0 sampai 1000.';
    }

    if (!const {'beginner', 'intermediate', 'advanced'}.contains(difficulty)) {
      return 'Difficulty mission tidak valid.';
    }

    //
    // COMPONENT BUILDER
    //
    if (gameType == 'component_builder') {
      if (configuration.isEmpty) {
        return 'Configuration Component Builder wajib diisi.';
      }

      final components = configuration['components'];

      final correctOrder = configuration['correct_order'];

      if (components is! List || components.isEmpty) {
        return 'Component Builder harus memiliki komponen.';
      }

      if (correctOrder is! List || correctOrder.isEmpty) {
        return 'Correct order Component Builder belum tersedia.';
      }

      return null;
    }
    if (gameType == 'accessibility_audit') {
      if (configuration.isEmpty) {
        return 'Configuration Accessibility Audit wajib diisi.';
      }

      final tasks = configuration['tasks'];

      if (tasks is! List || tasks.isEmpty) {
        return 'Accessibility Audit harus memiliki task.';
      }

      return null;
    }
    if (gameType == 'user_flow_builder') {
      if (configuration.isEmpty) {
        return 'Configuration User Flow wajib diisi.';
      }

      final nodes = configuration['nodes'];
      final correctOrder = configuration['correct_order'];

      if (nodes is! List || nodes.length < 2) {
        return 'User Flow harus mempunyai minimal dua node.';
      }

      if (correctOrder is! List || correctOrder.length < 2) {
        return 'Correct order User Flow belum lengkap.';
      }

      return null;
    }

    if (gameType == 'ux_case_study') {
      final stages = configuration['stages'];

      if (stages is! List || stages.isEmpty) {
        return 'UX Case Study harus memiliki stage.';
      }

      return null;
    }
    //
    // VISUAL HOTSPOT
    //
    if (scenario.trim().isEmpty) {
      return 'Skenario UI/UX wajib diisi.';
    }

    if (preview.title.trim().isEmpty) {
      return 'Judul mockup wajib diisi.';
    }

    if (preview.primaryCta.trim().isEmpty) {
      return 'Primary CTA wajib diisi.';
    }

    if (preview.emailLabel.trim().isEmpty) {
      return 'Label email wajib diisi.';
    }

    if (preview.passwordLabel.trim().isEmpty) {
      return 'Label password wajib diisi.';
    }

    if (issues.isEmpty) {
      return 'Mission harus mempunyai minimal satu hotspot UI/UX.';
    }

    final ids = <String>{};
    final usedTargets = <String>{};

    for (final issue in issues) {
      if (issue.id.trim().isEmpty) {
        return 'ID masalah UI/UX tidak boleh kosong.';
      }

      if (!ids.add(issue.id)) {
        return 'ID masalah "${issue.id}" duplikat.';
      }

      if (!supportedTargets.contains(issue.target)) {
        return 'Target "${issue.target}" tidak dikenali.';
      }

      if (!usedTargets.add(issue.target)) {
        return 'Target "${issue.target}" digunakan lebih dari satu masalah.';
      }

      if (issue.label.trim().isEmpty) {
        return 'Label masalah UI/UX tidak boleh kosong.';
      }

      if (issue.category.trim().isEmpty) {
        return 'Kategori masalah UI/UX tidak boleh kosong.';
      }

      if (issue.explanation.trim().isEmpty) {
        return 'Penjelasan masalah UI/UX tidak boleh kosong.';
      }

      if (issue.severity < 1 || issue.severity > 3) {
        return 'Severity harus antara 1 sampai 3.';
      }
    }

    if (priorityOrder.isEmpty) {
      return 'Urutan prioritas masalah belum tersedia.';
    }

    for (final id in priorityOrder) {
      if (!ids.contains(id)) {
        return 'Priority order mengandung ID masalah tidak dikenal: $id';
      }
    }

    return null;
  }
}

class UiUxPlayerProgress {
  const UiUxPlayerProgress({
    required this.missionId,
    required this.completed,
    required this.score,
    required this.stars,
    required this.attempts,
    required this.xpAwarded,
    this.lastResult = const {},
  });

  final String missionId;

  final bool completed;

  final int score;
  final int stars;
  final int attempts;
  final int xpAwarded;

  final Map<String, dynamic> lastResult;

  factory UiUxPlayerProgress.fromMap(Map<String, dynamic> map) {
    return UiUxPlayerProgress(
      missionId: map['mission_id']?.toString() ?? '',
      completed: map['completed'] == true,
      score: (map['score'] as num?)?.toInt() ?? 0,
      stars: (map['stars'] as num?)?.toInt() ?? 0,
      attempts: (map['attempts'] as num?)?.toInt() ?? 0,
      xpAwarded: (map['xp_awarded'] as num?)?.toInt() ?? 0,
      lastResult: map['last_result'] is Map
          ? Map<String, dynamic>.from(map['last_result'] as Map)
          : const {},
    );
  }
}
