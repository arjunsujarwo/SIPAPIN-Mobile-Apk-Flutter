import 'uiux_accessibility_models.dart';

class UiUxAccessibilityEvaluation {
  const UiUxAccessibilityEvaluation({
    required this.success,
    required this.score,
    required this.stars,
    required this.xpAwarded,
    required this.correctTasks,
    required this.failedTasks,
    required this.feedback,
  });

  final bool success;

  final int score;
  final int stars;
  final int xpAwarded;

  final List<String> correctTasks;
  final List<String> failedTasks;

  final String feedback;
}

class UiUxAccessibilityEngine {
  const UiUxAccessibilityEngine();

  UiUxAccessibilityEvaluation evaluate({
    required UiUxAccessibilityConfig config,
    required Map<String, double> sliderValues,
    required Map<String, bool> toggleValues,
    required int xpReward,
  }) {
    final correct = <String>[];
    final failed = <String>[];

    for (final task in config.tasks) {
      var solved = false;

      if (task.type == 'slider') {
        final value = sliderValues[task.id] ?? task.currentValue;

        solved = value >= task.targetValue;
      }

      if (task.type == 'toggle') {
        final value = toggleValues[task.id] ?? task.enabled;

        solved = value == task.expectedEnabled;
      }

      if (solved) {
        correct.add(task.id);
      } else {
        failed.add(task.id);
      }
    }

    final total = config.tasks.length;

    final score = total == 0 ? 0 : ((correct.length / total) * 100).round();

    final success = failed.isEmpty && score >= 75;

    final stars = switch (score) {
      >= 90 => 3,
      >= 75 => 2,
      >= 60 => 1,
      _ => 0,
    };

    final feedback = switch (score) {
      100 => 'Excellent! Semua masalah accessibility berhasil diperbaiki.',
      >= 75 => 'Bagus. Sebagian besar masalah accessibility sudah diperbaiki.',
      >= 50 =>
        'Masih ada beberapa masalah accessibility yang perlu diperhatikan.',
      _ =>
        'Audit belum selesai. Periksa kembali setiap accessibility requirement.',
    };

    return UiUxAccessibilityEvaluation(
      success: success,
      score: score,
      stars: stars,
      xpAwarded: success ? xpReward : 0,
      correctTasks: correct,
      failedTasks: failed,
      feedback: feedback,
    );
  }
}
