import 'bitmask64.dart';

/// Relative cell coordinate within a normalized piece bounding box.
final class CellOffset {
  final int x;
  final int y;

  const CellOffset(this.x, this.y);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CellOffset && x == other.x && y == other.y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x,$y)';
}

/// One concrete, normalized orientation of a [PieceDefinition].
final class PieceVariant {
  final int variantIndex;
  final int width;
  final int height;
  final List<CellOffset> cells;
  final BitMask64 baseMask;

  const PieceVariant({
    required this.variantIndex,
    required this.width,
    required this.height,
    required this.cells,
    required this.baseMask,
  });

  /// Shifts [baseMask] to board coordinates `(x, y)`.
  ///
  /// Caller must ensure `0 <= x`, `0 <= y`, `x + width <= 8`, `y + height <= 8`.
  BitMask64 maskAt(int x, int y) => baseMask.shiftLeft(y * 8 + x);
}

/// Declarative piece definition with tier weights and deduplicated rotations.
final class PieceDefinition {
  final String id;
  final int catalogIndex;
  final int cellCount;
  final int weightA;
  final int weightB;
  final int weightC;
  final List<PieceVariant> variants;

  const PieceDefinition({
    required this.id,
    required this.catalogIndex,
    required this.cellCount,
    required this.weightA,
    required this.weightB,
    required this.weightC,
    required this.variants,
  });
}

/// Canonical catalog of all 21 KuboSnap block shapes matching `docs/01` §3.3.
abstract final class PieceCatalog {
  static final List<PieceDefinition> all = List<PieceDefinition>.unmodifiable(
    _buildCatalog(),
  );

  static final Map<String, PieceDefinition> _byIdMap =
      Map<String, PieceDefinition>.unmodifiable({
    for (final def in all) def.id: def,
  });

  /// Catalog ordered by `cellCount ASC, catalogIndex ASC` for deterministic fallback.
  static final List<PieceDefinition> smallestFirst =
      List<PieceDefinition>.unmodifiable(
    [...all]..sort((a, b) {
        final cmp = a.cellCount.compareTo(b.cellCount);
        return cmp != 0 ? cmp : a.catalogIndex.compareTo(b.catalogIndex);
      }),
  );

  /// Looks up a piece by canonical ID (e.g. `'I2'`, `'L4'`, `'R23'`).
  static PieceDefinition byId(String id) {
    final def = _byIdMap[id];
    if (def == null) {
      throw ArgumentError.value(id, 'id', 'Unknown piece id');
    }
    return def;
  }

  static bool containsId(String id) => _byIdMap.containsKey(id);

  static List<PieceDefinition> _buildCatalog() {
    const specs = <_RawPieceSpec>[
      _RawPieceSpec('I1', [(0, 0)], 40, 20, 10),
      _RawPieceSpec('I2', [(0, 0), (1, 0)], 110, 70, 50),
      _RawPieceSpec('I3', [(0, 0), (1, 0), (2, 0)], 100, 90, 70),
      _RawPieceSpec('I4', [(0, 0), (1, 0), (2, 0), (3, 0)], 55, 70, 80),
      _RawPieceSpec(
        'I5',
        [(0, 0), (1, 0), (2, 0), (3, 0), (4, 0)],
        30,
        40,
        60,
      ),
      _RawPieceSpec('O2', [(0, 0), (1, 0), (0, 1), (1, 1)], 100, 80, 50),
      _RawPieceSpec(
        'O3',
        [
          (0, 0),
          (1, 0),
          (2, 0),
          (0, 1),
          (1, 1),
          (2, 1),
          (0, 2),
          (1, 2),
          (2, 2),
        ],
        5,
        10,
        30,
      ),
      _RawPieceSpec('L3', [(0, 0), (0, 1), (1, 1)], 110, 80, 50),
      _RawPieceSpec('L4', [(0, 0), (0, 1), (0, 2), (1, 2)], 45, 55, 55),
      _RawPieceSpec('J4', [(1, 0), (1, 1), (1, 2), (0, 2)], 45, 55, 55),
      _RawPieceSpec('T4', [(0, 0), (1, 0), (2, 0), (1, 1)], 45, 50, 50),
      _RawPieceSpec('S4', [(1, 0), (2, 0), (0, 1), (1, 1)], 35, 40, 40),
      _RawPieceSpec('Z4', [(0, 0), (1, 0), (1, 1), (2, 1)], 35, 40, 40),
      _RawPieceSpec(
        'R23',
        [(0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (2, 1)],
        60,
        60,
        80,
      ),
      _RawPieceSpec(
        'P5',
        [(1, 0), (0, 1), (1, 1), (2, 1), (1, 2)],
        10,
        40,
        60,
      ),
      _RawPieceSpec(
        'C5',
        [(0, 0), (0, 1), (0, 2), (1, 2), (2, 2)],
        20,
        45,
        70,
      ),
      _RawPieceSpec(
        'U5',
        [(0, 0), (2, 0), (0, 1), (1, 1), (2, 1)],
        15,
        35,
        55,
      ),
      _RawPieceSpec(
        'V5',
        [(0, 0), (1, 0), (0, 1), (1, 1), (0, 2)],
        25,
        45,
        60,
      ),
      _RawPieceSpec(
        'W5',
        [(0, 0), (0, 1), (1, 1), (1, 2), (2, 2)],
        10,
        30,
        50,
      ),
      _RawPieceSpec(
        'L5',
        [(0, 0), (0, 1), (0, 2), (0, 3), (1, 3)],
        20,
        50,
        70,
      ),
      _RawPieceSpec(
        'T5',
        [(0, 0), (1, 0), (2, 0), (1, 1), (1, 2)],
        15,
        35,
        55,
      ),
    ];

    final defs = <PieceDefinition>[];
    for (var idx = 0; idx < specs.length; idx++) {
      final spec = specs[idx];
      final initialCells = [
        for (final pair in spec.cells) CellOffset(pair.$1, pair.$2),
      ];
      final variants = _generateDeduplicatedRotations(initialCells);
      defs.add(
        PieceDefinition(
          id: spec.id,
          catalogIndex: idx,
          cellCount: initialCells.length,
          weightA: spec.weightA,
          weightB: spec.weightB,
          weightC: spec.weightC,
          variants: List<PieceVariant>.unmodifiable(variants),
        ),
      );
    }
    return defs;
  }

  /// Rotates 90° clockwise `(x, y) -> (maxY - y, x)` up to 4 times,
  /// normalizing each orientation to `(minX = 0, minY = 0)` and deduplicating
  /// while preserving first appearance order (0°, 90°, 180°, 270°).
  static List<PieceVariant> _generateDeduplicatedRotations(
    List<CellOffset> baseCells,
  ) {
    final seenMasks = <BitMask64>{};
    final variants = <PieceVariant>[];
    var current = _normalize(baseCells);

    for (var rot = 0; rot < 4; rot++) {
      if (rot > 0) {
        var maxY = 0;
        for (final c in current) {
          if (c.y > maxY) maxY = c.y;
        }
        current = _normalize([
          for (final c in current) CellOffset(maxY - c.y, c.x),
        ]);
      }

      var maxX = 0;
      var maxY = 0;
      var mask = BitMask64.zero;
      for (final c in current) {
        if (c.x > maxX) maxX = c.x;
        if (c.y > maxY) maxY = c.y;
        mask = mask.bitOr(BitMask64.fromBit(c.y * 8 + c.x));
      }

      if (seenMasks.add(mask)) {
        variants.add(
          PieceVariant(
            variantIndex: variants.length,
            width: maxX + 1,
            height: maxY + 1,
            cells: List<CellOffset>.unmodifiable(current),
            baseMask: mask,
          ),
        );
      }
    }
    return variants;
  }

  static List<CellOffset> _normalize(List<CellOffset> cells) {
    var minX = cells.first.x;
    var minY = cells.first.y;
    for (final c in cells) {
      if (c.x < minX) minX = c.x;
      if (c.y < minY) minY = c.y;
    }
    final normalized = [
      for (final c in cells) CellOffset(c.x - minX, c.y - minY),
    ]..sort((a, b) {
        final cmpY = a.y.compareTo(b.y);
        return cmpY != 0 ? cmpY : a.x.compareTo(b.x);
      });
    return normalized;
  }
}

final class _RawPieceSpec {
  final String id;
  final List<(int, int)> cells;
  final int weightA;
  final int weightB;
  final int weightC;

  const _RawPieceSpec(
    this.id,
    this.cells,
    this.weightA,
    this.weightB,
    this.weightC,
  );
}
