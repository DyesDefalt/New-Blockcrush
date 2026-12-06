// Monte Carlo balance simulation & golden replay generator for KuboSnap.
//
// Run from repo root:
//   dart run --packages=app/.dart_tool/package_config.json tools/simulate_balance.dart
//   dart run --packages=app/.dart_tool/package_config.json tools/simulate_balance.dart --runs=1000
//   dart run --packages=app/.dart_tool/package_config.json tools/simulate_balance.dart --write-golden=shared/golden_replays.json
import 'dart:convert';
import 'dart:io';

import 'package:kubosnap/core/core.dart';

/// Greedy tactical bot used to evaluate difficulty curve & fairness (`docs/01` §5).
///
/// Evaluates every legal `(trayIndex, x, y)` placement by:
/// 1. Maximizing immediate lines cleared & score gain
/// 2. Preferring cleaner boards (lower occupied count + fewer isolated empty holes)
(int trayIndex, int x, int y)? chooseBestMove(RunEngine engine) {
  final board = engine.board;
  final tray = engine.tray;
  (int, int, int)? bestMove;
  var bestEval = -1 << 30;

  for (var t = 0; t < tray.length; t++) {
    final slot = tray[t];
    if (slot.placed) continue;
    final variant = slot.variant;
    final maxX = BoardModel.size - variant.width;
    final maxY = BoardModel.size - variant.height;

    for (var y = 0; y <= maxY; y++) {
      for (var x = 0; x <= maxX; x++) {
        if (!board.canPlaceVariantAt(variant, x, y)) continue;
        final sim = board.clone();
        sim.place(variant, x, y, slot.colorId);
        final clear = sim.clearFullLines();
        final scoreEval = clear.lineCount * 120 +
            clear.cellCount * 8 +
            (clear.boardEmptyAfter ? 500 : 0) -
            sim.occupiedCount * 3 -
            _countRoughness(sim);

        if (scoreEval > bestEval) {
          bestEval = scoreEval;
          bestMove = (t, x, y);
        }
      }
    }
  }
  return bestMove;
}

int _countRoughness(BoardModel board) {
  var transitions = 0;
  for (var y = 0; y < BoardModel.size; y++) {
    for (var x = 0; x < BoardModel.size; x++) {
      final occ = board.isOccupied(x, y);
      if (x + 1 < BoardModel.size && occ != board.isOccupied(x + 1, y)) {
        transitions++;
      }
      if (y + 1 < BoardModel.size && occ != board.isOccupied(x, y + 1)) {
        transitions++;
      }
    }
  }
  return transitions;
}

/// Plays a full run deterministically until game over (optionally applying rescue once).
RunEngine simulateRun({
  required BitMask64 seed,
  GameMode mode = GameMode.classic,
  bool acceptRescue = false,
  int maxPlacements = 400,
}) {
  final engine = RunEngine();
  engine.startRun(seed: seed, mode: mode);

  while (engine.placementsCount < maxPlacements) {
    if (engine.phase == RunPhase.rescueOffer) {
      if (acceptRescue && engine.canOfferRescue) {
        final rescue = engine.applyRescue();
        if (!rescue.accepted) break;
        continue;
      } else {
        engine.declineRescue();
        break;
      }
    }
    if (engine.phase != RunPhase.awaitingPlacement) {
      break;
    }
    final move = chooseBestMove(engine);
    if (move == null) break;
    final outcome = engine.placePiece(move.$1, move.$2, move.$3);
    if (!outcome.accepted) break;
  }

  return engine;
}

/// Searches for deterministic golden replay vectors covering all required scenarios:
/// 1. `classic_standard` (valid Classic run)
/// 2. `daily_scored_2026_12_05` (valid Daily Challenge scored run using UTC+7 SHA-256 seed)
/// 3. `classic_with_rescue` (valid Classic run with score >= 500 triggering 1 rescue)
/// 4. `classic_multi_combo` (valid Classic run achieving combo >= 2 simultaneous lines)
/// 5. `classic_perfect_clear` (valid Classic run achieving a 300-point Perfect Clear!)
/// 6. `tampered_score_mismatch` (invalid vector: inflated score)
/// 7. `tampered_illegal_placement` (invalid vector: overlapping / out-of-bounds placement)
Map<String, dynamic> buildGoldenReplaysDocument() {
  final vectors = <Map<String, dynamic>>[];

  Map<String, dynamic> makeValidVector(String name, ReplayLog log) {
    final res = ReplayValidator.validate(log);
    if (!res.valid) {
      throw StateError('Golden vector "$name" failed validation: ${res.reason}');
    }
    return {
      'name': name,
      'expectValid': true,
      'expectedReason': null,
      'expectedReplayHash': res.replayHash,
      'replay': log.toJson(),
    };
  }

  // 1. Classic standard run (bounded to 18 placements for fast cross-language replay)
  final classicEngine = simulateRun(
    seed: BitMask64.fromHex('123456789abcdef0'),
    mode: GameMode.classic,
    maxPlacements: 18,
  );
  final classicLog = classicEngine.toReplayLog();
  vectors.add(makeValidVector('classic_standard', classicLog));

  // 2. Daily Challenge scored run using official UTC+7 seed for 2026-12-05
  final dailySeed = DailySeed.computeDailySeed('2026-12-05');
  final dailyEngine = simulateRun(
    seed: dailySeed,
    mode: GameMode.dailyScored,
    maxPlacements: 21,
  );
  vectors.add(
    makeValidVector('daily_scored_2026_12_05', dailyEngine.toReplayLog()),
  );

  // 3. Classic run with rescue (score >= 500 -> natural rescueOffer -> applyRescue -> continue)
  ReplayLog? rescuedLog;
  for (var s = 1; s <= 500; s++) {
    final seed = BitMask64(s * 2654435761, s * 40503 + 7);
    final engine = _simulateUntilRescueThenContinue(seed);
    if (engine != null && engine.rescuesUsed == 1 && engine.placementsCount >= 12) {
      rescuedLog = engine.toReplayLog();
      break;
    }
  }
  if (rescuedLog == null) {
    throw StateError('Failed to synthesize classic_with_rescue golden vector');
  }
  vectors.add(makeValidVector('classic_with_rescue', rescuedLog));

  // 4. Classic run with multi-line combo (>= 2 simultaneous lines)
  ReplayLog? multiComboLog;
  for (var s = 1; s <= 300; s++) {
    final seed = BitMask64(0xCAFE0000 + s, 0xBEEF0000 + s);
    final engine = RunEngine();
    engine.startRun(seed: seed, mode: GameMode.classic);
    var achievedMulti = false;
    while (engine.placementsCount < 60 &&
        engine.phase == RunPhase.awaitingPlacement) {
      final move = chooseBestMove(engine);
      if (move == null) break;
      final out = engine.placePiece(move.$1, move.$2, move.$3);
      if (out.clearResult.lineCount >= 2) {
        achievedMulti = true;
        break;
      }
    }
    if (achievedMulti && engine.maxCombo >= 2) {
      multiComboLog = engine.toReplayLog();
      break;
    }
  }
  if (multiComboLog == null) {
    throw StateError('Failed to synthesize classic_multi_combo golden vector');
  }
  vectors.add(makeValidVector('classic_multi_combo', multiComboLog));

  // 5. Classic run with Perfect Clear (+300 bonus when board empties after clear)
  ReplayLog? perfectLog;
  for (var s = 1; s <= 5000 && perfectLog == null; s++) {
    final seed = BitMask64(0x00A10000 + s, 0x00B20000 + s);
    final found = _findShortPerfectClearRun(seed);
    if (found != null) {
      perfectLog = found;
    }
  }
  if (perfectLog == null) {
    throw StateError('Failed to synthesize classic_perfect_clear golden vector');
  }
  vectors.add(makeValidVector('classic_perfect_clear', perfectLog));

  // 6. Tampered invalid vector: inflated score
  final tamperedScoreLog = ReplayLog(
    seedHex: classicLog.seedHex,
    mode: classicLog.mode,
    placements: classicLog.placements,
    rescueAfterPlacementIndices: classicLog.rescueAfterPlacementIndices,
    score: classicLog.score + 5000,
    linesCleared: classicLog.linesCleared,
    rescuesUsed: classicLog.rescuesUsed,
  );
  final tamperedScoreRes = ReplayValidator.validate(tamperedScoreLog);
  if (tamperedScoreRes.valid) {
    throw StateError('Expected tampered_score_mismatch to be invalid');
  }
  vectors.add({
    'name': 'tampered_score_mismatch',
    'expectValid': false,
    'expectedReason': tamperedScoreRes.reason,
    'expectedReplayHash': tamperedScoreRes.replayHash,
    'replay': tamperedScoreLog.toJson(),
  });

  // 7. Tampered invalid vector: illegal overlapping / out-of-bounds placement
  final badPlacements = List<PlacementRecord>.from(classicLog.placements);
  final last = badPlacements.last;
  badPlacements[badPlacements.length - 1] = PlacementRecord(
    trayIndex: last.trayIndex,
    pieceId: last.pieceId,
    variantIndex: last.variantIndex,
    x: 7,
    y: 7,
  );
  // Guarantee out-of-bounds or overlap even if last piece happens to be I1 at (7,7).
  final tamperedMoveLog = ReplayLog(
    seedHex: classicLog.seedHex,
    mode: classicLog.mode,
    placements: [
      badPlacements.first,
      PlacementRecord(
        trayIndex: classicLog.placements[1].trayIndex,
        pieceId: classicLog.placements[1].pieceId,
        variantIndex: classicLog.placements[1].variantIndex,
        x: classicLog.placements[0].x,
        y: classicLog.placements[0].y,
      ),
    ],
    rescueAfterPlacementIndices: const [],
    score: 0,
    linesCleared: 0,
    rescuesUsed: 0,
  );
  final tamperedMoveRes = ReplayValidator.validate(tamperedMoveLog);
  if (tamperedMoveRes.valid) {
    throw StateError('Expected tampered_illegal_placement to be invalid');
  }
  vectors.add({
    'name': 'tampered_illegal_placement',
    'expectValid': false,
    'expectedReason': tamperedMoveRes.reason,
    'expectedReplayHash': tamperedMoveRes.replayHash,
    'replay': tamperedMoveLog.toJson(),
  });

  return {
    'version': 1,
    'vectors': vectors,
  };
}

/// Plays smartly until `score >= 500`, then deliberately plays poorly to trigger
/// a genuine `RunPhase.rescueOffer`, applies rescue once, and plays 3 more moves.
RunEngine? _simulateUntilRescueThenContinue(BitMask64 seed) {
  final engine = RunEngine();
  engine.startRun(seed: seed, mode: GameMode.classic);
  var postRescueMoves = 0;

  while (engine.placementsCount < 140) {
    if (engine.phase == RunPhase.rescueOffer) {
      if (engine.rescuesUsed == 0 && engine.canOfferRescue) {
        final r = engine.applyRescue();
        if (!r.accepted) return null;
        continue;
      }
      engine.declineRescue();
      break;
    }
    if (engine.phase != RunPhase.awaitingPlacement) break;

    if (engine.rescuesUsed > 0) {
      final move = chooseBestMove(engine);
      if (move == null) break;
      engine.placePiece(move.$1, move.$2, move.$3);
      postRescueMoves++;
      if (postRescueMoves >= 3) break;
    } else if (engine.score < Tuning.minScoreForRescue) {
      final move = chooseBestMove(engine);
      if (move == null) break;
      engine.placePiece(move.$1, move.$2, move.$3);
    } else {
      // Score >= 500: intentionally pick a non-clearing move to crowd the board cleanly.
      final crowdingMove = _chooseCrowdingMove(engine);
      if (crowdingMove == null) break;
      engine.placePiece(crowdingMove.$1, crowdingMove.$2, crowdingMove.$3);
    }
  }

  return engine.rescuesUsed == 1 && postRescueMoves >= 2 ? engine : null;
}

(int, int, int)? _chooseCrowdingMove(RunEngine engine) {
  final board = engine.board;
  final tray = engine.tray;
  (int, int, int)? worstMove;
  var worstScore = 1 << 30;

  for (var t = 0; t < tray.length; t++) {
    final slot = tray[t];
    if (slot.placed) continue;
    final variant = slot.variant;
    final maxX = BoardModel.size - variant.width;
    final maxY = BoardModel.size - variant.height;

    for (var y = 0; y <= maxY; y++) {
      for (var x = 0; x <= maxX; x++) {
        if (!board.canPlaceVariantAt(variant, x, y)) continue;
        final sim = board.clone();
        sim.place(variant, x, y, slot.colorId);
        final clear = sim.clearFullLines();
        // Avoid clearing lines and maximize fragmentation to trigger natural game over quickly.
        final eval = clear.lineCount * 1000 - _countRoughness(sim);
        if (eval < worstScore) {
          worstScore = eval;
          worstMove = (t, x, y);
        }
      }
    }
  }
  return worstMove;
}

/// Finds a short Classic run that fills a single row (row 0) cleanly with exact
/// horizontal / 1-row pieces and clears the entire board to score a Perfect Clear.
ReplayLog? _findShortPerfectClearRun(BitMask64 seed) {
  final engine = RunEngine();
  engine.startRun(seed: seed, mode: GameMode.classic);

  // Check if the initial tray contains only 1-height pieces whose widths sum to 8,
  // or can fill row 0 cleanly within 1-2 trays without leaving residue!
  var filledCols = 0;
  for (var step = 0; step < 6; step++) {
    if (engine.phase != RunPhase.awaitingPlacement) return null;
    int? chosenTray;
    for (var t = 0; t < engine.tray.length; t++) {
      final slot = engine.tray[t];
      if (slot.placed) continue;
      if (slot.variant.height == 1 && filledCols + slot.variant.width <= 8) {
        chosenTray = t;
        break;
      }
    }
    if (chosenTray == null) return null;
    final w = engine.tray[chosenTray].variant.width;
    final outcome = engine.placePiece(chosenTray, filledCols, 0);
    if (!outcome.accepted) return null;
    filledCols += w;
    if (outcome.scoreResult?.isPerfectClear == true) {
      return engine.toReplayLog();
    }
  }
  return null;
}

void main(List<String> args) {
  var runs = 1000;
  String? goldenOutPath;

  for (final arg in args) {
    if (arg.startsWith('--runs=')) {
      runs = int.parse(arg.substring('--runs='.length));
    } else if (arg.startsWith('--write-golden=')) {
      goldenOutPath = arg.substring('--write-golden='.length);
    }
  }

  if (goldenOutPath != null) {
    final doc = buildGoldenReplaysDocument();
    final encoder = const JsonEncoder.withIndent('  ');
    final file = File(goldenOutPath);
    file.parent.createSync(recursive: true);
    file.writeAsStringSync('${encoder.convert(doc)}\n');
    stdout.writeln(
      'Wrote ${(doc['vectors'] as List).length} golden replay vectors to ${file.path}',
    );
    return;
  }

  var totalPlacements = 0;
  var underTenPlacements = 0;
  var totalScore = 0;
  var totalLines = 0;
  var totalTrays = 0;
  var deadTrays = 0;
  var fallbackTrays = 0;
  final comboHistogram = <int, int>{};

  for (var i = 0; i < runs; i++) {
    final seed = BitMask64((i + 1) * 2654435761, (i + 1) * 1597334677);
    final engine = RunEngine();
    engine.startRun(seed: seed, mode: GameMode.classic);

    if (engine.phase != RunPhase.awaitingPlacement) {
      deadTrays++;
    }

    while (engine.phase == RunPhase.awaitingPlacement) {
      final move = chooseBestMove(engine);
      if (move == null) {
        deadTrays++;
        break;
      }
      final out = engine.placePiece(move.$1, move.$2, move.$3);
      if (!out.accepted) break;
      if (out.clearResult.lineCount > 0) {
        final c = out.clearResult.lineCount;
        comboHistogram[c] = (comboHistogram[c] ?? 0) + 1;
      }
      if (out.trayRefilled && out.isGameOver) {
        // Refilled tray had zero legal placements! Must be 0% by fairness spec.
        deadTrays++;
      }
    }

    totalPlacements += engine.placementsCount;
    if (engine.placementsCount < 10) {
      underTenPlacements++;
    }
    totalScore += engine.score;
    totalLines += engine.linesCleared;
    totalTrays += engine.trayRefillCount;
    fallbackTrays += engine.fallbackCount;
  }

  final avgPlacements = totalPlacements / runs;
  final underTenRate = (underTenPlacements * 100.0) / runs;
  final avgScore = totalScore / runs;
  final avgLines = totalLines / runs;
  final deadTrayRate = totalTrays == 0 ? 0.0 : (deadTrays * 100.0) / totalTrays;

  stdout.writeln('=== KuboSnap Balance Simulation ($runs Classic runs) ===');
  stdout.writeln('Average placements : ${avgPlacements.toStringAsFixed(2)}');
  stdout.writeln('<10 placement rate : ${underTenRate.toStringAsFixed(2)}% ($underTenPlacements/$runs)');
  stdout.writeln('Average score      : ${avgScore.toStringAsFixed(1)}');
  stdout.writeln('Average lines      : ${avgLines.toStringAsFixed(2)}');
  stdout.writeln('Total trays dealt  : $totalTrays (fallbacks: $fallbackTrays)');
  stdout.writeln('Dead trays on deal : $deadTrays (${deadTrayRate.toStringAsFixed(4)}%)');
  stdout.writeln('Combo distribution : $comboHistogram');
}
