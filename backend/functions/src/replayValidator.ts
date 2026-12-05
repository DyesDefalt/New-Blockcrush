import { createHash } from 'node:crypto';
import { GameMode, LIMITS, ReplayPayload, ReplayPlacement } from './types';

export const BOARD_SIZE = 8;
export const TRAY_SIZE = 3;
export const COLOR_COUNT = 6;
export const DAILY_SALT = 'blockcrush-v1:';

export const TIER_A_TO_B_SCORE = 2500;
export const TIER_B_TO_C_SCORE = 10000;
export const MAX_GENERATOR_ATTEMPTS = 20;
export const SOFT_PITY_TRIGGER_PLACEMENTS = 4;
export const SOFT_PITY_MAX_CONSECUTIVE = 3;
export const SOFT_PITY_BOOST_NUMERATOR = 6;
export const SOFT_PITY_BOOST_DENOMINATOR = 5;
export const SOFT_PITY_PIECE_IDS: ReadonlySet<string> = new Set(['I2', 'I3', 'L3', 'O2']);

export const BASE_POINTS_PER_CELL = 10;
export const COMBO_STEP_TENTHS = 5;
export const STREAK_STEP_TENTHS = 1;
export const STREAK_MAX_TENTHS = 30;
export const PERFECT_CLEAR_BONUS = 300;
export const MIN_SCORE_FOR_RESCUE = 500;
export const MAX_RESCUES_PER_RUN = 1;
export const RESCUE_ROWS_TO_CLEAR = 2;

function popCount32(v: number): number {
  let x = v >>> 0;
  x = x - ((x >>> 1) & 0x55555555);
  x = (x & 0x33333333) + ((x >>> 2) & 0x33333333);
  return (((x + (x >>> 4)) & 0x0f0f0f0f) * 0x01010101) >>> 24;
}

/**
 * Immutable 64-bit unsigned bitmask stored as two 32-bit unsigned integers (lo, hi).
 * Guarantees 100% bit-exact parity across Dart VM, dart2js Web, and TypeScript/Node.
 */
export class BitMask64 {
  public readonly lo: number;
  public readonly hi: number;

  public static readonly ZERO = new BitMask64(0, 0);
  public static readonly FULL = new BitMask64(0xffffffff, 0xffffffff);

  constructor(lo: number, hi: number) {
    this.lo = lo >>> 0;
    this.hi = hi >>> 0;
  }

  public get isZero(): boolean {
    return this.lo === 0 && this.hi === 0;
  }

  public get popCount(): number {
    return popCount32(this.lo) + popCount32(this.hi);
  }

  public static fromBit(bitIndex: number): BitMask64 {
    if (bitIndex < 0 || bitIndex >= 64) {
      throw new RangeError(`Bit index out of range: ${bitIndex}`);
    }
    if (bitIndex < 32) {
      return new BitMask64((1 << bitIndex) >>> 0, 0);
    }
    return new BitMask64(0, (1 << (bitIndex - 32)) >>> 0);
  }

  public static fromXY(x: number, y: number): BitMask64 {
    return BitMask64.fromBit(y * BOARD_SIZE + x);
  }

  public static fromHex(hex: string): BitMask64 {
    const cleaned = hex.trim().toLowerCase().replace(/^0x/, '');
    if (!/^[0-9a-f]{1,16}$/.test(cleaned)) {
      throw new Error(`Invalid 64-bit hex string: ${hex}`);
    }
    const padded = cleaned.padStart(16, '0');
    const hi = parseInt(padded.slice(0, 8), 16) >>> 0;
    const lo = parseInt(padded.slice(8, 16), 16) >>> 0;
    return new BitMask64(lo, hi);
  }

  public static rowMask(y: number): BitMask64 {
    if (y < 0 || y >= BOARD_SIZE) {
      throw new RangeError(`Row out of range: ${y}`);
    }
    return new BitMask64(0xff, 0).shiftLeft(y * BOARD_SIZE);
  }

  public static colMask(x: number): BitMask64 {
    if (x < 0 || x >= BOARD_SIZE) {
      throw new RangeError(`Col out of range: ${x}`);
    }
    const colBits = (0x01010101 << x) >>> 0;
    return new BitMask64(colBits, colBits);
  }

  public toHex(): string {
    return (
      this.hi.toString(16).padStart(8, '0') +
      this.lo.toString(16).padStart(8, '0')
    );
  }

  public equals(other: BitMask64): boolean {
    return this.lo === other.lo && this.hi === other.hi;
  }

  public bitAnd(other: BitMask64): BitMask64 {
    return new BitMask64((this.lo & other.lo) >>> 0, (this.hi & other.hi) >>> 0);
  }

  public bitOr(other: BitMask64): BitMask64 {
    return new BitMask64((this.lo | other.lo) >>> 0, (this.hi | other.hi) >>> 0);
  }

  public bitXor(other: BitMask64): BitMask64 {
    return new BitMask64((this.lo ^ other.lo) >>> 0, (this.hi ^ other.hi) >>> 0);
  }

  public bitNot(): BitMask64 {
    return new BitMask64((~this.lo) >>> 0, (~this.hi) >>> 0);
  }

  public shiftLeft(n: number): BitMask64 {
    if (n <= 0) return this;
    if (n >= 64) return BitMask64.ZERO;
    if (n >= 32) {
      return new BitMask64(0, (this.lo << (n - 32)) >>> 0);
    }
    const hi = ((this.hi << n) | (this.lo >>> (32 - n))) >>> 0;
    const lo = (this.lo << n) >>> 0;
    return new BitMask64(lo, hi);
  }

  public shiftRightUnsigned(n: number): BitMask64 {
    if (n <= 0) return this;
    if (n >= 64) return BitMask64.ZERO;
    if (n >= 32) {
      return new BitMask64((this.hi >>> (n - 32)) >>> 0, 0);
    }
    const lo = ((this.lo >>> n) | (this.hi << (32 - n))) >>> 0;
    const hi = (this.hi >>> n) >>> 0;
    return new BitMask64(lo, hi);
  }

  public getBit(x: number, y: number): boolean {
    const idx = y * BOARD_SIZE + x;
    if (idx < 32) {
      return ((this.lo >>> idx) & 1) === 1;
    }
    return ((this.hi >>> (idx - 32)) & 1) === 1;
  }

  /** Unsigned 64-bit multiplication modulo 2^64 via exact 16-bit limbs. */
  public static mul64(a: BitMask64, b: BitMask64): BitMask64 {
    const a0 = a.lo & 0xffff;
    const a1 = a.lo >>> 16;
    const a2 = a.hi & 0xffff;
    const a3 = a.hi >>> 16;

    const b0 = b.lo & 0xffff;
    const b1 = b.lo >>> 16;
    const b2 = b.hi & 0xffff;
    const b3 = b.hi >>> 16;

    const t0 = a0 * b0;
    const c0 = t0 & 0xffff;
    let carry = Math.floor(t0 / 65536);

    const t1 = carry + a0 * b1 + a1 * b0;
    const c1 = t1 & 0xffff;
    carry = Math.floor(t1 / 65536);

    const t2 = carry + a0 * b2 + a1 * b1 + a2 * b0;
    const c2 = t2 & 0xffff;
    carry = Math.floor(t2 / 65536);

    const t3 = carry + a0 * b3 + a1 * b2 + a2 * b1 + a3 * b0;
    const c3 = t3 & 0xffff;

    const lo = ((c1 << 16) | c0) >>> 0;
    const hi = ((c3 << 16) | c2) >>> 0;
    return new BitMask64(lo, hi);
  }
}

const RNG_ZERO_SEED_FALLBACK = BitMask64.fromHex('9e3779b97f4a7c15');
const RNG_MULTIPLIER = BitMask64.fromHex('2545f4914f6cdd1d');

/**
 * Deterministic xorshift64* PRNG matching Dart core bit-for-bit.
 */
export class DeterministicRng {
  private state: BitMask64;

  constructor(seed: BitMask64) {
    this.state = seed.isZero ? RNG_ZERO_SEED_FALLBACK : seed;
  }

  public nextU64(): BitMask64 {
    let s = this.state;
    s = s.bitXor(s.shiftRightUnsigned(12));
    s = s.bitXor(s.shiftLeft(25));
    s = s.bitXor(s.shiftRightUnsigned(27));
    this.state = s;
    return BitMask64.mul64(s, RNG_MULTIPLIER);
  }

  /** Exact unsigned u64 % maxExclusive via 4x16-bit Horner limbs. */
  public nextInt(maxExclusive: number): number {
    if (maxExclusive <= 0 || !Number.isInteger(maxExclusive)) {
      throw new RangeError(`maxExclusive must be a positive integer, got ${maxExclusive}`);
    }
    const v = this.nextU64();
    let rem = 0;
    rem = (rem * 65536 + (v.hi >>> 16)) % maxExclusive;
    rem = (rem * 65536 + (v.hi & 0xffff)) % maxExclusive;
    rem = (rem * 65536 + (v.lo >>> 16)) % maxExclusive;
    rem = (rem * 65536 + (v.lo & 0xffff)) % maxExclusive;
    return rem;
  }
}

export interface CellOffset {
  readonly x: number;
  readonly y: number;
}

export interface PieceVariant {
  readonly variantIndex: number;
  readonly cells: readonly CellOffset[];
  readonly width: number;
  readonly height: number;
  readonly originMask: BitMask64;
}

export interface PieceDefinition {
  readonly catalogIndex: number;
  readonly id: string;
  readonly cellCount: number;
  readonly weightA: number;
  readonly weightB: number;
  readonly weightC: number;
  readonly variants: readonly PieceVariant[];
}

interface RawPieceSpec {
  id: string;
  cells: readonly (readonly [number, number])[];
  weightA: number;
  weightB: number;
  weightC: number;
}

const RAW_PIECE_SPECS: readonly RawPieceSpec[] = [
  { id: 'I1', cells: [[0, 0]], weightA: 40, weightB: 20, weightC: 10 },
  { id: 'I2', cells: [[0, 0], [1, 0]], weightA: 110, weightB: 70, weightC: 50 },
  { id: 'I3', cells: [[0, 0], [1, 0], [2, 0]], weightA: 100, weightB: 90, weightC: 70 },
  { id: 'I4', cells: [[0, 0], [1, 0], [2, 0], [3, 0]], weightA: 55, weightB: 70, weightC: 80 },
  { id: 'I5', cells: [[0, 0], [1, 0], [2, 0], [3, 0], [4, 0]], weightA: 30, weightB: 40, weightC: 60 },
  { id: 'O2', cells: [[0, 0], [1, 0], [0, 1], [1, 1]], weightA: 100, weightB: 80, weightC: 50 },
  {
    id: 'O3',
    cells: [
      [0, 0], [1, 0], [2, 0],
      [0, 1], [1, 1], [2, 1],
      [0, 2], [1, 2], [2, 2],
    ],
    weightA: 5,
    weightB: 10,
    weightC: 30,
  },
  { id: 'L3', cells: [[0, 0], [0, 1], [1, 1]], weightA: 110, weightB: 80, weightC: 50 },
  { id: 'L4', cells: [[0, 0], [0, 1], [0, 2], [1, 2]], weightA: 45, weightB: 55, weightC: 55 },
  { id: 'J4', cells: [[1, 0], [1, 1], [1, 2], [0, 2]], weightA: 45, weightB: 55, weightC: 55 },
  { id: 'T4', cells: [[0, 0], [1, 0], [2, 0], [1, 1]], weightA: 45, weightB: 50, weightC: 50 },
  { id: 'S4', cells: [[1, 0], [2, 0], [0, 1], [1, 1]], weightA: 35, weightB: 40, weightC: 40 },
  { id: 'Z4', cells: [[0, 0], [1, 0], [1, 1], [2, 1]], weightA: 35, weightB: 40, weightC: 40 },
  {
    id: 'R23',
    cells: [
      [0, 0], [1, 0], [2, 0],
      [0, 1], [1, 1], [2, 1],
    ],
    weightA: 60,
    weightB: 60,
    weightC: 80,
  },
  { id: 'P5', cells: [[1, 0], [0, 1], [1, 1], [2, 1], [1, 2]], weightA: 10, weightB: 40, weightC: 60 },
  { id: 'C5', cells: [[0, 0], [0, 1], [0, 2], [1, 2], [2, 2]], weightA: 20, weightB: 45, weightC: 70 },
  { id: 'U5', cells: [[0, 0], [2, 0], [0, 1], [1, 1], [2, 1]], weightA: 15, weightB: 35, weightC: 55 },
  { id: 'V5', cells: [[0, 0], [1, 0], [0, 1], [1, 1], [0, 2]], weightA: 25, weightB: 45, weightC: 60 },
  { id: 'W5', cells: [[0, 0], [0, 1], [1, 1], [1, 2], [2, 2]], weightA: 10, weightB: 30, weightC: 50 },
  { id: 'L5', cells: [[0, 0], [0, 1], [0, 2], [0, 3], [1, 3]], weightA: 20, weightB: 50, weightC: 70 },
  { id: 'T5', cells: [[0, 0], [1, 0], [2, 0], [1, 1], [1, 2]], weightA: 15, weightB: 35, weightC: 55 },
];

function normalizeCells(cells: readonly CellOffset[]): CellOffset[] {
  let minX = Infinity;
  let minY = Infinity;
  for (const c of cells) {
    if (c.x < minX) minX = c.x;
    if (c.y < minY) minY = c.y;
  }
  const normalized = cells.map((c) => ({ x: c.x - minX, y: c.y - minY }));
  normalized.sort((a, b) => (a.y !== b.y ? a.y - b.y : a.x - b.x));
  return normalized;
}

function rotate90CW(cells: readonly CellOffset[]): CellOffset[] {
  let maxY = 0;
  for (const c of cells) {
    if (c.y > maxY) maxY = c.y;
  }
  return normalizeCells(cells.map((c) => ({ x: maxY - c.y, y: c.x })));
}

function buildVariants(rawCells: readonly (readonly [number, number])[]): PieceVariant[] {
  const seenKeys = new Set<string>();
  const variants: PieceVariant[] = [];
  let current = normalizeCells(rawCells.map(([x, y]) => ({ x, y })));

  for (let rot = 0; rot < 4; rot++) {
    const key = current.map((c) => `${c.x},${c.y}`).join(';');
    if (!seenKeys.has(key)) {
      seenKeys.add(key);
      let maxX = 0;
      let maxY = 0;
      let mask = BitMask64.ZERO;
      for (const c of current) {
        if (c.x > maxX) maxX = c.x;
        if (c.y > maxY) maxY = c.y;
        mask = mask.bitOr(BitMask64.fromXY(c.x, c.y));
      }
      variants.push({
        variantIndex: variants.length,
        cells: current,
        width: maxX + 1,
        height: maxY + 1,
        originMask: mask,
      });
    }
    current = rotate90CW(current);
  }
  return variants;
}

export class PieceCatalog {
  public static readonly pieces: readonly PieceDefinition[] = RAW_PIECE_SPECS.map((spec, idx) => ({
    catalogIndex: idx,
    id: spec.id,
    cellCount: spec.cells.length,
    weightA: spec.weightA,
    weightB: spec.weightB,
    weightC: spec.weightC,
    variants: buildVariants(spec.cells),
  }));

  private static readonly byIdMap: ReadonlyMap<string, PieceDefinition> = new Map(
    PieceCatalog.pieces.map((p) => [p.id, p]),
  );

  public static readonly sortedBySmallest: readonly PieceDefinition[] = [...PieceCatalog.pieces].sort(
    (a, b) => (a.cellCount !== b.cellCount ? a.cellCount - b.cellCount : a.catalogIndex - b.catalogIndex),
  );

  public static byId(id: string): PieceDefinition | undefined {
    return PieceCatalog.byIdMap.get(id);
  }
}

export interface ClearResult {
  readonly cellCount: number;
  readonly lineCount: number;
  readonly clearMask: BitMask64;
  readonly clearedRows: readonly number[];
  readonly clearedCols: readonly number[];
  readonly boardEmptyAfter: boolean;
}

const ROW_MASKS: readonly BitMask64[] = Array.from({ length: BOARD_SIZE }, (_, y) => BitMask64.rowMask(y));
const COL_MASKS: readonly BitMask64[] = Array.from({ length: BOARD_SIZE }, (_, x) => BitMask64.colMask(x));

export class BoardModel {
  private occupied: BitMask64 = BitMask64.ZERO;
  private readonly colors: Uint8Array = new Uint8Array(BOARD_SIZE * BOARD_SIZE);

  public get occupiedMask(): BitMask64 {
    return this.occupied;
  }

  public get isEmpty(): boolean {
    return this.occupied.isZero;
  }

  public shiftedVariantMask(variant: PieceVariant, x: number, y: number): BitMask64 {
    return variant.originMask.shiftLeft(y * BOARD_SIZE + x);
  }

  public canPlaceVariantAt(variant: PieceVariant, x: number, y: number): boolean {
    if (
      !Number.isInteger(x) ||
      !Number.isInteger(y) ||
      x < 0 ||
      y < 0 ||
      x + variant.width > BOARD_SIZE ||
      y + variant.height > BOARD_SIZE
    ) {
      return false;
    }
    const shifted = this.shiftedVariantMask(variant, x, y);
    return this.occupied.bitAnd(shifted).isZero;
  }

  public place(variant: PieceVariant, x: number, y: number, colorId: number): void {
    if (!this.canPlaceVariantAt(variant, x, y)) {
      throw new Error(`Illegal placement at (${x}, ${y})`);
    }
    const shifted = this.shiftedVariantMask(variant, x, y);
    this.occupied = this.occupied.bitOr(shifted);
    for (const c of variant.cells) {
      this.colors[(y + c.y) * BOARD_SIZE + (x + c.x)] = colorId;
    }
  }

  public clearFullLines(): ClearResult {
    const clearedRows: number[] = [];
    const clearedCols: number[] = [];
    let clearMask = BitMask64.ZERO;

    for (let y = 0; y < BOARD_SIZE; y++) {
      const rm = ROW_MASKS[y];
      if (this.occupied.bitAnd(rm).equals(rm)) {
        clearedRows.push(y);
        clearMask = clearMask.bitOr(rm);
      }
    }
    for (let x = 0; x < BOARD_SIZE; x++) {
      const cm = COL_MASKS[x];
      if (this.occupied.bitAnd(cm).equals(cm)) {
        clearedCols.push(x);
        clearMask = clearMask.bitOr(cm);
      }
    }

    const lineCount = clearedRows.length + clearedCols.length;
    if (lineCount === 0) {
      return {
        cellCount: 0,
        lineCount: 0,
        clearMask: BitMask64.ZERO,
        clearedRows,
        clearedCols,
        boardEmptyAfter: this.occupied.isZero,
      };
    }

    const cellCount = clearMask.popCount;
    this.occupied = this.occupied.bitAnd(clearMask.bitNot());
    for (let y = 0; y < BOARD_SIZE; y++) {
      for (let x = 0; x < BOARD_SIZE; x++) {
        if (clearMask.getBit(x, y)) {
          this.colors[y * BOARD_SIZE + x] = 0;
        }
      }
    }

    return {
      cellCount,
      lineCount,
      clearMask,
      clearedRows,
      clearedCols,
      boardEmptyAfter: this.occupied.isZero,
    };
  }

  public findMostFilledRows(count: number): number[] {
    const rowStats = Array.from({ length: BOARD_SIZE }, (_, y) => ({
      y,
      filled: this.occupied.bitAnd(ROW_MASKS[y]).popCount,
    }));
    rowStats.sort((a, b) => (b.filled !== a.filled ? b.filled - a.filled : b.y - a.y));
    return rowStats.slice(0, count).map((r) => r.y);
  }

  public clearRows(rows: readonly number[]): void {
    let mask = BitMask64.ZERO;
    for (const y of rows) {
      if (y >= 0 && y < BOARD_SIZE) {
        mask = mask.bitOr(ROW_MASKS[y]);
        for (let x = 0; x < BOARD_SIZE; x++) {
          this.colors[y * BOARD_SIZE + x] = 0;
        }
      }
    }
    this.occupied = this.occupied.bitAnd(mask.bitNot());
  }

  public anyPlacementForVariant(variant: PieceVariant): boolean {
    const maxX = BOARD_SIZE - variant.width;
    const maxY = BOARD_SIZE - variant.height;
    for (let y = 0; y <= maxY; y++) {
      for (let x = 0; x <= maxX; x++) {
        if (this.occupied.bitAnd(this.shiftedVariantMask(variant, x, y)).isZero) {
          return true;
        }
      }
    }
    return false;
  }
}

export interface TraySlot {
  readonly piece: PieceDefinition;
  readonly variantIndex: number;
  readonly colorId: number;
}

export interface GeneratedTray {
  readonly slots: (TraySlot | null)[];
  readonly appliedSoftPity: boolean;
}

export function computePieceWeightScaled(
  piece: PieceDefinition,
  score: number,
  applySoftPity: boolean,
): number {
  let w: number;
  if (score <= 0) {
    w = piece.weightA * 1000;
  } else if (score < TIER_A_TO_B_SCORE) {
    w =
      piece.weightA * 1000 +
      Math.trunc(((piece.weightB - piece.weightA) * 1000 * score) / TIER_A_TO_B_SCORE);
  } else if (score < TIER_B_TO_C_SCORE) {
    w =
      piece.weightB * 1000 +
      Math.trunc(
        ((piece.weightC - piece.weightB) * 1000 * (score - TIER_A_TO_B_SCORE)) /
          (TIER_B_TO_C_SCORE - TIER_A_TO_B_SCORE),
      );
  } else {
    w = piece.weightC * 1000;
  }

  if (applySoftPity && SOFT_PITY_PIECE_IDS.has(piece.id)) {
    w = Math.trunc((w * SOFT_PITY_BOOST_NUMERATOR) / SOFT_PITY_BOOST_DENOMINATOR);
  }
  return w;
}

export class PieceGenerator {
  private static drawWeightedSlot(
    weights: readonly number[],
    totalWeight: number,
    rng: DeterministicRng,
  ): TraySlot {
    const r = rng.nextInt(totalWeight);
    let acc = 0;
    let chosen = PieceCatalog.pieces[PieceCatalog.pieces.length - 1];
    for (let i = 0; i < PieceCatalog.pieces.length; i++) {
      acc += weights[i];
      if (r < acc) {
        chosen = PieceCatalog.pieces[i];
        break;
      }
    }
    const variantIndex = rng.nextInt(chosen.variants.length);
    const colorId = 1 + rng.nextInt(COLOR_COUNT);
    return { piece: chosen, variantIndex, colorId };
  }

  public static generateTray(
    board: BoardModel,
    rng: DeterministicRng,
    score: number,
    mode: GameMode,
    noClearStreak: number,
    consecutivePityCount: number,
  ): GeneratedTray {
    const applySoftPity =
      mode === 'classic' &&
      noClearStreak >= SOFT_PITY_TRIGGER_PLACEMENTS &&
      consecutivePityCount < SOFT_PITY_MAX_CONSECUTIVE;

    const weights = PieceCatalog.pieces.map((p) =>
      computePieceWeightScaled(p, score, applySoftPity),
    );
    const totalWeight = weights.reduce((a, b) => a + b, 0);

    for (let attempt = 0; attempt < MAX_GENERATOR_ATTEMPTS; attempt++) {
      const s0 = PieceGenerator.drawWeightedSlot(weights, totalWeight, rng);
      const s1 = PieceGenerator.drawWeightedSlot(weights, totalWeight, rng);
      const s2 = PieceGenerator.drawWeightedSlot(weights, totalWeight, rng);

      if (s0.piece.id === s1.piece.id && s1.piece.id === s2.piece.id) {
        continue;
      }

      const anyPlaceable =
        board.anyPlacementForVariant(s0.piece.variants[s0.variantIndex]) ||
        board.anyPlacementForVariant(s1.piece.variants[s1.variantIndex]) ||
        board.anyPlacementForVariant(s2.piece.variants[s2.variantIndex]);

      if (anyPlaceable) {
        return { slots: [s0, s1, s2], appliedSoftPity: applySoftPity };
      }
    }

    // Fallback: smallest-placeable piece in slot 0, slots 1 & 2 drawn normally.
    let fallbackSlot0: TraySlot | null = null;
    outer: for (const piece of PieceCatalog.sortedBySmallest) {
      for (const variant of piece.variants) {
        if (board.anyPlacementForVariant(variant)) {
          const colorId = 1 + rng.nextInt(COLOR_COUNT);
          fallbackSlot0 = { piece, variantIndex: variant.variantIndex, colorId };
          break outer;
        }
      }
    }

    if (!fallbackSlot0) {
      // Board completely full (0 empty cells): still draw 3 deterministic slots.
      const s0 = PieceGenerator.drawWeightedSlot(weights, totalWeight, rng);
      const s1 = PieceGenerator.drawWeightedSlot(weights, totalWeight, rng);
      const s2 = PieceGenerator.drawWeightedSlot(weights, totalWeight, rng);
      return { slots: [s0, s1, s2], appliedSoftPity: applySoftPity };
    }

    const s1 = PieceGenerator.drawWeightedSlot(weights, totalWeight, rng);
    const s2 = PieceGenerator.drawWeightedSlot(weights, totalWeight, rng);
    return { slots: [fallbackSlot0, s1, s2], appliedSoftPity: applySoftPity };
  }
}

export interface ScoreResult {
  readonly gain: number;
  readonly newScore: number;
  readonly newStreak: number;
  readonly combo: number;
  readonly isPerfectClear: boolean;
}

export class ScoreCalculator {
  public static compute(params: {
    cellsCleared: number;
    linesCleared: number;
    previousScore: number;
    previousStreak: number;
    boardEmptyAfter: boolean;
  }): ScoreResult {
    const { cellsCleared, linesCleared, previousScore, previousStreak, boardEmptyAfter } = params;
    if (linesCleared <= 0) {
      return {
        gain: 0,
        newScore: previousScore,
        newStreak: 0,
        combo: 0,
        isPerfectClear: false,
      };
    }

    const newStreak = previousStreak + 1;
    const combo = linesCleared;
    const comboTenths = 10 + COMBO_STEP_TENTHS * (linesCleared - 1);
    const streakTenths = Math.min(10 + STREAK_STEP_TENTHS * (newStreak - 1), STREAK_MAX_TENTHS);
    const base = BASE_POINTS_PER_CELL * cellsCleared;
    const numerator = base * comboTenths * streakTenths;
    const scaled = Math.trunc((numerator + 50) / 100);
    const perfectBonus = boardEmptyAfter ? PERFECT_CLEAR_BONUS : 0;
    const gain = scaled + perfectBonus;
    const newScore = Math.min(previousScore + gain, LIMITS.maxSafeScore);

    return {
      gain,
      newScore,
      newStreak,
      combo,
      isPerfectClear: boardEmptyAfter,
    };
  }
}

/**
 * Computes the strict mathematical upper bound on score achievable in `placementCount` placements.
 * Largest simultaneous clear from any catalog piece (I5: 5 rows + 1 col = 6 lines, 43 unique cells)
 * with progressive streak cap and perfect clear bonus.
 */
export function theoreticalMaxScore(placementCount: number): number {
  if (placementCount <= 0 || !Number.isInteger(placementCount)) {
    return 0;
  }
  const maxBase = BASE_POINTS_PER_CELL * 43; // 430
  const maxComboTenths = 10 + COMBO_STEP_TENTHS * (6 - 1); // 35 (3.5x)
  let total = 0;
  for (let i = 0; i < placementCount; i++) {
    const streakTenths = Math.min(10 + STREAK_STEP_TENTHS * i, STREAK_MAX_TENTHS);
    const stepMax = Math.trunc((maxBase * maxComboTenths * streakTenths + 50) / 100) + PERFECT_CLEAR_BONUS;
    total = Math.min(total + stepMax, LIMITS.maxSafeScore);
  }
  return total;
}

export function computeDailySeed(dateYyyyMmDd: string, salt = DAILY_SALT): BitMask64 {
  const digest = createHash('sha256').update(`${salt}${dateYyyyMmDd}`, 'utf8').digest();
  const hi = digest.readUInt32BE(0) >>> 0;
  const lo = digest.readUInt32BE(4) >>> 0;
  return new BitMask64(lo, hi);
}

export function computeReplayHash(payload: {
  seedHex: string;
  mode: GameMode;
  placements: readonly ReplayPlacement[];
  rescueAfterPlacementIndices: readonly number[];
}): string {
  const seedNormalized = BitMask64.fromHex(payload.seedHex).toHex();
  const placementsStr = payload.placements
    .map((p) => `${p.trayIndex}:${p.pieceId}:${p.variantIndex}:${p.x}:${p.y}`)
    .join(',');
  const rescuesStr = payload.rescueAfterPlacementIndices.join(',');
  const canonical = `${seedNormalized}|${payload.mode}|${placementsStr}|${rescuesStr}`;
  return createHash('sha256').update(canonical, 'utf8').digest('hex');
}

export interface ReplayValidationResult {
  readonly valid: boolean;
  readonly reason: string;
  readonly computedScore: number;
  readonly computedLines: number;
  readonly computedRescues: number;
  readonly replayHash: string;
}

function anyRemainingTrayPlaceable(board: BoardModel, tray: readonly (TraySlot | null)[]): boolean {
  for (const slot of tray) {
    if (slot !== null && board.anyPlacementForVariant(slot.piece.variants[slot.variantIndex])) {
      return true;
    }
  }
  return false;
}

/**
 * Re-executes a complete run deterministically from `seedHex`, `mode`, `placements`, and
 * `rescueAfterPlacementIndices` to detect forged scores or illegal moves.
 */
export function validateReplay(payload: ReplayPayload): ReplayValidationResult {
  let seed: BitMask64;
  try {
    seed = BitMask64.fromHex(payload.seedHex);
  } catch {
    return {
      valid: false,
      reason: 'invalid_seed',
      computedScore: 0,
      computedLines: 0,
      computedRescues: 0,
      replayHash: '',
    };
  }

  const replayHash = computeReplayHash(payload);

  if (!Array.isArray(payload.placements) || !Array.isArray(payload.rescueAfterPlacementIndices)) {
    return {
      valid: false,
      reason: 'malformed_payload',
      computedScore: 0,
      computedLines: 0,
      computedRescues: 0,
      replayHash,
    };
  }

  if (payload.rescueAfterPlacementIndices.length > MAX_RESCUES_PER_RUN) {
    return {
      valid: false,
      reason: 'too_many_rescues',
      computedScore: 0,
      computedLines: 0,
      computedRescues: 0,
      replayHash,
    };
  }

  const rescueSet = new Set<number>();
  for (const idx of payload.rescueAfterPlacementIndices) {
    if (!Number.isInteger(idx) || idx < 0 || idx >= payload.placements.length) {
      return {
        valid: false,
        reason: 'invalid_rescue_index',
        computedScore: 0,
        computedLines: 0,
        computedRescues: 0,
        replayHash,
      };
    }
    if (rescueSet.has(idx)) {
      return {
        valid: false,
        reason: 'duplicate_rescue_index',
        computedScore: 0,
        computedLines: 0,
        computedRescues: 0,
        replayHash,
      };
    }
    rescueSet.add(idx);
  }

  const board = new BoardModel();
  const rng = new DeterministicRng(seed);
  let score = 0;
  let totalLines = 0;
  let streak = 0;
  let noClearStreak = 0;
  let consecutivePityCount = 0;
  let rescuesUsed = 0;

  let generated = PieceGenerator.generateTray(
    board,
    rng,
    score,
    payload.mode,
    noClearStreak,
    consecutivePityCount,
  );
  if (generated.appliedSoftPity) {
    consecutivePityCount += 1;
  }
  let tray = generated.slots;

  for (let i = 0; i < payload.placements.length; i++) {
    const move = payload.placements[i];

    if (
      !Number.isInteger(move.trayIndex) ||
      move.trayIndex < 0 ||
      move.trayIndex >= TRAY_SIZE
    ) {
      return {
        valid: false,
        reason: `invalid_tray_index_at_${i}`,
        computedScore: score,
        computedLines: totalLines,
        computedRescues: rescuesUsed,
        replayHash,
      };
    }

    const slot = tray[move.trayIndex];
    if (!slot) {
      return {
        valid: false,
        reason: `empty_tray_slot_at_${i}`,
        computedScore: score,
        computedLines: totalLines,
        computedRescues: rescuesUsed,
        replayHash,
      };
    }

    if (slot.piece.id !== move.pieceId || slot.variantIndex !== move.variantIndex) {
      return {
        valid: false,
        reason: `dealt_piece_mismatch_at_${i}`,
        computedScore: score,
        computedLines: totalLines,
        computedRescues: rescuesUsed,
        replayHash,
      };
    }

    const variant = slot.piece.variants[slot.variantIndex];
    if (!board.canPlaceVariantAt(variant, move.x, move.y)) {
      return {
        valid: false,
        reason: `illegal_placement_at_${i}`,
        computedScore: score,
        computedLines: totalLines,
        computedRescues: rescuesUsed,
        replayHash,
      };
    }

    board.place(variant, move.x, move.y, slot.colorId);
    tray[move.trayIndex] = null;

    const clear = board.clearFullLines();
    if (clear.lineCount > 0) {
      const scoreRes = ScoreCalculator.compute({
        cellsCleared: clear.cellCount,
        linesCleared: clear.lineCount,
        previousScore: score,
        previousStreak: streak,
        boardEmptyAfter: clear.boardEmptyAfter,
      });
      score = scoreRes.newScore;
      streak = scoreRes.newStreak;
      totalLines += clear.lineCount;
      noClearStreak = 0;
      consecutivePityCount = 0;
    } else {
      streak = 0;
      noClearStreak += 1;
    }

    // Refill tray when all 3 slots have been placed.
    const trayEmpty = tray.every((s) => s === null);
    if (trayEmpty) {
      generated = PieceGenerator.generateTray(
        board,
        rng,
        score,
        payload.mode,
        noClearStreak,
        consecutivePityCount,
      );
      if (generated.appliedSoftPity) {
        consecutivePityCount += 1;
      }
      tray = generated.slots;
    }

    // Check rescue trigger immediately after placement i (0-based index).
    if (rescueSet.has(i)) {
      if (score < MIN_SCORE_FOR_RESCUE) {
        return {
          valid: false,
          reason: `rescue_score_too_low_at_${i}`,
          computedScore: score,
          computedLines: totalLines,
          computedRescues: rescuesUsed,
          replayHash,
        };
      }
      if (rescuesUsed >= MAX_RESCUES_PER_RUN) {
        return {
          valid: false,
          reason: `rescue_limit_exceeded_at_${i}`,
          computedScore: score,
          computedLines: totalLines,
          computedRescues: rescuesUsed,
          replayHash,
        };
      }
      if (anyRemainingTrayPlaceable(board, tray)) {
        return {
          valid: false,
          reason: `rescue_when_moves_available_at_${i}`,
          computedScore: score,
          computedLines: totalLines,
          computedRescues: rescuesUsed,
          replayHash,
        };
      }

      const rowsToClear = board.findMostFilledRows(RESCUE_ROWS_TO_CLEAR);
      board.clearRows(rowsToClear);
      rescuesUsed += 1;
      noClearStreak = 0;
      consecutivePityCount = 0;

      generated = PieceGenerator.generateTray(
        board,
        rng,
        score,
        payload.mode,
        noClearStreak,
        consecutivePityCount,
      );
      if (generated.appliedSoftPity) {
        consecutivePityCount += 1;
      }
      tray = generated.slots;
    }
  }

  if (score !== payload.score) {
    return {
      valid: false,
      reason: `score_mismatch:expected_${score}_got_${payload.score}`,
      computedScore: score,
      computedLines: totalLines,
      computedRescues: rescuesUsed,
      replayHash,
    };
  }

  if (totalLines !== payload.lines) {
    return {
      valid: false,
      reason: `lines_mismatch:expected_${totalLines}_got_${payload.lines}`,
      computedScore: score,
      computedLines: totalLines,
      computedRescues: rescuesUsed,
      replayHash,
    };
  }

  if (rescuesUsed !== payload.rescues) {
    return {
      valid: false,
      reason: `rescues_mismatch:expected_${rescuesUsed}_got_${payload.rescues}`,
      computedScore: score,
      computedLines: totalLines,
      computedRescues: rescuesUsed,
      replayHash,
    };
  }

  return {
    valid: true,
    reason: 'ok',
    computedScore: score,
    computedLines: totalLines,
    computedRescues: rescuesUsed,
    replayHash,
  };
}
