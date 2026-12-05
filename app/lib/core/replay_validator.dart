import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'bitmask64.dart';
import 'run_state.dart';
import 'tuning.dart';

/// Output of deterministic replay verification (`docs/10` §8).
final class ReplayValidationResult {
  final bool valid;
  final String? reason;
  final int computedScore;
  final int computedLines;
  final int computedRescues;
  final String replayHash;

  const ReplayValidationResult({
    required this.valid,
    this.reason,
    required this.computedScore,
    required this.computedLines,
    required this.computedRescues,
    required this.replayHash,
  });
}

/// Replays a [ReplayLog] from scratch using [RunEngine] to detect forged scores,
/// illegal placements, piece mismatches, or invalid rescues.
abstract final class ReplayValidator {
  /// Canonical SHA-256 hex digest over `seedHex|mode|placements|rescues`.
  static String computeReplayHash(ReplayLog log) {
    final placementsStr = log.placements
        .map(
          (p) => '${p.trayIndex}:${p.pieceId}:${p.variantIndex}:${p.x}:${p.y}',
        )
        .join(',');
    final rescuesStr = log.rescueAfterPlacementIndices.join(',');
    final canonical =
        '${log.seedHex.toLowerCase()}|${log.mode.wireName}|$placementsStr|$rescuesStr';
    return sha256.convert(utf8.encode(canonical)).toString();
  }

  /// Validates [log] deterministically.
  static ReplayValidationResult validate(ReplayLog log) {
    final hash = computeReplayHash(log);

    final BitMask64 seed;
    try {
      seed = BitMask64.fromHex(log.seedHex);
    } on FormatException {
      return ReplayValidationResult(
        valid: false,
        reason: 'INVALID_SEED',
        computedScore: 0,
        computedLines: 0,
        computedRescues: 0,
        replayHash: hash,
      );
    }

    if (log.rescueAfterPlacementIndices.length > Tuning.maxRescuesPerRun ||
        log.rescuesUsed > Tuning.maxRescuesPerRun) {
      return ReplayValidationResult(
        valid: false,
        reason: 'RESCUE_LIMIT_EXCEEDED',
        computedScore: 0,
        computedLines: 0,
        computedRescues: 0,
        replayHash: hash,
      );
    }

    final rescueIndices = <int>{};
    for (final idx in log.rescueAfterPlacementIndices) {
      if (idx < 0 || idx >= log.placements.length || !rescueIndices.add(idx)) {
        return ReplayValidationResult(
          valid: false,
          reason: 'INVALID_RESCUE_INDEX',
          computedScore: 0,
          computedLines: 0,
          computedRescues: 0,
          replayHash: hash,
        );
      }
    }

    final engine = RunEngine();
    engine.startRun(seed: seed, mode: log.mode);

    for (var i = 0; i < log.placements.length; i++) {
      final p = log.placements[i];

      if (engine.phase != RunPhase.awaitingPlacement) {
        return ReplayValidationResult(
          valid: false,
          reason: 'RUN_ALREADY_ENDED',
          computedScore: engine.score,
          computedLines: engine.linesCleared,
          computedRescues: engine.rescuesUsed,
          replayHash: hash,
        );
      }

      if (p.trayIndex < 0 || p.trayIndex >= engine.tray.length) {
        return ReplayValidationResult(
          valid: false,
          reason: 'INVALID_TRAY_INDEX',
          computedScore: engine.score,
          computedLines: engine.linesCleared,
          computedRescues: engine.rescuesUsed,
          replayHash: hash,
        );
      }

      final dealt = engine.tray[p.trayIndex];
      if (dealt.placed) {
        return ReplayValidationResult(
          valid: false,
          reason: 'SLOT_ALREADY_PLACED',
          computedScore: engine.score,
          computedLines: engine.linesCleared,
          computedRescues: engine.rescuesUsed,
          replayHash: hash,
        );
      }

      if (dealt.piece.id != p.pieceId || dealt.variantIndex != p.variantIndex) {
        return ReplayValidationResult(
          valid: false,
          reason: 'PIECE_MISMATCH',
          computedScore: engine.score,
          computedLines: engine.linesCleared,
          computedRescues: engine.rescuesUsed,
          replayHash: hash,
        );
      }

      final outcome = engine.placePiece(p.trayIndex, p.x, p.y);
      if (!outcome.accepted) {
        return ReplayValidationResult(
          valid: false,
          reason: outcome.reason ?? 'ILLEGAL_PLACEMENT',
          computedScore: engine.score,
          computedLines: engine.linesCleared,
          computedRescues: engine.rescuesUsed,
          replayHash: hash,
        );
      }

      if (rescueIndices.contains(i)) {
        if (engine.phase != RunPhase.rescueOffer) {
          final reason = engine.score < Tuning.minScoreForRescue
              ? 'RESCUE_SCORE_TOO_LOW'
              : engine.rescuesUsed >= Tuning.maxRescuesPerRun
              ? 'RESCUE_LIMIT_EXCEEDED'
              : 'RESCUE_NOT_OFFERED';
          return ReplayValidationResult(
            valid: false,
            reason: reason,
            computedScore: engine.score,
            computedLines: engine.linesCleared,
            computedRescues: engine.rescuesUsed,
            replayHash: hash,
          );
        }
        final rescueOutcome = engine.applyRescue();
        if (!rescueOutcome.accepted) {
          return ReplayValidationResult(
            valid: false,
            reason: rescueOutcome.reason ?? 'RESCUE_FAILED',
            computedScore: engine.score,
            computedLines: engine.linesCleared,
            computedRescues: engine.rescuesUsed,
            replayHash: hash,
          );
        }
      }
    }

    if (engine.rescuesUsed != log.rescuesUsed) {
      return ReplayValidationResult(
        valid: false,
        reason: 'RESCUES_MISMATCH',
        computedScore: engine.score,
        computedLines: engine.linesCleared,
        computedRescues: engine.rescuesUsed,
        replayHash: hash,
      );
    }

    if (engine.linesCleared != log.linesCleared) {
      return ReplayValidationResult(
        valid: false,
        reason: 'LINES_MISMATCH',
        computedScore: engine.score,
        computedLines: engine.linesCleared,
        computedRescues: engine.rescuesUsed,
        replayHash: hash,
      );
    }

    if (engine.score != log.score) {
      return ReplayValidationResult(
        valid: false,
        reason: 'SCORE_MISMATCH',
        computedScore: engine.score,
        computedLines: engine.linesCleared,
        computedRescues: engine.rescuesUsed,
        replayHash: hash,
      );
    }

    return ReplayValidationResult(
      valid: true,
      computedScore: engine.score,
      computedLines: engine.linesCleared,
      computedRescues: engine.rescuesUsed,
      replayHash: hash,
    );
  }
}

/// Top-level convenience matching spec naming.
ReplayValidationResult validateReplay(ReplayLog log) =>
    ReplayValidator.validate(log);
