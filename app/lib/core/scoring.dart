import 'tuning.dart';

/// Immutable scoring output for a single piece placement.
final class ScoreResult {
  final int gain;
  final int newScore;
  final int newStreak;
  final int combo;
  final bool isPerfectClear;

  const ScoreResult({
    required this.gain,
    required this.newScore,
    required this.newStreak,
    required this.combo,
    required this.isPerfectClear,
  });
}

/// Pure integer-tenths score calculator matching `docs/01` §3.5.
abstract final class ScoreCalculator {
  /// Calculates score gain, updated score, streak, and combo for a placement.
  ///
  /// Uses exact integer tenths (`comboTenths`, `streakTenths`) and half-away-from-zero
  /// rounding `(base * comboTenths * streakTenths + 50) ~/ 100` to avoid IEEE-754 drift.
  static ScoreResult calculate({
    required int currentScore,
    required int previousStreak,
    required int cellsCleared,
    required int linesCleared,
    required bool boardEmptyAfter,
  }) {
    if (linesCleared <= 0 || cellsCleared <= 0) {
      final clamped = currentScore.clamp(0, Tuning.maxSafeScore);
      return ScoreResult(
        gain: 0,
        newScore: clamped,
        newStreak: 0,
        combo: 0,
        isPerfectClear: false,
      );
    }

    final newStreak = previousStreak + 1;
    final combo = linesCleared;
    final comboTenths =
        Tuning.comboBaseTenths + Tuning.comboStepTenths * (linesCleared - 1);
    final rawStreakTenths =
        Tuning.streakBaseTenths + Tuning.streakStepTenths * (newStreak - 1);
    final streakTenths = rawStreakTenths > Tuning.streakMaxTenths
        ? Tuning.streakMaxTenths
        : rawStreakTenths;

    final base = Tuning.basePointsPerCell * cellsCleared;
    final numerator = base * comboTenths * streakTenths;
    final scaled = (numerator + 50) ~/ 100;
    final isPerfectClear = boardEmptyAfter;
    final gain = scaled + (isPerfectClear ? Tuning.perfectClearBonus : 0);

    final rawNewScore = currentScore + gain;
    final newScore = rawNewScore > Tuning.maxSafeScore
        ? Tuning.maxSafeScore
        : rawNewScore;

    return ScoreResult(
      gain: gain,
      newScore: newScore,
      newStreak: newStreak,
      combo: combo,
      isPerfectClear: isPerfectClear,
    );
  }

  /// Conservative theoretical upper bound for anti-cheat sanity checks (`docs/10` §8).
  ///
  /// Even a hypothetical 6-line simultaneous clear (all 64 cells at max 3.0x streak
  /// plus perfect clear bonus) yields at most `64 * 10 * 3.5 * 3.0 + 300 = 7,020`
  /// points per placement.
  static int theoreticalMaxScoreForPlacements(int placements) {
    if (placements <= 0) return 0;
    const maxPerPlacement = 7020;
    final raw = placements * maxPerPlacement;
    return raw > Tuning.maxSafeScore ? Tuning.maxSafeScore : raw;
  }
}
