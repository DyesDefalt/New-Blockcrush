import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'bitmask64.dart';
import 'daily_seed.dart';
import 'leaderboard_models.dart';
import 'rng.dart';
import 'save_data.dart';
import 'tuning.dart';

/// Definition of one of the 10 MVP achievements (`docs/01` §7).
final class AchievementDefinition {
  final String id;
  final int rewardCoins;
  final String titleKey;
  final String descriptionKey;

  const AchievementDefinition({
    required this.id,
    required this.rewardCoins,
    required this.titleKey,
    required this.descriptionKey,
  });
}

/// Catalog of the 10 core achievements from `docs/01` §7.
abstract final class AchievementCatalog {
  static const List<AchievementDefinition> all = [
    AchievementDefinition(
      id: 'lines_100',
      rewardCoins: 100,
      titleKey: 'ach_lines_100_title',
      descriptionKey: 'ach_lines_100_desc',
    ),
    AchievementDefinition(
      id: 'combo_4',
      rewardCoins: 150,
      titleKey: 'ach_combo_4_title',
      descriptionKey: 'ach_combo_4_desc',
    ),
    AchievementDefinition(
      id: 'streak_10',
      rewardCoins: 200,
      titleKey: 'ach_streak_10_title',
      descriptionKey: 'ach_streak_10_desc',
    ),
    AchievementDefinition(
      id: 'perfect_clear_1',
      rewardCoins: 250,
      titleKey: 'ach_perfect_clear_title',
      descriptionKey: 'ach_perfect_clear_desc',
    ),
    AchievementDefinition(
      id: 'score_10k',
      rewardCoins: 200,
      titleKey: 'ach_score_10k_title',
      descriptionKey: 'ach_score_10k_desc',
    ),
    AchievementDefinition(
      id: 'score_25k',
      rewardCoins: 350,
      titleKey: 'ach_score_25k_title',
      descriptionKey: 'ach_score_25k_desc',
    ),
    AchievementDefinition(
      id: 'daily_streak_7',
      rewardCoins: 300,
      titleKey: 'ach_daily_streak_7_title',
      descriptionKey: 'ach_daily_streak_7_desc',
    ),
    AchievementDefinition(
      id: 'runs_50',
      rewardCoins: 200,
      titleKey: 'ach_runs_50_title',
      descriptionKey: 'ach_runs_50_desc',
    ),
    AchievementDefinition(
      id: 'all_themes',
      rewardCoins: 300,
      titleKey: 'ach_all_themes_title',
      descriptionKey: 'ach_all_themes_desc',
    ),
    AchievementDefinition(
      id: 'score_5k_no_rescue',
      rewardCoins: 250,
      titleKey: 'ach_score_5k_no_rescue_title',
      descriptionKey: 'ach_score_5k_no_rescue_desc',
    ),
  ];

  static AchievementDefinition? byId(String id) {
    for (final a in all) {
      if (a.id == id) return a;
    }
    return null;
  }
}

/// Type of daily mission metric.
enum DailyMissionType {
  clearLines,
  playRuns,
  reachCombo,
  scoreInSingleRun,
  reachStreak,
}

/// Deterministic daily mission definition (`30..80` coins).
final class DailyMission {
  final String id;
  final DailyMissionType type;
  final int target;
  final int rewardCoins;

  const DailyMission({
    required this.id,
    required this.type,
    required this.target,
    required this.rewardCoins,
  });
}

/// Result of any economy mutation, returning the updated immutable [SaveData].
final class EconomyResult {
  final SaveData save;
  final int coinsDelta;
  final int xpDelta;
  final int levelsGained;
  final bool applied;
  final String? reason;
  final List<String> newlyUnlockedAchievements;

  const EconomyResult({
    required this.save,
    this.coinsDelta = 0,
    this.xpDelta = 0,
    this.levelsGained = 0,
    this.applied = true,
    this.reason,
    this.newlyUnlockedAchievements = const [],
  });
}

/// Centralized pure-Dart economy & progression service (`docs/01` §7, `docs/02` §4).
///
/// Enforces:
/// - Idempotency keys (`claimedIds`) to prevent double claims
/// - Daily caps (`rewarded_daily_cap=12`, `daily_gift_cap=3`)
/// - Non-negative coin balance invariant
/// - Free accessibility themes (`classic`, `monochrome`)
abstract final class RewardService {
  static const List<DailyMission> _missionPool = [
    DailyMission(
      id: 'clear_10_lines',
      type: DailyMissionType.clearLines,
      target: 10,
      rewardCoins: 40,
    ),
    DailyMission(
      id: 'clear_25_lines',
      type: DailyMissionType.clearLines,
      target: 25,
      rewardCoins: 70,
    ),
    DailyMission(
      id: 'play_3_runs',
      type: DailyMissionType.playRuns,
      target: 3,
      rewardCoins: 50,
    ),
    DailyMission(
      id: 'reach_combo_2',
      type: DailyMissionType.reachCombo,
      target: 2,
      rewardCoins: 30,
    ),
    DailyMission(
      id: 'reach_combo_3',
      type: DailyMissionType.reachCombo,
      target: 3,
      rewardCoins: 60,
    ),
    DailyMission(
      id: 'score_2500_run',
      type: DailyMissionType.scoreInSingleRun,
      target: 2500,
      rewardCoins: 55,
    ),
    DailyMission(
      id: 'score_5000_run',
      type: DailyMissionType.scoreInSingleRun,
      target: 5000,
      rewardCoins: 80,
    ),
    DailyMission(
      id: 'reach_streak_4',
      type: DailyMissionType.reachStreak,
      target: 4,
      rewardCoins: 45,
    ),
  ];

  /// Generates 3 deterministic daily missions (`30..80` coins) for [dateYyyyMmDd].
  static List<DailyMission> generateDailyMissions(String dateYyyyMmDd) {
    final digest = sha256
        .convert(utf8.encode('kubosnap-missions:$dateYyyyMmDd'))
        .bytes;
    final rng = DeterministicRng(BitMask64.fromBigEndianBytes(digest, 0));
    final pool = List<DailyMission>.from(_missionPool);
    final chosen = <DailyMission>[];
    final usedTypes = <DailyMissionType>{};

    while (chosen.length < Tuning.dailyMissionCount && pool.isNotEmpty) {
      final idx = rng.nextInt(pool.length);
      final candidate = pool.removeAt(idx);
      if (usedTypes.add(candidate.type) ||
          pool.length < Tuning.dailyMissionCount - chosen.length) {
        chosen.add(candidate);
      }
    }
    return List<DailyMission>.unmodifiable(chosen);
  }

  /// XP formula (`docs/01` §7): `floor(score / 50) + lines * 2 + (perfect ? 50 : 0)`.
  static int computeXpGain({
    required int score,
    required int lines,
    required bool hadPerfectClear,
  }) {
    final safeScore = score < 0 ? 0 : score;
    final safeLines = lines < 0 ? 0 : lines;
    return (safeScore ~/ Tuning.xpScoreDivisor) +
        (safeLines * Tuning.xpPerLine) +
        (hadPerfectClear ? Tuning.xpPerfectClearBonus : 0);
  }

  /// XP required to advance from [level] to `level + 1`: `500 + 250 * level`.
  static int xpToNextLevel(int level) {
    final safeLevel = level < 1 ? 1 : level;
    return Tuning.xpBaseNextLevel + Tuning.xpPerLevelStep * safeLevel;
  }

  /// Base coins earned from finishing a run: `min(floor(score / 100), 50)`.
  static int computeRunCoins(int score) {
    if (score <= 0) return 0;
    final raw = score ~/ Tuning.runCoinsDivisor;
    return raw > Tuning.runCoinsCap ? Tuning.runCoinsCap : raw;
  }

  /// Maximum number of ephemeral per-run / daily-gift keys retained in
  /// `SaveData.economy.claimedIds` so saves never grow unbounded.
  static const int maxEphemeralClaimedIds = 200;

  /// Rolls over daily counters (`rewardedToday`, `dailyGiftsToday`,
  /// `interstitialsToday`, and daily mission progress) when the date has
  /// changed, allowing callers to refresh counters BEFORE launching any
  /// rewarded ad.
  ///
  /// Defaults to canonical UTC+7 (`Asia/Jakarta`) date derived from [nowUtc],
  /// or uses [localDate] (`YYYY-MM-DD`) when explicitly provided.
  static SaveData rolloverDailyCounters(
    SaveData save,
    DateTime nowUtc, {
    String? localDate,
  }) {
    final targetDate =
        localDate ?? DailySeed.utcPlus7DateString(nowUtc.toUtc());
    return _rolloverDailyCountersIfNeeded(save, targetDate);
  }

  /// Grants end-of-run coins, XP, level-ups, mission progress, and achievements.
  ///
  /// When [countAsScoredRun] is `false` (e.g. `GameMode.dailyPractice` or FTUE),
  /// zero progression stats (`bestScore`, `totalRuns`, `linesTotal`,
  /// `missionProgress`, or achievements) are mutated.
  static EconomyResult grantRunCoins(
    SaveData save, {
    required String runId,
    required int score,
    required int lines,
    int maxCombo = 0,
    int maxStreak = 0,
    bool hadPerfectClear = false,
    int rescuesUsed = 0,
    required String localDate,
    bool countAsScoredRun = true,
  }) {
    final key = 'run:$runId';
    if (save.economy.claimedIds.contains(key)) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: 'ALREADY_CLAIMED',
      );
    }

    var current = _rolloverDailyCountersIfNeeded(save, localDate);
    if (!countAsScoredRun) {
      final updated = current.copyWith(
        economy: current.economy.copyWith(
          claimedIds: _appendClaimedId(current.economy.claimedIds, key),
        ),
      );
      return EconomyResult(
        save: updated,
        coinsDelta: 0,
        xpDelta: 0,
        levelsGained: 0,
        applied: true,
      );
    }

    final runCoins = computeRunCoins(score);
    final xpGain = computeXpGain(
      score: score,
      lines: lines,
      hadPerfectClear: hadPerfectClear,
    );

    final (newLevel, newXp, levelsGained) = _applyXp(
      current.player.level,
      current.player.xp,
      xpGain,
    );

    final nextBestScore = score > current.player.bestScore
        ? score
        : current.player.bestScore;
    final nextNoRescueStreak = rescuesUsed == 0
        ? current.player.runsWithoutRescueStreak + 1
        : 0;

    final updatedPlayer = current.player.copyWith(
      level: newLevel,
      xp: newXp,
      coins: current.player.coins + runCoins,
      bestScore: nextBestScore,
      totalRuns: current.player.totalRuns + 1,
      runsWithoutRescueStreak: nextNoRescueStreak,
    );

    final updatedStats = current.stats.copyWith(
      linesTotal: current.stats.linesTotal + (lines < 0 ? 0 : lines),
      perfectClears: current.stats.perfectClears + (hadPerfectClear ? 1 : 0),
      bestCombo: maxCombo > current.stats.bestCombo
          ? maxCombo
          : current.stats.bestCombo,
      bestStreak: maxStreak > current.stats.bestStreak
          ? maxStreak
          : current.stats.bestStreak,
      rescuesTotal:
          current.stats.rescuesTotal + (rescuesUsed < 0 ? 0 : rescuesUsed),
    );

    // Update daily mission progress.
    final missions = generateDailyMissions(localDate);
    final nextProgress = Map<String, int>.from(current.economy.missionProgress);
    for (final m in missions) {
      final prev = nextProgress[m.id] ?? 0;
      switch (m.type) {
        case DailyMissionType.clearLines:
          nextProgress[m.id] = prev + (lines < 0 ? 0 : lines);
        case DailyMissionType.playRuns:
          nextProgress[m.id] = prev + 1;
        case DailyMissionType.reachCombo:
          if (maxCombo > prev) nextProgress[m.id] = maxCombo;
        case DailyMissionType.scoreInSingleRun:
          if (score > prev) nextProgress[m.id] = score;
        case DailyMissionType.reachStreak:
          if (maxStreak > prev) nextProgress[m.id] = maxStreak;
      }
    }

    current = current.copyWith(
      player: updatedPlayer,
      stats: updatedStats,
      economy: current.economy.copyWith(
        claimedIds: _appendClaimedId(current.economy.claimedIds, key),
        missionDate: localDate,
        missionProgress: Map<String, int>.unmodifiable(nextProgress),
      ),
    );

    final achResult = unlockAchievements(
      current,
      runScore: score,
      runRescuesUsed: rescuesUsed,
    );

    return EconomyResult(
      save: achResult.save,
      coinsDelta: runCoins + achResult.coinsDelta,
      xpDelta: xpGain,
      levelsGained: levelsGained,
      applied: true,
      newlyUnlockedAchievements: achResult.newlyUnlockedAchievements,
    );
  }

  /// Grants rewarded double run coins (`+baseRunCoins`, capped at `+50`, counts toward daily rewarded cap).
  static EconomyResult grantDoubleRunCoins(
    SaveData save, {
    required String runId,
    required int baseRunCoins,
    required String localDate,
    int? rewardedEpochMs,
  }) {
    final key = 'double_run:$runId';
    if (save.economy.claimedIds.contains(key)) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: 'ALREADY_CLAIMED',
      );
    }
    final current = _rolloverDailyCountersIfNeeded(save, localDate);
    if (current.economy.rewardedToday >= Tuning.rewardedDailyCap) {
      return EconomyResult(
        save: current,
        applied: false,
        reason: 'REWARDED_DAILY_CAP',
      );
    }
    final bonus = baseRunCoins.clamp(0, Tuning.runCoinsCap);
    final updated = current.copyWith(
      player: current.player.copyWith(coins: current.player.coins + bonus),
      economy: current.economy.copyWith(
        rewardedToday: current.economy.rewardedToday + 1,
        lastRewardedEpochMs:
            rewardedEpochMs ?? current.economy.lastRewardedEpochMs,
        claimedIds: _appendClaimedId(current.economy.claimedIds, key),
      ),
    );
    return EconomyResult(save: updated, coinsDelta: bonus, applied: true);
  }

  /// Grants optional rewarded Daily Gift (`+50` coins, max `3/day` and `12/day` total rewarded).
  static EconomyResult grantDailyGift(
    SaveData save, {
    required String giftId,
    required String localDate,
    int? rewardedEpochMs,
  }) {
    final key = 'daily_gift:$localDate:$giftId';
    if (save.economy.claimedIds.contains(key)) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: 'ALREADY_CLAIMED',
      );
    }
    final current = _rolloverDailyCountersIfNeeded(save, localDate);
    if (current.economy.dailyGiftsToday >= Tuning.dailyGiftCap) {
      return EconomyResult(
        save: current,
        applied: false,
        reason: 'DAILY_GIFT_CAP',
      );
    }
    if (current.economy.rewardedToday >= Tuning.rewardedDailyCap) {
      return EconomyResult(
        save: current,
        applied: false,
        reason: 'REWARDED_DAILY_CAP',
      );
    }
    final updated = current.copyWith(
      player: current.player.copyWith(
        coins: current.player.coins + Tuning.dailyGiftCoins,
      ),
      economy: current.economy.copyWith(
        dailyGiftsToday: current.economy.dailyGiftsToday + 1,
        rewardedToday: current.economy.rewardedToday + 1,
        lastRewardedEpochMs:
            rewardedEpochMs ?? current.economy.lastRewardedEpochMs,
        claimedIds: _appendClaimedId(current.economy.claimedIds, key),
      ),
    );
    return EconomyResult(
      save: updated,
      coinsDelta: Tuning.dailyGiftCoins,
      applied: true,
    );
  }

  /// Grants 7-day rotating daily login reward (`25, 50, 75, 100, 150, 200, 300`).
  ///
  /// Rejects duplicate claims on the same day or backwards device-clock dates.
  static EconomyResult grantDailyLogin(
    SaveData save, {
    required String localDate,
  }) {
    final last = save.daily.lastClaimDate;
    if (last.isNotEmpty && localDate.compareTo(last) <= 0) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: localDate == last ? 'ALREADY_CLAIMED_TODAY' : 'CLOCK_ROLLBACK',
      );
    }

    final key = 'daily_login:$localDate';
    if (save.economy.claimedIds.contains(key)) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: 'ALREADY_CLAIMED',
      );
    }

    final nextDay = (save.daily.loginDay % Tuning.dailyLoginRewards.length) + 1;
    final reward = Tuning.dailyLoginRewards[nextDay - 1];

    final updated = save.copyWith(
      player: save.player.copyWith(coins: save.player.coins + reward),
      daily: save.daily.copyWith(lastClaimDate: localDate, loginDay: nextDay),
      economy: save.economy.copyWith(
        claimedIds: _appendClaimedId(save.economy.claimedIds, key),
      ),
    );

    return EconomyResult(save: updated, coinsDelta: reward, applied: true);
  }

  /// Completes a Daily Challenge scored attempt (`docs/01` §4 & §7):
  /// - Tracks streak (consecutive day `+1`, missed 1 day uses monthly Grace Token, else reset to `1`).
  /// - Refreshes 1 free monthly Grace Token when month (`YYYY-MM`) changes.
  /// - Awards `+100` coins if `score >= 1000` (idempotent per date).
  /// - Awards `+50` coins if `isTopHalf` (idempotent per date).
  static EconomyResult completeDailyChallenge(
    SaveData save, {
    required String challengeDateUtc7,
    required int score,
    bool isTopHalf = false,
    String? seedHex,
  }) {
    final monthKey = challengeDateUtc7.length >= 7
        ? challengeDateUtc7.substring(0, 7)
        : '';

    var graceTokens = save.daily.graceTokens;
    var graceTokenMonth = save.daily.graceTokenMonth;
    if (monthKey.isNotEmpty && monthKey != graceTokenMonth) {
      graceTokens = Tuning.monthlyGraceTokens;
      graceTokenMonth = monthKey;
    }

    var streak = save.daily.streak;
    var lastDate = save.daily.lastChallengeDate;
    var bestDailyScore = save.daily.lastChallengeScore;

    if (lastDate != challengeDateUtc7) {
      if (lastDate.isEmpty) {
        streak = 1;
      } else {
        final gapDays = _daysBetweenYyyyMmDd(lastDate, challengeDateUtc7);
        if (gapDays == 1) {
          streak += 1;
        } else if (gapDays == 2 && graceTokens > 0) {
          // Missed exactly 1 day -> consume 1 free monthly Grace Token to preserve streak.
          graceTokens -= 1;
          streak += 1;
        } else if (gapDays > 2 || (gapDays == 2 && graceTokens <= 0)) {
          streak = 1;
        }
        // If gapDays <= 0 (clock rollback), do not inflate streak.
      }
      if (lastDate.isEmpty || challengeDateUtc7.compareTo(lastDate) > 0) {
        lastDate = challengeDateUtc7;
        bestDailyScore = score;
      }
    } else if (score > bestDailyScore) {
      bestDailyScore = score;
    }

    var coinsDelta = 0;
    var claimedIds = save.economy.claimedIds;

    final baseKey = 'daily_challenge_base:$challengeDateUtc7';
    if (score >= Tuning.dailyChallengeMinScore &&
        !claimedIds.contains(baseKey)) {
      coinsDelta += Tuning.dailyChallengeBaseCoins;
      claimedIds = _appendClaimedId(claimedIds, baseKey);
    }

    final topHalfKey = 'daily_challenge_top50:$challengeDateUtc7';
    if (isTopHalf && !claimedIds.contains(topHalfKey)) {
      coinsDelta += Tuning.dailyChallengeTopHalfBonusCoins;
      claimedIds = _appendClaimedId(claimedIds, topHalfKey);
    }

    final updated = save.copyWith(
      player: save.player.copyWith(coins: save.player.coins + coinsDelta),
      daily: save.daily.copyWith(
        streak: streak,
        graceTokens: graceTokens,
        graceTokenMonth: graceTokenMonth,
        lastChallengeDate: lastDate,
        lastChallengeScore: bestDailyScore,
        lastChallengeSeedHex: seedHex ?? save.daily.lastChallengeSeedHex,
      ),
      economy: save.economy.copyWith(claimedIds: claimedIds),
    );

    final achResult = unlockAchievements(updated);
    return EconomyResult(
      save: achResult.save,
      coinsDelta: coinsDelta + achResult.coinsDelta,
      applied:
          coinsDelta > 0 ||
          save.daily.lastChallengeDate != challengeDateUtc7 ||
          achResult.newlyUnlockedAchievements.isNotEmpty,
      newlyUnlockedAchievements: achResult.newlyUnlockedAchievements,
    );
  }

  /// Claims a completed daily mission idempotently.
  static EconomyResult claimMission(
    SaveData save, {
    required String dateYyyyMmDd,
    required String missionId,
  }) {
    final missions = generateDailyMissions(dateYyyyMmDd);
    DailyMission? mission;
    for (final m in missions) {
      if (m.id == missionId) {
        mission = m;
        break;
      }
    }
    if (mission == null) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: 'UNKNOWN_MISSION',
      );
    }

    final key = 'mission:$dateYyyyMmDd:$missionId';
    if (save.economy.claimedIds.contains(key) ||
        (save.economy.missionDate == dateYyyyMmDd &&
            save.economy.claimedMissionIds.contains(missionId))) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: 'ALREADY_CLAIMED',
      );
    }

    final progress = save.economy.missionDate == dateYyyyMmDd
        ? (save.economy.missionProgress[missionId] ?? 0)
        : 0;
    if (progress < mission.target) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: 'MISSION_INCOMPLETE',
      );
    }

    final updated = save.copyWith(
      player: save.player.copyWith(
        coins: save.player.coins + mission.rewardCoins,
      ),
      economy: save.economy.copyWith(
        claimedIds: _appendClaimedId(save.economy.claimedIds, key),
        claimedMissionIds: _appendUnique(
          save.economy.claimedMissionIds,
          missionId,
        ),
      ),
    );
    return EconomyResult(
      save: updated,
      coinsDelta: mission.rewardCoins,
      applied: true,
    );
  }

  /// Evaluates all 10 achievements and unlocks newly met ones idempotently.
  static EconomyResult unlockAchievements(
    SaveData save, {
    int? runScore,
    int? runRescuesUsed,
  }) {
    final already = save.economy.unlockedAchievements.toSet();
    final newlyUnlocked = <String>[];
    var totalBonusCoins = 0;

    bool meets(String id) {
      return switch (id) {
        'lines_100' => save.stats.linesTotal >= 100,
        'combo_4' => save.stats.bestCombo >= 4,
        'streak_10' => save.stats.bestStreak >= 10,
        'perfect_clear_1' => save.stats.perfectClears >= 1,
        'score_10k' => save.player.bestScore >= 10000,
        'score_25k' => save.player.bestScore >= 25000,
        'daily_streak_7' => save.daily.streak >= 7,
        'runs_50' => save.player.totalRuns >= 50,
        'all_themes' => Tuning.allThemes.every(
          (t) => save.entitlements.themes.contains(t),
        ),
        'score_5k_no_rescue' =>
          (runScore ?? 0) >= 5000 && (runRescuesUsed ?? 1) == 0,
        _ => false,
      };
    }

    for (final ach in AchievementCatalog.all) {
      if (!already.contains(ach.id) && meets(ach.id)) {
        newlyUnlocked.add(ach.id);
        totalBonusCoins += ach.rewardCoins;
      }
    }

    if (newlyUnlocked.isEmpty) {
      return EconomyResult(save: save, applied: false);
    }

    var claimedIds = save.economy.claimedIds;
    var unlocked = save.economy.unlockedAchievements;
    for (final id in newlyUnlocked) {
      unlocked = _appendUnique(unlocked, id);
      claimedIds = _appendClaimedId(claimedIds, 'achievement:$id');
    }

    final updated = save.copyWith(
      player: save.player.copyWith(coins: save.player.coins + totalBonusCoins),
      economy: save.economy.copyWith(
        unlockedAchievements: unlocked,
        claimedIds: claimedIds,
      ),
    );

    return EconomyResult(
      save: updated,
      coinsDelta: totalBonusCoins,
      applied: true,
      newlyUnlockedAchievements: List<String>.unmodifiable(newlyUnlocked),
    );
  }

  /// Purchases a cosmetic theme with coins (`classic`/`monochrome` free, `sunset`/`neon` 2500 coins).
  static EconomyResult purchaseThemeWithCoins(
    SaveData save, {
    required String themeId,
  }) {
    final normalized = themeId.trim().toLowerCase();
    if (!Tuning.allThemes.contains(normalized)) {
      return EconomyResult(save: save, applied: false, reason: 'UNKNOWN_THEME');
    }
    if (save.entitlements.themes.contains(normalized) ||
        Tuning.freeThemes.contains(normalized)) {
      return EconomyResult(save: save, applied: false, reason: 'ALREADY_OWNED');
    }

    final cost = normalized == 'sunset'
        ? Tuning.themeSunsetCoinCost
        : Tuning.themeNeonCoinCost;
    if (save.player.coins < cost) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: 'INSUFFICIENT_COINS',
      );
    }

    final updated = save.copyWith(
      player: save.player.copyWith(coins: save.player.coins - cost),
      entitlements: save.entitlements.copyWith(
        themes: [...save.entitlements.themes, normalized],
      ),
    );
    final achResult = unlockAchievements(updated);
    return EconomyResult(
      save: achResult.save,
      coinsDelta: -cost + achResult.coinsDelta,
      applied: true,
      newlyUnlockedAchievements: achResult.newlyUnlockedAchievements,
    );
  }

  /// Spends [cost] coins (defaults to `Tuning.rescueCoinCost`, 250) for a
  /// single run rescue, enforcing non-negative balance & idempotency.
  static EconomyResult spendRescueCoins(
    SaveData save, {
    required String runId,
    int cost = Tuning.rescueCoinCost,
  }) {
    final key = 'rescue_spend:$runId';
    if (save.economy.claimedIds.contains(key)) {
      return EconomyResult(save: save, applied: false, reason: 'ALREADY_SPENT');
    }
    final effectiveCost = cost < 0 ? 0 : cost;
    if (save.player.coins < effectiveCost) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: 'INSUFFICIENT_COINS',
      );
    }
    final updated = save.copyWith(
      player: save.player.copyWith(coins: save.player.coins - effectiveCost),
      economy: save.economy.copyWith(
        claimedIds: _appendClaimedId(save.economy.claimedIds, key),
      ),
    );
    return EconomyResult(
      save: updated,
      coinsDelta: -effectiveCost,
      applied: true,
    );
  }

  /// Grants Weekly League season coin reward once per `seasonId` (never to bots/opted-out).
  static EconomyResult grantLeagueReward(
    SaveData save, {
    required String seasonId,
    required LeagueTier tier,
    required int rank,
    bool isBot = false,
  }) {
    final key = 'league_reward:$seasonId';
    if (save.economy.claimedIds.contains(key)) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: 'ALREADY_CLAIMED',
      );
    }
    final coins = leagueCoinReward(
      tier: tier,
      rank: rank,
      isBot: isBot,
      optedOut: save.leaderboard.optOut,
      active: true,
    );
    if (coins <= 0) {
      return EconomyResult(save: save, applied: false, reason: 'NOT_ELIGIBLE');
    }
    final updated = save.copyWith(
      player: save.player.copyWith(coins: save.player.coins + coins),
      economy: save.economy.copyWith(
        claimedIds: _appendClaimedId(save.economy.claimedIds, key),
      ),
    );
    return EconomyResult(save: updated, coinsDelta: coins, applied: true);
  }

  /// Grants IAP coin pack idempotently by purchase token / transaction ID.
  static EconomyResult grantIapCoins(
    SaveData save, {
    required String purchaseToken,
    required int coins,
    int? purchaseEpochMs,
  }) {
    if (coins <= 0) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: 'INVALID_AMOUNT',
      );
    }
    final key = 'iap:$purchaseToken';
    if (save.economy.claimedIds.contains(key)) {
      return EconomyResult(
        save: save,
        applied: false,
        reason: 'ALREADY_CLAIMED',
      );
    }
    final updated = save.copyWith(
      player: save.player.copyWith(coins: save.player.coins + coins),
      economy: save.economy.copyWith(
        lastPurchaseEpochMs:
            purchaseEpochMs ?? save.economy.lastPurchaseEpochMs,
        claimedIds: _appendClaimedId(save.economy.claimedIds, key),
      ),
    );
    return EconomyResult(save: updated, coinsDelta: coins, applied: true);
  }

  /// Prunes ephemeral per-run / daily-gift idempotency keys (`run:`,
  /// `double_run:`, `daily_gift:`, `rescue_spend:`) beyond [maxEphemeral],
  /// while preserving all permanent keys (`iap:`, `iap_starter_pack`,
  /// `achievement:`, `daily_login:`, `login:`, `season:`, `season_reward:`,
  /// `league_reward:`, `mission:`, `daily_challenge_*`).
  static List<String> pruneClaimedIds(
    List<String> claimedIds, {
    int maxEphemeral = maxEphemeralClaimedIds,
  }) {
    final safeCap = maxEphemeral < 0 ? 0 : maxEphemeral;
    var ephemeralCount = 0;
    for (final id in claimedIds) {
      if (_isEphemeralClaimedId(id)) {
        ephemeralCount++;
      }
    }
    if (ephemeralCount <= safeCap) {
      return claimedIds;
    }

    var toDrop = ephemeralCount - safeCap;
    final pruned = <String>[];
    for (final id in claimedIds) {
      if (_isEphemeralClaimedId(id) && toDrop > 0) {
        toDrop--;
        continue;
      }
      pruned.add(id);
    }
    return List<String>.unmodifiable(pruned);
  }

  static bool _isEphemeralClaimedId(String id) {
    return id.startsWith('run:') ||
        id.startsWith('double_run:') ||
        id.startsWith('daily_gift:') ||
        id.startsWith('rescue_spend:');
  }

  static SaveData _rolloverDailyCountersIfNeeded(
    SaveData save,
    String localDate,
  ) {
    if (save.economy.dailyResetDate == localDate) {
      return save;
    }
    final resetMissions = save.economy.missionDate != localDate;
    return save.copyWith(
      economy: save.economy.copyWith(
        dailyResetDate: localDate,
        rewardedToday: 0,
        dailyGiftsToday: 0,
        interstitialsToday: 0,
        claimedIds: pruneClaimedIds(save.economy.claimedIds),
        missionDate: resetMissions ? localDate : save.economy.missionDate,
        missionProgress: resetMissions
            ? const {}
            : save.economy.missionProgress,
        claimedMissionIds: resetMissions
            ? const []
            : save.economy.claimedMissionIds,
      ),
    );
  }

  static (int level, int xp, int gained) _applyXp(
    int level,
    int xp,
    int xpGain,
  ) {
    var curLevel = level < 1 ? 1 : level;
    var curXp = (xp < 0 ? 0 : xp) + (xpGain < 0 ? 0 : xpGain);
    var gained = 0;
    while (curXp >= xpToNextLevel(curLevel)) {
      curXp -= xpToNextLevel(curLevel);
      curLevel++;
      gained++;
    }
    return (curLevel, curXp, gained);
  }

  static int _daysBetweenYyyyMmDd(String from, String to) {
    final start = DateTime.tryParse('${from}T00:00:00Z');
    final end = DateTime.tryParse('${to}T00:00:00Z');
    if (start == null || end == null) return 999;
    return end.difference(start).inDays;
  }

  static List<String> _appendClaimedId(List<String> list, String value) {
    if (list.contains(value)) return pruneClaimedIds(list);
    return pruneClaimedIds(List<String>.unmodifiable([...list, value]));
  }

  static List<String> _appendUnique(List<String> list, String value) {
    if (list.contains(value)) return list;
    return List<String>.unmodifiable([...list, value]);
  }
}
