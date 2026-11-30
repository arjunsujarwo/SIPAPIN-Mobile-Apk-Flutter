import 'uiux_user_flow_models.dart';

class UiUxUserFlowEvaluation {
  const UiUxUserFlowEvaluation({
    required this.success,
    required this.score,
    required this.stars,
    required this.xpAwarded,
    required this.correctPositions,
    required this.correctConnections,
    required this.missingNodes,
    required this.extraNodes,
    required this.feedback,
  });

  final bool success;

  final int score;
  final int stars;
  final int xpAwarded;

  final int correctPositions;
  final int correctConnections;

  final List<String> missingNodes;
  final List<String> extraNodes;

  final String feedback;
}

class UiUxUserFlowEngine {
  const UiUxUserFlowEngine();

  UiUxUserFlowEvaluation evaluate({
    required UiUxUserFlowConfig config,
    required List<String> userOrder,
    required int xpReward,
  }) {
    final expected = config.correctOrder;

    final expectedSet = expected.toSet();
    final userSet = userOrder.toSet();

    final missingNodes = expected.where((id) => !userSet.contains(id)).toList();

    final extraNodes = userOrder
        .where((id) => !expectedSet.contains(id))
        .toList();

    var correctPositions = 0;

    final compareLength = userOrder.length < expected.length
        ? userOrder.length
        : expected.length;

    for (var index = 0; index < compareLength; index++) {
      if (userOrder[index] == expected[index]) {
        correctPositions++;
      }
    }

    var correctConnections = 0;

    for (var index = 0; index < userOrder.length - 1; index++) {
      final current = userOrder[index];
      final next = userOrder[index + 1];

      for (
        var expectedIndex = 0;
        expectedIndex < expected.length - 1;
        expectedIndex++
      ) {
        if (expected[expectedIndex] == current &&
            expected[expectedIndex + 1] == next) {
          correctConnections++;
          break;
        }
      }
    }

    final requiredCount = expected.isEmpty ? 1 : expected.length;

    final positionScore = ((correctPositions / requiredCount) * 45).round();

    final expectedConnections = expected.length <= 1 ? 1 : expected.length - 1;

    final connectionScore = ((correctConnections / expectedConnections) * 35)
        .round();

    final completenessScore = missingNodes.isEmpty ? 20 : 0;

    var penalty = extraNodes.length * 5 + missingNodes.length * 5;

    if (penalty > 25) {
      penalty = 25;
    }

    var score = positionScore + connectionScore + completenessScore - penalty;

    score = score.clamp(0, 100).toInt();

    final success = score >= 75 && missingNodes.isEmpty;

    final stars = switch (score) {
      >= 90 => 3,
      >= 75 => 2,
      >= 60 => 1,
      _ => 0,
    };

    final String feedback;

    if (missingNodes.isNotEmpty) {
      feedback = 'Masih ada langkah penting yang belum masuk ke user flow.';
    } else if (correctConnections < expectedConnections) {
      feedback =
          'Semua langkah sudah tersedia, tetapi beberapa hubungan antar langkah belum logis.';
    } else if (score >= 90) {
      feedback = 'Excellent! User flow tersusun sangat logis dan efisien.';
    } else if (success) {
      feedback =
          'User flow berhasil. Masih ada sedikit ruang untuk meningkatkan urutannya.';
    } else {
      feedback = 'Periksa kembali urutan perjalanan pengguna.';
    }

    return UiUxUserFlowEvaluation(
      success: success,
      score: score,
      stars: stars,
      xpAwarded: success ? xpReward : 0,
      correctPositions: correctPositions,
      correctConnections: correctConnections,
      missingNodes: missingNodes,
      extraNodes: extraNodes,
      feedback: feedback,
    );
  }
}
