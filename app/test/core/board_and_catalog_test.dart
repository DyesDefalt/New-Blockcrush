import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/core.dart';

void main() {
  group('PieceCatalog', () {
    test('contains all 21 shapes in canonical order with exact weights and rotations', () {
      const expected = <(String id, int cells, int rots, int a, int b, int c)>[
        ('I1', 1, 1, 40, 20, 10),
        ('I2', 2, 2, 110, 70, 50),
        ('I3', 3, 2, 100, 90, 70),
        ('I4', 4, 2, 55, 70, 80),
        ('I5', 5, 2, 30, 40, 60),
        ('O2', 4, 1, 100, 80, 50),
        ('O3', 9, 1, 5, 10, 30),
        ('L3', 3, 4, 110, 80, 50),
        ('L4', 4, 4, 45, 55, 55),
        ('J4', 4, 4, 45, 55, 55),
        ('T4', 4, 4, 45, 50, 50),
        ('S4', 4, 2, 35, 40, 40),
        ('Z4', 4, 2, 35, 40, 40),
        ('R23', 6, 2, 60, 60, 80),
        ('P5', 5, 1, 10, 40, 60),
        ('C5', 5, 4, 20, 45, 70),
        ('U5', 5, 4, 15, 35, 55),
        ('V5', 5, 4, 25, 45, 60),
        ('W5', 5, 4, 10, 30, 50),
        ('L5', 5, 4, 20, 50, 70),
        ('T5', 5, 4, 15, 35, 55),
      ];

      expect(PieceCatalog.all.length, 21);

      for (var i = 0; i < expected.length; i++) {
        final exp = expected[i];
        final def = PieceCatalog.all[i];
        expect(def.id, exp.$1);
        expect(def.catalogIndex, i);
        expect(def.cellCount, exp.$2, reason: '${def.id} cellCount');
        expect(def.variants.length, exp.$3, reason: '${def.id} rotation count');
        expect(def.weightA, exp.$4, reason: '${def.id} weightA');
        expect(def.weightB, exp.$5, reason: '${def.id} weightB');
        expect(def.weightC, exp.$6, reason: '${def.id} weightC');

        final masks = <BitMask64>{};
        for (var v = 0; v < def.variants.length; v++) {
          final variant = def.variants[v];
          expect(variant.variantIndex, v);
          expect(variant.baseMask.popCount, exp.$2);
          expect(masks.add(variant.baseMask), isTrue);
          // Normalized to top-left (minX == 0 and minY == 0).
          expect(variant.cells.any((c) => c.x == 0), isTrue);
          expect(variant.cells.any((c) => c.y == 0), isTrue);
        }
      }
    });
  });

  group('BoardModel', () {
    test('enforces bounds and overlap on placement', () {
      final board = BoardModel();
      final i4Horiz = PieceCatalog.byId('I4').variants[0]; // 4x1
      expect(board.canPlaceVariantAt(i4Horiz, -1, 0), isFalse);
      expect(board.canPlaceVariantAt(i4Horiz, 5, 0), isFalse); // 5+4 > 8
      expect(board.canPlaceVariantAt(i4Horiz, 4, 0), isTrue);
      expect(board.canPlaceVariantAt(i4Horiz, 0, 8), isFalse);

      board.place(i4Horiz, 4, 0, 3);
      expect(board.canPlaceVariantAt(i4Horiz, 4, 0), isFalse);
      expect(board.canPlaceVariantAt(i4Horiz, 1, 0), isFalse); // overlaps (4,0)
      expect(board.canPlaceVariantAt(i4Horiz, 0, 0), isTrue);
      expect(board.colorAt(4, 0), 3);
      expect(board.colorAt(0, 0), 0);
    });

    test(
      'clears row + col intersection counting intersection cell exactly once',
      () {
        final board = BoardModel();
        final i1 = PieceCatalog.byId('I1').variants[0];
        // Fill row 2 and col 5 completely -> 8 + 8 - 1 = 15 unique cells.
        for (var x = 0; x < 8; x++) {
          board.place(i1, x, 2, 1);
        }
        for (var y = 0; y < 8; y++) {
          if (y != 2) board.place(i1, 5, y, 2);
        }

        expect(board.occupiedCount, 15);
        final res = board.clearFullLines();
        expect(res.lineCount, 2);
        expect(res.cellCount, 15);
        expect(res.clearedRows, [2]);
        expect(res.clearedCols, [5]);
        expect(res.boardEmptyAfter, isTrue);
        expect(board.isEmpty, isTrue);

        // Clear idempotency: clearing twice changes nothing.
        final res2 = board.clearFullLines();
        expect(res2.lineCount, 0);
        expect(res2.cellCount, 0);
        expect(board.isEmpty, isTrue);
      },
    );

    test(
      'findMostFilledRows sorts descending with bottom-most tie-breaker',
      () {
        final board = BoardModel();
        final i1 = PieceCatalog.byId('I1').variants[0];
        // Row 1: 4 cells; Row 4: 4 cells; Row 7: 4 cells; Row 2: 5 cells
        for (var x = 0; x < 5; x++) {
          board.place(i1, x, 2, 1);
        }
        for (var x = 0; x < 4; x++) {
          board.place(i1, x, 1, 2);
          board.place(i1, x, 4, 3);
          board.place(i1, x, 7, 4);
        }

        // Highest is row 2 (5 cells), next tie of 4 cells -> row 7 (largest y) wins!
        expect(board.findMostFilledRows(2), [2, 7]);
        expect(board.findMostFilledRows(3), [2, 7, 4]);

        final cleared = board.clearRows([2, 7]);
        expect(cleared.length, 9);
        expect(board.occupiedCount, 8); // rows 1 and 4 remain
      },
    );

    test('boardSummary reports accessibility metrics accurately', () {
      final board = BoardModel();
      final i1 = PieceCatalog.byId('I1').variants[0];
      for (var x = 0; x < 7; x++) {
        board.place(i1, x, 3, 1);
      }
      final summary = board.boardSummary;
      expect(summary.occupiedCount, 7);
      expect(summary.emptyCount, 57);
      expect(summary.fullestRow, 3);
      expect(summary.fullestRowCount, 7);
      expect(summary.rowsNearFull, 1);
    });
  });
}
