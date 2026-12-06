import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';

void main() {
  group('SaveData & SaveMigrator', () {
    test('migrates legacy v0 flat payload to v1 with safe defaults and free themes', () {
      final v0 = <String, dynamic>{
        'highScore': 14200,
        'coins': -50, // Negative must clamp to 0
        'removeAds': true,
        'themes': ['sunset'],
      };
      final migrated = SaveMigrator.migrate(v0);
      expect(migrated.version, SaveData.currentVersion);
      expect(migrated.player.bestScore, 14200);
      expect(migrated.player.coins, 0);
      expect(migrated.entitlements.removeAds, isTrue);
      // Accessibility guarantee: classic & monochrome are always unlocked.
      expect(
        migrated.entitlements.themes,
        containsAll(['classic', 'monochrome', 'sunset']),
      );

      // Round-trip JSON
      final roundTrip = SaveData.fromJson(migrated.toJson());
      expect(roundTrip.player.bestScore, 14200);
      expect(
        roundTrip.entitlements.themes,
        containsAll(['classic', 'monochrome', 'sunset']),
      );
      expect(roundTrip.player.sessionCount, 0);
      expect(roundTrip.flags.ageVerified, isFalse);
      expect(roundTrip.flags.personalizedAdsAllowed, isFalse);
      expect(roundTrip.flags.blockedUids, isEmpty);
      expect(roundTrip.flags.offlineQueue, isEmpty);
    });

    test('persists sessionCount, ageVerified, personalizedAdsAllowed, blockedUids, and caps offlineQueue at 20', () {
      // Backward-compat: older v1 save lacking new fields parses cleanly.
      final legacyV1 = SaveData.fromJson({
        'version': 1,
        'player': {'bestScore': 999, 'totalRuns': 4},
        'flags': {'consentGranted': true, 'ftueComplete': true},
      });
      expect(legacyV1.player.sessionCount, 0);
      expect(legacyV1.flags.ageVerified, isFalse);
      expect(legacyV1.flags.personalizedAdsAllowed, isFalse);
      expect(legacyV1.flags.blockedUids, isEmpty);
      expect(legacyV1.flags.offlineQueue, isEmpty);

      // 25 queued entries -> capped at latest 20 on copyWith/toJson and fromJson.
      final rawQueue = [
        for (var i = 0; i < 25; i++)
          <String, dynamic>{'id': 'run_$i', 'score': i * 100},
      ];
      final updated = legacyV1.copyWith(
        player: legacyV1.player.copyWith(sessionCount: 7),
        flags: legacyV1.flags.copyWith(
          ageVerified: true,
          personalizedAdsAllowed: true,
          blockedUids: ['uid_a', 'uid_b', 'uid_a', '  '],
          offlineQueue: rawQueue,
        ),
      );
      expect(updated.player.sessionCount, 7);
      expect(updated.flags.ageVerified, isTrue);
      expect(updated.flags.personalizedAdsAllowed, isTrue);
      expect(updated.flags.blockedUids, ['uid_a', 'uid_b']);
      expect(updated.flags.offlineQueue.length, 20);
      expect(updated.flags.offlineQueue.first['id'], 'run_5');
      expect(updated.flags.offlineQueue.last['id'], 'run_24');

      // Also enforce cap on direct fromJson parse with >20 entries.
      final json = updated.toJson();
      (json['flags'] as Map<String, dynamic>)['offlineQueue'] = rawQueue;
      final reparsed = SaveData.fromJson(json);
      expect(reparsed.player.sessionCount, 7);
      expect(reparsed.flags.ageVerified, isTrue);
      expect(reparsed.flags.personalizedAdsAllowed, isTrue);
      expect(reparsed.flags.blockedUids, ['uid_a', 'uid_b']);
      expect(reparsed.flags.offlineQueue.length, 20);
      expect(reparsed.flags.offlineQueue.first['id'], 'run_5');
      expect(reparsed.flags.offlineQueue.last['id'], 'run_24');
    });
  });

  group('RewardService (Economy)', () {
    test('run coins cap at 50, XP levels up accurately, and double claims are blocked', () {
      var save = SaveData.initial();
      final res = RewardService.grantRunCoins(
        save,
        runId: 'run-1',
        score: 8000, // floor(8000/100)=80 -> capped at 50; XP = 160 + 40 + 50 = 250
        lines: 20,
        maxCombo: 4,
        maxStreak: 10,
        hadPerfectClear: true,
        rescuesUsed: 0,
        localDate: '2026-12-05',
      );
      expect(res.applied, isTrue);
      expect(res.xpDelta, 250);
      expect(
        res.newlyUnlockedAchievements,
        containsAll([
          'combo_4',
          'streak_10',
          'perfect_clear_1',
          'score_5k_no_rescue',
        ]),
      );
      // Base 50 + combo_4(150) + streak_10(200) + perfect_clear_1(250) + score_5k_no_rescue(250) = 900
      expect(res.coinsDelta, 900);
      expect(res.save.player.coins, 900);

      // Idempotency: re-claiming same runId yields 0 delta.
      final dup = RewardService.grantRunCoins(
        res.save,
        runId: 'run-1',
        score: 8000,
        lines: 20,
        localDate: '2026-12-05',
      );
      expect(dup.applied, isFalse);
      expect(dup.save.player.coins, 900);

      // XP level-up formula: xpToNext(1) = 750, xpToNext(2) = 1000.
      expect(RewardService.xpToNextLevel(1), 750);
      expect(RewardService.xpToNextLevel(2), 1000);
      final bigXp = RewardService.grantRunCoins(
        res.save,
        runId: 'run-2',
        score: 30000, // XP = 600 -> 250 + 600 = 850 -> level 2 with 100 xp
        lines: 0,
        localDate: '2026-12-05',
      );
      expect(bigXp.save.player.level, 2);
      expect(bigXp.save.player.xp, 100);
      expect(bigXp.levelsGained, 1);
    });

    test(
      '7-day daily login cycles 25..300 and blocks same-day or clock rollback',
      () {
        var save = SaveData.initial();
        const expected = [25, 50, 75, 100, 150, 200, 300, 25];
        for (var d = 1; d <= 8; d++) {
          final date = '2026-12-${d.toString().padLeft(2, '0')}';
          final r = RewardService.grantDailyLogin(save, localDate: date);
          expect(r.applied, isTrue);
          expect(r.coinsDelta, expected[d - 1]);
          save = r.save;
        }
        // Same day blocked
        expect(
          RewardService.grantDailyLogin(save, localDate: '2026-12-08').applied,
          isFalse,
        );
        // Rollback blocked
        expect(
          RewardService.grantDailyLogin(save, localDate: '2026-12-07').reason,
          'CLOCK_ROLLBACK',
        );
      },
    );

    test('Daily Challenge streak uses monthly Grace Token on 1 missed day and is idempotent', () {
      var save = SaveData.initial();
      // Day 1: score >= 1000 -> +100 coins, streak 1
      var r = RewardService.completeDailyChallenge(
        save,
        challengeDateUtc7: '2026-12-01',
        score: 1500,
        isTopHalf: true,
      );
      expect(r.coinsDelta, 150); // 100 + 50 top half
      expect(r.save.daily.streak, 1);
      expect(r.save.daily.graceTokens, 1);
      save = r.save;

      // Re-completing same date yields 0 coins
      r = RewardService.completeDailyChallenge(
        save,
        challengeDateUtc7: '2026-12-01',
        score: 2000,
        isTopHalf: true,
      );
      expect(r.coinsDelta, 0);

      // Miss 2026-12-02, play 2026-12-03 -> consumes Grace Token, streak becomes 2!
      r = RewardService.completeDailyChallenge(
        save,
        challengeDateUtc7: '2026-12-03',
        score: 1200,
      );
      expect(r.save.daily.streak, 2);
      expect(r.save.daily.graceTokens, 0);
      save = r.save;

      // Miss 2026-12-04 (no Grace Token left), play 2026-12-05 -> resets streak to 1.
      r = RewardService.completeDailyChallenge(
        save,
        challengeDateUtc7: '2026-12-05',
        score: 1200,
      );
      expect(r.save.daily.streak, 1);
    });

    test('enforces daily gift cap (3/day), rewarded cap (12/day), theme & rescue coin spend', () {
      var save = SaveData.initial();
      // 3 daily gifts succeed, 4th blocked
      for (var i = 1; i <= 3; i++) {
        final r = RewardService.grantDailyGift(
          save,
          giftId: 'g$i',
          localDate: '2026-12-05',
        );
        expect(r.applied, isTrue);
        expect(r.coinsDelta, 50);
        save = r.save;
      }
      expect(
        RewardService.grantDailyGift(
          save,
          giftId: 'g4',
          localDate: '2026-12-05',
        ).reason,
        'DAILY_GIFT_CAP',
      );

      // Remaining 9 rewarded double-run ads reach cap of 12; 13th blocked
      for (var i = 1; i <= 9; i++) {
        final r = RewardService.grantDoubleRunCoins(
          save,
          runId: 'dr$i',
          baseRunCoins: 50,
          localDate: '2026-12-05',
        );
        expect(r.applied, isTrue);
        save = r.save;
      }
      expect(save.economy.rewardedToday, 12);
      expect(
        RewardService.grantDoubleRunCoins(
          save,
          runId: 'dr10',
          baseRunCoins: 50,
          localDate: '2026-12-05',
        ).reason,
        'REWARDED_DAILY_CAP',
      );

      // Rescue spend (250 coins) respects balance & idempotency
      final rescueSpend = RewardService.spendRescueCoins(save, runId: 'r1');
      expect(rescueSpend.applied, isTrue);
      expect(rescueSpend.coinsDelta, -250);
      expect(
        RewardService.spendRescueCoins(rescueSpend.save, runId: 'r1').applied,
        isFalse,
      );

      // Theme purchase: sunset costs 2500 (insufficient now -> fails, non-negative invariant preserved)
      expect(
        RewardService.purchaseThemeWithCoins(
          rescueSpend.save,
          themeId: 'sunset',
        ).reason,
        'INSUFFICIENT_COINS',
      );
      final rich = rescueSpend.save.copyWith(
        player: rescueSpend.save.player.copyWith(coins: 5000),
      );
      final boughtSunset = RewardService.purchaseThemeWithCoins(
        rich,
        themeId: 'sunset',
      );
      expect(boughtSunset.applied, isTrue);
      expect(boughtSunset.save.entitlements.themes, contains('sunset'));
      final boughtNeon = RewardService.purchaseThemeWithCoins(
        boughtSunset.save,
        themeId: 'neon',
      );
      expect(boughtNeon.applied, isTrue);
      expect(boughtNeon.newlyUnlockedAchievements, contains('all_themes'));
    });

    test('generates 3 deterministic daily missions (30..80 coins) and claims completed ones', () {
      final m1 = RewardService.generateDailyMissions('2026-12-05');
      final m2 = RewardService.generateDailyMissions('2026-12-05');
      expect(m1.length, 3);
      expect(m1.map((m) => m.id).toList(), m2.map((m) => m.id).toList());
      for (final m in m1) {
        expect(m.rewardCoins, inInclusiveRange(30, 80));
      }

      // Complete missions via a high-scoring run, then claim
      var save = SaveData.initial();
      save = RewardService.grantRunCoins(
        save,
        runId: 'm-run-1',
        score: 6000,
        lines: 30,
        maxCombo: 4,
        maxStreak: 6,
        localDate: '2026-12-05',
      ).save;
      save = RewardService.grantRunCoins(
        save,
        runId: 'm-run-2',
        score: 100,
        lines: 1,
        localDate: '2026-12-05',
      ).save;
      save = RewardService.grantRunCoins(
        save,
        runId: 'm-run-3',
        score: 100,
        lines: 1,
        localDate: '2026-12-05',
      ).save;

      final firstMission = m1.first;
      final claim = RewardService.claimMission(
        save,
        dateYyyyMmDd: '2026-12-05',
        missionId: firstMission.id,
      );
      expect(claim.applied, isTrue);
      expect(claim.coinsDelta, firstMission.rewardCoins);
      // Double claim blocked
      expect(
        RewardService.claimMission(
          claim.save,
          dateYyyyMmDd: '2026-12-05',
          missionId: firstMission.id,
        ).applied,
        isFalse,
      );
    });

    test('rolloverDailyCounters resets dailyGiftsToday & rewardedToday BEFORE rewarded ads on day change', () {
      var save = SaveData.initial();
      // Day 1: claim 1 daily gift -> dailyGiftsToday == 1, rewardedToday == 1.
      final day1Gift = RewardService.grantDailyGift(
        save,
        giftId: 'gift_1',
        localDate: '2026-12-05',
      );
      expect(day1Gift.applied, isTrue);
      save = day1Gift.save;
      expect(save.economy.dailyResetDate, '2026-12-05');
      expect(save.economy.dailyGiftsToday, 1);
      expect(save.economy.rewardedToday, 1);

      // Same UTC+7 day -> rollover is a no-op.
      final sameDay = RewardService.rolloverDailyCounters(
        save,
        DateTime.utc(2026, 12, 5, 10, 0), // 17:00 WIB on 2026-12-05
      );
      expect(sameDay.economy.dailyGiftsToday, 1);
      expect(sameDay.economy.rewardedToday, 1);

      // Next UTC+7 day (18:00 UTC on Dec 5 == 01:00 WIB on Dec 6) -> resets BEFORE ad!
      final day2Rolled = RewardService.rolloverDailyCounters(
        save,
        DateTime.utc(2026, 12, 5, 18, 0),
      );
      expect(day2Rolled.economy.dailyResetDate, '2026-12-06');
      expect(day2Rolled.economy.dailyGiftsToday, 0);
      expect(day2Rolled.economy.rewardedToday, 0);
      expect(day2Rolled.economy.interstitialsToday, 0);

      // Now Day 2 gifts #1, #2, #3 all succeed cleanly with zero Day-2 collision!
      var day2Save = day2Rolled;
      for (var i = 1; i <= 3; i++) {
        final giftNum = day2Save.economy.dailyGiftsToday + 1;
        expect(giftNum, i);
        final res = RewardService.grantDailyGift(
          day2Save,
          giftId: 'gift_$giftNum',
          localDate: '2026-12-06',
        );
        expect(res.applied, isTrue);
        day2Save = res.save;
      }
      expect(day2Save.economy.dailyGiftsToday, 3);
      expect(day2Save.economy.rewardedToday, 3);
    });

    test('spendRescueCoins honors custom cost parameter while defaulting to Tuning.rescueCoinCost', () {
      final base = SaveData.initial().copyWith(
        player: const PlayerSaveData(coins: 400),
      );

      // Custom remote-config cost = 350 -> succeeds with -350 delta
      final customSpend = RewardService.spendRescueCoins(
        base,
        runId: 'rescue_custom_1',
        cost: 350,
      );
      expect(customSpend.applied, isTrue);
      expect(customSpend.coinsDelta, -350);
      expect(customSpend.save.player.coins, 50);

      // Insufficient for custom cost = 100 -> rejected without mutating balance
      final tooExpensive = RewardService.spendRescueCoins(
        customSpend.save,
        runId: 'rescue_custom_2',
        cost: 100,
      );
      expect(tooExpensive.applied, isFalse);
      expect(tooExpensive.reason, 'INSUFFICIENT_COINS');
      expect(tooExpensive.save.player.coins, 50);

      // Lower custom cost = 50 -> succeeds cleanly to 0
      final exactSpend = RewardService.spendRescueCoins(
        customSpend.save,
        runId: 'rescue_custom_3',
        cost: 50,
      );
      expect(exactSpend.applied, isTrue);
      expect(exactSpend.coinsDelta, -50);
      expect(exactSpend.save.player.coins, 0);
    });

    test('dailyPractice (countAsScoredRun: false) does NOT mutate bestScore, totalRuns, linesTotal, missionProgress, or achievements', () {
      final before = SaveData.initial().copyWith(
        player: const PlayerSaveData(
          level: 2,
          xp: 120,
          coins: 500,
          bestScore: 3000,
          totalRuns: 4,
          runsWithoutRescueStreak: 2,
        ),
        stats: const StatsSaveData(
          linesTotal: 95,
          perfectClears: 0,
          bestCombo: 2,
          bestStreak: 3,
          rescuesTotal: 1,
        ),
      );

      final res = RewardService.grantRunCoins(
        before,
        runId: 'practice_run_1',
        score: 30000, // Would unlock score_10k, score_25k, score_5k_no_rescue if scored!
        lines: 40, // Would push linesTotal >= 100 & unlock lines_100 if scored!
        maxCombo: 5, // Would unlock combo_4 if scored!
        maxStreak: 12, // Would unlock streak_10 if scored!
        hadPerfectClear: true, // Would unlock perfect_clear_1 if scored!
        rescuesUsed: 0,
        localDate: '2026-12-05',
        countAsScoredRun: false,
      );

      expect(res.applied, isTrue);
      expect(res.coinsDelta, 0);
      expect(res.xpDelta, 0);
      expect(res.levelsGained, 0);
      expect(res.newlyUnlockedAchievements, isEmpty);

      expect(res.save.player.level, 2);
      expect(res.save.player.xp, 120);
      expect(res.save.player.coins, 500);
      expect(res.save.player.bestScore, 3000);
      expect(res.save.player.totalRuns, 4);
      expect(res.save.player.runsWithoutRescueStreak, 2);
      expect(res.save.stats.linesTotal, 95);
      expect(res.save.stats.perfectClears, 0);
      expect(res.save.stats.bestCombo, 2);
      expect(res.save.stats.bestStreak, 3);
      expect(res.save.stats.rescuesTotal, 1);
      expect(res.save.economy.missionProgress, isEmpty);
      expect(res.save.economy.unlockedAchievements, isEmpty);

      // Still idempotent if re-submitted with the same runId.
      final dup = RewardService.grantRunCoins(
        res.save,
        runId: 'practice_run_1',
        score: 30000,
        lines: 40,
        localDate: '2026-12-05',
        countAsScoredRun: false,
      );
      expect(dup.applied, isFalse);
      expect(dup.reason, 'ALREADY_CLAIMED');
    });

    test('prunes ephemeral run:/daily_gift: claimedIds beyond 200 while keeping all permanent keys', () {
      const permanentKeys = [
        'iap:tok_perm_1',
        'iap_starter_pack',
        'achievement:lines_100',
        'daily_login:2026-12-01',
        'login:2026-12-02',
        'season:2026-W48',
        'season_reward:2026-W48:300',
        'league_reward:2026-W48',
        'mission:2026-12-05:clear_10_lines',
        'daily_challenge_base:2026-12-05',
      ];
      final ephemeralKeys = [
        for (var i = 0; i < 230; i++)
          i.isEven ? 'run:r_$i' : 'daily_gift:2026-12-05:g_$i',
      ];
      var save = SaveData.initial().copyWith(
        economy: EconomySaveData(
          dailyResetDate: '2026-12-05',
          claimedIds: [...permanentKeys, ...ephemeralKeys],
        ),
      );

      // Adding one more run key triggers pruning to permanent + latest 200 ephemeral.
      final res = RewardService.grantRunCoins(
        save,
        runId: 'r_final',
        score: 500,
        lines: 2,
        localDate: '2026-12-05',
      );
      final ids = res.save.economy.claimedIds;

      for (final perm in permanentKeys) {
        expect(ids, contains(perm));
      }
      final remainingEphemeral = ids
          .where(
            (id) =>
                id.startsWith('run:') ||
                id.startsWith('double_run:') ||
                id.startsWith('daily_gift:') ||
                id.startsWith('rescue_spend:'),
          )
          .toList();
      expect(remainingEphemeral.length, RewardService.maxEphemeralClaimedIds);
      expect(remainingEphemeral.last, 'run:r_final');
      expect(remainingEphemeral, isNot(contains('run:r_0')));
      expect(remainingEphemeral, isNot(contains('daily_gift:2026-12-05:g_1')));
    });
  });

  group('InterstitialPolicy (all 11 gates + kill switch)', () {
    final now = DateTime.utc(2026, 12, 5, 12, 0, 0);

    InterstitialContext validCtx() => InterstitialContext(
      consentGranted: true,
      removeAdsEntitled: false,
      interstitialEnabled: true,
      sessionIndex: 1,
      runsCompleted: 3,
      mode: GameMode.classic,
      now: now,
      lastInterstitialAt: now.subtract(const Duration(seconds: 180)),
      lastRewardedAt: now.subtract(const Duration(seconds: 90)),
      lastPurchaseAt: now.subtract(const Duration(hours: 24)),
      interstitialsThisSession: 1,
      interstitialsToday: 5,
      interstitialLoaded: true,
    );

    test('allows when all 11 gates pass and blocks each gate individually', () {
      expect(canShowInterstitial(validCtx()), isTrue);

      final blockedCases = <(InterstitialContext, InterstitialBlockReason)>[
        (
          InterstitialContext(
            consentGranted: false,
            removeAdsEntitled: false,
            sessionIndex: 1,
            runsCompleted: 5,
            mode: GameMode.classic,
            now: now,
            interstitialsThisSession: 0,
            interstitialsToday: 0,
            interstitialLoaded: true,
          ),
          InterstitialBlockReason.consentNotGranted,
        ),
        (
          InterstitialContext(
            consentGranted: true,
            removeAdsEntitled: true,
            sessionIndex: 1,
            runsCompleted: 5,
            mode: GameMode.classic,
            now: now,
            interstitialsThisSession: 0,
            interstitialsToday: 0,
            interstitialLoaded: true,
          ),
          InterstitialBlockReason.removeAdsEntitled,
        ),
        (
          InterstitialContext(
            consentGranted: true,
            removeAdsEntitled: false,
            interstitialEnabled: false,
            sessionIndex: 1,
            runsCompleted: 5,
            mode: GameMode.classic,
            now: now,
            interstitialsThisSession: 0,
            interstitialsToday: 0,
            interstitialLoaded: true,
          ),
          InterstitialBlockReason.killSwitchDisabled,
        ),
        (
          InterstitialContext(
            consentGranted: true,
            removeAdsEntitled: false,
            sessionIndex: 0,
            runsCompleted: 5,
            mode: GameMode.classic,
            now: now,
            interstitialsThisSession: 0,
            interstitialsToday: 0,
            interstitialLoaded: true,
          ),
          InterstitialBlockReason.firstSession,
        ),
        (
          InterstitialContext(
            consentGranted: true,
            removeAdsEntitled: false,
            sessionIndex: 1,
            runsCompleted: 2,
            mode: GameMode.classic,
            now: now,
            interstitialsThisSession: 0,
            interstitialsToday: 0,
            interstitialLoaded: true,
          ),
          InterstitialBlockReason.ftueRunsNotMet,
        ),
        (
          InterstitialContext(
            consentGranted: true,
            removeAdsEntitled: false,
            sessionIndex: 1,
            runsCompleted: 5,
            mode: GameMode.dailyScored,
            now: now,
            interstitialsThisSession: 0,
            interstitialsToday: 0,
            interstitialLoaded: true,
          ),
          InterstitialBlockReason.disallowedMode,
        ),
        (
          InterstitialContext(
            consentGranted: true,
            removeAdsEntitled: false,
            sessionIndex: 1,
            runsCompleted: 5,
            mode: GameMode.classic,
            now: now,
            lastInterstitialAt: now.subtract(const Duration(seconds: 179)),
            interstitialsThisSession: 0,
            interstitialsToday: 0,
            interstitialLoaded: true,
          ),
          InterstitialBlockReason.interstitialCooldown,
        ),
        (
          InterstitialContext(
            consentGranted: true,
            removeAdsEntitled: false,
            sessionIndex: 1,
            runsCompleted: 5,
            mode: GameMode.classic,
            now: now,
            lastRewardedAt: now.subtract(const Duration(seconds: 89)),
            interstitialsThisSession: 0,
            interstitialsToday: 0,
            interstitialLoaded: true,
          ),
          InterstitialBlockReason.rewardedCooldown,
        ),
        (
          InterstitialContext(
            consentGranted: true,
            removeAdsEntitled: false,
            sessionIndex: 1,
            runsCompleted: 5,
            mode: GameMode.classic,
            now: now,
            lastPurchaseAt: now.subtract(
              const Duration(hours: 23, minutes: 59),
            ),
            interstitialsThisSession: 0,
            interstitialsToday: 0,
            interstitialLoaded: true,
          ),
          InterstitialBlockReason.purchaseCooldown,
        ),
        (
          InterstitialContext(
            consentGranted: true,
            removeAdsEntitled: false,
            sessionIndex: 1,
            runsCompleted: 5,
            mode: GameMode.classic,
            now: now,
            interstitialsThisSession: 2,
            interstitialsToday: 2,
            interstitialLoaded: true,
          ),
          InterstitialBlockReason.sessionCapReached,
        ),
        (
          InterstitialContext(
            consentGranted: true,
            removeAdsEntitled: false,
            sessionIndex: 1,
            runsCompleted: 5,
            mode: GameMode.classic,
            now: now,
            interstitialsThisSession: 0,
            interstitialsToday: 6,
            interstitialLoaded: true,
          ),
          InterstitialBlockReason.dailyCapReached,
        ),
        (
          InterstitialContext(
            consentGranted: true,
            removeAdsEntitled: false,
            sessionIndex: 1,
            runsCompleted: 5,
            mode: GameMode.classic,
            now: now,
            interstitialsThisSession: 0,
            interstitialsToday: 0,
            interstitialLoaded: false,
          ),
          InterstitialBlockReason.notLoaded,
        ),
      ];

      for (final (ctx, expectedReason) in blockedCases) {
        final decision = evaluateInterstitial(ctx);
        expect(decision.allowed, isFalse, reason: 'expected $expectedReason');
        expect(decision.blockReason, expectedReason);
      }
    });
  });

  group('LeaderboardModels & PacerEngine', () {
    test(
      '5-step tie-breaker comparator orders score, time, rescues, lines, hash',
      () {
        final t1 = DateTime.utc(2026, 12, 5, 10, 0);
        final t2 = DateTime.utc(2026, 12, 5, 10, 1);

        final a = LeaderboardEntry(
          uid: 'uid-a',
          displayName: 'Alpha',
          score: 10000,
          submittedAtUtc: t1,
          rescues: 0,
          lines: 40,
        );
        final b = LeaderboardEntry(
          uid: 'uid-b',
          displayName: 'Beta',
          score: 10000,
          submittedAtUtc: t2,
          rescues: 0,
          lines: 50,
        );
        expect(
          compareLeaderboardEntries(a, b),
          lessThan(0),
        ); // Earlier time wins

        final c = a.copyWith(rescues: 1);
        expect(
          compareLeaderboardEntries(a, c),
          lessThan(0),
        ); // Fewer rescues wins

        final d = a.copyWith(lines: 35);
        expect(compareLeaderboardEntries(a, d), lessThan(0)); // More lines wins

        final e1 = LeaderboardEntry(
          uid: 'uid-1',
          displayName: 'One',
          score: 5000,
          submittedAtUtc: t1,
        );
        final e2 = LeaderboardEntry(
          uid: 'uid-2',
          displayName: 'Two',
          score: 5000,
          submittedAtUtc: t1,
        );
        expect(compareLeaderboardEntries(e1, e2), isNot(0));
        expect(
          compareLeaderboardEntries(e1, e2),
          -compareLeaderboardEntries(e2, e1),
        );
      },
    );

    test('promotion/demotion boundaries and league coin reward table match docs/10', () {
      expect(
        evaluateSeasonAction(rank: 10, tier: LeagueTier.bronze, active: true),
        SeasonOutcomeAction.promote,
      );
      expect(
        evaluateSeasonAction(rank: 1, tier: LeagueTier.diamond, active: true),
        SeasonOutcomeAction.stay,
      );
      expect(
        evaluateSeasonAction(rank: 41, tier: LeagueTier.bronze, active: true),
        SeasonOutcomeAction.stay,
      );
      expect(
        evaluateSeasonAction(rank: 41, tier: LeagueTier.gold, active: true),
        SeasonOutcomeAction.demote,
      );
      expect(
        evaluateSeasonAction(rank: 1, tier: LeagueTier.gold, active: false),
        SeasonOutcomeAction.inactive,
      );

      // Reward table spot checks across all 5 tiers
      expect(leagueCoinReward(tier: LeagueTier.bronze, rank: 1), 150);
      expect(leagueCoinReward(tier: LeagueTier.bronze, rank: 50), 25);
      expect(leagueCoinReward(tier: LeagueTier.silver, rank: 2), 175);
      expect(leagueCoinReward(tier: LeagueTier.gold, rank: 7), 200);
      expect(leagueCoinReward(tier: LeagueTier.platinum, rank: 25), 150);
      expect(leagueCoinReward(tier: LeagueTier.diamond, rank: 1), 900);
      expect(
        leagueCoinReward(tier: LeagueTier.diamond, rank: 1, isBot: true),
        0,
      );
      expect(
        leagueCoinReward(tier: LeagueTier.diamond, rank: 1, optedOut: true),
        0,
      );
    });

    test('DisplayNameValidator blocks profanity, leetspeak evasion, URLs, phones, impersonation, >14 chars', () {
      expect(DisplayNameValidator.validate('KuboHero_99').valid, isTrue);
      expect(DisplayNameValidator.validate('Player-1000').valid, isTrue);
      expect(
        DisplayNameValidator.validate('ThisNameIsWayTooLong').reason,
        'TOO_LONG',
      );
      expect(DisplayNameValidator.validate('visit.com').reason, 'URL_BLOCKED');
      expect(
        DisplayNameValidator.validate('08123456789').reason,
        'PHONE_BLOCKED',
      );
      expect(
        DisplayNameValidator.validate('Admin_Real').reason,
        'BLOCKED_TERM',
      );
      expect(DisplayNameValidator.validate('Pacer01').reason, 'BLOCKED_TERM');
      expect(DisplayNameValidator.validate('anjing123').reason, 'BLOCKED_TERM');
      // RT-14: Leetspeak normalization matches backend moderation rules
      expect(
        DisplayNameValidator.normalizeForModeration(r'P4c3r-01_@$'),
        'paceroias',
      );
      for (final spoof in [
        'P4cer-01',
        'p4c3r',
        'Adm1n',
        'Kub0Snap',
        'f4ck',
        '4nj1ng',
        '5h17',
        'm0d3r4t0r',
        '5t4ff',
        '0ff1c14l',
        'k0nt0l',
        'G_M',
      ]) {
        final res = DisplayNameValidator.validate(spoof);
        expect(res.valid, isFalse, reason: 'Expected $spoof to be blocked');
        expect(res.reason, 'BLOCKED_TERM', reason: 'Wrong reason for $spoof');
      }
      expect(
        DisplayNameValidator.sanitizeOrDefault(
          'http://spam.com',
          fallbackDigits: 4821,
        ),
        'Player-4821',
      );
    });

    test('PacerEngine enforces lifecycle modes, hard-coded Pacer label, and top-3/top-10 caps', () {
      const engine = PacerEngine();
      final t = DateTime.utc(2026, 12, 5, 10, 0);

      List<LeaderboardEntry> makeReal(int count, {int baseScore = 4000}) => [
        for (var i = 0; i < count; i++)
          LeaderboardEntry(
            uid: 'real-$i',
            displayName: 'Player-${1000 + i}',
            score: baseScore + i * 700,
            submittedAtUtc: t.add(Duration(seconds: i)),
          ),
      ];

      // Cold start (<20 real -> fills with labeled pacers, max 1 in top 3, max 3 in top 10)
      final cold = engine.composeCohort(
        seasonId: '2026-W49',
        tier: LeagueTier.gold,
        realEntries: makeReal(10),
        globalDau: 200,
      );
      final coldTop3Bots = cold.take(3).where((e) => e.isBot).length;
      final coldTop10Bots = cold.take(10).where((e) => e.isBot).length;
      expect(coldTop3Bots, lessThanOrEqualTo(1));
      expect(coldTop10Bots, lessThanOrEqualTo(3));
      for (final bot in cold.where((e) => e.isBot)) {
        expect(bot.botLabel, 'Pacer');
        expect(bot.displayName.startsWith('Pacer-'), isTrue);
      }

      // Hybrid (20..44 real -> max 5 pacers)
      final hybrid = engine.composeCohort(
        seasonId: '2026-W49',
        tier: LeagueTier.gold,
        realEntries: makeReal(25),
        globalDau: 500,
      );
      expect(hybrid.where((e) => e.isBot).length, lessThanOrEqualTo(5));
      expect(hybrid.take(3).where((e) => e.isBot).length, lessThanOrEqualTo(1));
      expect(
        hybrid.take(10).where((e) => e.isBot).length,
        lessThanOrEqualTo(3),
      );

      // Organic (>=45 real -> 0 pacers)
      final organic = engine.composeCohort(
        seasonId: '2026-W49',
        tier: LeagueTier.gold,
        realEntries: makeReal(45),
        globalDau: 500,
      );
      expect(organic.where((e) => e.isBot).length, 0);

      // Off (globalDau >= 1000 -> 0 pacers even with 5 real players)
      final off = engine.composeCohort(
        seasonId: '2026-W49',
        tier: LeagueTier.gold,
        realEntries: makeReal(5),
        globalDau: 1000,
      );
      expect(off.where((e) => e.isBot).length, 0);
    });
  });
}
