import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';

void main() {
  group('RunEngine state machine & Rescue', () {
    test(
      'beginPlacing / cancelPlacing / invalid drop preserve board state',
      () {
        final engine = RunEngine();
        engine.startRun(seed: BitMask64.fromHex('000000000000002a'));
        expect(engine.phase, RunPhase.awaitingPlacement);

        expect(engine.beginPlacing(0), isTrue);
        expect(engine.phase, RunPhase.placing);
        engine.cancelPlacing();
        expect(engine.phase, RunPhase.awaitingPlacement);

        final invalid = engine.placePiece(0, -1, 0);
        expect(invalid.accepted, isFalse);
        expect(engine.board.isEmpty, isTrue);
        expect(engine.placementsCount, 0);
      },
    );

    test('rescue is NOT offered when score < 500 and IS offered once when score >= 500', () {
      // Craft a board where only a single O3 cannot fit, while a 1x1 placement scores 0 (<500) -> result.
      final o3 = PieceCatalog.byId('O3');
      final i1 = PieceCatalog.byId('I1');

      // Checkerboard mask leaves no 3x3 space, but (0,0) is empty for I1.
      var mask = BitMask64.zero;
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < 8; x++) {
          if ((x + y).isOdd) {
            mask = mask.bitOr(BitMask64.fromBit(y * 8 + x));
          }
        }
      }
      final board = BoardModel.fromState(mask, List<int>.filled(64, 1));
      final engineLow = RunEngine();
      engineLow.startRun(
        seed: BitMask64.fromHex('1111111111111111'),
        mode: GameMode.classic,
        initialBoard: board,
        customInitialTray: [
          TraySlot(piece: i1, variantIndex: 0, colorId: 1),
          TraySlot(piece: o3, variantIndex: 0, colorId: 2),
          TraySlot(piece: o3, variantIndex: 0, colorId: 3),
        ],
      );
      final outLow = engineLow.placePiece(0, 0, 0);
      expect(outLow.accepted, isTrue);
      expect(outLow.isGameOver, isTrue);
      expect(outLow.rescueAvailable, isFalse);
      expect(engineLow.phase, RunPhase.result);
      expect(engineLow.applyRescue().accepted, isFalse);

      // Now fill rows 0..1 except (0,0) and (0,1), plus checkerboard below, and trigger a >=500 multi-line clear!
      // Instead, fill rows 0, 1, 2 except col 0 -> placing I3 vertical at (0,0) clears 3 rows = 24 cells * 10 * 2.0 = 480...
      // Fill rows 0, 1, 2, 3 except col 0 -> placing I4 vertical at (0,0) clears 4 rows = 32 cells * 10 * 2.5 = 800 >= 500!
      // Keep rows 4..7 in a checkerboard so O3 cannot fit after clear (only rows 0..3 cleared? Wait: rows 0..3 empty CAN fit O3!).
      // Better: fill rows 0, 1, 2, 3? No, keep rows 0..7 all checkerboard except rows 0 and 1 have 7 cells, col 0 has 7 cells ->
      // Actually use 2 rows + 1 col intersection? Wait: if 2 rows clear, rows 0..1 are empty (height 2), so O3 (height 3) STILL CANNOT FIT if rows 2..7 have alternating occupied cells!
      // Wait: 2 rows + 1 col = 3 lines = 22 cells * 10 * 2.0 = 440; what about 2 rows + 2 cols = 4 lines = 28 cells * 10 * 2.5 = 700 >= 500!
      // Check if O3 fits when rows 0,1 and cols 0,1 are cleared: top-left 2x2 is empty, rows 0..1 empty (height 2), cols 0..1 empty (width 2).
      // Put occupied cells at (2,2), (5,2), (2,5), (5,5), (7,2), (7,5), (2,7), (5,7) -> NO 3x3 empty box anywhere!
      var boardMask = BitMask64.zero;
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < 8; x++) {
          final inRow01 = y == 0 || y == 1;
          final inCol01 = x == 0 || x == 1;
          final isCorner2x2 = inRow01 && inCol01;
          if ((inRow01 || inCol01) && !isCorner2x2) {
            boardMask = boardMask.bitOr(BitMask64.fromBit(y * 8 + x));
          } else if (!inRow01 && !inCol01 && (x % 2 == 0) && (y % 2 == 0)) {
            boardMask = boardMask.bitOr(BitMask64.fromBit(y * 8 + x));
          }
        }
      }
      final o2 = PieceCatalog.byId('O2');
      final boardHigh = BoardModel.fromState(
        boardMask,
        List<int>.filled(64, 1),
      );
      final engineHigh = RunEngine();
      engineHigh.startRun(
        seed: BitMask64.fromHex('2222222222222222'),
        mode: GameMode.classic,
        initialBoard: boardHigh,
        customInitialTray: [
          TraySlot(piece: o2, variantIndex: 0, colorId: 1),
          TraySlot(piece: o3, variantIndex: 0, colorId: 2),
          TraySlot(piece: o3, variantIndex: 0, colorId: 3),
        ],
      );
      final outHigh = engineHigh.placePiece(0, 0, 0);
      expect(outHigh.accepted, isTrue);
      expect(engineHigh.score, 700); // 28 cells * 10 * 2.5
      expect(outHigh.isGameOver, isTrue);
      expect(outHigh.rescueAvailable, isTrue);
      expect(engineHigh.phase, RunPhase.rescueOffer);

      final scoreBeforeRescue = engineHigh.score;
      final rescue = engineHigh.applyRescue();
      expect(rescue.accepted, isTrue);
      expect(rescue.clearedRows.length, 2);
      expect(
        engineHigh.score,
        scoreBeforeRescue,
      ); // Rescue never reduces or adds score.
      expect(engineHigh.rescuesUsed, 1);
      expect(engineHigh.phase, RunPhase.awaitingPlacement);
      expect(engineHigh.canOfferRescue, isFalse);
      // 2nd rescue is never allowed.
      expect(engineHigh.applyRescue().accepted, isFalse);
    });
  });

  group('Determinism & ReplayValidator', () {
    test('1,000-run determinism: identical seeds produce identical score, lines, and replayHash', () {
      for (var i = 0; i < 1000; i++) {
        final seed = BitMask64((i + 1) * 1664525, (i + 1) * 1013904223);
        final a = _playFastGreedy(seed, maxMoves: 12);
        final b = _playFastGreedy(seed, maxMoves: 12);

        expect(a.score, b.score);
        expect(a.linesCleared, b.linesCleared);
        expect(a.board.occupied, b.board.occupied);

        final logA = a.toReplayLog();
        final logB = b.toReplayLog();
        expect(
          ReplayValidator.computeReplayHash(logA),
          ReplayValidator.computeReplayHash(logB),
        );

        // Validate every 20th full replay to keep unit test fast while proving parity.
        if (i % 20 == 0) {
          final vr = ReplayValidator.validate(logA);
          expect(
            vr.valid,
            isTrue,
            reason: 'seed ${seed.toHex()}: ${vr.reason}',
          );
          expect(vr.computedScore, logA.score);
        }
      }
    });

    test('validates all 7 shared/golden_replays.json vectors (5 valid + 2 tampered)', () {
      final file = File('../shared/golden_replays.json');
      expect(
        file.existsSync(),
        isTrue,
        reason: 'shared/golden_replays.json must exist',
      );

      final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final vectors = (raw['vectors'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(vectors.length, greaterThanOrEqualTo(7));

      var validCount = 0;
      var invalidCount = 0;
      for (final v in vectors) {
        final name = v['name'] as String;
        final expectValid = v['expectValid'] as bool;
        final expectedReason = v['expectedReason'] as String?;
        final expectedHash = v['expectedReplayHash'] as String;
        final log = ReplayLog.fromJson(v['replay'] as Map<String, dynamic>);

        final result = ReplayValidator.validate(log);
        expect(
          result.valid,
          expectValid,
          reason: 'vector $name (${result.reason})',
        );
        expect(
          result.replayHash,
          expectedHash,
          reason: 'hash mismatch on $name',
        );
        if (expectValid) {
          validCount++;
          if (name == 'daily_scored_2026_12_05') {
            expect(
              log.seedHex,
              DailySeed.computeDailySeed('2026-12-05').toHex(),
            );
          }
          expect(result.computedScore, log.score);
          expect(result.computedLines, log.linesCleared);
          expect(result.computedRescues, log.rescuesUsed);
        } else {
          invalidCount++;
          if (expectedReason != null) {
            expect(
              result.reason,
              expectedReason,
              reason: 'reason mismatch on $name',
            );
          }
        }
      }

      expect(validCount, 5);
      expect(invalidCount, 2);
    });

    test('rejects piece mismatch, invalid seed, and invalid rescue timing', () {
      final engine = _playFastGreedy(
        BitMask64.fromHex('123456789abcdef0'),
        maxMoves: 6,
      );
      final log = engine.toReplayLog();

      // Bad seed
      final badSeed = ReplayLog(
        seedHex: 'not-hex!',
        mode: log.mode,
        placements: log.placements,
        rescueAfterPlacementIndices: const [],
        score: log.score,
        linesCleared: log.linesCleared,
        rescuesUsed: 0,
      );
      expect(ReplayValidator.validate(badSeed).reason, 'INVALID_SEED');

      // Wrong pieceId
      final swapped = List<PlacementRecord>.from(log.placements);
      swapped[0] = PlacementRecord(
        trayIndex: swapped[0].trayIndex,
        pieceId: swapped[0].pieceId == 'I1' ? 'O3' : 'I1',
        variantIndex: 0,
        x: swapped[0].x,
        y: swapped[0].y,
      );
      final badPiece = ReplayLog(
        seedHex: log.seedHex,
        mode: log.mode,
        placements: swapped,
        rescueAfterPlacementIndices: const [],
        score: log.score,
        linesCleared: log.linesCleared,
        rescuesUsed: 0,
      );
      expect(ReplayValidator.validate(badPiece).reason, 'PIECE_MISMATCH');

      // Rescue attempted when score < 500
      final earlyRescue = ReplayLog(
        seedHex: log.seedHex,
        mode: log.mode,
        placements: log.placements,
        rescueAfterPlacementIndices: const [0],
        score: log.score,
        linesCleared: log.linesCleared,
        rescuesUsed: 1,
      );
      final resEarly = ReplayValidator.validate(earlyRescue);
      expect(resEarly.valid, isFalse);
      expect(resEarly.reason, 'RESCUE_SCORE_TOO_LOW');
    });
  });
}

RunEngine _playFastGreedy(BitMask64 seed, {required int maxMoves}) {
  final engine = RunEngine();
  engine.startRun(seed: seed, mode: GameMode.classic);
  while (engine.placementsCount < maxMoves &&
      engine.phase == RunPhase.awaitingPlacement) {
    var placed = false;
    for (var t = 0; t < engine.tray.length && !placed; t++) {
      final slot = engine.tray[t];
      if (slot.placed) continue;
      for (var y = 0; y <= 8 - slot.variant.height && !placed; y++) {
        for (var x = 0; x <= 8 - slot.variant.width && !placed; x++) {
          if (engine.board.canPlaceVariantAt(slot.variant, x, y)) {
            final prevScore = engine.score;
            final out = engine.placePiece(t, x, y);
            expect(out.accepted, isTrue);
            expect(engine.score, greaterThanOrEqualTo(prevScore));
            placed = true;
          }
        }
      }
    }
    if (!placed) break;
  }
  return engine;
}
