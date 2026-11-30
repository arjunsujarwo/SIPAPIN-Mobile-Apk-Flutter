import 'uiux_case_study_models.dart';

class UiUxCaseStudyEvaluation {
  const UiUxCaseStudyEvaluation({
    required this.success,
    required this.score,
    required this.stars,
    required this.xpAwarded,
    required this.stageScores,
    required this.feedback,
  });

  final bool success;

  final int score;
  final int stars;
  final int xpAwarded;

  final Map<String, int> stageScores;

  final String feedback;
}

class UiUxCaseStudyEngine {
  const UiUxCaseStudyEngine();

  UiUxCaseStudyEvaluation evaluate({
    required UiUxCaseStudyConfig config,
    required Map<String, List<String>>
        answers,
    required int xpReward,
  }) {
    final stageScores = <String, int>{};

    for (final stage in config.stages) {
      final user =
          answers[stage.id] ?? const [];

      var score = 0;

      if (stage.type == 'order') {
        final expected =
            stage.correctAnswers;

        if (expected.isNotEmpty) {
          var correct = 0;

          for (var index = 0;
              index < user.length &&
                  index < expected.length;
              index++) {
            if (user[index] ==
                expected[index]) {
              correct++;
            }
          }

          score =
              ((correct / expected.length) *
                      100)
                  .round();
        }
      } else {
        final expected =
            stage.correctAnswers.toSet();

        final userSet = user.toSet();

        final correct =
            userSet
                .where(expected.contains)
                .length;

        final wrong =
            userSet
                .where(
                  (id) =>
                      !expected.contains(id),
                )
                .length;

        if (expected.isNotEmpty) {
          score =
              ((correct / expected.length) *
                      100)
                  .round();

          score -= wrong * 15;
        }

        score = score.clamp(0, 100);
      }

      stageScores[stage.id] = score;
    }

    final total = stageScores.values.fold<int>(
      0,
      (sum, value) => sum + value,
    );

    final score =
        config.stages.isEmpty
            ? 0
            : (total / config.stages.length)
                .round();

    final success = score >= 75;

    final stars = switch (score) {
      >= 90 => 3,
      >= 75 => 2,
      >= 60 => 1,
      _ => 0,
    };

    final feedback = switch (score) {
      >= 90 =>
        'Excellent! Kamu berhasil menggabungkan berbagai prinsip UX dengan sangat baik.',
      >= 75 =>
        'Case study berhasil diselesaikan. Beberapa keputusan masih bisa ditingkatkan.',
      >= 60 =>
        'Pemahaman dasar sudah terlihat, tetapi masih ada keputusan UX yang kurang tepat.',
      _ =>
        'Pelajari kembali hasil setiap tahap dan coba perbaiki keputusan UX-mu.',
    };

    return UiUxCaseStudyEvaluation(
      success: success,
      score: score,
      stars: stars,
      xpAwarded:
          success ? xpReward : 0,
      stageScores: stageScores,
      feedback: feedback,
    );
  }
}