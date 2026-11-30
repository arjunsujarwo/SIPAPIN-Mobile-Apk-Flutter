/// The five question-based arenas. Programming uses its own board simulator.
class ArenaQuizCategory {
  const ArenaQuizCategory({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.description,
  });

  final String id;
  final String title;
  final String subtitle;
  final String description;

  static const values = <ArenaQuizCategory>[
    ArenaQuizCategory(
      id: 'database',
      title: 'Database',
      subtitle: 'Kelola data dengan tepat',
      description:
          'Pecahkan skenario SQL, relasi tabel, dan integritas basis data.',
    ),
    ArenaQuizCategory(
      id: 'uiux',
      title: 'UI/UX Design',
      subtitle: 'Pahami kebutuhan pengguna',
      description:
          'Pilih solusi desain antarmuka, aksesibilitas, dan pengalaman pengguna.',
    ),
    ArenaQuizCategory(
      id: 'analyst',
      title: 'System Analyst',
      subtitle: 'Ubah kebutuhan menjadi solusi',
      description:
          'Analisis kebutuhan, proses bisnis, dan rancangan sistem informasi.',
    ),
    ArenaQuizCategory(
      id: 'security',
      title: 'Cyber Security',
      subtitle: 'Lindungi sistem dan informasi',
      description:
          'Latih keputusan tentang keamanan akun, akses, dan penanganan ancaman.',
    ),
    ArenaQuizCategory(
      id: 'analytics',
      title: 'Data Analytics',
      subtitle: 'Temukan makna di balik data',
      description:
          'Tafsirkan metrik, pilih visualisasi, dan ambil keputusan berdasarkan data.',
    ),
  ];

  static ArenaQuizCategory? fromId(String id) {
    for (final category in values) {
      if (category.id == id) return category;
    }
    return null;
  }
}

class ArenaQuizQuestion {
  const ArenaQuizQuestion({
    required this.id,
    required this.category,
    required this.title,
    required this.prompt,
    required this.options,
    required this.level,
    required this.xp,
    required this.published,
    this.correctIndex,
    this.explanation = '',
  });

  final String id;
  final String category;
  final String title;
  final String prompt;
  final List<String> options;
  final int? correctIndex;
  final String explanation;
  final int level;
  final int xp;
  final bool published;

  factory ArenaQuizQuestion.fromMap(Map<String, dynamic> map) =>
      ArenaQuizQuestion(
        id: map['id'].toString(),
        category: map['category'].toString(),
        title: map['title'].toString(),
        prompt: map['prompt'].toString(),
        options: List<String>.from(map['options'] as List),
        correctIndex: (map['correct_index'] as num?)?.toInt(),
        explanation: map['explanation']?.toString() ?? '',
        level: (map['level_number'] as num).toInt(),
        xp: (map['xp_reward'] as num).toInt(),
        published: map['is_published'] == true,
      );

  Map<String, dynamic> toMap() => {
    'category': category,
    'title': title.trim(),
    'prompt': prompt.trim(),
    'options': options.map((option) => option.trim()).toList(),
    'correct_index': correctIndex,
    'explanation': explanation.trim(),
    'level_number': level,
    'xp_reward': xp,
    'is_published': published,
  };

  /// Authoring validation. Student listings deliberately omit the answer and
  /// therefore must not use this getter to determine whether a question loads.
  String? get validationError {
    if (ArenaQuizCategory.fromId(category) == null) {
      return 'Kategori arena tidak dikenal.';
    }
    if (title.trim().length < 3 || title.trim().length > 120) {
      return 'Judul soal harus berisi 3 sampai 120 karakter.';
    }
    if (prompt.trim().length < 3 || prompt.trim().length > 4000) {
      return 'Skenario soal harus berisi 3 sampai 4000 karakter.';
    }
    if (options.length < 2 || options.length > 6) {
      return 'Soal harus memiliki 2 sampai 6 pilihan jawaban.';
    }
    final normalizedOptions = options.map((option) => option.trim()).toList();
    if (normalizedOptions.any(
      (option) => option.isEmpty || option.length > 500,
    )) {
      return 'Setiap pilihan wajib diisi dan maksimal 500 karakter.';
    }
    if (normalizedOptions.toSet().length != options.length) {
      return 'Pilihan jawaban tidak boleh duplikat.';
    }
    final answer = correctIndex;
    if (answer == null || answer < 0 || answer >= options.length) {
      return 'Pilih satu kunci jawaban yang valid.';
    }
    if (explanation.trim().length > 2000) {
      return 'Pembahasan maksimal 2000 karakter.';
    }
    if (level < 1 || level > 9999) {
      return 'Nomor level harus 1 sampai 9999.';
    }
    if (xp < 0 || xp > 1000) {
      return 'Hadiah XP harus 0 sampai 1000.';
    }
    return null;
  }
}

class ArenaQuizProgress {
  const ArenaQuizProgress({
    required this.userId,
    required this.questionId,
    required this.completedAt,
    required this.xpAwarded,
    this.playerName = '',
    this.questionTitle = '',
    this.category = '',
  });

  final String userId;
  final String questionId;
  final DateTime completedAt;
  final int xpAwarded;
  final String playerName;
  final String questionTitle;
  final String category;

  factory ArenaQuizProgress.fromMap(Map<String, dynamic> map) =>
      ArenaQuizProgress(
        userId: map['user_id'].toString(),
        questionId: map['question_id'].toString(),
        completedAt: DateTime.parse(map['completed_at'].toString()),
        xpAwarded: (map['xp_awarded'] as num).toInt(),
        playerName: map['player_name']?.toString() ?? '',
        questionTitle: map['question_title']?.toString() ?? '',
        category: map['category']?.toString() ?? '',
      );
}
