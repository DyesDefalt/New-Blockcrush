import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:kubosnap/game/floating_text_pool.dart';
import 'package:kubosnap/game/particle_pool.dart';
import 'package:kubosnap/game/theme_palette.dart';

void main() {
  group('KuboThemePalette & Accessibility', () {
    test('all 4 themes resolve with 6 swatches and wireName round-trip', () {
      expect(KuboThemeId.values.length, 4);
      expect(
        KuboThemeId.values,
        containsAll([
          KuboThemeId.classic,
          KuboThemeId.sunset,
          KuboThemeId.neon,
          KuboThemeId.monochrome,
        ]),
      );

      for (final themeId in KuboThemeId.values) {
        expect(KuboThemeId.fromWireName(themeId.wireName), themeId);
        final palette = KuboThemePalette.resolve(themeId: themeId);
        expect(palette.blockSwatches.length, 6);
        // Valid ghost fill is 35% opacity emerald green (~0.349).
        expect(palette.validGhostFill.a, closeTo(0.35, 0.01));
      }
    });

    test(
      'monochrome and colorblind modes enable Okabe-Ito palette and glyphs',
      () {
        final classicOff = KuboThemePalette.resolve(
          themeId: KuboThemeId.classic,
          colorblindMode: ColorblindMode.off,
        );
        expect(classicOff.usesOkabeItoPalette, isFalse);
        expect(classicOff.showBlockGlyphs, isFalse);

        final monochrome = KuboThemePalette.resolve(
          themeId: KuboThemeId.monochrome,
          colorblindMode: ColorblindMode.off,
        );
        expect(monochrome.usesOkabeItoPalette, isTrue);
        expect(monochrome.showBlockGlyphs, isTrue);
        expect(monochrome.blockSwatches, KuboThemePalette.okabeItoSwatches);

        for (final mode in [
          ColorblindMode.symbols,
          ColorblindMode.highContrast,
        ]) {
          for (final themeId in KuboThemeId.values) {
            final palette = KuboThemePalette.resolve(
              themeId: themeId,
              colorblindMode: mode,
            );
            expect(
              palette.usesOkabeItoPalette,
              isTrue,
              reason: '$themeId + $mode must use Okabe-Ito swatches',
            );
            expect(
              palette.showBlockGlyphs,
              isTrue,
              reason: '$themeId + $mode must draw block glyphs',
            );
            expect(palette.blockSwatches, KuboThemePalette.okabeItoSwatches);
          }
        }
      },
    );

    test('6 distinct geometric BlockShapeGlyphs map deterministically to colorIds 1..6', () {
      expect(BlockShapeGlyph.values.length, 6);
      final mapped = <BlockShapeGlyph>{};
      for (var colorId = 1; colorId <= 6; colorId++) {
        final glyph = KuboThemePalette.glyphForColorId(colorId);
        mapped.add(glyph);
        // Deterministic on repeated calls
        expect(KuboThemePalette.glyphForColorId(colorId), glyph);
      }
      expect(mapped.length, 6);
    });

    test(
      'all themes satisfy WCAG >= 4.5:1 contrast for UI text and block glyphs',
      () {
        for (final themeId in KuboThemeId.values) {
          for (final cbMode in ColorblindMode.values) {
            final p = KuboThemePalette.resolve(
              themeId: themeId,
              colorblindMode: cbMode,
            );
            final label = '$themeId/$cbMode';

            expect(
              KuboThemePalette.contrastRatio(p.uiTextPrimary, p.uiSurface),
              greaterThanOrEqualTo(4.5),
              reason: '$label primary text vs uiSurface',
            );
            expect(
              KuboThemePalette.contrastRatio(
                p.uiTextPrimary,
                p.uiSurfaceElevated,
              ),
              greaterThanOrEqualTo(4.5),
              reason: '$label primary text vs uiSurfaceElevated',
            );
            expect(
              KuboThemePalette.contrastRatio(
                p.uiTextPrimary,
                p.canvasBackground,
              ),
              greaterThanOrEqualTo(4.5),
              reason: '$label primary text vs canvasBackground',
            );
            expect(
              KuboThemePalette.contrastRatio(p.uiTextSecondary, p.uiSurface),
              greaterThanOrEqualTo(4.5),
              reason: '$label secondary text vs uiSurface',
            );
            expect(
              KuboThemePalette.contrastRatio(
                p.uiTextSecondary,
                p.canvasBackground,
              ),
              greaterThanOrEqualTo(4.5),
              reason: '$label secondary text vs canvasBackground',
            );
            expect(
              KuboThemePalette.contrastRatio(p.uiOnAccent, p.uiAccent),
              greaterThanOrEqualTo(4.5),
              reason: '$label uiOnAccent vs uiAccent',
            );

            for (var i = 0; i < p.blockSwatches.length; i++) {
              final swatch = p.blockSwatches[i];
              expect(
                KuboThemePalette.contrastRatio(swatch.glyphColor, swatch.fill),
                greaterThanOrEqualTo(4.5),
                reason: '$label swatch ${i + 1} glyph contrast',
              );
            }
          }
        }
      },
    );

    test('BlockCellPainter renders all 6 glyphs without error', () {
      final painter = BlockCellPainter();
      final palette = KuboThemePalette.resolve(themeId: KuboThemeId.monochrome);
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);

      for (var colorId = 1; colorId <= 6; colorId++) {
        painter.drawBlock(
          canvas,
          rect: Rect.fromLTWH((colorId - 1) * 44.0, 0, 40, 40),
          swatch: palette.swatchForColorId(colorId),
          colorId: colorId,
          drawGlyph: true,
        );
      }
      final picture = recorder.endRecording();
      picture.dispose();
    });
  });

  group('ParticlePool', () {
    test(
      'hard cap never exceeds 120 active particles even when 500 requested',
      () {
        final pool = ParticlePool();
        expect(pool.capacity, 120);
        expect(pool.activeCount, 0);

        for (var i = 0; i < 500; i++) {
          pool.spawn(
            x: i.toDouble(),
            y: 100.0,
            vx: 10.0,
            vy: -20.0,
            color: const Color(0xFF56B4E9),
            lifetime: 0.35,
          );
          expect(
            pool.activeCount,
            lessThanOrEqualTo(ParticlePool.maxParticles),
          );
        }
        expect(pool.activeCount, ParticlePool.maxParticles);

        // Even with additional bursts after aging, cap stays <= 120.
        pool.update(0.05);
        pool.spawnConfettiBurst(
          centerX: 200,
          centerY: 200,
          colors: const [Color(0xFFFFFFFF), Color(0xFFFACC15)],
          count: 200,
        );
        expect(pool.activeCount, lessThanOrEqualTo(ParticlePool.maxParticles));

        // Render and expire all particles cleanly.
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        pool.render(canvas);
        recorder.endRecording().dispose();

        pool.update(1.0);
        expect(pool.activeCount, 0);
      },
    );
  });

  group('FloatingTextPool', () {
    test(
      'pre-allocated 16 slots handle overflow and expire within 80-420ms',
      () {
        final pool = FloatingTextPool();
        expect(pool.capacity, 16);

        for (var i = 0; i < 24; i++) {
          pool.spawn(
            text: '+${(i + 1) * 10}',
            x: 150.0,
            y: 200.0,
            color: const Color(0xFFFFFFFF),
            lifetimeSeconds: 1.5, // Clamped to max 0.42s
          );
          expect(
            pool.activeCount,
            lessThanOrEqualTo(FloatingTextPool.maxSlots),
          );
        }
        expect(pool.activeCount, FloatingTextPool.maxSlots);

        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        pool.render(canvas);
        recorder.endRecording().dispose();

        // Still alive at 0.30s, fully expired by 0.45s (since max is 0.42s).
        pool.update(0.30);
        expect(pool.activeCount, FloatingTextPool.maxSlots);
        pool.update(0.15);
        expect(pool.activeCount, 0);
      },
    );
  });
}
