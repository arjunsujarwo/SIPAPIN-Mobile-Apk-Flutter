class LessonReflection {
  const LessonReflection({
    required this.role,
    required this.prompt,
    required this.inspiration,
  });

  final String role;
  final String prompt;
  final String inspiration;

  factory LessonReflection.fromMap(Map<String, dynamic> map) =>
      LessonReflection(
        role: map['role'] is String ? (map['role'] as String).trim() : '',
        prompt: map['prompt'] is String ? (map['prompt'] as String).trim() : '',
        inspiration: map['inspiration'] is String
            ? (map['inspiration'] as String).trim()
            : '',
      );

  Map<String, dynamic> toJson() => {
    'role': role,
    'prompt': prompt,
    'inspiration': inspiration,
  };

  static const defaults = <LessonReflection>[
    LessonReflection(
      role: 'Analis sistem',
      prompt:
          'Saat pengisian KRS, mahasiswa mengantre karena persetujuan '
          'dosen masih lewat chat. Siapa saja pengguna sistem ini dan '
          'bagian proses mana yang perlu diperbaiki lebih dulu?',
      inspiration:
          'Petakan mahasiswa, dosen pembimbing, dan bagian akademik. '
          'Gambarkan alur pengajuan hingga persetujuan, lalu tentukan '
          'kebutuhan utama: status pengajuan yang bisa dilacak semua pihak.',
    ),
    LessonReflection(
      role: 'Perancang data',
      prompt:
          'Dalam sistem KRS, satu mahasiswa mengambil beberapa mata '
          'kuliah dan setiap kelas memiliki kuota. Data apa yang perlu '
          'dipisahkan agar riwayat studi tetap rapi?',
      inspiration:
          'Pisahkan mahasiswa, mata kuliah, kelas, dan pengambilan '
          'KRS. Hubungkan dengan ID yang konsisten. Cegah pengambilan '
          'kelas ganda untuk mahasiswa yang sama pada semester yang sama.',
    ),
    LessonReflection(
      role: 'Pengembang',
      prompt:
          'Dua mahasiswa memilih kursi terakhir di kelas yang sama '
          'secara bersamaan. Bagaimana sistem KRS memeriksa kuota '
          'dan memberi informasi yang jelas kepada keduanya?',
      inspiration:
          'Periksa dan simpan pengambilan kelas dalam satu '
          'transaksi di server. Jika kursi sudah terisi, tampilkan pesan '
          'yang jelas dan tawarkan kelas lain. Uji dua permintaan bersamaan.',
    ),
  ];
}

class CourseLesson {
  const CourseLesson({
    required this.id,
    required this.title,
    required this.description,
    required this.contentText,
    required this.sortOrder,
    required this.isCompleted,
    this.videoUrl,
    this.resourceUrl,
    this.reflectionPrompts = const [],
    this.isPublished = true,
  });

  final String id;
  final String title;
  final String description;
  final String contentText;
  final int sortOrder;
  final bool isCompleted;
  final String? videoUrl;
  final String? resourceUrl;
  final List<LessonReflection> reflectionPrompts;
  final bool isPublished;

  factory CourseLesson.fromMap(
    Map<String, dynamic> map, {
    Set<String> completedLessonIds = const {},
  }) {
    final id = map['id']?.toString() ?? '';
    return CourseLesson(
      id: id,
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      contentText: map['content_text']?.toString() ?? '',
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      isCompleted: completedLessonIds.contains(id),
      videoUrl: map['video_url']?.toString(),
      resourceUrl: map['resource_url']?.toString(),
      reflectionPrompts: map['reflection_prompts'] is List
          ? (map['reflection_prompts'] as List)
                .whereType<Map>()
                .map(
                  (row) =>
                      LessonReflection.fromMap(Map<String, dynamic>.from(row)),
                )
                .where(
                  (item) =>
                      item.role.isNotEmpty &&
                      item.prompt.isNotEmpty &&
                      item.inspiration.isNotEmpty,
                )
                .toList()
          : const [],
      isPublished: map['is_published'] != false,
    );
  }
}

class BlockChallenge {
  const BlockChallenge({
    required this.id,
    required this.title,
    required this.description,
    required this.availableBlocks,
    required this.sortOrder,
    this.solutionBlocks = const [],
    this.lessonId,
    this.isPublished = true,
    this.gameBoard = const BlockGameBoard(),
  });

  final String id;
  final String title;
  final String description;
  final List<String> availableBlocks;
  final List<String> solutionBlocks;
  final int sortOrder;
  final String? lessonId;
  final bool isPublished;
  final BlockGameBoard gameBoard;

  factory BlockChallenge.fromMap(Map<String, dynamic> map) {
    return BlockChallenge(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      availableBlocks: _stringList(map['available_blocks']),
      solutionBlocks: _stringList(map['solution_blocks']),
      sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
      lessonId: map['lesson_id']?.toString(),
      isPublished: map['is_published'] != false,
      gameBoard: BlockGameBoard.fromMap(map['game_board']),
    );
  }

  static List<String> _stringList(dynamic value) {
    if (value is! List) return const [];
    return value.whereType<String>().toList();
  }
}

class BlockGameBoard {
  const BlockGameBoard({
    this.size = 7,
    this.startX = 0,
    this.startY = 6,
    this.startDirection = 0,
    this.goalX = 4,
    this.goalY = 2,
    this.isValid = false,
  });

  final int size;
  final int startX;
  final int startY;
  final int startDirection;
  final int goalX;
  final int goalY;
  final bool isValid;

  factory BlockGameBoard.fromMap(dynamic value) {
    if (value is! Map) return const BlockGameBoard();
    final start = value['start'];
    final goal = value['goal'];
    if (start is! Map || goal is! Map) return const BlockGameBoard();
    return BlockGameBoard(
      size: _asInt(value['size'], 7),
      startX: _asInt(start['x'], 0),
      startY: _asInt(start['y'], 6),
      startDirection: _asInt(start['direction'], 0),
      goalX: _asInt(goal['x'], 4),
      goalY: _asInt(goal['y'], 2),
      isValid: value['is_valid'] == true,
    );
  }

  static int _asInt(dynamic value, int fallback) =>
      value is num ? value.toInt() : fallback;
}

class CourseLearningContent {
  const CourseLearningContent({
    required this.course,
    required this.lessons,
    required this.challenges,
    required this.completedLessonIds,
    required this.solvedChallengeIds,
  });

  final Map<String, dynamic> course;
  final List<CourseLesson> lessons;
  final List<BlockChallenge> challenges;
  final Set<String> completedLessonIds;
  final Set<String> solvedChallengeIds;

  int get focusDurationMinutes {
    final value = course['focus_duration_minutes'];
    return value is num && value >= 5 && value <= 60 && value == value.toInt()
        ? value.toInt()
        : 10;
  }

  factory CourseLearningContent.fromMap(Map<String, dynamic> map) {
    final completed = _rowList(map['completed_lessons']);
    final attempts = _rowList(map['challenge_attempts']);
    final completedIds = completed
        .map((row) => row['lesson_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();
    final solvedIds = attempts
        .where((row) => row['is_correct'] == true)
        .map((row) => row['challenge_id']?.toString() ?? '')
        .where((id) => id.isNotEmpty)
        .toSet();

    return CourseLearningContent(
      course: map['course'] is Map
          ? Map<String, dynamic>.from(map['course'] as Map)
          : const {},
      lessons: _rowList(map['lessons'])
          .map(
            (row) =>
                CourseLesson.fromMap(row, completedLessonIds: completedIds),
          )
          .toList(),
      challenges: _rowList(
        map['challenges'],
      ).map(BlockChallenge.fromMap).toList(),
      completedLessonIds: completedIds,
      solvedChallengeIds: solvedIds,
    );
  }

  static List<Map<String, dynamic>> _rowList(dynamic value) {
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }
}
