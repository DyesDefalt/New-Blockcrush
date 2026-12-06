import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { describe, expect, it } from 'vitest';
import {
  BitMask64,
  BoardModel,
  DAILY_SALT,
  DeterministicRng,
  PieceCatalog,
  PieceGenerator,
  ScoreCalculator,
  computeDailySeed,
  computeReplayHash,
  validateReplay,
} from '../src/replayValidator';
import { ReplayPayload, ReplayPlacement } from '../src/types';

interface GoldenVector {
  name: string;
  expectValid: boolean;
  expectedReason?: string;
  expectedReplayHash?: string;
  replay: ReplayPayload;
}

interface GoldenReplayFile {
  version: number;
  vectors: GoldenVector[];
}

describe('Core TypeScript Parity & Golden Replays', () => {
  it('verifies all 21 PieceCatalog rotation counts match docs/01 §3.3', () => {
    const expectedRotations: Record<string, number> = {
      I1: 1,
      I2: 2,
      I3: 2,
      I4: 2,
      I5: 2,
      O2: 1,
      O3: 1,
      L3: 4,
      L4: 4,
      J4: 4,
      T4: 4,
      S4: 2,
      Z4: 2,
      R23: 2,
      P5: 1,
      C5: 4,
      U5: 4,
      V5: 4,
      W5: 4,
      L5: 4,
      T5: 4,
    };

    expect(PieceCatalog.pieces).toHaveLength(21);
    for (const piece of PieceCatalog.pieces) {
      expect(piece.variants.length).toBe(expectedRotations[piece.id]);
    }
  });

  it('matches docs/01 §3.5 exact scoring table (80, 225, 528, 1050, 380)', () => {
    expect(
      ScoreCalculator.compute({
        cellsCleared: 8,
        linesCleared: 1,
        previousScore: 0,
        previousStreak: 0,
        boardEmptyAfter: false,
      }).gain,
    ).toBe(80);

    expect(
      ScoreCalculator.compute({
        cellsCleared: 15,
        linesCleared: 2,
        previousScore: 0,
        previousStreak: 0,
        boardEmptyAfter: false,
      }).gain,
    ).toBe(225);

    expect(
      ScoreCalculator.compute({
        cellsCleared: 22,
        linesCleared: 3,
        previousScore: 0,
        previousStreak: 2,
        boardEmptyAfter: false,
      }).gain,
    ).toBe(528);

    expect(
      ScoreCalculator.compute({
        cellsCleared: 28,
        linesCleared: 4,
        previousScore: 0,
        previousStreak: 5,
        boardEmptyAfter: false,
      }).gain,
    ).toBe(1050);

    expect(
      ScoreCalculator.compute({
        cellsCleared: 8,
        linesCleared: 1,
        previousScore: 0,
        previousStreak: 0,
        boardEmptyAfter: true,
      }).gain,
    ).toBe(380);
  });

  it('produces deterministic BitMask64, xorshift64*, and daily seeds', () => {
    const rngZero = new DeterministicRng(BitMask64.ZERO);
    const rngFallback = new DeterministicRng(BitMask64.fromHex('9e3779b97f4a7c15'));
    for (let i = 0; i < 10; i++) {
      expect(rngZero.nextU64().toHex()).toBe(rngFallback.nextU64().toHex());
    }

    expect(DAILY_SALT).toBe('kubosnap-v1:');
    expect(computeDailySeed('2026-12-05').toHex()).toBe('235f0878625a50b2');

    const dailyA = computeDailySeed('2026-12-09');
    const dailyB = computeDailySeed('2026-12-09');
    expect(dailyA.toHex()).toBe(dailyB.toHex());
    expect(dailyA.toHex()).toHaveLength(16);
  });

  it('validates a genuine simulated run and rejects tampered score/move/rescue', () => {
    const seedHex = '0123456789abcdef';
    const board = new BoardModel();
    const rng = new DeterministicRng(BitMask64.fromHex(seedHex));
    let score = 0;
    let lines = 0;
    let streak = 0;
    let noClearStreak = 0;
    let consecutivePityCount = 0;
    const placements: ReplayPlacement[] = [];

    let gen = PieceGenerator.generateTray(board, rng, score, 'classic', 0, 0);
    let tray = gen.slots;

    for (let step = 0; step < 15; step++) {
      let moved = false;
      for (let t = 0; t < 3; t++) {
        const slot = tray[t];
        if (!slot) continue;
        const v = slot.piece.variants[slot.variantIndex];
        outer: for (let y = 0; y <= 8 - v.height; y++) {
          for (let x = 0; x <= 8 - v.width; x++) {
            if (board.canPlaceVariantAt(v, x, y)) {
              board.place(v, x, y, slot.colorId);
              placements.push({
                trayIndex: t,
                pieceId: slot.piece.id,
                variantIndex: slot.variantIndex,
                x,
                y,
              });
              tray[t] = null;
              const clear = board.clearFullLines();
              if (clear.lineCount > 0) {
                const res = ScoreCalculator.compute({
                  cellsCleared: clear.cellCount,
                  linesCleared: clear.lineCount,
                  previousScore: score,
                  previousStreak: streak,
                  boardEmptyAfter: clear.boardEmptyAfter,
                });
                score = res.newScore;
                streak = res.newStreak;
                lines += clear.lineCount;
                noClearStreak = 0;
                consecutivePityCount = 0;
              } else {
                streak = 0;
                noClearStreak += 1;
              }
              if (tray.every((s) => s === null)) {
                gen = PieceGenerator.generateTray(
                  board,
                  rng,
                  score,
                  'classic',
                  noClearStreak,
                  consecutivePityCount,
                );
                if (gen.appliedSoftPity) consecutivePityCount += 1;
                tray = gen.slots;
              }
              moved = true;
              break outer;
            }
          }
        }
        if (moved) break;
      }
      if (!moved) break;
    }

    const validPayload: ReplayPayload = {
      seedHex,
      mode: 'classic',
      placements,
      rescueAfterPlacementIndices: [],
      score,
      lines,
      rescues: 0,
    };

    const ok = validateReplay(validPayload);
    expect(ok.valid).toBe(true);
    expect(ok.computedScore).toBe(score);
    expect(ok.computedLines).toBe(lines);
    expect(ok.replayHash).toBe(computeReplayHash(validPayload));

    // Tampered score
    const badScore = validateReplay({ ...validPayload, score: score + 10 });
    expect(badScore.valid).toBe(false);

    // Illegal rescue when score < 500 or moves available
    const badRescue = validateReplay({
      ...validPayload,
      rescueAfterPlacementIndices: [0],
      rescues: 1,
    });
    expect(badRescue.valid).toBe(false);
  });

  it('achieves 100% parity with shared/golden_replays.json when present', () => {
    const goldenPath = resolve(__dirname, '../../../shared/golden_replays.json');
    if (!existsSync(goldenPath)) {
      // File generated by Dart core suite; skipped only before Dart generates it.
      return;
    }

    const parsed = JSON.parse(readFileSync(goldenPath, 'utf8')) as GoldenReplayFile;
    expect(parsed.version).toBe(1);
    expect(parsed.vectors.length).toBeGreaterThanOrEqual(1);

    for (const vec of parsed.vectors) {
      const result = validateReplay(vec.replay);
      expect(result.valid, `Vector "${vec.name}" failed: ${result.reason}`).toBe(vec.expectValid);
      if (vec.expectedReplayHash) {
        expect(result.replayHash, `Vector "${vec.name}" replayHash mismatch`).toBe(
          vec.expectedReplayHash,
        );
      }
      if (vec.expectValid) {
        if (vec.name === 'daily_scored_2026_12_05') {
          expect(vec.replay.seedHex).toBe(computeDailySeed('2026-12-05').toHex());
        }
        expect(result.computedScore, `Vector "${vec.name}" score mismatch`).toBe(vec.replay.score);
        expect(result.computedLines, `Vector "${vec.name}" lines mismatch`).toBe(vec.replay.lines);
        expect(result.computedRescues, `Vector "${vec.name}" rescues mismatch`).toBe(
          vec.replay.rescues,
        );
      }
    }
  });
});
