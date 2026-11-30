import 'uiux_game_models.dart';

class UiUxChapter {
  const UiUxChapter({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.description,
    required this.startLevel,
    required this.endLevel,
  });

  final int number;
  final String title;
  final String subtitle;
  final String description;

  final int startLevel;
  final int endLevel;

  bool containsLevel(int level) {
    return level >= startLevel && level <= endLevel;
  }

  int get bossLevel => endLevel;
}

class UiUxProgression {
  const UiUxProgression._();

  static const chapters = <UiUxChapter>[
    UiUxChapter(
      number: 1,
      title: 'UX Detective',
      subtitle: 'Temukan Masalah',
      description:
          'Pelajari dasar usability dengan mencari masalah langsung pada antarmuka.',
      startLevel: 1,
      endLevel: 5,
    ),
    UiUxChapter(
      number: 2,
      title: 'Design Builder',
      subtitle: 'Perbaiki Desain',
      description:
          'Susun komponen dan bangun antarmuka yang lebih mudah digunakan.',
      startLevel: 6,
      endLevel: 10,
    ),
    UiUxChapter(
      number: 3,
      title: 'Accessibility Hero',
      subtitle: 'Desain Untuk Semua',
      description:
          'Pelajari accessibility, kontras, label, touch target, dan semantic UI.',
      startLevel: 11,
      endLevel: 15,
    ),
    UiUxChapter(
      number: 4,
      title: 'UX Master',
      subtitle: 'Rancang Pengalaman',
      description:
          'Bangun user flow dan selesaikan simulasi UI/UX tingkat lanjut.',
      startLevel: 16,
      endLevel: 20,
    ),
  ];

  static UiUxChapter chapterForLevel(int level) {
    for (final chapter in chapters) {
      if (chapter.containsLevel(level)) {
        return chapter;
      }
    }

    return chapters.last;
  }

  static UiUxPlayerProgress? progressFor({
    required String missionId,
    required List<UiUxPlayerProgress> progress,
  }) {
    for (final item in progress) {
      if (item.missionId == missionId) {
        return item;
      }
    }

    return null;
  }

  static UiUxMission? missionForLevel({
    required int level,
    required List<UiUxMission> missions,
  }) {
    for (final mission in missions) {
      if (mission.curriculumOrder == level) {
        return mission;
      }
    }

    return null;
  }

  static bool isMissionCompleted({
    required UiUxMission mission,
    required List<UiUxPlayerProgress> progress,
  }) {
    return progressFor(missionId: mission.id, progress: progress)?.completed ==
        true;
  }

  static bool isLevelCompleted({
    required int level,
    required List<UiUxMission> missions,
    required List<UiUxPlayerProgress> progress,
  }) {
    final mission = missionForLevel(level: level, missions: missions);

    if (mission == null) {
      return false;
    }

    return isMissionCompleted(mission: mission, progress: progress);
  }

  static bool isLevelUnlocked({
    required int level,
    required List<UiUxMission> missions,
    required List<UiUxPlayerProgress> progress,
  }) {
    if (level <= 1) {
      return true;
    }

    final previousMission = missionForLevel(
      level: level - 1,
      missions: missions,
    );

    if (previousMission == null) {
      return false;
    }

    return isMissionCompleted(mission: previousMission, progress: progress);
  }

  static bool isChapterUnlocked({
    required UiUxChapter chapter,
    required List<UiUxMission> missions,
    required List<UiUxPlayerProgress> progress,
  }) {
    if (chapter.number == 1) {
      return true;
    }

    return isLevelCompleted(
      level: chapter.startLevel - 1,
      missions: missions,
      progress: progress,
    );
  }

  static int completedInChapter({
    required UiUxChapter chapter,
    required List<UiUxMission> missions,
    required List<UiUxPlayerProgress> progress,
  }) {
    var completed = 0;

    for (var level = chapter.startLevel; level <= chapter.endLevel; level++) {
      if (isLevelCompleted(
        level: level,
        missions: missions,
        progress: progress,
      )) {
        completed++;
      }
    }

    return completed;
  }

  static int publishedInChapter({
    required UiUxChapter chapter,
    required List<UiUxMission> missions,
  }) {
    return missions.where((mission) {
      return chapter.containsLevel(mission.curriculumOrder);
    }).length;
  }

  static double chapterProgress({
    required UiUxChapter chapter,
    required List<UiUxMission> missions,
    required List<UiUxPlayerProgress> progress,
  }) {
    final total = publishedInChapter(chapter: chapter, missions: missions);

    if (total == 0) {
      return 0;
    }

    final completed = completedInChapter(
      chapter: chapter,
      missions: missions,
      progress: progress,
    );

    return completed / total;
  }
}
