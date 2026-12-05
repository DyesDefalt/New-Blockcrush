import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/events.dart';
import 'package:flame/game.dart';

import '../core/bitmask64.dart';
import '../core/piece_catalog.dart';
import '../core/piece_generator.dart';
import '../core/run_state.dart';
import '../core/service_ports.dart';
import '../core/tuning.dart';
import 'floating_text_pool.dart';
import 'particle_pool.dart';
import 'theme_palette.dart';

/// Responsive portrait layout geometry for [KuboSnapGame].
final class KuboGameLayout {
  final Vector2 viewportSize;
  final Rect boardRect;
  final double cellSize;
  final Rect trayRect;
  final List<Rect> traySlotRects;
  final double trayCellSize;

  const KuboGameLayout({
    required this.viewportSize,
    required this.boardRect,
    required this.cellSize,
    required this.trayRect,
    required this.traySlotRects,
    required this.trayCellSize,
  });
}

/// Snapped board target computed from the lifted dragged piece position.
final class DragSnapResult {
  final int boardX;
  final int boardY;
  final bool isOverBoard;
  final bool isValid;

  const DragSnapResult({
    required this.boardX,
    required this.boardY,
    required this.isOverBoard,
    required this.isValid,
  });
}

/// Core Flame 2D game canvas for KuboSnap (`docs/01` §6, Phase 3).
///
/// Owns visual rendering, drag-and-drop with `48.0` dp lift offset, pooled
/// particles (hard cap 120), pooled floating popups (16 slots), and juice
/// effects while delegating authoritative rules to [RunEngine].
class KuboSnapGame extends FlameGame with DragCallbacks {
  static const double dragLiftOffsetDp = 48.0;
  static const double draggedPieceScale = 1.08;
  static const double minTouchTargetDp = 48.0;
  static const double maxShakePixels = 4.0;

  static const double pickupDurationSeconds = 0.08;
  static const double snapBounceDurationSeconds = 0.09;
  static const double invalidShakeDurationSeconds = 0.14;
  static const double clearFlashDurationSeconds = 0.18;
  static const double multiClearPulseDurationSeconds = 0.22;
  static const double comboSlowMoDurationSeconds = 0.06;
  static const double comboSlowMoTimeScale = 0.35;
  static const double perfectGlowDurationSeconds = 0.32;
  static const double gameOverDesatDurationSeconds = 0.30;

  static const double _boardPulsePeakScale = 1.02;

  final RunEngine runEngine;
  final AudioPort audio;
  final HapticPort haptics;

  final VoidCallback? onStateChanged;
  final void Function(PlacementOutcome outcome)? onPlacementOutcome;
  final void Function(bool isDragging, int? traySlotIndex)? onDragChanged;

  KuboThemeId _themeId;
  ColorblindMode _colorblindMode;
  bool _reducedMotion;
  KuboThemePalette _palette;

  KuboGameLayout _layout;

  final ParticlePool _particlePool = ParticlePool();
  final FloatingTextPool _floatingTextPool = FloatingTextPool();
  final BlockCellPainter _blockPainter = BlockCellPainter();

  // Drag state
  int? _draggedSlotIndex;
  int? _activePointerId;
  final Vector2 _pointerPosition = Vector2.zero();
  DragSnapResult? _currentSnap;
  bool _wasInInvalidOverBoard = false;
  bool _cancellingDragEvent = false;
  double _pickupTimer = 0.0;

  // Juice timers & masks (zero blocking input)
  double _snapBounceRemaining = 0.0;
  BitMask64 _snappedMask = BitMask64.zero;

  double _shakeRemaining = 0.0;
  double _invalidTintRemaining = 0.0;

  double _clearFlashRemaining = 0.0;
  BitMask64 _clearFlashMask = BitMask64.zero;
  final Uint8List _clearFlashColors = Uint8List(Tuning.boardCells);

  double _boardPulseRemaining = 0.0;
  double _slowMoRemaining = 0.0;
  double _perfectGlowRemaining = 0.0;

  bool _isGameOverDesaturated = false;
  double _gameOverDesatProgress = 0.0;

  // Pre-allocated paints for 60fps zero-churn rendering
  final Paint _surfacePaint = Paint()..style = PaintingStyle.fill;
  final Paint _borderPaint = Paint()..style = PaintingStyle.stroke;
  final Paint _emptyCellPaint = Paint()..style = PaintingStyle.fill;
  final Paint _gridLinePaint = Paint()..style = PaintingStyle.stroke;
  final Paint _ghostFillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _ghostOutlinePaint = Paint()..style = PaintingStyle.stroke;
  final Paint _flashPaint = Paint()..style = PaintingStyle.fill;
  final Paint _shadowPaint = Paint()..style = PaintingStyle.fill;
  final Paint _desatLayerPaint = Paint();

  KuboSnapGame({
    required this.runEngine,
    required this.audio,
    required this.haptics,
    KuboThemeId initialThemeId = KuboThemeId.classic,
    ColorblindMode initialColorblindMode = ColorblindMode.off,
    this._reducedMotion = false,
    this.onStateChanged,
    this.onPlacementOutcome,
    this.onDragChanged,
  }) : _themeId = initialThemeId,
       _colorblindMode = initialColorblindMode,
       _palette = KuboThemePalette.resolve(
         themeId: initialThemeId,
         colorblindMode: initialColorblindMode,
       ),
       _layout = computeLayoutForSize(Vector2(390, 844));

  // Public getters & testable helpers
  KuboThemeId get themeId => _themeId;
  ColorblindMode get colorblindMode => _colorblindMode;
  bool get reducedMotion => _reducedMotion;
  KuboThemePalette get palette => _palette;

  KuboGameLayout get layout => _layout;
  Rect get boardRect => _layout.boardRect;
  List<Rect> get traySlotRects => _layout.traySlotRects;
  double get cellSize => _layout.cellSize;

  ParticlePool get particlePool => _particlePool;
  FloatingTextPool get floatingTextPool => _floatingTextPool;

  bool get isDragging => _draggedSlotIndex != null;
  int? get draggedSlotIndex => _draggedSlotIndex;
  DragSnapResult? get currentSnap => _currentSnap;

  bool get isClearFlashActive => _clearFlashRemaining > 0.0;
  bool get isSnapBounceActive => _snapBounceRemaining > 0.0;
  bool get isGameOverDesaturated => _isGameOverDesaturated;
  double get gameOverDesatProgress => _gameOverDesatProgress;

  /// Active slow-motion duration remaining (always `0.0` when [reducedMotion] is enabled).
  double get slowMoRemaining => _reducedMotion ? 0.0 : _slowMoRemaining;

  /// Current board pulse scale (`1.0` when idle or [reducedMotion] is enabled, up to `1.02`).
  double get boardPulseScale {
    if (_reducedMotion || _boardPulseRemaining <= 0.0) return 1.0;
    final progress =
        1.0 - (_boardPulseRemaining / multiClearPulseDurationSeconds);
    final wave = math.sin(progress.clamp(0.0, 1.0) * math.pi);
    return 1.0 + (_boardPulsePeakScale - 1.0) * wave;
  }

  /// Active screen shake offset, strictly bounded to `<= 4.0` px and always
  /// [Offset.zero] when [reducedMotion] is true.
  Offset get activeShakeOffset {
    if (_reducedMotion || _shakeRemaining <= 0.0) return Offset.zero;
    final progress = (1.0 - (_shakeRemaining / invalidShakeDurationSeconds))
        .clamp(0.0, 1.0);
    final decay = 1.0 - progress;
    final dx =
        math.cos(progress * 3.0 * 2.0 * math.pi) * maxShakePixels * decay;
    return Offset(dx.clamp(-maxShakePixels, maxShakePixels), 0.0);
  }

  @override
  Color backgroundColor() => _palette.canvasBackground;

  /// Computes responsive portrait layout with an 8x8 centered board and
  /// thumb-friendly 3-slot tray (`>= 48dp` targets).
  KuboGameLayout computeLayout(Vector2 size) => computeLayoutForSize(size);

  /// Pure static layout calculator shared by initialization, resize, and tests.
  static KuboGameLayout computeLayoutForSize(Vector2 size) {
    final width = size.x > 0 ? size.x : 390.0;
    final height = size.y > 0 ? size.y : 844.0;

    final sideMargin = (width * 0.055).clamp(14.0, 32.0);
    final topMargin = (height * 0.025).clamp(10.0, 24.0);
    final bottomMargin = (height * 0.025).clamp(10.0, 24.0);
    final boardTrayGap = (height * 0.03).clamp(12.0, 28.0);
    final trayHeight = (height * 0.22).clamp(104.0, 168.0);

    final availWidth = math.max(120.0, width - sideMargin * 2.0);
    final availHeight = math.max(
      120.0,
      height - topMargin - bottomMargin - boardTrayGap - trayHeight,
    );
    final boardSide = math.min(availWidth, availHeight).clamp(120.0, 520.0);
    final cellSize = boardSide / Tuning.boardSize;

    final totalContentHeight = boardSide + boardTrayGap + trayHeight;
    final usableHeight = height - topMargin - bottomMargin;
    final contentTop =
        topMargin + math.max(0.0, (usableHeight - totalContentHeight) * 0.5);

    final boardLeft = (width - boardSide) * 0.5;
    final boardRect = Rect.fromLTWH(
      boardLeft,
      contentTop,
      boardSide,
      boardSide,
    );

    final slotGap = 10.0;
    final minTrayWidth = minTouchTargetDp * 3.0 + slotGap * 2.0;
    final trayWidth = math
        .max(boardSide, minTrayWidth)
        .clamp(minTrayWidth, math.max(minTrayWidth, width - sideMargin * 2.0))
        .toDouble();
    final trayLeft = (width - trayWidth) * 0.5;
    final trayTop = boardRect.bottom + boardTrayGap;
    final actualTrayHeight = math.max(trayHeight, minTouchTargetDp);
    final trayRect = Rect.fromLTWH(
      trayLeft,
      trayTop,
      trayWidth,
      actualTrayHeight,
    );

    final slotWidth = (trayWidth - slotGap * 2.0) / 3.0;
    final slots = List<Rect>.unmodifiable([
      for (var i = 0; i < Tuning.traySize; i++)
        Rect.fromLTWH(
          trayLeft + i * (slotWidth + slotGap),
          trayTop,
          slotWidth,
          actualTrayHeight,
        ),
    ]);

    final trayCellSize = math
        .min((slotWidth - 16.0) / 5.0, (actualTrayHeight - 16.0) / 5.0)
        .clamp(8.0, cellSize * 0.62);

    return KuboGameLayout(
      viewportSize: Vector2(width, height),
      boardRect: boardRect,
      cellSize: cellSize,
      trayRect: trayRect,
      traySlotRects: slots,
      trayCellSize: trayCellSize,
    );
  }

  /// Lifts the dragged piece center by `48.0` dp above [pointerPosition].
  Vector2 computeLiftedCenter(Vector2 pointerPosition) {
    return Vector2(pointerPosition.x, pointerPosition.y - dragLiftOffsetDp);
  }

  /// Converts a raw [pointerPosition] (after applying the `48.0` dp lift offset)
  /// to a snapped board coordinate and validity preview.
  DragSnapResult computeSnapTarget(
    Vector2 pointerPosition,
    PieceVariant variant,
  ) {
    final liftedCenter = computeLiftedCenter(pointerPosition);
    final cell = _layout.cellSize;
    final topLeftX = liftedCenter.x - (variant.width * cell) * 0.5;
    final topLeftY = liftedCenter.y - (variant.height * cell) * 0.5;

    final boardX = ((topLeftX - _layout.boardRect.left) / cell).round();
    final boardY = ((topLeftY - _layout.boardRect.top) / cell).round();

    final isOverBoard = _layout.boardRect.contains(
      Offset(liftedCenter.x, liftedCenter.y),
    );
    final isValid =
        isOverBoard &&
        runEngine.board.canPlaceVariantAt(variant, boardX, boardY);

    return DragSnapResult(
      boardX: boardX,
      boardY: boardY,
      isOverBoard: isOverBoard,
      isValid: isValid,
    );
  }

  /// Updates visual/accessibility settings without resetting the active run.
  void updateSettings({
    KuboThemeId? themeId,
    ColorblindMode? colorblindMode,
    bool? reducedMotion,
  }) {
    if (themeId != null) _themeId = themeId;
    if (colorblindMode != null) _colorblindMode = colorblindMode;
    if (reducedMotion != null) {
      _reducedMotion = reducedMotion;
      if (_reducedMotion) {
        _shakeRemaining = 0.0;
        _slowMoRemaining = 0.0;
        _boardPulseRemaining = 0.0;
        _particlePool.clear();
      }
    }
    _palette = KuboThemePalette.resolve(
      themeId: _themeId,
      colorblindMode: _colorblindMode,
    );
    onStateChanged?.call();
  }

  /// Cancels any active drag cleanly (e.g. when pausing mid-drag, `docs/01` §3.2).
  void cancelActiveDrag() {
    if (_draggedSlotIndex == null) return;
    _draggedSlotIndex = null;
    _activePointerId = null;
    _currentSnap = null;
    _wasInInvalidOverBoard = false;
    _pickupTimer = 0.0;
    runEngine.cancelPlacing();
    onDragChanged?.call(false, null);
    onStateChanged?.call();
  }

  /// Triggers the non-blocking `NEW BEST!` celebration (`docs/01` §6).
  void triggerNewBestCelebration() {
    _floatingTextPool.spawn(
      text: 'NEW BEST!',
      x: _layout.boardRect.center.dx,
      y: _layout.boardRect.top + _layout.cellSize * 1.4,
      color: _palette.comboGold,
      fontSize: 24.0,
      lifetimeSeconds: 0.42,
      riseSpeed: 38.0,
    );
    if (!_reducedMotion) {
      _particlePool.spawnConfettiBurst(
        centerX: _layout.boardRect.center.dx,
        centerY: _layout.boardRect.top + _layout.cellSize * 1.5,
        colors: [for (final s in _palette.blockSwatches) s.fill],
        count: 28,
        spreadWidth: _layout.boardRect.width * 0.7,
      );
    }
    unawaited(audio.playSfx(SfxId.newBest));
    unawaited(haptics.trigger(HapticPattern.light));
  }

  /// Visual feedback when Rescue clears 2 rows and resumes play.
  void triggerRescueEffect(List<int> clearedRows) {
    _isGameOverDesaturated = false;
    _gameOverDesatProgress = 0.0;

    var mask = BitMask64.zero;
    for (final row in clearedRows) {
      if (row >= 0 && row < Tuning.boardSize) {
        mask = mask.bitOr(BitMask64.rowMask(row));
      }
    }
    if (!mask.isZero) {
      _clearFlashMask = mask;
      _clearFlashRemaining = clearFlashDurationSeconds;
      if (!_reducedMotion) {
        for (final row in clearedRows) {
          if (row < 0 || row >= Tuning.boardSize) continue;
          for (var x = 0; x < Tuning.boardSize; x++) {
            final center = _cellCenter(x, row);
            _particlePool.spawnCellBurst(
              centerX: center.dx,
              centerY: center.dy,
              color: _palette.uiAccent,
              count: 3,
              baseSpeed: 120.0,
            );
          }
        }
      }
    }
    onStateChanged?.call();
  }

  /// Clears transient VFX state (call when starting or restarting a run).
  void resetVisualEffects() {
    cancelActiveDrag();
    _snapBounceRemaining = 0.0;
    _snappedMask = BitMask64.zero;
    _shakeRemaining = 0.0;
    _invalidTintRemaining = 0.0;
    _clearFlashRemaining = 0.0;
    _clearFlashMask = BitMask64.zero;
    _boardPulseRemaining = 0.0;
    _slowMoRemaining = 0.0;
    _perfectGlowRemaining = 0.0;
    _isGameOverDesaturated = false;
    _gameOverDesatProgress = 0.0;
    _particlePool.clear();
    _floatingTextPool.clear();
    onStateChanged?.call();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _layout = computeLayout(size);
  }

  // DragCallbacks integration
  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    startDragAt(event.canvasPosition, pointerId: event.pointerId);
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    super.onDragUpdate(event);
    updateDragAt(event.canvasStartPosition, pointerId: event.pointerId);
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    if (_cancellingDragEvent) return;
    endDrag(pointerId: event.pointerId);
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    _cancellingDragEvent = true;
    try {
      super.onDragCancel(event);
    } finally {
      _cancellingDragEvent = false;
    }
    if (_activePointerId == event.pointerId) {
      cancelActiveDrag();
    }
  }

  /// Starts dragging a tray block if [canvasPosition] hits an unplaced tray slot.
  bool startDragAt(Vector2 canvasPosition, {int pointerId = 0}) {
    if (_draggedSlotIndex != null) return false;
    if (runEngine.phase != RunPhase.awaitingPlacement) return false;

    final slotIndex = _hitTestTraySlot(canvasPosition);
    if (slotIndex == null) return false;
    if (slotIndex >= runEngine.tray.length ||
        runEngine.tray[slotIndex].placed) {
      return false;
    }

    if (!runEngine.beginPlacing(slotIndex)) return false;

    _draggedSlotIndex = slotIndex;
    _activePointerId = pointerId;
    _pointerPosition.setFrom(canvasPosition);
    _pickupTimer = pickupDurationSeconds;
    _wasInInvalidOverBoard = false;
    _currentSnap = computeSnapTarget(
      _pointerPosition,
      runEngine.tray[slotIndex].variant,
    );

    unawaited(audio.playSfx(SfxId.pick));
    unawaited(haptics.trigger(HapticPattern.light));
    onDragChanged?.call(true, slotIndex);
    onStateChanged?.call();
    return true;
  }

  /// Updates active drag position and ghost preview.
  void updateDragAt(Vector2 canvasPosition, {int pointerId = 0}) {
    final slotIndex = _draggedSlotIndex;
    if (slotIndex == null || _activePointerId != pointerId) return;
    if (slotIndex >= runEngine.tray.length) return;

    _pointerPosition.setFrom(canvasPosition);
    final snap = computeSnapTarget(
      _pointerPosition,
      runEngine.tray[slotIndex].variant,
    );
    _currentSnap = snap;

    final nowInvalidOverBoard = snap.isOverBoard && !snap.isValid;
    if (nowInvalidOverBoard && !_wasInInvalidOverBoard) {
      unawaited(audio.playSfx(SfxId.invalid));
    }
    _wasInInvalidOverBoard = nowInvalidOverBoard;
  }

  /// Resolves the drop when the pointer is released.
  PlacementOutcome? endDrag({int pointerId = 0}) {
    final slotIndex = _draggedSlotIndex;
    if (slotIndex == null || _activePointerId != pointerId) return null;

    final snap = _currentSnap;
    final slot = slotIndex < runEngine.tray.length
        ? runEngine.tray[slotIndex]
        : null;

    _draggedSlotIndex = null;
    _activePointerId = null;
    _currentSnap = null;
    _wasInInvalidOverBoard = false;
    _pickupTimer = 0.0;
    onDragChanged?.call(false, null);

    // Released outside board bounds -> cancel cleanly, snap back to tray.
    if (slot == null || snap == null || !snap.isOverBoard) {
      runEngine.cancelPlacing();
      onStateChanged?.call();
      return null;
    }

    // Released inside board bounds on invalid cells -> cancel + shake + error feedback.
    if (!snap.isValid) {
      runEngine.cancelPlacing();
      _triggerInvalidDropFeedback();
      onStateChanged?.call();
      return null;
    }

    // Snapshot pre-clear colors (including newly placed cells) for particles & flash.
    final preClearColors = Uint8List.fromList(runEngine.board.colorsSnapshot);
    var placedMask = BitMask64.zero;
    for (final cell in slot.variant.cells) {
      final bx = snap.boardX + cell.x;
      final by = snap.boardY + cell.y;
      if (bx >= 0 &&
          bx < Tuning.boardSize &&
          by >= 0 &&
          by < Tuning.boardSize) {
        final idx = by * Tuning.boardSize + bx;
        preClearColors[idx] = slot.colorId & 0xFF;
        placedMask = placedMask.bitOr(BitMask64.fromBit(idx));
      }
    }

    final outcome = runEngine.placePiece(slotIndex, snap.boardX, snap.boardY);
    if (!outcome.accepted) {
      _triggerInvalidDropFeedback();
      onStateChanged?.call();
      return outcome;
    }

    _applyPlacementJuice(
      outcome: outcome,
      placedMask: placedMask,
      preClearColors: preClearColors,
    );

    onPlacementOutcome?.call(outcome);
    onStateChanged?.call();
    return outcome;
  }

  void _triggerInvalidDropFeedback() {
    _invalidTintRemaining = invalidShakeDurationSeconds;
    if (!_reducedMotion) {
      _shakeRemaining = invalidShakeDurationSeconds;
    }
    unawaited(audio.playSfx(SfxId.invalid));
    unawaited(haptics.trigger(HapticPattern.error));
  }

  void _applyPlacementJuice({
    required PlacementOutcome outcome,
    required BitMask64 placedMask,
    required Uint8List preClearColors,
  }) {
    // 1. Snap feedback (90ms scale bounce + thock + light haptic)
    _snappedMask = placedMask;
    _snapBounceRemaining = snapBounceDurationSeconds;
    unawaited(audio.playSfx(SfxId.snap));
    unawaited(haptics.trigger(HapticPattern.light));

    final clear = outcome.clearResult;
    final scoreResult = outcome.scoreResult;

    // 2. Line clear feedback
    if (clear.lineCount >= 1) {
      _clearFlashMask = clear.clearMask;
      _clearFlashColors.setAll(0, preClearColors);
      _clearFlashRemaining = clearFlashDurationSeconds;

      // Centroid of cleared cells for floating score/combo popups
      var sumX = 0.0;
      var sumY = 0.0;
      var count = 0;

      for (var i = 0; i < Tuning.boardCells; i++) {
        if (!clear.clearMask.getBitIndex(i)) continue;
        final cx = i % Tuning.boardSize;
        final cy = i ~/ Tuning.boardSize;
        final center = _cellCenter(cx, cy);
        sumX += center.dx;
        sumY += center.dy;
        count++;

        if (!_reducedMotion) {
          final colorId = preClearColors[i] > 0 ? preClearColors[i] : 1;
          final swatch = _palette.swatchForColorId(colorId);
          _particlePool.spawnCellBurst(
            centerX: center.dx,
            centerY: center.dy,
            color: swatch.fill,
            count: clear.lineCount >= 2 ? 5 : 4,
            baseSpeed: clear.lineCount >= 2 ? 175.0 : 135.0,
          );
        }
      }

      final popupX = count > 0 ? sumX / count : _layout.boardRect.center.dx;
      final popupY = count > 0 ? sumY / count : _layout.boardRect.center.dy;

      // Progressive line clear audio & haptic
      if (clear.lineCount == 1) {
        unawaited(audio.playSfx(SfxId.clear1));
      } else if (clear.lineCount == 2) {
        unawaited(audio.playSfx(SfxId.clear2));
      } else if (clear.lineCount == 3) {
        unawaited(audio.playSfx(SfxId.clear3));
      } else {
        unawaited(audio.playSfx(SfxId.clear4));
      }
      unawaited(haptics.trigger(HapticPattern.medium));

      // Subtle board pulse (1.02) on 2+ lines (suppressed when reducedMotion)
      if (clear.lineCount >= 2 && !_reducedMotion) {
        _boardPulseRemaining = multiClearPulseDurationSeconds;
      }

      // Score popup (preserved even in reducedMotion)
      if (scoreResult != null && scoreResult.gain > 0) {
        _floatingTextPool.spawn(
          text: '+${scoreResult.gain}',
          x: popupX,
          y: popupY,
          color: _palette.uiTextPrimary,
          fontSize: 22.0,
          lifetimeSeconds: 0.30,
          riseSpeed: 54.0,
        );
      }

      // Streak popup (streak >= 2)
      if (scoreResult != null && scoreResult.newStreak >= 2) {
        _floatingTextPool.spawn(
          text: 'STREAK ${scoreResult.newStreak}',
          x: _layout.boardRect.center.dx,
          y: popupY + 26.0,
          color: _palette.uiAccent,
          fontSize: 18.0,
          lifetimeSeconds: 0.30,
          riseSpeed: 42.0,
        );
      }

      // Combo >= 3: golden popup + 60ms slow-mo (suppressed in reducedMotion) + heavy impact
      if (scoreResult != null && scoreResult.combo >= 3) {
        _floatingTextPool.spawn(
          text: 'COMBO x${scoreResult.combo}',
          x: _layout.boardRect.center.dx,
          y: popupY - 26.0,
          color: _palette.comboGold,
          fontSize: 26.0,
          lifetimeSeconds: 0.34,
          riseSpeed: 48.0,
        );
        if (!_reducedMotion) {
          _slowMoRemaining = comboSlowMoDurationSeconds;
        }
        unawaited(audio.playSfx(SfxId.comboImpact));
        unawaited(haptics.trigger(HapticPattern.heavy));
      }

      // Perfect clear: PERFECT! + glow + celebratory burst (suppressed in reducedMotion)
      if (scoreResult != null && scoreResult.isPerfectClear) {
        _perfectGlowRemaining = perfectGlowDurationSeconds;
        _floatingTextPool.spawn(
          text: 'PERFECT!',
          x: _layout.boardRect.center.dx,
          y: _layout.boardRect.center.dy - 14.0,
          color: _palette.comboGold,
          fontSize: 30.0,
          lifetimeSeconds: 0.42,
          riseSpeed: 36.0,
        );
        if (!_reducedMotion) {
          _particlePool.spawnConfettiBurst(
            centerX: _layout.boardRect.center.dx,
            centerY: _layout.boardRect.center.dy,
            colors: [for (final s in _palette.blockSwatches) s.fill],
            count: 48,
            spreadWidth: _layout.boardRect.width * 0.85,
          );
        }
        unawaited(audio.playSfx(SfxId.perfectFanfare));
        unawaited(haptics.trigger(HapticPattern.heavy));
      }
    }

    // 3. Music intensity layer (high intensity when streak >= 5)
    unawaited(audio.setMusicIntensity(highIntensity: runEngine.streak >= 5));

    // 4. Game over desaturation & audio
    if (outcome.isGameOver) {
      _isGameOverDesaturated = true;
      _gameOverDesatProgress = 0.0;
      unawaited(audio.playSfx(SfxId.gameOver));
    }
  }

  int? _hitTestTraySlot(Vector2 pos) {
    final point = Offset(pos.x, pos.y);
    for (var i = 0; i < _layout.traySlotRects.length; i++) {
      // Generous touch hitbox (at least 48dp, expanded by 4dp for thumb comfort).
      if (_layout.traySlotRects[i].inflate(4.0).contains(point)) {
        return i;
      }
    }
    return null;
  }

  Offset _cellCenter(int boardX, int boardY) {
    final c = _layout.cellSize;
    return Offset(
      _layout.boardRect.left + (boardX + 0.5) * c,
      _layout.boardRect.top + (boardY + 0.5) * c,
    );
  }

  Rect _cellRect(int boardX, int boardY, {double inset = 1.8}) {
    final c = _layout.cellSize;
    return Rect.fromLTWH(
      _layout.boardRect.left + boardX * c + inset,
      _layout.boardRect.top + boardY * c + inset,
      c - inset * 2.0,
      c - inset * 2.0,
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    final rawDt = dt.clamp(0.0, 0.05);

    // Slow-motion runs in real time while scaling visual VFX updates.
    var effectiveDt = rawDt;
    if (!_reducedMotion && _slowMoRemaining > 0.0) {
      _slowMoRemaining = math.max(0.0, _slowMoRemaining - rawDt);
      effectiveDt = rawDt * comboSlowMoTimeScale;
    } else if (_reducedMotion) {
      _slowMoRemaining = 0.0;
    }

    if (_pickupTimer > 0.0) {
      _pickupTimer = math.max(0.0, _pickupTimer - rawDt);
    }
    if (_snapBounceRemaining > 0.0) {
      _snapBounceRemaining = math.max(0.0, _snapBounceRemaining - effectiveDt);
    }
    if (_shakeRemaining > 0.0) {
      _shakeRemaining = _reducedMotion
          ? 0.0
          : math.max(0.0, _shakeRemaining - rawDt);
    }
    if (_invalidTintRemaining > 0.0) {
      _invalidTintRemaining = math.max(0.0, _invalidTintRemaining - rawDt);
    }
    if (_clearFlashRemaining > 0.0) {
      _clearFlashRemaining = math.max(0.0, _clearFlashRemaining - effectiveDt);
    }
    if (_boardPulseRemaining > 0.0) {
      _boardPulseRemaining = _reducedMotion
          ? 0.0
          : math.max(0.0, _boardPulseRemaining - effectiveDt);
    }
    if (_perfectGlowRemaining > 0.0) {
      _perfectGlowRemaining = math.max(
        0.0,
        _perfectGlowRemaining - effectiveDt,
      );
    }
    if (_isGameOverDesaturated && _gameOverDesatProgress < 1.0) {
      _gameOverDesatProgress =
          (_gameOverDesatProgress + rawDt / gameOverDesatDurationSeconds).clamp(
            0.0,
            1.0,
          );
    }

    _particlePool.update(effectiveDt);
    _floatingTextPool.update(effectiveDt);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final shake = activeShakeOffset;
    final pulse = boardPulseScale;
    final boardCenter = _layout.boardRect.center;

    final applyDesat = _isGameOverDesaturated && _gameOverDesatProgress > 0.01;
    if (applyDesat) {
      final saturation = 1.0 - 0.65 * _gameOverDesatProgress;
      _desatLayerPaint.colorFilter = ColorFilter.matrix(
        _saturationMatrix(saturation),
      );
      canvas.saveLayer(
        Rect.fromLTWH(0, 0, _layout.viewportSize.x, _layout.viewportSize.y),
        _desatLayerPaint,
      );
    }

    // Board + Grid + Blocks + Ghost (with shake & subtle 1.02 pulse)
    canvas.save();
    if (shake != Offset.zero) {
      canvas.translate(shake.dx, shake.dy);
    }
    if (pulse != 1.0) {
      canvas.translate(boardCenter.dx, boardCenter.dy);
      canvas.scale(pulse, pulse);
      canvas.translate(-boardCenter.dx, -boardCenter.dy);
    }

    _renderBoardSurface(canvas);
    _renderBoardBlocks(canvas);
    _renderClearFlash(canvas);
    _renderGhostPreview(canvas);
    _renderBoardFeedbackOverlays(canvas);
    canvas.restore();

    // 3-slot tray
    _renderTray(canvas);

    if (applyDesat) {
      canvas.restore();
    }

    // Dragged piece, particles, and floating popups stay crisp above desaturation
    _renderDraggedPiece(canvas);
    _particlePool.render(canvas);
    _floatingTextPool.render(canvas);
  }

  void _renderBoardSurface(Canvas canvas) {
    final outer = _layout.boardRect.inflate(6.0);
    final outerRRect = RRect.fromRectAndRadius(
      outer,
      const Radius.circular(14),
    );

    _surfacePaint.color = _palette.boardSurface;
    canvas.drawRRect(outerRRect, _surfacePaint);

    _borderPaint
      ..color = _palette.boardBorder
      ..strokeWidth = 2.0;
    canvas.drawRRect(outerRRect, _borderPaint);

    // 8x8 empty cell tiles
    _emptyCellPaint.color = _palette.emptyCell;
    final cellRadius = (_layout.cellSize * 0.14).clamp(2.0, 6.0);
    for (var y = 0; y < Tuning.boardSize; y++) {
      for (var x = 0; x < Tuning.boardSize; x++) {
        final r = _cellRect(x, y, inset: 1.5);
        canvas.drawRRect(
          RRect.fromRectAndRadius(r, Radius.circular(cellRadius)),
          _emptyCellPaint,
        );
      }
    }

    // Crisp grid lines
    _gridLinePaint
      ..color = _palette.gridLine.withValues(alpha: 0.45)
      ..strokeWidth = 1.0;
    final c = _layout.cellSize;
    for (var i = 1; i < Tuning.boardSize; i++) {
      final vx = _layout.boardRect.left + i * c;
      canvas.drawLine(
        Offset(vx, _layout.boardRect.top),
        Offset(vx, _layout.boardRect.bottom),
        _gridLinePaint,
      );
      final hy = _layout.boardRect.top + i * c;
      canvas.drawLine(
        Offset(_layout.boardRect.left, hy),
        Offset(_layout.boardRect.right, hy),
        _gridLinePaint,
      );
    }
  }

  void _renderBoardBlocks(Canvas canvas) {
    final board = runEngine.board;
    final bounceActive = _snapBounceRemaining > 0.0;
    var bounceScale = 1.0;
    if (bounceActive) {
      // Scale bounce 1.0 -> 0.96 -> 1.0 over 90ms
      final p = (1.0 - _snapBounceRemaining / snapBounceDurationSeconds).clamp(
        0.0,
        1.0,
      );
      bounceScale = 1.0 - 0.04 * math.sin(p * math.pi);
    }

    for (var y = 0; y < Tuning.boardSize; y++) {
      for (var x = 0; x < Tuning.boardSize; x++) {
        if (!board.isOccupied(x, y)) continue;
        final colorId = board.colorAt(x, y);
        final swatch = _palette.swatchForColorId(colorId);
        var rect = _cellRect(x, y, inset: 1.8);

        if (bounceActive && _snappedMask.getBit(x, y)) {
          final halfW = rect.width * bounceScale * 0.5;
          final halfH = rect.height * bounceScale * 0.5;
          rect = Rect.fromCenter(
            center: rect.center,
            width: halfW * 2.0,
            height: halfH * 2.0,
          );
        }

        _blockPainter.drawBlock(
          canvas,
          rect: rect,
          swatch: swatch,
          colorId: colorId,
          drawGlyph: _palette.showBlockGlyphs,
        );
      }
    }
  }

  void _renderClearFlash(Canvas canvas) {
    if (_clearFlashRemaining <= 0.0 || _clearFlashMask.isZero) return;
    // Single smooth fade-out pulse over 180ms (<= 3Hz, non-strobing).
    final t = (_clearFlashRemaining / clearFlashDurationSeconds).clamp(
      0.0,
      1.0,
    );
    final shrink = 0.55 + 0.45 * t;
    final radius = (_layout.cellSize * 0.16).clamp(2.0, 6.0);

    _flashPaint.color = _palette.flashColor.withValues(alpha: 0.85 * t);

    for (var i = 0; i < Tuning.boardCells; i++) {
      if (!_clearFlashMask.getBitIndex(i)) continue;
      final bx = i % Tuning.boardSize;
      final by = i ~/ Tuning.boardSize;
      final base = _cellRect(bx, by, inset: 1.6);
      final shrunk = Rect.fromCenter(
        center: base.center,
        width: base.width * shrink,
        height: base.height * shrink,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(shrunk, Radius.circular(radius)),
        _flashPaint,
      );
    }
  }

  void _renderGhostPreview(Canvas canvas) {
    final slotIndex = _draggedSlotIndex;
    final snap = _currentSnap;
    if (slotIndex == null || snap == null || !snap.isOverBoard) return;
    if (slotIndex >= runEngine.tray.length) return;

    final slot = runEngine.tray[slotIndex];
    final variant = slot.variant;
    final radius = (_layout.cellSize * 0.16).clamp(2.0, 6.0);

    _ghostFillPaint.color = snap.isValid
        ? _palette.validGhostFill
        : _palette.invalidGhostFill;
    _ghostOutlinePaint
      ..color = snap.isValid
          ? _palette.validGhostOutline
          : _palette.invalidGhostOutline
      ..strokeWidth = 2.2;

    for (final cell in variant.cells) {
      final bx = snap.boardX + cell.x;
      final by = snap.boardY + cell.y;
      if (bx < 0 ||
          bx >= Tuning.boardSize ||
          by < 0 ||
          by >= Tuning.boardSize) {
        continue;
      }
      final rect = _cellRect(bx, by, inset: 1.8);
      final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
      canvas.drawRRect(rrect, _ghostFillPaint);
      canvas.drawRRect(rrect, _ghostOutlinePaint);

      if (_palette.showBlockGlyphs) {
        _blockPainter.drawShapeGlyph(
          canvas,
          center: rect.center,
          radius: rect.shortestSide * 0.22,
          glyph: KuboThemePalette.glyphForColorId(slot.colorId),
          color:
              (snap.isValid
                      ? _palette.validGhostOutline
                      : _palette.invalidGhostOutline)
                  .withValues(alpha: 0.9),
        );
      }
    }
  }

  void _renderBoardFeedbackOverlays(Canvas canvas) {
    if (_invalidTintRemaining > 0.0) {
      final t = (_invalidTintRemaining / invalidShakeDurationSeconds).clamp(
        0.0,
        1.0,
      );
      final outer = RRect.fromRectAndRadius(
        _layout.boardRect.inflate(6.0),
        const Radius.circular(14),
      );
      _flashPaint.color = _palette.invalidGhostOutline.withValues(
        alpha: 0.16 * t,
      );
      canvas.drawRRect(outer, _flashPaint);
      _borderPaint
        ..color = _palette.invalidGhostOutline.withValues(alpha: 0.85 * t)
        ..strokeWidth = 3.0;
      canvas.drawRRect(outer, _borderPaint);
    }

    if (_perfectGlowRemaining > 0.0) {
      final t = (_perfectGlowRemaining / perfectGlowDurationSeconds).clamp(
        0.0,
        1.0,
      );
      final outer = RRect.fromRectAndRadius(
        _layout.boardRect.inflate(6.0),
        const Radius.circular(14),
      );
      _borderPaint
        ..color = _palette.comboGold.withValues(alpha: 0.9 * t)
        ..strokeWidth = 4.0;
      canvas.drawRRect(outer, _borderPaint);
    }
  }

  void _renderTray(Canvas canvas) {
    final trayBg = RRect.fromRectAndRadius(
      _layout.trayRect.inflate(4.0),
      const Radius.circular(16),
    );
    _surfacePaint.color = _palette.traySurface;
    canvas.drawRRect(trayBg, _surfacePaint);

    final tray = runEngine.tray;
    for (var i = 0; i < _layout.traySlotRects.length; i++) {
      final slotRect = _layout.traySlotRects[i];
      final rrect = RRect.fromRectAndRadius(
        slotRect,
        const Radius.circular(12),
      );

      _surfacePaint.color = _palette.traySlotFill;
      canvas.drawRRect(rrect, _surfacePaint);

      _borderPaint
        ..color = _palette.traySlotBorder.withValues(alpha: 0.65)
        ..strokeWidth = 1.4;
      canvas.drawRRect(rrect, _borderPaint);

      if (i >= tray.length) continue;
      final slot = tray[i];
      if (slot.placed || _draggedSlotIndex == i) continue;

      final canFit = runEngine.board.anyPlacementForVariant(slot.variant);
      _renderTrayPiece(canvas, slot, slotRect, alpha: canFit ? 1.0 : 0.35);
    }
  }

  void _renderTrayPiece(
    Canvas canvas,
    TraySlot slot,
    Rect slotRect, {
    required double alpha,
  }) {
    final variant = slot.variant;
    final cell = _layout.trayCellSize;
    final pieceW = variant.width * cell;
    final pieceH = variant.height * cell;
    final originX = slotRect.center.dx - pieceW * 0.5;
    final originY = slotRect.center.dy - pieceH * 0.5;
    final swatch = _palette.swatchForColorId(slot.colorId);

    for (final c in variant.cells) {
      final rect = Rect.fromLTWH(
        originX + c.x * cell + 1.2,
        originY + c.y * cell + 1.2,
        cell - 2.4,
        cell - 2.4,
      );
      _blockPainter.drawBlock(
        canvas,
        rect: rect,
        swatch: swatch,
        colorId: slot.colorId,
        drawGlyph: _palette.showBlockGlyphs,
        alpha: alpha,
      );
    }
  }

  void _renderDraggedPiece(Canvas canvas) {
    final slotIndex = _draggedSlotIndex;
    if (slotIndex == null || slotIndex >= runEngine.tray.length) return;

    final slot = runEngine.tray[slotIndex];
    final variant = slot.variant;
    final swatch = _palette.swatchForColorId(slot.colorId);
    final liftedCenter = computeLiftedCenter(_pointerPosition);

    final liftProgress = (1.0 - (_pickupTimer / pickupDurationSeconds)).clamp(
      0.0,
      1.0,
    );
    final scale = 1.0 + (draggedPieceScale - 1.0) * liftProgress;
    final cell = _layout.cellSize * scale;

    final pieceW = variant.width * cell;
    final pieceH = variant.height * cell;
    final originX = liftedCenter.x - pieceW * 0.5;
    final originY = liftedCenter.y - pieceH * 0.5;

    final invalidHover =
        _currentSnap != null &&
        _currentSnap!.isOverBoard &&
        !_currentSnap!.isValid;
    final pieceAlpha = invalidHover ? 0.72 : 1.0;

    // Soft elevated drop shadow
    _shadowPaint.color = const Color(0x55000000);
    final shadowRadius = (cell * 0.18).clamp(2.0, 8.0);
    for (final c in variant.cells) {
      final shadowRect = Rect.fromLTWH(
        originX + c.x * cell + 2.0,
        originY + c.y * cell + 8.0,
        cell - 3.6,
        cell - 3.6,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(shadowRect, Radius.circular(shadowRadius)),
        _shadowPaint,
      );
    }

    // Crisp elevated dragged blocks (with geometric glyphs when active)
    for (final c in variant.cells) {
      final rect = Rect.fromLTWH(
        originX + c.x * cell + 1.8,
        originY + c.y * cell + 1.8,
        cell - 3.6,
        cell - 3.6,
      );
      _blockPainter.drawBlock(
        canvas,
        rect: rect,
        swatch: swatch,
        colorId: slot.colorId,
        drawGlyph: _palette.showBlockGlyphs,
        alpha: pieceAlpha,
      );
    }
  }

  static List<double> _saturationMatrix(double s) {
    final inv = 1.0 - s;
    final r = 0.2126 * inv;
    final g = 0.7152 * inv;
    final b = 0.0722 * inv;
    return <double>[
      r + s,
      g,
      b,
      0,
      0,
      r,
      g + s,
      b,
      0,
      0,
      r,
      g,
      b + s,
      0,
      0,
      0,
      0,
      0,
      1,
      0,
    ];
  }
}
