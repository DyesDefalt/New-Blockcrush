import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'bitmask64.dart';
import 'leaderboard_models.dart';
import 'rng.dart';
import 'tuning.dart';

/// Lifecycle phase for transparent Pacer bots (`docs/10` §9.4).
enum PacerMode {
  coldStart,
  hybrid,
  organic,
  off;

  static PacerMode fromWireName(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'cold_start':
      case 'coldstart':
        return PacerMode.coldStart;
      case 'hybrid':
        return PacerMode.hybrid;
      case 'organic':
        return PacerMode.organic;
      case 'off':
        return PacerMode.off;
      default:
        return PacerMode.coldStart;
    }
  }
}

/// Configuration knobs for [PacerEngine] (label visibility is NEVER configurable).
final class PacerConfig {
  final int coldStartRealThreshold;
  final int coldStartTargetTotal;
  final int hybridRealThreshold;
  final int hybridMaxPacers;
  final int offGlobalDau;
  final int maxTop3;
  final int maxTop10;
  final int cohortSize;

  const PacerConfig({
    this.coldStartRealThreshold = Tuning.pacerColdStartRealThreshold,
    this.coldStartTargetTotal = Tuning.pacerColdStartTargetTotal,
    this.hybridRealThreshold = Tuning.pacerHybridRealThreshold,
    this.hybridMaxPacers = Tuning.pacerHybridMaxPacers,
    this.offGlobalDau = Tuning.pacerOffGlobalDau,
    this.maxTop3 = Tuning.pacerMaxTop3,
    this.maxTop10 = Tuning.pacerMaxTop10,
    this.cohortSize = Tuning.leagueCohortSize,
  });
}

/// Transparent, static-score Pacer engine adhering strictly to `docs/10` §9.
///
/// Guarantees:
/// - Every generated bot has `isBot == true` and immutable `botLabel == 'Pacer'`.
/// - Names strictly `Pacer-01`, `Pacer-02`, ... (zero human names or real photos).
/// - At most 1 Pacer in top 3 and at most 3 Pacers in top 10.
/// - Scores are static per `(seasonId, tier)` and never react to individual players.
final class PacerEngine {
  final PacerConfig config;

  const PacerEngine({this.config = const PacerConfig()});

  /// Determines active lifecycle phase from real cohort count and global DAU.
  PacerMode determineMode({
    required int realPlayerCount,
    required int globalDau,
    PacerMode? remoteOverride,
  }) {
    if (remoteOverride == PacerMode.off || globalDau >= config.offGlobalDau) {
      return PacerMode.off;
    }
    if (realPlayerCount >= config.hybridRealThreshold) {
      return PacerMode.organic;
    }
    if (realPlayerCount >= config.coldStartRealThreshold) {
      return PacerMode.hybrid;
    }
    if (remoteOverride == PacerMode.hybrid) {
      return PacerMode.hybrid;
    }
    if (remoteOverride == PacerMode.organic) {
      return PacerMode.organic;
    }
    return PacerMode.coldStart;
  }

  /// Composes a ranked cohort by combining real active entries with labeled Pacers
  /// while enforcing lifecycle counts and top-3 / top-10 Pacer caps.
  List<LeaderboardEntry> composeCohort({
    required String seasonId,
    required LeagueTier tier,
    required List<LeaderboardEntry> realEntries,
    required int globalDau,
    PacerMode? remoteOverride,
    DateTime? seasonStartUtc,
  }) {
    final eligibleReal = [
      for (final e in realEntries)
        if (!e.isBot && !e.banned && !e.optedOut) e,
    ]..sort(compareLeaderboardEntries);

    final mode = determineMode(
      realPlayerCount: eligibleReal.length,
      globalDau: globalDau,
      remoteOverride: remoteOverride,
    );

    final pacerCount = _targetPacerCount(mode, eligibleReal.length);
    if (pacerCount <= 0) {
      return rankLeaderboardEntries(eligibleReal);
    }

    final rawPacers = _generateStaticPacers(
      seasonId: seasonId,
      tier: tier,
      count: pacerCount,
      seasonStartUtc: seasonStartUtc ?? DateTime.utc(2026, 1, 1),
    );

    final cappedPacers = _enforceTopCaps(
      realSorted: eligibleReal,
      pacersSorted: rawPacers,
    );

    return rankLeaderboardEntries([...eligibleReal, ...cappedPacers]);
  }

  int _targetPacerCount(PacerMode mode, int realCount) {
    final openSlots = (config.cohortSize - realCount).clamp(
      0,
      config.cohortSize,
    );
    switch (mode) {
      case PacerMode.off:
      case PacerMode.organic:
        return 0;
      case PacerMode.hybrid:
        return config.hybridMaxPacers < openSlots
            ? config.hybridMaxPacers
            : openSlots;
      case PacerMode.coldStart:
        final needed = (config.coldStartTargetTotal - realCount).clamp(
          0,
          openSlots,
        );
        return needed;
    }
  }

  /// Generates static-score Pacers from baseline percentiles (`2000..35000`, `docs/10` §9.3)
  /// deterministically seeded by `(seasonId, tier)`.
  List<LeaderboardEntry> _generateStaticPacers({
    required String seasonId,
    required LeagueTier tier,
    required int count,
    required DateTime seasonStartUtc,
  }) {
    final seedDigest = sha256
        .convert(utf8.encode('kubosnap-pacer:$seasonId:${tier.wireName}'))
        .bytes;
    final rng = DeterministicRng(BitMask64.fromBigEndianBytes(seedDigest, 0));

    // Baseline percentiles from docs/10 §9.3: P10=2000, P25=5000, P50=10000, P75=20000, P90=35000.
    const tierFactorPct = <LeagueTier, int>{
      LeagueTier.bronze: 60,
      LeagueTier.silver: 80,
      LeagueTier.gold: 100,
      LeagueTier.platinum: 120,
      LeagueTier.diamond: 140,
    };
    final factor = tierFactorPct[tier] ?? 100;

    final pacers = <LeaderboardEntry>[];
    for (var i = 0; i < count; i++) {
      final quantile = count == 1 ? 0.5 : i / (count - 1);
      final baseline = _interpolateBaseline(quantile);
      final jitter = rng.nextInt(401) - 200; // +-200 static per season
      final score = (((baseline * factor) ~/ 100) + jitter).clamp(500, 100000);
      final number = (i + 1).toString().padLeft(2, '0');
      pacers.add(
        LeaderboardEntry(
          uid: 'pacer_${seasonId}_${tier.wireName}_$number',
          displayName: 'Pacer-$number',
          score: score,
          submittedAtUtc: seasonStartUtc.add(Duration(minutes: i + 1)),
          rescues: 0,
          lines: score ~/ 250,
          isBot: true,
          avatarId: 'pacer_bot',
        ),
      );
    }

    pacers.sort(compareLeaderboardEntries);
    return pacers;
  }

  int _interpolateBaseline(double q) {
    // Anchors: (0.0 -> 1500), (0.1 -> 2000), (0.25 -> 5000), (0.5 -> 10000), (0.75 -> 20000), (0.9 -> 35000), (1.0 -> 38000)
    const anchors = <(double, int)>[
      (0.00, 1500),
      (0.10, 2000),
      (0.25, 5000),
      (0.50, 10000),
      (0.75, 20000),
      (0.90, 35000),
      (1.00, 38000),
    ];
    for (var i = 0; i < anchors.length - 1; i++) {
      final (q0, s0) = anchors[i];
      final (q1, s1) = anchors[i + 1];
      if (q <= q1) {
        final t = (q - q0) / (q1 - q0);
        return (s0 + (s1 - s0) * t).round();
      }
    }
    return anchors.last.$2;
  }

  /// Ensures at most `maxTop3` (1) Pacer sits in ranks 1..3 and at most `maxTop10` (3)
  /// Pacers sit in ranks 1..10 whenever enough real players exist to occupy those slots.
  ///
  /// When fewer real players exist than `3 - maxTop3` (or `10 - maxTop10`), trims excess
  /// Pacers so the top-3 / top-10 caps are STILL never violated!
  List<LeaderboardEntry> _enforceTopCaps({
    required List<LeaderboardEntry> realSorted,
    required List<LeaderboardEntry> pacersSorted,
  }) {
    final adjusted = <LeaderboardEntry>[];
    var pacersInTop3 = 0;
    var pacersInTop10 = 0;

    for (var i = 0; i < pacersSorted.length; i++) {
      var candidate = pacersSorted[i];

      // Determine how many real players currently outrank candidate.
      var realAbove = _countRealAhead(realSorted, candidate);

      // Rank if placed now = realAbove + adjusted.length + 1 (approx; check iteratively).
      var projectedRank = realAbove + adjusted.length + 1;

      // Enforce top-3 cap (max 1 Pacer in ranks 1..3).
      if (projectedRank <= 3 && pacersInTop3 >= config.maxTop3) {
        final neededRealIndex =
            3 - config.maxTop3 - 1; // index 1 (2nd real player)
        if (realSorted.length > neededRealIndex) {
          final ceiling = (realSorted[neededRealIndex].score - 10 - i).clamp(
            100,
            candidate.score,
          );
          candidate = candidate.copyWith(score: ceiling);
          realAbove = _countRealAhead(realSorted, candidate);
          projectedRank = realAbove + adjusted.length + 1;
        } else {
          // Not enough real players to fill top 3 without exceeding pacer cap -> drop excess pacer.
          continue;
        }
      }

      // Enforce top-10 cap (max 3 Pacers in ranks 1..10).
      if (projectedRank <= 10 && pacersInTop10 >= config.maxTop10) {
        final neededRealIndex =
            10 - config.maxTop10 - 1; // index 6 (7th real player)
        if (realSorted.length > neededRealIndex) {
          final ceiling = (realSorted[neededRealIndex].score - 10 - i).clamp(
            50,
            candidate.score,
          );
          candidate = candidate.copyWith(score: ceiling);
          realAbove = _countRealAhead(realSorted, candidate);
          projectedRank = realAbove + adjusted.length + 1;
        } else {
          // Not enough real players to fill top 10 without exceeding pacer cap -> drop excess pacer.
          continue;
        }
      }

      if (projectedRank <= 3) pacersInTop3++;
      if (projectedRank <= 10) pacersInTop10++;
      adjusted.add(candidate);
    }

    // Final verification pass on merged sorted list: drop any excess top-3/top-10 pacers
    // in edge cases where ties pushed a pacer up.
    final merged = [...realSorted, ...adjusted]
      ..sort(compareLeaderboardEntries);
    final allowedBotUids = <String>{};
    var seenTop3 = 0;
    var seenTop10 = 0;
    var rank = 0;
    for (final entry in merged) {
      if (!entry.isBot) {
        rank++;
        continue;
      }
      final nextRank = rank + 1;
      if (nextRank <= 3 && seenTop3 >= config.maxTop3) {
        continue;
      }
      if (nextRank <= 10 && seenTop10 >= config.maxTop10) {
        continue;
      }
      rank = nextRank;
      if (rank <= 3) seenTop3++;
      if (rank <= 10) seenTop10++;
      allowedBotUids.add(entry.uid);
    }

    return [
      for (final p in adjusted)
        if (allowedBotUids.contains(p.uid)) p,
    ];
  }

  int _countRealAhead(
    List<LeaderboardEntry> realSorted,
    LeaderboardEntry candidate,
  ) {
    var count = 0;
    for (final r in realSorted) {
      if (compareLeaderboardEntries(r, candidate) < 0) {
        count++;
      }
    }
    return count;
  }
}
