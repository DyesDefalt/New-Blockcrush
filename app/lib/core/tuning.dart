/// Single source of truth for KuboSnap core gameplay, economy, ads, and league tuning.
///
/// Mirrors `docs/01`, `docs/02`, `docs/06`, and `docs/10`.
/// Pure Dart only — zero Flutter framework dependencies.
abstract final class Tuning {
  // Board & tray
  static const int boardSize = 8;
  static const int boardCells = boardSize * boardSize; // 64
  static const int traySize = 3;
  static const int colorCount = 6;
  static const String dailySalt = 'blockcrush-v1:';

  // Difficulty tiers
  static const int tierAToBScore = 2500;
  static const int tierBToCScore = 10000;
  static const int difficultyFreezeScore = 50000;

  // Generator & soft pity
  static const int maxGeneratorAttempts = 20;
  static const int weightScale = 1000;
  static const int softPityTriggerPlacements = 4;
  static const int softPityMaxConsecutive = 3;
  static const int softPityBoostNumerator = 6;
  static const int softPityBoostDenominator = 5;
  static const Set<String> softPityPieceIds = {'I2', 'I3', 'L3', 'O2'};

  // Scoring
  static const int basePointsPerCell = 10;
  static const int comboBaseTenths = 10;
  static const int comboStepTenths = 5;
  static const int streakBaseTenths = 10;
  static const int streakStepTenths = 1;
  static const int streakMaxTenths = 30;
  static const int perfectClearBonus = 300;
  static const int maxSafeScore = 9007199254740991; // 2^53 - 1 (JS/Web safe)

  // Rescue
  static const int minScoreForRescue = 500;
  static const int maxRescuesPerRun = 1;
  static const int rescueRowsToClear = 2;
  static const int rescueCoinCost = 250;

  // Economy & meta progression
  static const int runCoinsDivisor = 100;
  static const int runCoinsCap = 50;
  static const int dailyChallengeMinScore = 1000;
  static const int dailyChallengeBaseCoins = 100;
  static const int dailyChallengeTopHalfBonusCoins = 50;
  static const List<int> dailyLoginRewards = [25, 50, 75, 100, 150, 200, 300];
  static const int monthlyGraceTokens = 1;
  static const int dailyMissionCount = 3;
  static const int dailyMissionMinCoins = 30;
  static const int dailyMissionMaxCoins = 80;
  static const int rewardedDailyCap = 12;
  static const int dailyGiftCap = 3;
  static const int dailyGiftCoins = 50;
  static const int rewardedDailyCoinsCap = 150;
  static const int themeSunsetCoinCost = 2500;
  static const int themeNeonCoinCost = 2500;
  static const Set<String> freeThemes = {'classic', 'monochrome'};
  static const Set<String> allThemes = {
    'classic',
    'monochrome',
    'sunset',
    'neon',
  };
  static const int xpScoreDivisor = 50;
  static const int xpPerLine = 2;
  static const int xpPerfectClearBonus = 50;
  static const int xpBaseNextLevel = 500;
  static const int xpPerLevelStep = 250;

  // Interstitial & ad caps
  static const int ftueAdFreeRuns = 3;
  static const int interstitialCooldownSeconds = 180;
  static const int interstitialAfterRewardedCooldownSeconds = 90;
  static const int interstitialAfterPurchaseCooldownSeconds = 86400; // 24h
  static const int interstitialSessionCap = 2;
  static const int interstitialDailyCap = 6;

  // League, moderation & pacer
  static const int leagueCohortSize = 50;
  static const int leaguePromoteRankMax = 10;
  static const int leagueDemoteRankMin = 41;
  static const int displayNameMaxLength = 14;
  static const String pacerLabel = 'Pacer';
  static const int pacerColdStartRealThreshold = 20;
  static const int pacerColdStartTargetTotal = 35;
  static const int pacerHybridRealThreshold = 45;
  static const int pacerHybridMaxPacers = 5;
  static const int pacerOffGlobalDau = 1000;
  static const int pacerMaxTop3 = 1;
  static const int pacerMaxTop10 = 3;
  static const double pacerMaxRatio = 0.8;
  static const int leaderboardCacheSeconds = 30;
  static const int submitCooldownSeconds = 30;
  static const int submitDailyCap = 60;
  static const int analyticsOfflineBufferMax = 50;
}
