import 'bitmask64.dart';
import 'board.dart';
import 'piece_generator.dart';
import 'rng.dart';
import 'scoring.dart';
import 'tuning.dart';

/// Playable game modes (`docs/01` §4).
enum GameMode {
  classic('classic'),
  dailyScored('daily_scored'),
  dailyPractice('daily_practice'),
  ftue('ftue');

  final String wireName;
  const GameMode(this.wireName);

  bool get allowsSoftPity => this == GameMode.classic;
  bool get isDaily =>
      this == GameMode.dailyScored || this == GameMode.dailyPractice;

  static GameMode fromWireName(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final m in values) {
      if (m.wireName == normalized) return m;
    }
    throw ArgumentError.value(raw, 'raw', 'Unknown GameMode wireName');
  }
}

/// Run state machine phases (`docs/01` §3.2).
enum RunPhase {
  idle,
  awaitingPlacement,
  placing,
  resolving,
  gameOver,
  rescueOffer,
  result,
}

/// Immutable record of a single legal piece placement for replay verification.
final class PlacementRecord {
  final int trayIndex;
  final String pieceId;
  final int variantIndex;
  final int x;
  final int y;

  const PlacementRecord({
    required this.trayIndex,
    required this.pieceId,
    required this.variantIndex,
    required this.x,
    required this.y,
  });

  Map<String, dynamic> toJson() => {
        'trayIndex': trayIndex,
        'pieceId': pieceId,
        'variantIndex': variantIndex,
        'x': x,
        'y': y,
      };

  factory PlacementRecord.fromJson(Map<String, dynamic> json) {
    return PlacementRecord(
      trayIndex: (json['trayIndex'] as num).toInt(),
      pieceId: json['pieceId'] as String,
      variantIndex: (json['variantIndex'] as num).toInt(),
      x: (json['x'] as num).toInt(),
      y: (json['y'] as num).toInt(),
    );
  }
}

/// Complete deterministic replay payload for local & backend verification.
final class ReplayLog {
  final String seedHex;
  final GameMode mode;
  final List<PlacementRecord> placements;

  /// 0-based placement indices right after which rescue was applied.
  final List<int> rescueAfterPlacementIndices;
  final int score;
  final int linesCleared;
  final int rescuesUsed;

  const ReplayLog({
    required this.seedHex,
    required this.mode,
    required this.placements,
    required this.rescueAfterPlacementIndices,
    required this.score,
    required this.linesCleared,
    required this.rescuesUsed,
  });

  Map<String, dynamic> toJson() => {
        'seedHex': seedHex,
        'mode': mode.wireName,
        'placements': [for (final p in placements) p.toJson()],
        'rescueAfterPlacementIndices': rescueAfterPlacementIndices,
        'score': score,
        'lines': linesCleared,
        'rescues': rescuesUsed,
      };

  factory ReplayLog.fromJson(Map<String, dynamic> json) {
    final rawPlacements = json['placements'] as List<dynamic>? ?? const [];
    final rawRescues =
        json['rescueAfterPlacementIndices'] as List<dynamic>? ?? const [];
    final linesValue = json['lines'] ?? json['linesCleared'] ?? 0;
    final rescuesValue = json['rescues'] ?? json['rescuesUsed'] ?? 0;
    return ReplayLog(
      seedHex: (json['seedHex'] as String).toLowerCase(),
      mode: GameMode.fromWireName(json['mode'] as String),
      placements: List<PlacementRecord>.unmodifiable([
        for (final item in rawPlacements)
          PlacementRecord.fromJson(Map<String, dynamic>.from(item as Map)),
      ]),
      rescueAfterPlacementIndices: List<int>.unmodifiable([
        for (final item in rawRescues) (item as num).toInt(),
      ]),
      score: (json['score'] as num).toInt(),
      linesCleared: (linesValue as num).toInt(),
      rescuesUsed: (rescuesValue as num).toInt(),
    );
  }
}

/// Outcome of attempting to place a piece from the tray onto the board.
final class PlacementOutcome {
  final bool accepted;
  final String? reason;
  final ClearResult clearResult;
  final ScoreResult? scoreResult;
  final bool trayRefilled;
  final RunPhase newPhase;
  final bool isGameOver;
  final bool rescueAvailable;

  const PlacementOutcome({
    required this.accepted,
    this.reason,
    this.clearResult = ClearResult.none,
    this.scoreResult,
    this.trayRefilled = false,
    required this.newPhase,
    this.isGameOver = false,
    this.rescueAvailable = false,
  });
}

/// Outcome of executing a rescue (`docs/01` §3.6).
final class RescueOutcome {
  final bool accepted;
  final String? reason;
  final List<int> clearedRows;
  final List<int> clearedCellIndices;
  final List<TraySlot> newTray;

  const RescueOutcome({
    required this.accepted,
    this.reason,
    this.clearedRows = const [],
    this.clearedCellIndices = const [],
    this.newTray = const [],
  });
}

/// Authoritative pure-Dart state machine for a single KuboSnap run.
final class RunEngine {
  BoardModel _board = BoardModel();
  List<TraySlot> _tray = const [];
  GameMode _mode = GameMode.classic;
  RunPhase _phase = RunPhase.idle;
  int? _activePlacingTrayIndex;

  int _score = 0;
  int _linesCleared = 0;
  int _combo = 0;
  int _streak = 0;
  int _maxCombo = 0;
  int _maxStreak = 0;
  int _perfectClears = 0;
  int _rescuesUsed = 0;
  int _noClearStreak = 0;
  int _consecutivePityCount = 0;
  int _trayRefillCount = 0;
  int _fallbackCount = 0;

  BitMask64 _seed = DeterministicRng.defaultSeed;
  DeterministicRng _rng = DeterministicRng(DeterministicRng.defaultSeed);
  final List<PlacementRecord> _placements = [];
  final List<int> _rescueAfterPlacementIndices = [];

  BoardModel get board => _board;
  List<TraySlot> get tray => List<TraySlot>.unmodifiable(_tray);
  GameMode get mode => _mode;
  RunPhase get phase => _phase;
  int? get activePlacingTrayIndex => _activePlacingTrayIndex;

  int get score => _score;
  int get linesCleared => _linesCleared;
  int get combo => _combo;
  int get streak => _streak;
  int get maxCombo => _maxCombo;
  int get maxStreak => _maxStreak;
  int get perfectClears => _perfectClears;
  int get placementsCount => _placements.length;
  int get rescuesUsed => _rescuesUsed;
  int get noClearStreak => _noClearStreak;
  int get consecutivePityCount => _consecutivePityCount;
  int get trayRefillCount => _trayRefillCount;
  int get fallbackCount => _fallbackCount;
  BitMask64 get seed => _seed;
  List<PlacementRecord> get placements =>
      List<PlacementRecord>.unmodifiable(_placements);
  List<int> get rescueAfterPlacementIndices =>
      List<int>.unmodifiable(_rescueAfterPlacementIndices);

  /// Whether the run currently satisfies the rescue eligibility gate (`docs/01` §3.6).
  bool get canOfferRescue =>
      _mode != GameMode.ftue &&
      _score >= Tuning.minScoreForRescue &&
      _rescuesUsed < Tuning.maxRescuesPerRun;

  /// Starts (or restarts) a run with [seed] and [mode].
  void startRun({
    required BitMask64 seed,
    GameMode mode = GameMode.classic,
    BoardModel? initialBoard,
    List<TraySlot>? customInitialTray,
  }) {
    _seed = seed.isZero ? DeterministicRng.defaultSeed : seed;
    _rng = DeterministicRng(_seed);
    _mode = mode;
    _board = initialBoard != null ? initialBoard.clone() : BoardModel();
    _score = 0;
    _linesCleared = 0;
    _combo = 0;
    _streak = 0;
    _maxCombo = 0;
    _maxStreak = 0;
    _perfectClears = 0;
    _rescuesUsed = 0;
    _noClearStreak = 0;
    _consecutivePityCount = 0;
    _trayRefillCount = 0;
    _fallbackCount = 0;
    _activePlacingTrayIndex = null;
    _placements.clear();
    _rescueAfterPlacementIndices.clear();

    if (customInitialTray != null) {
      _tray = List<TraySlot>.unmodifiable(customInitialTray);
    } else {
      _refillTray();
    }
    _phase = _anyRemainingTrayPlacementAvailable()
        ? RunPhase.awaitingPlacement
        : RunPhase.result;
  }

  /// Marks a tray piece as picked up (`AWAIT_PLACEMENT -> PLACING`).
  bool beginPlacing(int trayIndex) {
    if (_phase != RunPhase.awaitingPlacement) return false;
    if (trayIndex < 0 || trayIndex >= _tray.length) return false;
    if (_tray[trayIndex].placed) return false;
    _activePlacingTrayIndex = trayIndex;
    _phase = RunPhase.placing;
    return true;
  }

  /// Cancels an active drag/placement and returns the block to the tray (`PLACING -> AWAIT_PLACEMENT`).
  void cancelPlacing() {
    if (_phase == RunPhase.placing) {
      _activePlacingTrayIndex = null;
      _phase = RunPhase.awaitingPlacement;
    }
  }

  /// Attempts to place tray slot [trayIndex] at board coordinate `(x, y)`.
  PlacementOutcome placePiece(int trayIndex, int x, int y) {
    if (_phase != RunPhase.awaitingPlacement && _phase != RunPhase.placing) {
      return PlacementOutcome(
        accepted: false,
        reason: 'INVALID_PHASE',
        newPhase: _phase,
      );
    }
    if (trayIndex < 0 || trayIndex >= _tray.length) {
      cancelPlacing();
      return PlacementOutcome(
        accepted: false,
        reason: 'INVALID_TRAY_INDEX',
        newPhase: _phase,
      );
    }
    final slot = _tray[trayIndex];
    if (slot.placed) {
      cancelPlacing();
      return PlacementOutcome(
        accepted: false,
        reason: 'SLOT_ALREADY_PLACED',
        newPhase: _phase,
      );
    }
    if (!_board.canPlaceVariantAt(slot.variant, x, y)) {
      cancelPlacing();
      return PlacementOutcome(
        accepted: false,
        reason: 'ILLEGAL_PLACEMENT',
        newPhase: _phase,
      );
    }

    _activePlacingTrayIndex = null;
    _phase = RunPhase.resolving;

    _board.place(slot.variant, x, y, slot.colorId);
    final clearResult = _board.clearFullLines();
    final scoreResult = ScoreCalculator.calculate(
      currentScore: _score,
      previousStreak: _streak,
      cellsCleared: clearResult.cellCount,
      linesCleared: clearResult.lineCount,
      boardEmptyAfter: clearResult.boardEmptyAfter,
    );

    _score = scoreResult.newScore;
    _linesCleared += clearResult.lineCount;
    _combo = scoreResult.combo;
    _streak = scoreResult.newStreak;
    if (_combo > _maxCombo) _maxCombo = _combo;
    if (_streak > _maxStreak) _maxStreak = _streak;
    if (scoreResult.isPerfectClear) _perfectClears++;

    if (clearResult.lineCount > 0) {
      _noClearStreak = 0;
      _consecutivePityCount = 0;
    } else {
      _noClearStreak++;
    }

    _placements.add(
      PlacementRecord(
        trayIndex: trayIndex,
        pieceId: slot.piece.id,
        variantIndex: slot.variantIndex,
        x: x,
        y: y,
      ),
    );

    final updatedTray = List<TraySlot>.from(_tray);
    updatedTray[trayIndex] = slot.copyWith(placed: true);
    _tray = List<TraySlot>.unmodifiable(updatedTray);

    var trayRefilled = false;
    final allPlaced = _tray.every((s) => s.placed);
    if (allPlaced) {
      _refillTray();
      trayRefilled = true;
    }

    final canContinue = _anyRemainingTrayPlacementAvailable();
    if (canContinue) {
      _phase = RunPhase.awaitingPlacement;
      return PlacementOutcome(
        accepted: true,
        clearResult: clearResult,
        scoreResult: scoreResult,
        trayRefilled: trayRefilled,
        newPhase: _phase,
      );
    }

    // No legal moves remain -> transition through gameOver to rescueOffer or result.
    _phase = RunPhase.gameOver;
    final rescueEligible = canOfferRescue;
    _phase = rescueEligible ? RunPhase.rescueOffer : RunPhase.result;
    return PlacementOutcome(
      accepted: true,
      clearResult: clearResult,
      scoreResult: scoreResult,
      trayRefilled: trayRefilled,
      newPhase: _phase,
      isGameOver: true,
      rescueAvailable: rescueEligible,
    );
  }

  /// Applies rescue (`docs/01` §3.6 & `docs/06` §5.4):
  /// clears 2 most-filled rows (ties: bottom-most), resets pity counters,
  /// refills a guaranteed-placeable tray, and does NOT alter score.
  RescueOutcome applyRescue() {
    if (_phase != RunPhase.rescueOffer) {
      return const RescueOutcome(
        accepted: false,
        reason: 'RESCUE_NOT_OFFERED',
      );
    }
    if (!canOfferRescue) {
      return const RescueOutcome(
        accepted: false,
        reason: 'RESCUE_INELIGIBLE',
      );
    }

    final rowsToClear = _board.findMostFilledRows(Tuning.rescueRowsToClear);
    final clearedCells = _board.clearRows(rowsToClear);

    _noClearStreak = 0;
    _consecutivePityCount = 0;
    _refillTray();

    _rescuesUsed++;
    _rescueAfterPlacementIndices.add(_placements.length - 1);
    _phase = _anyRemainingTrayPlacementAvailable()
        ? RunPhase.awaitingPlacement
        : RunPhase.result;

    return RescueOutcome(
      accepted: true,
      clearedRows: rowsToClear,
      clearedCellIndices: clearedCells,
      newTray: _tray,
    );
  }

  /// Declines the rescue offer and transitions straight to [RunPhase.result].
  void declineRescue() {
    if (_phase == RunPhase.rescueOffer || _phase == RunPhase.gameOver) {
      _phase = RunPhase.result;
    }
  }

  /// Voluntarily quits an active run to [RunPhase.result].
  void quitRun() {
    if (_phase != RunPhase.idle) {
      _activePlacingTrayIndex = null;
      _phase = RunPhase.result;
    }
  }

  /// Exports a deterministic [ReplayLog] for validation and leaderboard submission.
  ReplayLog toReplayLog() {
    return ReplayLog(
      seedHex: _seed.toHex(),
      mode: _mode,
      placements: List<PlacementRecord>.unmodifiable(_placements),
      rescueAfterPlacementIndices:
          List<int>.unmodifiable(_rescueAfterPlacementIndices),
      score: _score,
      linesCleared: _linesCleared,
      rescuesUsed: _rescuesUsed,
    );
  }

  bool _anyRemainingTrayPlacementAvailable() {
    for (final slot in _tray) {
      if (!slot.placed && _board.anyPlacementForVariant(slot.variant)) {
        return true;
      }
    }
    return false;
  }

  void _refillTray() {
    final result = PieceGenerator.generateTray(
      board: _board,
      score: _score,
      rng: _rng,
      allowSoftPity: _mode.allowsSoftPity,
      noClearStreak: _noClearStreak,
      consecutivePityCount: _consecutivePityCount,
    );
    if (result.usedSoftPity) {
      _consecutivePityCount++;
    }
    if (result.usedFallback) {
      _fallbackCount++;
    }
    _trayRefillCount++;
    _tray = result.slots;
  }
}
