import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';

void main() {
  group('ScoreCalculator (docs/01 §3.5)', () {
    test('matches all 5 GDD §3.5 table examples exactly', () {
      // 1 line, 8 cells, streak 1 -> 80
      final r1 = ScoreCalculator.calculate(
        currentScore: 0,
        previousStreak: 0,
        cellsCleared: 8,
        linesCleared: 1,
        boardEmptyAfter: false,
      );
      expect(r1.gain, 80);
      expect(r1.newStreak, 1);
      expect(r1.combo, 1);

      // 2 lines (intersection), 15 cells, streak 1 -> 225
      final r2 = ScoreCalculator.calculate(
        currentScore: 0,
        previousStreak: 0,
        cellsCleared: 15,
        linesCleared: 2,
        boardEmptyAfter: false,
      );
      expect(r2.gain, 225);
      expect(r2.combo, 2);

      // 3 lines, 22 cells, streak 3 (previousStreak = 2) -> 528
      final r3 = ScoreCalculator.calculate(
        currentScore: 1000,
        previousStreak: 2,
        cellsCleared: 22,
        linesCleared: 3,
        boardEmptyAfter: false,
      );
      expect(r3.gain, 528);
      expect(r3.newScore, 1528);
      expect(r3.newStreak, 3);

      // 4 lines, 28 cells, streak 6 (previousStreak = 5) -> 1050
      final r4 = ScoreCalculator.calculate(
        currentScore: 0,
        previousStreak: 5,
        cellsCleared: 28,
        linesCleared: 4,
        boardEmptyAfter: false,
      );
      expect(r4.gain, 1050);
      expect(r4.newStreak, 6);

      // 1 line, 8 cells, streak 1 + perfect clear -> 380
      final r5 = ScoreCalculator.calculate(
        currentScore: 0,
        previousStreak: 0,
        cellsCleared: 8,
        linesCleared: 1,
        boardEmptyAfter: true,
      );
      expect(r5.gain, 380);
      expect(r5.isPerfectClear, isTrue);
    });

    test(
      'streak resets on 0 lines, caps at 3.0x, and clamps at maxSafeScore',
      () {
        final zero = ScoreCalculator.calculate(
          currentScore: 1200,
          previousStreak: 8,
          cellsCleared: 0,
          linesCleared: 0,
          boardEmptyAfter: false,
        );
        expect(zero.gain, 0);
        expect(zero.newStreak, 0);
        expect(zero.combo, 0);
        expect(zero.newScore, 1200);

        // Streak 25 -> capped at 3.0x (30 tenths): 80 * 1.0 * 3.0 = 240
        final capped = ScoreCalculator.calculate(
          currentScore: 0,
          previousStreak: 24,
          cellsCleared: 8,
          linesCleared: 1,
          boardEmptyAfter: false,
        );
        expect(capped.gain, 240);
        expect(capped.newStreak, 25);

        final overflow = ScoreCalculator.calculate(
          currentScore: Tuning.maxSafeScore - 10,
          previousStreak: 0,
          cellsCleared: 8,
          linesCleared: 1,
          boardEmptyAfter: false,
        );
        expect(overflow.newScore, Tuning.maxSafeScore);
      },
    );
  });

  group('PieceGenerator', () {
    test('interpolates tier weights linearly across 0..2500..10000', () {
      final i1 = PieceCatalog.byId('I1'); // A40 B20 C10
      expect(PieceGenerator.interpolatedWeight(i1, 0), 40000);
      expect(PieceGenerator.interpolatedWeight(i1, 1250), 30000);
      expect(PieceGenerator.interpolatedWeight(i1, 2500), 20000);
      expect(PieceGenerator.interpolatedWeight(i1, 6250), 15000);
      expect(PieceGenerator.interpolatedWeight(i1, 10000), 10000);
      expect(PieceGenerator.interpolatedWeight(i1, 50000), 10000);

      final o3 = PieceCatalog.byId('O3'); // A5 B10 C30
      expect(PieceGenerator.interpolatedWeight(o3, 0), 5000);
      expect(PieceGenerator.interpolatedWeight(o3, 2500), 10000);
      expect(PieceGenerator.interpolatedWeight(o3, 10000), 30000);
    });

    test(
      'soft pity boosts I2/I3/L3/O2 by exact 6/5 ratio and respects caps/Daily',
      () {
        final normal = PieceGenerator.computeWeights(
          score: 0,
          applySoftPity: false,
        );
        final boosted = PieceGenerator.computeWeights(
          score: 0,
          applySoftPity: true,
        );

        for (var i = 0; i < PieceCatalog.all.length; i++) {
          final id = PieceCatalog.all[i].id;
          if (Tuning.softPityPieceIds.contains(id)) {
            expect(boosted[i], (normal[i] * 6) ~/ 5);
          } else {
            expect(boosted[i], normal[i]);
          }
        }

        final board = BoardModel();
        final rng = DeterministicRng.fromHex('0102030405060708');
        // Soft pity active in Classic when noClearStreak >= 4 && consecutivePityCount < 3
        final resClassic = PieceGenerator.generateTray(
          board: board,
          score: 0,
          rng: rng,
          allowSoftPity: true,
          noClearStreak: 4,
          consecutivePityCount: 2,
        );
        expect(resClassic.usedSoftPity, isTrue);

        // Blocked when consecutivePityCount == 3
        final resCapped = PieceGenerator.generateTray(
          board: board,
          score: 0,
          rng: rng,
          allowSoftPity: true,
          noClearStreak: 7,
          consecutivePityCount: 3,
        );
        expect(resCapped.usedSoftPity, isFalse);

        // Disabled in Daily (allowSoftPity == false)
        final resDaily = PieceGenerator.generateTray(
          board: board,
          score: 0,
          rng: rng,
          allowSoftPity: false,
          noClearStreak: 10,
          consecutivePityCount: 0,
        );
        expect(resDaily.usedSoftPity, isFalse);
      },
    );

    test('fallback guarantees placeable I1 on 63/64 full board', () {
      final i1 = PieceCatalog.byId('I1').variants[0];
      // Leave only (7, 7) empty (without filling any row/col? Place directly via fromState).
      final fullExceptCorner = BitMask64.all.bitAnd(
        BitMask64.fromBit(63).bitNot(),
      );
      final tightBoard = BoardModel.fromState(
        fullExceptCorner,
        List<int>.filled(64, 1),
      );
      expect(tightBoard.emptyCount, 1);

      final rng = DeterministicRng.fromHex('deadbeefcafebabe');
      final res = PieceGenerator.generateTray(
        board: tightBoard,
        score: 12000,
        rng: rng,
        allowSoftPity: false,
        noClearStreak: 0,
        consecutivePityCount: 0,
      );
      expect(
        res.slots.any((s) => tightBoard.anyPlacementForVariant(s.variant)),
        isTrue,
      );
      expect(tightBoard.canPlaceVariantAt(i1, 7, 7), isTrue);
    });

    test('property: 10,000 generated trays have 0% dead trays and 0% triple duplicates', () {
      final rng = DeterministicRng.fromHex('1122334455667788');
      var deadCount = 0;
      var tripleDupCount = 0;

      for (var i = 0; i < 10000; i++) {
        // Synthesize varied board occupancy (0..45 cells occupied).
        final maskLo = rng.nextU64().lo & rng.nextU64().lo;
        final maskHi = rng.nextU64().hi & rng.nextU64().hi;
        final mask = BitMask64(maskLo, maskHi);
        final board = BoardModel.fromState(mask, List<int>.filled(64, 1));
        final score = (i % 15) * 1000;

        final res = PieceGenerator.generateTray(
          board: board,
          score: score,
          rng: rng,
          allowSoftPity: i.isEven,
          noClearStreak: i % 6,
          consecutivePityCount: i % 4,
        );

        final anyFit = res.slots.any(
          (s) => board.anyPlacementForVariant(s.variant),
        );
        if (!anyFit) deadCount++;

        if (!res.usedFallback) {
          final allSame =
              res.slots[0].piece.id == res.slots[1].piece.id &&
              res.slots[1].piece.id == res.slots[2].piece.id;
          if (allSame) tripleDupCount++;
        }
      }

      expect(deadCount, 0);
      expect(tripleDupCount, 0);
    });
  });
}
