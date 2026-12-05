import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';
import 'package:kubosnap/services/services.dart';

void main() {
  group('FileSaveService (atomic write, .bak recovery, migration, delete)', () {
    late Directory tempDir;
    late FileSaveService saveService;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('kubosnap_save_test_');
      saveService = FileSaveService(
        directory: tempDir,
        defaultDisplayName: 'Player-4242',
      );
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('returns SaveData.initial safely when no save files exist', () async {
      final loaded = await saveService.load();

      expect(loaded.version, SaveData.currentVersion);
      expect(loaded.player.coins, 0);
      expect(loaded.player.bestScore, 0);
      expect(loaded.leaderboard.displayName, 'Player-4242');
      expect(
        loaded.entitlements.themes,
        containsAll(['classic', 'monochrome']),
      );
      expect(saveService.lastLoadFellBackToInitial, isTrue);
      expect(saveService.lastLoadRecoveredFromBackup, isFalse);
    });

    test('atomic write persists save.json, creates save.bak on overwrite, and leaves no .tmp', () async {
      final first = SaveData.initial().copyWith(
        player: const PlayerSaveData(coins: 120, bestScore: 3400, totalRuns: 2),
      );
      await saveService.save(first);

      final primaryFile = File('${tempDir.path}/save.json');
      final tempFile = File('${tempDir.path}/save.json.tmp');
      final backupFile = File('${tempDir.path}/save.bak');

      expect(primaryFile.existsSync(), isTrue);
      expect(tempFile.existsSync(), isFalse);
      expect(backupFile.existsSync(), isFalse);

      final second = first.copyWith(
        player: first.player.copyWith(
          coins: 450,
          bestScore: 8900,
          totalRuns: 5,
        ),
      );
      await saveService.save(second);

      expect(primaryFile.existsSync(), isTrue);
      expect(tempFile.existsSync(), isFalse);
      expect(backupFile.existsSync(), isTrue);

      final loaded = await saveService.load();
      expect(loaded.player.coins, 450);
      expect(loaded.player.bestScore, 8900);
      expect(loaded.player.totalRuns, 5);
      expect(saveService.lastLoadRecoveredFromBackup, isFalse);

      // Verify save.bak holds the previous valid snapshot.
      final backupJson =
          jsonDecode(backupFile.readAsStringSync()) as Map<String, dynamic>;
      final backupData = SaveData.fromJson(backupJson);
      expect(backupData.player.coins, 120);
      expect(backupData.player.bestScore, 3400);
    });

    test(
      'recovers seamlessly from save.bak when save.json is corrupt',
      () async {
        final goodFirst = SaveData.initial().copyWith(
          player: const PlayerSaveData(
            coins: 777,
            bestScore: 12500,
            totalRuns: 9,
          ),
          entitlements: const EntitlementsSaveData(
            removeAds: true,
            themes: ['classic', 'monochrome', 'sunset'],
          ),
        );
        await saveService.save(goodFirst);

        final goodSecond = goodFirst.copyWith(
          player: goodFirst.player.copyWith(coins: 999),
        );
        await saveService.save(goodSecond);

        // Corrupt primary save.json with truncated invalid JSON.
        File('${tempDir.path}/save.json')
            .writeAsStringSync('{"version":1,"player":{CORRUPT');

        final recovered = await saveService.load();
        expect(saveService.lastLoadRecoveredFromBackup, isTrue);
        expect(saveService.lastLoadFellBackToInitial, isFalse);
        expect(recovered.player.coins, 777);
        expect(recovered.player.bestScore, 12500);
        expect(recovered.entitlements.removeAds, isTrue);
        expect(recovered.entitlements.themes, contains('sunset'));
      },
    );

    test('falls back safely to SaveData.initial when both save.json and save.bak are corrupt', () async {
      File('${tempDir.path}/save.json').writeAsStringSync('not valid json!!!');
      File('${tempDir.path}/save.bak').writeAsStringSync('["not-an-object"]');

      final recovered = await saveService.load();
      expect(saveService.lastLoadRecoveredFromBackup, isFalse);
      expect(saveService.lastLoadFellBackToInitial, isTrue);
      expect(recovered.version, SaveData.currentVersion);
      expect(recovered.player.coins, 0);
      expect(recovered.leaderboard.displayName, 'Player-4242');
    });

    test('migrates legacy v0 flat JSON save to v1 and preserves free accessibility themes', () async {
      final legacyV0 = {
        'version': 0,
        'highScore': 15200,
        'coins': 640,
        'totalRuns': 14,
        'removeAds': true,
        'themes': ['sunset'], // missing free themes classic & monochrome
        'settings': {'activeTheme': 'nonexistent_theme', 'language': 'en'},
      };
      File('${tempDir.path}/save.json').writeAsStringSync(jsonEncode(legacyV0));

      final migrated = await saveService.load();
      expect(migrated.version, SaveData.currentVersion);
      expect(migrated.player.bestScore, 15200);
      expect(migrated.player.coins, 640);
      expect(migrated.player.totalRuns, 14);
      expect(migrated.entitlements.removeAds, isTrue);
      expect(
        migrated.entitlements.themes,
        containsAll(['classic', 'monochrome', 'sunset']),
      );
      expect(migrated.settings.activeTheme, 'classic');
      expect(migrated.settings.language, 'en');
    });

    test('delete() removes both save.json and save.bak', () async {
      final data = SaveData.initial().copyWith(
        player: const PlayerSaveData(coins: 300),
      );
      await saveService.save(data);
      await saveService.save(
        data.copyWith(player: const PlayerSaveData(coins: 600)),
      );

      expect(File('${tempDir.path}/save.json').existsSync(), isTrue);
      expect(File('${tempDir.path}/save.bak').existsSync(), isTrue);

      await saveService.delete();

      expect(File('${tempDir.path}/save.json').existsSync(), isFalse);
      expect(File('${tempDir.path}/save.bak').existsSync(), isFalse);

      final reloaded = await saveService.load();
      expect(reloaded.player.coins, 0);
    });
  });

  group(
    'InMemorySaveService & RewardService economy persistence integration',
    () {
      test('InMemorySaveService recovers from backup on corrupt primary and supports delete', () async {
        final mem = InMemorySaveService(defaultDisplayName: 'Player-7777');
        await mem.save(
          SaveData.initial().copyWith(player: const PlayerSaveData(coins: 250)),
        );
        await mem.save(
          SaveData.initial().copyWith(player: const PlayerSaveData(coins: 500)),
        );

        mem.writeRawPrimaryForTesting('{corrupt');
        final recovered = await mem.load();
        expect(mem.lastLoadRecoveredFromBackup, isTrue);
        expect(recovered.player.coins, 250);

        await mem.delete();
        final fresh = await mem.load();
        expect(fresh.player.coins, 0);
        expect(fresh.leaderboard.displayName, 'Player-7777');
      });

      test('persists run rewards, daily login, streak grace token, and theme purchase idempotently', () async {
        final clock = FakeClockService(
          initialUtc: DateTime.utc(2026, 12, 5, 3, 0), // 10:00 WIB (2026-12-05)
        );
        final savePort = InMemorySaveService();
        var save = await savePort.load();

        // 1. Complete a scored run (5000 score -> 50 run coins + 250 score_5k_no_rescue achievement).
        final runRes = RewardService.grantRunCoins(
          save,
          runId: 'run_001',
          score: 5000,
          lines: 20,
          maxCombo: 3,
          maxStreak: 5,
          hadPerfectClear: false,
          rescuesUsed: 0,
          localDate: clock.localDateString,
        );
        expect(runRes.applied, isTrue);
        expect(runRes.coinsDelta, 300); // 50 run + 250 achievement
        save = runRes.save;
        await savePort.save(save);

        // Re-claiming same runId after reload is idempotent.
        save = await savePort.load();
        final dupRun = RewardService.grantRunCoins(
          save,
          runId: 'run_001',
          score: 5000,
          lines: 20,
          localDate: clock.localDateString,
        );
        expect(dupRun.applied, isFalse);
        expect(dupRun.reason, 'ALREADY_CLAIMED');

        // 2. Daily login + clock rollback guard.
        final login1 = RewardService.grantDailyLogin(
          save,
          localDate: clock.localDateString,
        );
        expect(login1.applied, isTrue);
        expect(login1.coinsDelta, 25);
        save = login1.save;

        final rollbackLogin = RewardService.grantDailyLogin(
          save,
          localDate: '2026-12-04',
        );
        expect(rollbackLogin.applied, isFalse);
        expect(rollbackLogin.reason, 'CLOCK_ROLLBACK');

        // 3. Daily Challenge streak with 1-day miss preserved by monthly Grace Token.
        final dc1 = RewardService.completeDailyChallenge(
          save,
          challengeDateUtc7: '2026-12-05',
          score: 1800,
          isTopHalf: true,
        );
        expect(dc1.save.daily.streak, 1);
        expect(dc1.coinsDelta, 150); // 100 base + 50 top half
        save = dc1.save;

        // Skip 2026-12-06, play 2026-12-07 -> consumes 1 monthly Grace Token.
        final dc2 = RewardService.completeDailyChallenge(
          save,
          challengeDateUtc7: '2026-12-07',
          score: 1200,
        );
        expect(dc2.save.daily.streak, 2);
        expect(dc2.save.daily.graceTokens, 0);
        save = dc2.save;

        // 4. Purchase paid cosmetic theme after earning enough coins, persist & reload.
        save = save.copyWith(player: save.player.copyWith(coins: 2600));
        final buyTheme = RewardService.purchaseThemeWithCoins(
          save,
          themeId: 'sunset',
        );
        expect(buyTheme.applied, isTrue);
        expect(buyTheme.save.player.coins, 100);
        expect(buyTheme.save.entitlements.themes, contains('sunset'));
        await savePort.save(buyTheme.save);

        final persisted = await savePort.load();
        expect(persisted.player.coins, 100);
        expect(
          persisted.entitlements.themes,
          containsAll(['classic', 'monochrome', 'sunset']),
        );
        expect(persisted.daily.streak, 2);
      });
    },
  );
}
