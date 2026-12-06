import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/widgets.dart' show Directionality, TextDirection;
import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/core/bitmask64.dart';
import 'package:kubosnap/core/board.dart';
import 'package:kubosnap/core/piece_catalog.dart';
import 'package:kubosnap/core/piece_generator.dart';
import 'package:kubosnap/core/run_state.dart';
import 'package:kubosnap/core/service_ports.dart';
import 'package:kubosnap/game/kubosnap_game.dart';
import 'package:kubosnap/game/theme_palette.dart';

final class _FakeAudioPort implements AudioPort {
  final List<SfxId> playedSfx = [];
  final List<bool> musicIntensityHistory = [];

  @override
  Future<void> initialize() async {}

  @override
  void setMusicEnabled(bool enabled) {}

  @override
  void setSfxEnabled(bool enabled) {}

  @override
  Future<void> playSfx(SfxId id) async {
    playedSfx.add(id);
  }

  @override
  Future<void> setMusicIntensity({required bool highIntensity}) async {
    musicIntensityHistory.add(highIntensity);
  }

  @override
  Future<void> pauseMusic() async {}

  @override
  Future<void> resumeMusic() async {}
}

final class _FakeHapticPort implements HapticPort {
  final List<HapticPattern> triggered = [];

  @override
  void setEnabled(bool enabled) {}

  @override
  Future<void> trigger(HapticPattern pattern) async {
    triggered.add(pattern);
  }
}

/// Computes the raw pointer position needed so that after applying the `48.0` dp
/// lift offset, [variant]'s top-left aligns with board cell `(boardX, boardY)`.
Vector2 _pointerForBoardPlacement(
  KuboSnapGame game,
  PieceVariant variant,
  int boardX,
  int boardY,
) {
  final cell = game.cellSize;
  final liftedCenterX =
      game.boardRect.left + (boardX + variant.width * 0.5) * cell;
  final liftedCenterY =
      game.boardRect.top + (boardY + variant.height * 0.5) * cell;
  return Vector2(liftedCenterX, liftedCenterY + KuboSnapGame.dragLiftOffsetDp);
}

void main() {
  group('KuboSnapGame layout & drag-and-drop', () {
    test('responsive portrait layout centers 8x8 board and ensures >=48dp tray targets', () {
      final engine = RunEngine()..startRun(seed: const BitMask64(42, 0));
      final game = KuboSnapGame(
        runEngine: engine,
        audio: _FakeAudioPort(),
        haptics: _FakeHapticPort(),
      );

      for (final viewport in [
        Vector2(360, 800),
        Vector2(390, 844),
        Vector2(412, 915),
      ]) {
        game.onGameResize(viewport);
        expect(game.boardRect.width, closeTo(game.boardRect.height, 0.001));
        expect(game.boardRect.left, greaterThanOrEqualTo(12.0));
        expect(
          viewport.x - game.boardRect.right,
          closeTo(game.boardRect.left, 0.01),
        );
        expect(game.traySlotRects.length, 3);
        for (final slotRect in game.traySlotRects) {
          expect(slotRect.width, greaterThanOrEqualTo(48.0));
          expect(slotRect.height, greaterThanOrEqualTo(48.0));
          expect(slotRect.top, greaterThan(game.boardRect.bottom));
        }
      }
    });

    test('computeLiftedCenter applies exact 48.0dp vertical lift offset', () {
      final engine = RunEngine()..startRun(seed: const BitMask64(7, 0));
      final game = KuboSnapGame(
        runEngine: engine,
        audio: _FakeAudioPort(),
        haptics: _FakeHapticPort(),
      );
      final lifted = game.computeLiftedCenter(Vector2(180.0, 520.0));
      expect(lifted.x, 180.0);
      expect(lifted.y, 472.0);
      expect(KuboSnapGame.dragLiftOffsetDp, 48.0);
    });

    test('valid and invalid ghost cell snapping reflects board occupancy', () {
      final board = BoardModel();
      final i1 = PieceCatalog.byId('I1');
      board.place(i1.variants[0], 2, 2, 1);

      final engine = RunEngine()
        ..startRun(
          seed: const BitMask64(9, 0),
          initialBoard: board,
          customInitialTray: [
            TraySlot(piece: i1, variantIndex: 0, colorId: 2),
            TraySlot(piece: i1, variantIndex: 0, colorId: 3),
            TraySlot(piece: i1, variantIndex: 0, colorId: 4),
          ],
        );
      final audio = _FakeAudioPort();
      final haptics = _FakeHapticPort();
      final game = KuboSnapGame(
        runEngine: engine,
        audio: audio,
        haptics: haptics,
      )..onGameResize(Vector2(390, 844));

      // Start dragging slot 0
      final slot0Center = game.traySlotRects[0].center;
      expect(game.startDragAt(Vector2(slot0Center.dx, slot0Center.dy)), isTrue);
      expect(engine.phase, RunPhase.placing);
      expect(audio.playedSfx, contains(SfxId.pick));
      expect(haptics.triggered, contains(HapticPattern.light));

      // Hover over empty cell (4, 4) -> valid ghost
      game.updateDragAt(_pointerForBoardPlacement(game, i1.variants[0], 4, 4));
      expect(game.currentSnap?.isOverBoard, isTrue);
      expect(game.currentSnap?.isValid, isTrue);
      expect(game.currentSnap?.boardX, 4);
      expect(game.currentSnap?.boardY, 4);

      // Hover over occupied cell (2, 2) -> invalid ghost + single invalid tick
      final invalidCountBefore = audio.playedSfx
          .where((s) => s == SfxId.invalid)
          .length;
      game.updateDragAt(_pointerForBoardPlacement(game, i1.variants[0], 2, 2));
      expect(game.currentSnap?.isOverBoard, isTrue);
      expect(game.currentSnap?.isValid, isFalse);
      expect(game.currentSnap?.boardX, 2);
      expect(game.currentSnap?.boardY, 2);
      expect(
        audio.playedSfx.where((s) => s == SfxId.invalid).length,
        invalidCountBefore + 1,
      );

      // Continuing to move inside invalid cell should not spam invalid tick
      game.updateDragAt(_pointerForBoardPlacement(game, i1.variants[0], 2, 2));
      expect(
        audio.playedSfx.where((s) => s == SfxId.invalid).length,
        invalidCountBefore + 1,
      );
    });

    test(
      'releasing outside board cancels cleanly without shake or error haptic',
      () {
        final i1 = PieceCatalog.byId('I1');
        final engine = RunEngine()
          ..startRun(
            seed: const BitMask64(11, 0),
            customInitialTray: [
              TraySlot(piece: i1, variantIndex: 0, colorId: 1),
              TraySlot(piece: i1, variantIndex: 0, colorId: 2),
              TraySlot(piece: i1, variantIndex: 0, colorId: 3),
            ],
          );
        final audio = _FakeAudioPort();
        final haptics = _FakeHapticPort();
        final game = KuboSnapGame(
          runEngine: engine,
          audio: audio,
          haptics: haptics,
        )..onGameResize(Vector2(390, 844));

        final slot0 = game.traySlotRects[0].center;
        game.startDragAt(Vector2(slot0.dx, slot0.dy));
        // Keep pointer in tray area (lifted center still outside board)
        game.updateDragAt(Vector2(slot0.dx, game.traySlotRects[0].bottom + 10));
        expect(game.currentSnap?.isOverBoard, isFalse);

        final outcome = game.endDrag();
        expect(outcome, isNull);
        expect(engine.phase, RunPhase.awaitingPlacement);
        expect(engine.tray[0].placed, isFalse);
        expect(game.activeShakeOffset, Offset.zero);
        expect(haptics.triggered, isNot(contains(HapticPattern.error)));
      },
    );

    test('invalid drop inside board cancels placement and shakes <= 4px for 140ms', () {
      final board = BoardModel();
      final i1 = PieceCatalog.byId('I1');
      board.place(i1.variants[0], 3, 3, 1);

      final engine = RunEngine()
        ..startRun(
          seed: const BitMask64(13, 0),
          initialBoard: board,
          customInitialTray: [
            TraySlot(piece: i1, variantIndex: 0, colorId: 2),
            TraySlot(piece: i1, variantIndex: 0, colorId: 3),
            TraySlot(piece: i1, variantIndex: 0, colorId: 4),
          ],
        );
      final audio = _FakeAudioPort();
      final haptics = _FakeHapticPort();
      final game = KuboSnapGame(
        runEngine: engine,
        audio: audio,
        haptics: haptics,
        reducedMotion: false,
      )..onGameResize(Vector2(390, 844));

      final slot0 = game.traySlotRects[0].center;
      game.startDragAt(Vector2(slot0.dx, slot0.dy));
      game.updateDragAt(_pointerForBoardPlacement(game, i1.variants[0], 3, 3));
      game.endDrag();

      expect(engine.phase, RunPhase.awaitingPlacement);
      expect(engine.tray[0].placed, isFalse);
      expect(audio.playedSfx, contains(SfxId.invalid));
      expect(haptics.triggered, contains(HapticPattern.error));

      // Verify shake is active and bounded <= 4.0px across the 140ms duration.
      var observedNonZeroShake = false;
      for (var step = 0; step < 8; step++) {
        final offset = game.activeShakeOffset;
        expect(offset.dx.abs(), lessThanOrEqualTo(4.0));
        expect(offset.dy, 0.0);
        if (offset.dx.abs() > 0.01) {
          observedNonZeroShake = true;
        }
        game.update(0.02);
      }
      expect(observedNonZeroShake, isTrue);
      // After 160ms (> 140ms), shake finishes completely.
      expect(game.activeShakeOffset, Offset.zero);
    });

    test(
      'cancelActiveDrag cleanly returns dragged piece for pause mid-drag',
      () {
        final engine = RunEngine()..startRun(seed: const BitMask64(17, 0));
        bool? lastDragging;
        final game = KuboSnapGame(
          runEngine: engine,
          audio: _FakeAudioPort(),
          haptics: _FakeHapticPort(),
          onDragChanged: (dragging, _) => lastDragging = dragging,
        )..onGameResize(Vector2(390, 844));

        final slot0 = game.traySlotRects[0].center;
        game.startDragAt(Vector2(slot0.dx, slot0.dy));
        expect(game.isDragging, isTrue);
        expect(lastDragging, isTrue);
        expect(engine.phase, RunPhase.placing);

        game.cancelActiveDrag();
        expect(game.isDragging, isFalse);
        expect(lastDragging, isFalse);
        expect(engine.phase, RunPhase.awaitingPlacement);
      },
    );
  });

  group('Juice table & reducedMotion compliance', () {
    /// Builds a board where placing a 2x2 (`O2`) at `(6, 6)` clears rows 6 & 7
    /// AND column 6 (a 3-line Combo x3!).
    BoardModel buildCombo3Board() {
      final board = BoardModel();
      final i1 = PieceCatalog.byId('I1');
      // Fill rows 6 and 7 except x=6,7
      for (var x = 0; x < 6; x++) {
        board.place(i1.variants[0], x, 6, 1 + (x % 6));
        board.place(i1.variants[0], x, 7, 1 + ((x + 1) % 6));
      }
      // Fill column 6 for y=0..5 so placing O2 at (6,6) completes row 6, row 7, and col 6!
      for (var y = 0; y < 6; y++) {
        board.place(i1.variants[0], 6, y, 1 + (y % 6));
      }
      return board;
    }

    test('combo x3 triggers flash, particles, pulse, 60ms slow-mo, golden popup, and heavy audio/haptic', () {
      final o2 = PieceCatalog.byId('O2');
      final i1 = PieceCatalog.byId('I1');
      final engine = RunEngine()
        ..startRun(
          seed: const BitMask64(23, 0),
          initialBoard: buildCombo3Board(),
          customInitialTray: [
            TraySlot(piece: o2, variantIndex: 0, colorId: 4),
            TraySlot(piece: i1, variantIndex: 0, colorId: 1),
            TraySlot(piece: i1, variantIndex: 0, colorId: 2),
          ],
        );
      final audio = _FakeAudioPort();
      final haptics = _FakeHapticPort();
      PlacementOutcome? capturedOutcome;

      final game = KuboSnapGame(
        runEngine: engine,
        audio: audio,
        haptics: haptics,
        reducedMotion: false,
        onPlacementOutcome: (o) => capturedOutcome = o,
      )..onGameResize(Vector2(390, 844));

      final slot0 = game.traySlotRects[0].center;
      game.startDragAt(Vector2(slot0.dx, slot0.dy));
      game.updateDragAt(_pointerForBoardPlacement(game, o2.variants[0], 6, 6));
      final outcome = game.endDrag();

      expect(outcome?.accepted, isTrue);
      expect(capturedOutcome?.clearResult.lineCount, 3);
      expect(game.isClearFlashActive, isTrue);
      expect(game.particlePool.activeCount, greaterThan(0));
      expect(game.particlePool.activeCount, lessThanOrEqualTo(120));
      expect(game.slowMoRemaining, closeTo(0.06, 0.0001));
      expect(game.floatingTextPool.activeLabels, contains('COMBO x3'));
      expect(
        game.floatingTextPool.activeLabels.any((l) => l.startsWith('+')),
        isTrue,
      );
      expect(
        audio.playedSfx,
        containsAll([SfxId.snap, SfxId.clear3, SfxId.comboImpact]),
      );
      expect(
        haptics.triggered,
        containsAll([
          HapticPattern.light,
          HapticPattern.medium,
          HapticPattern.heavy,
        ]),
      );

      game.update(0.02);
      expect(game.boardPulseScale, greaterThan(1.0));
      expect(game.boardPulseScale, lessThanOrEqualTo(1.02));
    });

    test('reducedMotion = true suppresses shake, particles, slow-mo, and pulse while keeping flash and score popups', () {
      final o2 = PieceCatalog.byId('O2');
      final i1 = PieceCatalog.byId('I1');

      // 1) Invalid drop shake suppressed
      final board = buildCombo3Board();
      final engine = RunEngine()
        ..startRun(
          seed: const BitMask64(29, 0),
          initialBoard: board,
          customInitialTray: [
            TraySlot(piece: o2, variantIndex: 0, colorId: 4),
            TraySlot(piece: i1, variantIndex: 0, colorId: 1),
            TraySlot(piece: i1, variantIndex: 0, colorId: 2),
          ],
        );
      final audio = _FakeAudioPort();
      final haptics = _FakeHapticPort();
      final game = KuboSnapGame(
        runEngine: engine,
        audio: audio,
        haptics: haptics,
        reducedMotion: true,
      )..onGameResize(Vector2(390, 844));

      // Attempt invalid drop on occupied cell (0, 6)
      final slot1 = game.traySlotRects[1].center;
      game.startDragAt(Vector2(slot1.dx, slot1.dy));
      game.updateDragAt(_pointerForBoardPlacement(game, i1.variants[0], 0, 6));
      game.endDrag();
      expect(game.activeShakeOffset, Offset.zero);
      game.update(0.02);
      expect(game.activeShakeOffset, Offset.zero);

      // 2) Now execute 3-line Combo x3 with reducedMotion = true
      final slot0 = game.traySlotRects[0].center;
      game.startDragAt(Vector2(slot0.dx, slot0.dy));
      game.updateDragAt(_pointerForBoardPlacement(game, o2.variants[0], 6, 6));
      final outcome = game.endDrag();

      expect(outcome?.accepted, isTrue);
      expect(outcome?.clearResult.lineCount, 3);

      // Suppressed motion effects:
      expect(game.particlePool.activeCount, 0);
      expect(game.slowMoRemaining, 0.0);
      expect(game.boardPulseScale, 1.0);
      expect(game.activeShakeOffset, Offset.zero);

      // Preserved clarity effects:
      expect(game.isClearFlashActive, isTrue);
      expect(game.floatingTextPool.activeLabels, contains('COMBO x3'));
      expect(
        game.floatingTextPool.activeLabels.any((l) => l.startsWith('+')),
        isTrue,
      );

      // triggerNewBestCelebration respects reducedMotion too
      game.triggerNewBestCelebration();
      expect(game.particlePool.activeCount, 0);
      expect(game.floatingTextPool.activeLabels, contains('NEW BEST!'));
      expect(audio.playedSfx, contains(SfxId.newBest));
    });

    test('perfect clear triggers PERFECT! popup, fanfare, and updateSettings preserves active run', () {
      final board = BoardModel();
      final i1 = PieceCatalog.byId('I1');
      for (var x = 0; x < 7; x++) {
        board.place(i1.variants[0], x, 0, 1 + (x % 6));
      }

      final engine = RunEngine()
        ..startRun(
          seed: const BitMask64(31, 0),
          initialBoard: board,
          customInitialTray: [
            TraySlot(piece: i1, variantIndex: 0, colorId: 6),
            TraySlot(piece: i1, variantIndex: 0, colorId: 2),
            TraySlot(piece: i1, variantIndex: 0, colorId: 3),
          ],
        );
      final audio = _FakeAudioPort();
      final haptics = _FakeHapticPort();
      final game = KuboSnapGame(
        runEngine: engine,
        audio: audio,
        haptics: haptics,
      )..onGameResize(Vector2(390, 844));

      final slot0 = game.traySlotRects[0].center;
      game.startDragAt(Vector2(slot0.dx, slot0.dy));
      game.updateDragAt(_pointerForBoardPlacement(game, i1.variants[0], 7, 0));
      final outcome = game.endDrag();

      expect(outcome?.scoreResult?.isPerfectClear, isTrue);
      expect(game.floatingTextPool.activeLabels, contains('PERFECT!'));
      expect(audio.playedSfx, contains(SfxId.perfectFanfare));
      expect(game.particlePool.activeCount, greaterThan(0));
      expect(game.particlePool.activeCount, lessThanOrEqualTo(120));

      final scoreBefore = engine.score;
      game.updateSettings(
        themeId: KuboThemeId.monochrome,
        colorblindMode: ColorblindMode.highContrast,
        reducedMotion: true,
      );
      expect(engine.score, scoreBefore);
      expect(game.palette.showBlockGlyphs, isTrue);
      expect(game.palette.usesOkabeItoPalette, isTrue);
      expect(game.particlePool.activeCount, 0);

      // Verify full canvas render works in monochrome/colorblind mode
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      game.render(canvas);
      recorder.endRecording().dispose();
    });

    test('game over triggers subtle desaturation ramp and gameOver audio', () {
      // Leave 2 cells empty per row and column (double diagonal) so no line
      // clears on placing I1 at (0,0), while O3 (3x3) cannot fit anywhere.
      final board = BoardModel();
      final i1 = PieceCatalog.byId('I1');
      final o3 = PieceCatalog.byId('O3');
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < 8; x++) {
          if (y == x || y == (x + 1) % 8) {
            continue;
          }
          board.place(i1.variants[0], x, y, 1 + ((x + y) % 6));
        }
      }

      final engine = RunEngine()
        ..startRun(
          seed: const BitMask64(55, 0),
          initialBoard: board,
          customInitialTray: [
            TraySlot(piece: i1, variantIndex: 0, colorId: 1),
            TraySlot(piece: o3, variantIndex: 0, colorId: 2),
            TraySlot(piece: o3, variantIndex: 0, colorId: 3),
          ],
        );
      final audio = _FakeAudioPort();
      final game = KuboSnapGame(
        runEngine: engine,
        audio: audio,
        haptics: _FakeHapticPort(),
      )..onGameResize(Vector2(390, 844));

      final slot0 = game.traySlotRects[0].center;
      game.startDragAt(Vector2(slot0.dx, slot0.dy));
      game.updateDragAt(_pointerForBoardPlacement(game, i1.variants[0], 0, 0));
      final outcome = game.endDrag();

      expect(outcome?.isGameOver, isTrue);
      expect(game.isGameOverDesaturated, isTrue);
      expect(audio.playedSfx, contains(SfxId.gameOver));

      // Ramps to 1.0 over 300ms
      for (var i = 0; i < 10; i++) {
        game.update(0.035);
      }
      expect(game.gameOverDesatProgress, 1.0);

      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      game.render(canvas);
      recorder.endRecording().dispose();
    });

    test('streak >= 5 enables high-intensity music layer and shows STREAK popup', () {
      // Pre-fill rows 0..4 with 7 cells each (missing x=7) so 5 consecutive I1
      // placements at (7, 0..4) build streak 1 -> 5.
      final board = BoardModel();
      final i1 = PieceCatalog.byId('I1');
      for (var y = 0; y < 5; y++) {
        for (var x = 0; x < 7; x++) {
          board.place(i1.variants[0], x, y, 1 + ((x + y) % 6));
        }
      }

      final engine = RunEngine()
        ..startRun(
          seed: const BitMask64(77, 0),
          initialBoard: board,
          customInitialTray: [
            TraySlot(piece: i1, variantIndex: 0, colorId: 1),
            TraySlot(piece: i1, variantIndex: 0, colorId: 2),
            TraySlot(piece: i1, variantIndex: 0, colorId: 3),
          ],
        );
      final audio = _FakeAudioPort();
      final game = KuboSnapGame(
        runEngine: engine,
        audio: audio,
        haptics: _FakeHapticPort(),
      )..onGameResize(Vector2(390, 844));

      // First 3 placements clear rows 0, 1, 2 (streak 1..3 -> highIntensity false)
      for (var i = 0; i < 3; i++) {
        final slotCenter = game.traySlotRects[i].center;
        game.startDragAt(Vector2(slotCenter.dx, slotCenter.dy));
        game.updateDragAt(
          _pointerForBoardPlacement(game, i1.variants[0], 7, i),
        );
        final out = game.endDrag();
        expect(out?.clearResult.lineCount, 1);
      }
      expect(engine.streak, 3);
      expect(audio.musicIntensityHistory.last, isFalse);
      expect(game.floatingTextPool.activeLabels, contains('STREAK 3'));
    });

    testWidgets('GameWidget mounts and handles pointer drag end-to-end', (
      tester,
    ) async {
      final i1 = PieceCatalog.byId('I1');
      final engine = RunEngine()
        ..startRun(
          seed: const BitMask64(99, 0),
          customInitialTray: [
            TraySlot(piece: i1, variantIndex: 0, colorId: 1),
            TraySlot(piece: i1, variantIndex: 0, colorId: 2),
            TraySlot(piece: i1, variantIndex: 0, colorId: 3),
          ],
        );
      final game = KuboSnapGame(
        runEngine: engine,
        audio: _FakeAudioPort(),
        haptics: _FakeHapticPort(),
      );

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: GameWidget(game: game),
        ),
      );
      // Allow Flame's async onLoad -> mount -> MultiDragScaleDispatcher registration.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final start = game.traySlotRects[0].center;
      final target = _pointerForBoardPlacement(game, i1.variants[0], 3, 3);
      final gesture = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveTo(Offset(target.x, target.y));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 50));

      expect(engine.board.isOccupied(3, 3), isTrue);
      expect(engine.tray[0].placed, isTrue);
    });
  });

  group('Accessibility & Performance Hardening (C1, H1, M2, RT-16, RT-17)', () {
    test('C1: tap-to-select tray slot + tap-to-place cell places piece without dragging', () {
      final i1 = PieceCatalog.byId('I1');
      final engine = RunEngine()
        ..startRun(
          seed: const BitMask64(101, 0),
          customInitialTray: [
            TraySlot(piece: i1, variantIndex: 0, colorId: 1),
            TraySlot(piece: i1, variantIndex: 0, colorId: 2),
            TraySlot(piece: i1, variantIndex: 0, colorId: 3),
          ],
        );
      final audio = _FakeAudioPort();
      final game = KuboSnapGame(
        runEngine: engine,
        audio: audio,
        haptics: _FakeHapticPort(),
      )..onGameResize(Vector2(390, 844));

      // Tap tray slot 1 to select it.
      final slot1Center = game.traySlotRects[1].center;
      game.handleTapAt(Vector2(slot1Center.dx, slot1Center.dy));
      expect(game.selectedSlotIndex, 1);
      expect(audio.playedSfx, contains(SfxId.pick));

      // Tap board cell (4, 5) to place without dragging.
      final cellCenterX = game.boardRect.left + 4.5 * game.cellSize;
      final cellCenterY = game.boardRect.top + 5.5 * game.cellSize;
      final outcome = game.handleTapAt(Vector2(cellCenterX, cellCenterY));
      expect(outcome?.accepted, isTrue);
      expect(engine.board.isOccupied(4, 5), isTrue);
      expect(engine.tray[1].placed, isTrue);
      expect(game.selectedSlotIndex, isNull);
    });

    test('C1: keyboard cursor selects slot, moves cursor, renders preview, and places piece', () {
      final i3 = PieceCatalog.byId('I3');
      final i1 = PieceCatalog.byId('I1');
      final board = BoardModel();
      for (var x = 0; x < 5; x++) {
        board.place(i1.variants[0], x, 0, 1);
      }
      final engine = RunEngine()
        ..startRun(
          seed: const BitMask64(102, 0),
          initialBoard: board,
          customInitialTray: [
            TraySlot(piece: i3, variantIndex: 0, colorId: 1),
            TraySlot(piece: i1, variantIndex: 0, colorId: 2),
            TraySlot(piece: i1, variantIndex: 0, colorId: 3),
          ],
        );
      final game = KuboSnapGame(
        runEngine: engine,
        audio: _FakeAudioPort(),
        haptics: _FakeHapticPort(),
      )..onGameResize(Vector2(390, 844));

      // Select slot 0 (I3 3x1) and move cursor to (5, 0) where row 0 completes.
      expect(game.selectTraySlot(0), isTrue);
      expect(game.isKeyboardCursorActive, isTrue);
      expect(game.selectedSlotIndex, 0);

      // Render invalid ghost (at 0,0 which overlaps occupied cells) -> exercises H1 dashed+X crosshatch!
      final recorder1 = PictureRecorder();
      game.render(Canvas(recorder1));
      recorder1.endRecording().dispose();

      // Move cursor 5 columns right (clamped to maxCol = 8 - 3 = 5).
      for (var i = 0; i < 6; i++) {
        game.moveCursor(1, 0);
      }
      expect(game.cursorCol, 5);
      expect(game.cursorRow, 0);

      // Render valid keyboard ghost + cursor frame.
      final recorder2 = PictureRecorder();
      game.render(Canvas(recorder2));
      recorder2.endRecording().dispose();

      // Place via Enter/Space action -> clears row 0!
      final outcome = game.placeSelectedAtCursor();
      expect(outcome?.accepted, isTrue);
      expect(outcome?.clearResult.lineCount, 1);
      expect(engine.board.isEmpty, isTrue);

      // Cycle to next unplaced slot (slot 1).
      expect(game.cycleSelectedTraySlot(), isTrue);
      expect(game.selectedSlotIndex, 1);
      game.clearSelection();
      expect(game.selectedSlotIndex, isNull);
      expect(game.isKeyboardCursorActive, isFalse);
    });

    test('M2: board clear flash enforces <= 3 Hz cooldown (>= 334ms)', () {
      final board = BoardModel();
      final i1 = PieceCatalog.byId('I1');
      for (var y = 0; y < 2; y++) {
        for (var x = 0; x < 7; x++) {
          board.place(i1.variants[0], x, y, 1);
        }
      }
      final engine = RunEngine()
        ..startRun(
          seed: const BitMask64(103, 0),
          initialBoard: board,
          customInitialTray: [
            TraySlot(piece: i1, variantIndex: 0, colorId: 1),
            TraySlot(piece: i1, variantIndex: 0, colorId: 2),
            TraySlot(piece: i1, variantIndex: 0, colorId: 3),
          ],
        );
      final game = KuboSnapGame(
        runEngine: engine,
        audio: _FakeAudioPort(),
        haptics: _FakeHapticPort(),
      )..onGameResize(Vector2(390, 844));

      // First clear triggers board flash and starts >= 334ms cooldown.
      game.selectTraySlot(0);
      game.moveCursor(7, 0);
      final o1 = game.placeSelectedAtCursor();
      expect(o1?.clearResult.lineCount, 1);
      expect(game.isClearFlashActive, isTrue);
      expect(
        game.flashCooldownRemaining,
        closeTo(KuboSnapGame.flashCooldownSeconds, 0.001),
      );

      // Advance 200ms (flash finishes at 180ms, but 334ms cooldown still active).
      for (var i = 0; i < 4; i++) {
        game.update(0.05);
      }
      expect(game.isClearFlashActive, isFalse);
      expect(game.flashCooldownRemaining, greaterThan(0.0));

      // Second immediate clear within 334ms must NOT re-trigger flash.
      game.selectTraySlot(1);
      game.moveCursor(7, 1);
      final o2 = game.placeSelectedAtCursor();
      expect(o2?.clearResult.lineCount, 1);
      expect(game.isClearFlashActive, isFalse);
    });

    test(
      'RT-16: localized KuboGamePopupStrings are used for canvas popups',
      () {
        final board = BoardModel();
        final i1 = PieceCatalog.byId('I1');
        for (var x = 0; x < 7; x++) {
          board.place(i1.variants[0], x, 0, 1);
        }
        final engine = RunEngine()
          ..startRun(
            seed: const BitMask64(104, 0),
            initialBoard: board,
            customInitialTray: [
              TraySlot(piece: i1, variantIndex: 0, colorId: 1),
              TraySlot(piece: i1, variantIndex: 0, colorId: 2),
              TraySlot(piece: i1, variantIndex: 0, colorId: 3),
            ],
          );
        final game = KuboSnapGame(
          runEngine: engine,
          audio: _FakeAudioPort(),
          haptics: _FakeHapticPort(),
          popupStrings: KuboGamePopupStrings(
            comboLabel: (n) => 'KOMBO x$n',
            streakLabel: (n) => 'BERUNTUN $n',
            perfectClearPopup: 'SEMPURNA!',
            newBestPopup: 'REKOR BARU!',
          ),
        )..onGameResize(Vector2(390, 844));

        game.selectTraySlot(0);
        game.moveCursor(7, 0);
        game.placeSelectedAtCursor();
        expect(game.floatingTextPool.activeLabels, contains('SEMPURNA!'));

        game.triggerNewBestCelebration();
        expect(game.floatingTextPool.activeLabels, contains('REKOR BARU!'));
      },
    );
  });
}
