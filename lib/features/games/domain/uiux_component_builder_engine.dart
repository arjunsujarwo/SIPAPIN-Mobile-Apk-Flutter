import 'uiux_component_builder_models.dart';

class UiUxBuilderEvaluation {
  const UiUxBuilderEvaluation({
    required this.success,
    required this.score,
    required this.stars,
    required this.xpAwarded,
    required this.feedback,
    required this.missingComponents,
    required this.extraComponents,
    required this.correctPositions,
  });

  final bool success;

  final int score;
  final int stars;
  final int xpAwarded;

  final String feedback;

  final List<String> missingComponents;
  final List<String> extraComponents;

  final int correctPositions;
}

class UiUxComponentBuilderEngine {
  const UiUxComponentBuilderEngine();

  UiUxBuilderEvaluation evaluate({
    required UiUxComponentBuilderConfig config,
    required List<String> userOrder,
    required int xpReward,
  }) {
    final expected = config.correctOrder;

    final expectedSet = expected.toSet();
    final userSet = userOrder.toSet();

    final missing = expected.where((id) => !userSet.contains(id)).toList();

    final extra = userOrder.where((id) => !expectedSet.contains(id)).toList();

    //
    // 50 poin:
    // kelengkapan komponen.
    //
    final completenessRatio = expected.isEmpty
        ? 0.0
        : (expected.length - missing.length) / expected.length;

    var componentScore = (completenessRatio * 50).round();

    //
    // 40 poin:
    // posisi komponen.
    //
    var correctPositions = 0;

    final compareLength = userOrder.length < expected.length
        ? userOrder.length
        : expected.length;

    for (var index = 0; index < compareLength; index++) {
      if (userOrder[index] == expected[index]) {
        correctPositions++;
      }
    }

    final positionScore = expected.isEmpty
        ? 0
        : ((correctPositions / expected.length) * 40).round();

    //
    // 10 poin:
    // tidak menggunakan komponen tambahan.
    //
    final cleanlinessScore = extra.isEmpty ? 10 : 0;

    //
    // Penalti tambahan.
    //
    componentScore -= extra.length * 5;

    if (componentScore < 0) {
      componentScore = 0;
    }

    var score = componentScore + positionScore + cleanlinessScore;

    score = score.clamp(0, 100).toInt();

    final success = score >= 75 && missing.isEmpty;

    final stars = switch (score) {
      >= 90 => 3,
      >= 75 => 2,
      >= 60 => 1,
      _ => 0,
    };

    String feedback;

    if (missing.isNotEmpty) {
      feedback = 'Masih ada komponen penting yang belum ditempatkan.';
    } else if (correctPositions != expected.length) {
      feedback =
          'Semua komponen sudah ada, tetapi urutannya masih bisa diperbaiki.';
    } else if (extra.isNotEmpty) {
      feedback =
          'Struktur utama sudah benar. Kurangi komponen yang tidak diperlukan.';
    } else if (score >= 90) {
      feedback = 'Excellent! Struktur antarmuka yang kamu buat sangat baik.';
    } else {
      feedback = 'Design berhasil. Struktur komponen sudah cukup baik.';
    }

    return UiUxBuilderEvaluation(
      success: success,
      score: score,
      stars: stars,
      xpAwarded: success ? xpReward : 0,
      feedback: feedback,
      missingComponents: missing,
      extraComponents: extra,
      correctPositions: correctPositions,
    );
  }
}
