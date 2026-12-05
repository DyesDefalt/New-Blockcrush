import 'dart:typed_data';

import 'bitmask64.dart';
import 'piece_catalog.dart';
import 'tuning.dart';

/// Result of clearing all completed rows and columns after a placement.
final class ClearResult {
  final int cellCount;
  final int lineCount;
  final BitMask64 clearMask;
  final List<int> clearedRows;
  final List<int> clearedCols;
  final bool boardEmptyAfter;

  const ClearResult({
    required this.cellCount,
    required this.lineCount,
    required this.clearMask,
    required this.clearedRows,
    required this.clearedCols,
    required this.boardEmptyAfter,
  });

  static const ClearResult none = ClearResult(
    cellCount: 0,
    lineCount: 0,
    clearMask: BitMask64.zero,
    clearedRows: [],
    clearedCols: [],
    boardEmptyAfter: false,
  );
}

/// Structured board summary for screen readers and accessibility semantics.
final class BoardSummary {
  final int occupiedCount;
  final int emptyCount;
  final int fullestRow;
  final int fullestRowCount;
  final int rowsNearFull;
  final int colsNearFull;
  final List<int> rowCounts;
  final List<int> colCounts;

  const BoardSummary({
    required this.occupiedCount,
    required this.emptyCount,
    required this.fullestRow,
    required this.fullestRowCount,
    required this.rowsNearFull,
    required this.colsNearFull,
    required this.rowCounts,
    required this.colCounts,
  });
}

/// Mutable 8x8 puzzle board backed by a 64-bit occupancy [BitMask64] and color grid.
final class BoardModel {
  static const int size = Tuning.boardSize;

  BitMask64 _occupied;
  final Uint8List _colors;

  BoardModel()
    : _occupied = BitMask64.zero,
      _colors = Uint8List(Tuning.boardCells);

  BoardModel._internal(this._occupied, this._colors);

  /// Creates a board initialized from an explicit occupancy mask and color bytes.
  factory BoardModel.fromState(BitMask64 occupied, List<int> colors) {
    if (colors.length != Tuning.boardCells) {
      throw ArgumentError.value(
        colors.length,
        'colors.length',
        'Must be ${Tuning.boardCells}',
      );
    }
    final copy = Uint8List(Tuning.boardCells);
    for (var i = 0; i < Tuning.boardCells; i++) {
      copy[i] = occupied.getBitIndex(i) ? (colors[i] & 0xFF) : 0;
    }
    return BoardModel._internal(occupied, copy);
  }

  BoardModel clone() =>
      BoardModel._internal(_occupied, Uint8List.fromList(_colors));

  BitMask64 get occupied => _occupied;
  bool get isEmpty => _occupied.isZero;
  int get occupiedCount => _occupied.popCount;
  int get emptyCount => Tuning.boardCells - occupiedCount;

  /// Returns an immutable copy of the 64-cell color array (`0` = empty, `1..6` = colorId).
  List<int> get colorsSnapshot => List<int>.unmodifiable(_colors);

  bool isOccupied(int x, int y) {
    if (x < 0 || x >= size || y < 0 || y >= size) return false;
    return _occupied.getBit(x, y);
  }

  /// Returns color ID (`0` if empty, `1..6` if occupied).
  int colorAt(int x, int y) {
    if (x < 0 || x >= size || y < 0 || y >= size) return 0;
    return _colors[y * size + x];
  }

  /// True when [shiftedMask] has zero overlap with currently occupied cells.
  bool canPlace(BitMask64 shiftedMask) => _occupied.bitAnd(shiftedMask).isZero;

  /// Validates board bounds first, then checks bitmask non-overlap.
  bool canPlaceVariantAt(PieceVariant variant, int x, int y) {
    if (x < 0 ||
        y < 0 ||
        x + variant.width > size ||
        y + variant.height > size) {
      return false;
    }
    return canPlace(variant.maskAt(x, y));
  }

  /// Places [variant] at `(x, y)` with [colorId] (`1..6`).
  void place(PieceVariant variant, int x, int y, int colorId) {
    if (!canPlaceVariantAt(variant, x, y)) {
      throw StateError(
        'Cannot place variant ${variant.variantIndex} at ($x, $y)',
      );
    }
    final shifted = variant.maskAt(x, y);
    _occupied = _occupied.bitOr(shifted);
    final byteColor = colorId & 0xFF;
    for (final cell in variant.cells) {
      final idx = (y + cell.y) * size + (x + cell.x);
      _colors[idx] = byteColor;
    }
  }

  /// Clears all full rows and columns simultaneously, counting intersections once.
  ClearResult clearFullLines() {
    var clearMask = BitMask64.zero;
    final clearedRows = <int>[];
    final clearedCols = <int>[];

    for (var y = 0; y < size; y++) {
      final row = BitMask64.rowMask(y);
      if (_occupied.bitAnd(row) == row) {
        clearMask = clearMask.bitOr(row);
        clearedRows.add(y);
      }
    }
    for (var x = 0; x < size; x++) {
      final col = BitMask64.colMask(x);
      if (_occupied.bitAnd(col) == col) {
        clearMask = clearMask.bitOr(col);
        clearedCols.add(x);
      }
    }

    final lineCount = clearedRows.length + clearedCols.length;
    if (lineCount == 0) {
      return ClearResult(
        cellCount: 0,
        lineCount: 0,
        clearMask: BitMask64.zero,
        clearedRows: const [],
        clearedCols: const [],
        boardEmptyAfter: _occupied.isZero,
      );
    }

    final cellCount = clearMask.popCount;
    _occupied = _occupied.bitAnd(clearMask.bitNot());
    for (var i = 0; i < Tuning.boardCells; i++) {
      if (clearMask.getBitIndex(i)) {
        _colors[i] = 0;
      }
    }

    return ClearResult(
      cellCount: cellCount,
      lineCount: lineCount,
      clearMask: clearMask,
      clearedRows: List<int>.unmodifiable(clearedRows),
      clearedCols: List<int>.unmodifiable(clearedCols),
      boardEmptyAfter: _occupied.isZero,
    );
  }

  /// Returns up to [count] row indices sorted by occupancy DESC, tie-breaker row index DESC
  /// (bottom-most row with largest `y` wins ties).
  List<int> findMostFilledRows(int count) {
    final clampedCount = count.clamp(0, size);
    final entries = <(int row, int filled)>[
      for (var y = 0; y < size; y++)
        (y, _occupied.bitAnd(BitMask64.rowMask(y)).popCount),
    ];
    entries.sort((a, b) {
      final cmpCount = b.$2.compareTo(a.$2);
      if (cmpCount != 0) return cmpCount;
      return b.$1.compareTo(a.$1); // Bottom-most row wins ties.
    });
    return List<int>.unmodifiable([
      for (var i = 0; i < clampedCount; i++) entries[i].$1,
    ]);
  }

  /// Clears all cells in the given [rows], returning the occupied cell indices cleared.
  List<int> clearRows(List<int> rows) {
    var mask = BitMask64.zero;
    for (final y in rows) {
      if (y >= 0 && y < size) {
        mask = mask.bitOr(BitMask64.rowMask(y));
      }
    }
    final clearedBits = _occupied.bitAnd(mask);
    _occupied = _occupied.bitAnd(mask.bitNot());
    final clearedIndices = <int>[];
    for (var i = 0; i < Tuning.boardCells; i++) {
      if (mask.getBitIndex(i)) {
        _colors[i] = 0;
        if (clearedBits.getBitIndex(i)) {
          clearedIndices.add(i);
        }
      }
    }
    return List<int>.unmodifiable(clearedIndices);
  }

  /// Returns true if [variant] can be legally placed at any coordinate on this board.
  bool anyPlacementForVariant(PieceVariant variant) {
    final maxX = size - variant.width;
    final maxY = size - variant.height;
    for (var y = 0; y <= maxY; y++) {
      for (var x = 0; x <= maxX; x++) {
        if (canPlace(variant.maskAt(x, y))) {
          return true;
        }
      }
    }
    return false;
  }

  /// Returns true if [def] (optionally locked to [fixedVariantIndex]) fits anywhere on this board.
  bool anyPlacementFor(PieceDefinition def, [int? fixedVariantIndex]) {
    if (fixedVariantIndex != null) {
      if (fixedVariantIndex < 0 || fixedVariantIndex >= def.variants.length) {
        return false;
      }
      return anyPlacementForVariant(def.variants[fixedVariantIndex]);
    }
    for (final variant in def.variants) {
      if (anyPlacementForVariant(variant)) return true;
    }
    return false;
  }

  /// Computes a snapshot summary suitable for accessibility / screen-reader descriptions.
  BoardSummary get boardSummary {
    final rowCounts = List<int>.filled(size, 0);
    final colCounts = List<int>.filled(size, 0);
    var fullestRow = 0;
    var fullestRowCount = -1;
    var rowsNearFull = 0;
    var colsNearFull = 0;

    for (var y = 0; y < size; y++) {
      final c = _occupied.bitAnd(BitMask64.rowMask(y)).popCount;
      rowCounts[y] = c;
      if (c > fullestRowCount || (c == fullestRowCount && y > fullestRow)) {
        fullestRowCount = c;
        fullestRow = y;
      }
      if (c >= size - 2 && c < size) {
        rowsNearFull++;
      }
    }

    for (var x = 0; x < size; x++) {
      final c = _occupied.bitAnd(BitMask64.colMask(x)).popCount;
      colCounts[x] = c;
      if (c >= size - 2 && c < size) {
        colsNearFull++;
      }
    }

    final occ = occupiedCount;
    return BoardSummary(
      occupiedCount: occ,
      emptyCount: Tuning.boardCells - occ,
      fullestRow: fullestRow,
      fullestRowCount: fullestRowCount < 0 ? 0 : fullestRowCount,
      rowsNearFull: rowsNearFull,
      colsNearFull: colsNearFull,
      rowCounts: List<int>.unmodifiable(rowCounts),
      colCounts: List<int>.unmodifiable(colCounts),
    );
  }
}
