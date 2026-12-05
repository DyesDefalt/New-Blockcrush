import 'board.dart';
import 'piece_catalog.dart';
import 'rng.dart';
import 'tuning.dart';

/// One slot in the 3-piece player tray.
final class TraySlot {
  final PieceDefinition piece;
  final int variantIndex;
  final int colorId;
  final bool placed;

  const TraySlot({
    required this.piece,
    required this.variantIndex,
    required this.colorId,
    this.placed = false,
  });

  PieceVariant get variant => piece.variants[variantIndex];

  TraySlot copyWith({bool? placed}) => TraySlot(
        piece: piece,
        variantIndex: variantIndex,
        colorId: colorId,
        placed: placed ?? this.placed,
      );
}

/// Output of generating a 3-slot tray.
final class TrayGenerationResult {
  final List<TraySlot> slots;
  final bool usedSoftPity;
  final bool usedFallback;
  final int attempts;

  const TrayGenerationResult({
    required this.slots,
    required this.usedSoftPity,
    required this.usedFallback,
    required this.attempts,
  });
}

/// Fair, deterministic tray generator matching `docs/01` §3.4 & `docs/06` §5.3.
abstract final class PieceGenerator {
  /// Exact integer weight scaled by [Tuning.weightScale] (`1000`).
  ///
  /// Uses Dart truncating division (`~/`, matching JS `Math.trunc`) so
  /// Dart VM, `dart2js`, and TypeScript compute bit-identical weights.
  static int interpolatedWeight(PieceDefinition piece, int score) {
    const scale = Tuning.weightScale;
    if (score <= 0) {
      return piece.weightA * scale;
    }
    if (score < Tuning.tierAToBScore) {
      return piece.weightA * scale +
          ((piece.weightB - piece.weightA) * scale * score) ~/
              Tuning.tierAToBScore;
    }
    if (score < Tuning.tierBToCScore) {
      const span = Tuning.tierBToCScore - Tuning.tierAToBScore;
      return piece.weightB * scale +
          ((piece.weightC - piece.weightB) *
                  scale *
                  (score - Tuning.tierAToBScore)) ~/
              span;
    }
    return piece.weightC * scale;
  }

  /// Computes scaled weights for all 21 shapes, optionally applying 6/5 soft pity boost.
  static List<int> computeWeights({
    required int score,
    required bool applySoftPity,
  }) {
    final catalog = PieceCatalog.all;
    final weights = List<int>.filled(catalog.length, 0);
    for (var i = 0; i < catalog.length; i++) {
      final piece = catalog[i];
      var w = interpolatedWeight(piece, score);
      if (applySoftPity && Tuning.softPityPieceIds.contains(piece.id)) {
        w = (w * Tuning.softPityBoostNumerator) ~/
            Tuning.softPityBoostDenominator;
      }
      weights[i] = w;
    }
    return weights;
  }

  /// Generates a 3-slot tray that is never 3-of-a-kind and guarantees at least
  /// one slot is legally placeable on [board] (unless the board has zero empty cells).
  static TrayGenerationResult generateTray({
    required BoardModel board,
    required int score,
    required DeterministicRng rng,
    required bool allowSoftPity,
    required int noClearStreak,
    required int consecutivePityCount,
  }) {
    final applySoftPity = allowSoftPity &&
        noClearStreak >= Tuning.softPityTriggerPlacements &&
        consecutivePityCount < Tuning.softPityMaxConsecutive;

    final weights = computeWeights(score: score, applySoftPity: applySoftPity);
    var totalWeight = 0;
    for (final w in weights) {
      totalWeight += w;
    }

    for (var attempt = 1; attempt <= Tuning.maxGeneratorAttempts; attempt++) {
      final s0 = _drawSlot(weights, totalWeight, rng);
      final s1 = _drawSlot(weights, totalWeight, rng);
      final s2 = _drawSlot(weights, totalWeight, rng);

      final allSamePiece =
          s0.piece.id == s1.piece.id && s1.piece.id == s2.piece.id;
      if (allSamePiece) {
        continue;
      }

      final anyPlaceable = board.anyPlacementForVariant(s0.variant) ||
          board.anyPlacementForVariant(s1.variant) ||
          board.anyPlacementForVariant(s2.variant);
      if (!anyPlaceable) {
        continue;
      }

      return TrayGenerationResult(
        slots: List<TraySlot>.unmodifiable([s0, s1, s2]),
        usedSoftPity: applySoftPity,
        usedFallback: false,
        attempts: attempt,
      );
    }

    // Deterministic fallback: pick smallest placeable (piece, variant) for slot 0,
    // and fill slots 1 and 2 via weighted draw.
    final fallbackSlot0 = _findSmallestPlaceableSlot(board, rng);
    final slot1 = _drawSlot(weights, totalWeight, rng);
    final slot2 = _drawSlot(weights, totalWeight, rng);

    return TrayGenerationResult(
      slots: List<TraySlot>.unmodifiable([fallbackSlot0, slot1, slot2]),
      usedSoftPity: applySoftPity,
      usedFallback: true,
      attempts: Tuning.maxGeneratorAttempts,
    );
  }

  static TraySlot _drawSlot(
    List<int> weights,
    int totalWeight,
    DeterministicRng rng,
  ) {
    final roll = rng.nextInt(totalWeight);
    var acc = 0;
    var chosenIndex = weights.length - 1;
    for (var i = 0; i < weights.length; i++) {
      acc += weights[i];
      if (roll < acc) {
        chosenIndex = i;
        break;
      }
    }
    final piece = PieceCatalog.all[chosenIndex];
    final variantIndex = rng.nextInt(piece.variants.length);
    final colorId = 1 + rng.nextInt(Tuning.colorCount);
    return TraySlot(
      piece: piece,
      variantIndex: variantIndex,
      colorId: colorId,
    );
  }

  static TraySlot _findSmallestPlaceableSlot(
    BoardModel board,
    DeterministicRng rng,
  ) {
    for (final piece in PieceCatalog.smallestFirst) {
      for (var v = 0; v < piece.variants.length; v++) {
        if (board.anyPlacementForVariant(piece.variants[v])) {
          final colorId = 1 + rng.nextInt(Tuning.colorCount);
          return TraySlot(
            piece: piece,
            variantIndex: v,
            colorId: colorId,
          );
        }
      }
    }
    // Defensive fallback if board is synthetically 100% full (64/64).
    final i1 = PieceCatalog.smallestFirst.first;
    return TraySlot(
      piece: i1,
      variantIndex: 0,
      colorId: 1 + rng.nextInt(Tuning.colorCount),
    );
  }
}
