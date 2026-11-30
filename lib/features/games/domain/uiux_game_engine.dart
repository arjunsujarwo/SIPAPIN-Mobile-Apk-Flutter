import 'uiux_game_models.dart';

class UiUxEvaluation {
  const UiUxEvaluation({
    required this.success,
    required this.score,
    required this.stars,
    required this.xpAwarded,
    required this.feedback,
    required this.correctSelected,
    required this.missedIssues,
    required this.wrongTargets,
  });

  final bool success;

  final int score;
  final int stars;

  final int xpAwarded;

  final String feedback;

  final List<String> correctSelected;

  final List<String> missedIssues;

  final List<String> wrongTargets;
}

class UiUxGameEngine {
  const UiUxGameEngine();

  UiUxEvaluation evaluate({
    required UiUxMission mission,
    required List<String> selectedIssueIds,
    required List<String> priorityOrder,
    required List<String> wrongTargets,
  }) {
    final correctIds = mission.issues.map((issue) => issue.id).toSet();

    final selectedSet = selectedIssueIds.toSet();

    final correctSelected = selectedSet.where(correctIds.contains).toList();

    final missedIssues = correctIds
        .where((id) => !selectedSet.contains(id))
        .toList();

    //
    // Maksimal 70 poin dari kemampuan menemukan masalah.
    //
    final detectionRatio = correctIds.isEmpty
        ? 0.0
        : correctSelected.length / correctIds.length;

    var detectionScore = (detectionRatio * 70).round();

    //
    // Salah klik dikurangi 5 poin.
    //
    detectionScore -= wrongTargets.length * 5;

    if (detectionScore < 0) {
      detectionScore = 0;
    }

    //
    // Maksimal 30 poin dari prioritas.
    //
    final expectedPriority = mission.priorityOrder.isNotEmpty
        ? mission.priorityOrder
        : _priorityFromSeverity(mission);

    final actualPriority = priorityOrder.where(correctIds.contains).toList();

    var priorityScore = 0;

    final comparisonLength = expectedPriority.length < 3
        ? expectedPriority.length
        : 3;

    for (var index = 0; index < comparisonLength; index++) {
      if (index < actualPriority.length &&
          actualPriority[index] == expectedPriority[index]) {
        priorityScore += 10;
      }
    }

    var score = detectionScore + priorityScore;

    score = score.clamp(0, 100).toInt();

    //
    // Semua masalah critical wajib ditemukan.
    //
    final criticalIssues = mission.issues
        .where((issue) => issue.severity >= 3)
        .map((issue) => issue.id);

    final allCriticalFound = criticalIssues.every(selectedSet.contains);

    final success = score >= 70 && allCriticalFound;

    final stars = switch (score) {
      >= 90 => 3,
      >= 75 => 2,
      >= 60 => 1,
      _ => 0,
    };

    String feedback;

    if (!allCriticalFound) {
      feedback =
          'Masih ada masalah kritis pada desain yang belum kamu temukan.';
    } else if (wrongTargets.length >= 3) {
      feedback =
          'Masalah utama sudah ditemukan, tetapi masih terlalu banyak area yang salah ditandai.';
    } else if (!success) {
      feedback =
          'Temuanmu sudah cukup baik. Periksa kembali urutan prioritas perbaikannya.';
    } else if (score >= 90) {
      feedback =
          'Excellent! Kamu mampu melakukan design review dan menentukan prioritas seperti UX reviewer.';
    } else {
      feedback =
          'Review berhasil. Kamu menemukan masalah penting dan menentukan prioritas dengan baik.';
    }

    return UiUxEvaluation(
      success: success,
      score: score,
      stars: stars,
      xpAwarded: success ? mission.xpReward : 0,
      feedback: feedback,
      correctSelected: correctSelected,
      missedIssues: missedIssues,
      wrongTargets: wrongTargets,
    );
  }

  List<String> _priorityFromSeverity(UiUxMission mission) {
    final copy = [...mission.issues];

    copy.sort((a, b) => b.severity.compareTo(a.severity));

    return copy.map((issue) => issue.id).toList();
  }
}
