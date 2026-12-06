import 'dart:math' as math;
import 'dart:ui';

import '../core/tuning.dart';

/// Cosmetic themes supported by KuboSnap (`docs/01` §7).
///
/// [classic] and [monochrome] are always free accessibility-friendly themes;
/// [sunset] and [neon] are unlockable via coins or shop.
enum KuboThemeId {
  classic('classic'),
  sunset('sunset'),
  neon('neon'),
  monochrome('monochrome');

  final String wireName;
  const KuboThemeId(this.wireName);

  static KuboThemeId fromWireName(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return KuboThemeId.classic;
  }
}

/// Independent, always-free accessibility colorblind modes (`docs/01` §8).
enum ColorblindMode {
  off('off'),
  symbols('symbols'),
  highContrast('high_contrast');

  final String wireName;
  const ColorblindMode(this.wireName);

  static ColorblindMode fromWireName(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final value in values) {
      if (value.wireName == normalized) return value;
    }
    return ColorblindMode.off;
  }
}

/// Six distinct geometric glyphs deterministically mapped to block colorIds `1..6`.
///
/// Ensures block categories are never communicated by color alone (`docs/01` §8).
enum BlockShapeGlyph { circle, triangle, square, diamond, star, cross }

/// Color styling for one block color channel (`colorId` in `1..6`).
final class BlockSwatch {
  final Color fill;
  final Color highlight;
  final Color shadow;
  final Color glyphColor;

  const BlockSwatch({
    required this.fill,
    required this.highlight,
    required this.shadow,
    required this.glyphColor,
  });
}

/// Complete visual palette for both the Flame canvas and reactive Flutter UI.
///
/// All text/surface pairs and block glyph/fill pairs maintain a WCAG 2.1
/// contrast ratio of at least `4.5:1`.
final class KuboThemePalette {
  final KuboThemeId themeId;
  final ColorblindMode colorblindMode;
  final bool showBlockGlyphs;
  final bool usesOkabeItoPalette;

  final Color canvasBackground;
  final Color boardSurface;
  final Color boardBorder;
  final Color emptyCell;
  final Color gridLine;
  final Color traySurface;
  final Color traySlotFill;
  final Color traySlotBorder;

  /// Valid placement ghost fill (`35%` opacity emerald green).
  final Color validGhostFill;
  final Color validGhostOutline;

  /// Invalid placement ghost fill & outline (red).
  final Color invalidGhostFill;
  final Color invalidGhostOutline;

  final Color flashColor;
  final Color comboGold;

  final Color uiSurface;
  final Color uiSurfaceElevated;
  final Color uiTextPrimary;
  final Color uiTextSecondary;
  final Color uiAccent;
  final Color uiOnAccent;

  /// Exactly 6 swatches indexed `0..5` corresponding to `colorId` `1..6`.
  final List<BlockSwatch> blockSwatches;

  const KuboThemePalette({
    required this.themeId,
    required this.colorblindMode,
    required this.showBlockGlyphs,
    required this.usesOkabeItoPalette,
    required this.canvasBackground,
    required this.boardSurface,
    required this.boardBorder,
    required this.emptyCell,
    required this.gridLine,
    required this.traySurface,
    required this.traySlotFill,
    required this.traySlotBorder,
    required this.validGhostFill,
    required this.validGhostOutline,
    required this.invalidGhostFill,
    required this.invalidGhostOutline,
    required this.flashColor,
    required this.comboGold,
    required this.uiSurface,
    required this.uiSurfaceElevated,
    required this.uiTextPrimary,
    required this.uiTextSecondary,
    required this.uiAccent,
    required this.uiOnAccent,
    required this.blockSwatches,
  });

  /// Canonical Okabe-Ito 6-color colorblind-safe high-contrast block swatches.
  ///
  /// 1: Sky Blue, 2: Orange, 3: Bluish Green, 4: Yellow, 5: Blue, 6: Vermilion.
  static const List<BlockSwatch> okabeItoSwatches = [
    // 1 - Sky Blue (#56B4E9)
    BlockSwatch(
      fill: Color(0xFF56B4E9),
      highlight: Color(0xFF9AD5F5),
      shadow: Color(0xFF2879A8),
      glyphColor: Color(0xFF090D16),
    ),
    // 2 - Orange (#E69F00)
    BlockSwatch(
      fill: Color(0xFFE69F00),
      highlight: Color(0xFFF7C95C),
      shadow: Color(0xFF9B6800),
      glyphColor: Color(0xFF090D16),
    ),
    // 3 - Bluish Green (#009E73)
    BlockSwatch(
      fill: Color(0xFF009E73),
      highlight: Color(0xFF4CD1AB),
      shadow: Color(0xFF006448),
      glyphColor: Color(0xFF090D16),
    ),
    // 4 - Yellow (#F0E442)
    BlockSwatch(
      fill: Color(0xFFF0E442),
      highlight: Color(0xFFF9F29B),
      shadow: Color(0xFFA79C14),
      glyphColor: Color(0xFF090D16),
    ),
    // 5 - Blue (#0072B2)
    BlockSwatch(
      fill: Color(0xFF0072B2),
      highlight: Color(0xFF47A5DB),
      shadow: Color(0xFF004873),
      glyphColor: Color(0xFFFFFFFF),
    ),
    // 6 - Vermilion (#D55E00)
    BlockSwatch(
      fill: Color(0xFFD55E00),
      highlight: Color(0xFFF2964B),
      shadow: Color(0xFF8C3B00),
      glyphColor: Color(0xFF090D16),
    ),
  ];

  static const List<BlockSwatch> _classicSwatches = [
    // 1 - Cobalt Azure
    BlockSwatch(
      fill: Color(0xFF3B82F6),
      highlight: Color(0xFF7CB2FA),
      shadow: Color(0xFF1D4ED8),
      glyphColor: Color(0xFF090D16),
    ),
    // 2 - Coral Ember
    BlockSwatch(
      fill: Color(0xFFF43F5E),
      highlight: Color(0xFFFB8498),
      shadow: Color(0xFFBE123C),
      glyphColor: Color(0xFF090D16),
    ),
    // 3 - Emerald Jade
    BlockSwatch(
      fill: Color(0xFF10B981),
      highlight: Color(0xFF5EE0B2),
      shadow: Color(0xFF047857),
      glyphColor: Color(0xFF090D16),
    ),
    // 4 - Amber Sun
    BlockSwatch(
      fill: Color(0xFFF59E0B),
      highlight: Color(0xFFFBC85C),
      shadow: Color(0xFFB45309),
      glyphColor: Color(0xFF090D16),
    ),
    // 5 - Royal Violet
    BlockSwatch(
      fill: Color(0xFFA855F7),
      highlight: Color(0xFFD09CFB),
      shadow: Color(0xFF7E22CE),
      glyphColor: Color(0xFF090D16),
    ),
    // 6 - Glacier Cyan
    BlockSwatch(
      fill: Color(0xFF06B6D4),
      highlight: Color(0xFF67E8F9),
      shadow: Color(0xFF0E7490),
      glyphColor: Color(0xFF090D16),
    ),
  ];

  static const List<BlockSwatch> _sunsetSwatches = [
    // 1 - Tangerine Glow
    BlockSwatch(
      fill: Color(0xFFFB923C),
      highlight: Color(0xFFFDC493),
      shadow: Color(0xFFC2410C),
      glyphColor: Color(0xFF090D16),
    ),
    // 2 - Flamingo Rose
    BlockSwatch(
      fill: Color(0xFFFB7185),
      highlight: Color(0xFFFDAAB7),
      shadow: Color(0xFFBE123C),
      glyphColor: Color(0xFF090D16),
    ),
    // 3 - Marigold Gold
    BlockSwatch(
      fill: Color(0xFFFACC15),
      highlight: Color(0xFFFDE678),
      shadow: Color(0xFFA16207),
      glyphColor: Color(0xFF090D16),
    ),
    // 4 - Orchid Dusk
    BlockSwatch(
      fill: Color(0xFFC084FC),
      highlight: Color(0xFFE0BEFD),
      shadow: Color(0xFF7E22CE),
      glyphColor: Color(0xFF090D16),
    ),
    // 5 - Coastal Teal
    BlockSwatch(
      fill: Color(0xFF2DD4BF),
      highlight: Color(0xFF81EAE0),
      shadow: Color(0xFF0F766E),
      glyphColor: Color(0xFF090D16),
    ),
    // 6 - Warm Apricot Coral
    BlockSwatch(
      fill: Color(0xFFF87171),
      highlight: Color(0xFFFCA5A5),
      shadow: Color(0xFFB91C1C),
      glyphColor: Color(0xFF090D16),
    ),
  ];

  static const List<BlockSwatch> _neonSwatches = [
    // 1 - Electric Cyan
    BlockSwatch(
      fill: Color(0xFF22D3EE),
      highlight: Color(0xFF99F0FC),
      shadow: Color(0xFF0891B2),
      glyphColor: Color(0xFF090D16),
    ),
    // 2 - Neon Magenta
    BlockSwatch(
      fill: Color(0xFFF472B6),
      highlight: Color(0xFFFBC2DF),
      shadow: Color(0xFFBE185D),
      glyphColor: Color(0xFF090D16),
    ),
    // 3 - Volt Lime
    BlockSwatch(
      fill: Color(0xFFA3E635),
      highlight: Color(0xFFD4F593),
      shadow: Color(0xFF4D7C0F),
      glyphColor: Color(0xFF090D16),
    ),
    // 4 - Hyper Orange
    BlockSwatch(
      fill: Color(0xFFFB923C),
      highlight: Color(0xFFFDC897),
      shadow: Color(0xFFC2410C),
      glyphColor: Color(0xFF090D16),
    ),
    // 5 - Laser Violet
    BlockSwatch(
      fill: Color(0xFFA78BFA),
      highlight: Color(0xFFD6C8FD),
      shadow: Color(0xFF6D28D9),
      glyphColor: Color(0xFF090D16),
    ),
    // 6 - Plasma Yellow
    BlockSwatch(
      fill: Color(0xFFFDE047),
      highlight: Color(0xFFFEF09F),
      shadow: Color(0xFFA16207),
      glyphColor: Color(0xFF090D16),
    ),
  ];

  /// Resolves the active palette for [themeId] and [colorblindMode].
  ///
  /// When [colorblindMode] is active (`!= ColorblindMode.off`) OR [themeId] is
  /// [KuboThemeId.monochrome], switches the block palette to Okabe-Ito
  /// colorblind-safe high-contrast swatches and enables geometric glyphs.
  static KuboThemePalette resolve({
    required KuboThemeId themeId,
    ColorblindMode colorblindMode = ColorblindMode.off,
  }) {
    final useAccessibleBlocks =
        colorblindMode != ColorblindMode.off ||
        themeId == KuboThemeId.monochrome;
    final highContrast =
        colorblindMode == ColorblindMode.highContrast ||
        themeId == KuboThemeId.monochrome;

    // 35% opacity valid ghost fill (0x59 / 255 ≈ 0.3490).
    const validFill = Color(0x5910B981);
    const validOutline = Color(0xFF34D399);
    const invalidFill = Color(0x47EF4444);
    const invalidOutline = Color(0xFFFF8080);

    switch (themeId) {
      case KuboThemeId.classic:
        return KuboThemePalette(
          themeId: themeId,
          colorblindMode: colorblindMode,
          showBlockGlyphs: useAccessibleBlocks,
          usesOkabeItoPalette: useAccessibleBlocks,
          canvasBackground: const Color(0xFF0F172A),
          boardSurface: const Color(0xFF1E293B),
          boardBorder: highContrast
              ? const Color(0xFFCBD5E1)
              : const Color(0xFF7D92AD),
          emptyCell: const Color(0xFF273549),
          gridLine: highContrast
              ? const Color(0xFFB8C7DC)
              : const Color(0xFF8CA0BA),
          traySurface: const Color(0xFF172133),
          traySlotFill: const Color(0xFF1E293B),
          traySlotBorder: highContrast
              ? const Color(0xFFCBD5E1)
              : const Color(0xFF7D92AD),
          validGhostFill: validFill,
          validGhostOutline: validOutline,
          invalidGhostFill: invalidFill,
          invalidGhostOutline: highContrast
              ? const Color(0xFFFCA5A5)
              : invalidOutline,
          flashColor: const Color(0xFFFFFFFF),
          comboGold: const Color(0xFFFACC15),
          uiSurface: const Color(0xFF1E293B),
          uiSurfaceElevated: const Color(0xFF263449),
          uiTextPrimary: const Color(0xFFF8FAFC),
          uiTextSecondary: const Color(0xFFCBD5E1),
          uiAccent: const Color(0xFF38BDF8),
          uiOnAccent: const Color(0xFF082F49),
          blockSwatches: useAccessibleBlocks
              ? okabeItoSwatches
              : _classicSwatches,
        );

      case KuboThemeId.sunset:
        return KuboThemePalette(
          themeId: themeId,
          colorblindMode: colorblindMode,
          showBlockGlyphs: useAccessibleBlocks,
          usesOkabeItoPalette: useAccessibleBlocks,
          canvasBackground: const Color(0xFF1C1226),
          boardSurface: const Color(0xFF2B1C3A),
          boardBorder: highContrast
              ? const Color(0xFFDDD6FE)
              : const Color(0xFF9A7EB8),
          emptyCell: const Color(0xFF38254B),
          gridLine: highContrast
              ? const Color(0xFFC4B5FD)
              : const Color(0xFFA186BF),
          traySurface: const Color(0xFF241731),
          traySlotFill: const Color(0xFF2E1E3E),
          traySlotBorder: highContrast
              ? const Color(0xFFDDD6FE)
              : const Color(0xFF9A7EB8),
          validGhostFill: validFill,
          validGhostOutline: validOutline,
          invalidGhostFill: invalidFill,
          invalidGhostOutline: highContrast
              ? const Color(0xFFFCA5A5)
              : invalidOutline,
          flashColor: const Color(0xFFFFFFFF),
          comboGold: const Color(0xFFFDE047),
          uiSurface: const Color(0xFF2B1C3A),
          uiSurfaceElevated: const Color(0xFF38254B),
          uiTextPrimary: const Color(0xFFFFF7ED),
          uiTextSecondary: const Color(0xFFE2D4EE),
          uiAccent: const Color(0xFFFB923C),
          uiOnAccent: const Color(0xFF1C1018),
          blockSwatches: useAccessibleBlocks
              ? okabeItoSwatches
              : _sunsetSwatches,
        );

      case KuboThemeId.neon:
        return KuboThemePalette(
          themeId: themeId,
          colorblindMode: colorblindMode,
          showBlockGlyphs: useAccessibleBlocks,
          usesOkabeItoPalette: useAccessibleBlocks,
          canvasBackground: const Color(0xFF090B16),
          boardSurface: const Color(0xFF13172B),
          boardBorder: highContrast
              ? const Color(0xFF67E8F9)
              : const Color(0xFF7082C7),
          emptyCell: const Color(0xFF1C223D),
          gridLine: highContrast
              ? const Color(0xFF93C5FD)
              : const Color(0xFF788BCE),
          traySurface: const Color(0xFF101426),
          traySlotFill: const Color(0xFF171D36),
          traySlotBorder: highContrast
              ? const Color(0xFF67E8F9)
              : const Color(0xFF7082C7),
          validGhostFill: validFill,
          validGhostOutline: const Color(0xFF4ADE80),
          invalidGhostFill: invalidFill,
          invalidGhostOutline: const Color(0xFFFB7185),
          flashColor: const Color(0xFFFFFFFF),
          comboGold: const Color(0xFFFDE047),
          uiSurface: const Color(0xFF13172B),
          uiSurfaceElevated: const Color(0xFF1C223D),
          uiTextPrimary: const Color(0xFFF8FAFC),
          uiTextSecondary: const Color(0xFFCBD5E1),
          uiAccent: const Color(0xFF22D3EE),
          uiOnAccent: const Color(0xFF05131E),
          blockSwatches: useAccessibleBlocks ? okabeItoSwatches : _neonSwatches,
        );

      case KuboThemeId.monochrome:
        return KuboThemePalette(
          themeId: themeId,
          colorblindMode: colorblindMode,
          showBlockGlyphs: true,
          usesOkabeItoPalette: true,
          canvasBackground: const Color(0xFF0D0F14),
          boardSurface: const Color(0xFF171B24),
          boardBorder: const Color(0xFFE2E8F0),
          emptyCell: const Color(0xFF222834),
          gridLine: const Color(0xFF94A3B8),
          traySurface: const Color(0xFF141821),
          traySlotFill: const Color(0xFF1B202C),
          traySlotBorder: const Color(0xFFCBD5E1),
          validGhostFill: validFill,
          validGhostOutline: const Color(0xFF4ADE80),
          invalidGhostFill: invalidFill,
          invalidGhostOutline: const Color(0xFFFCA5A5),
          flashColor: const Color(0xFFFFFFFF),
          comboGold: const Color(0xFFFDE047),
          uiSurface: const Color(0xFF171B24),
          uiSurfaceElevated: const Color(0xFF222834),
          uiTextPrimary: const Color(0xFFFFFFFF),
          uiTextSecondary: const Color(0xFFD6DCE6),
          uiAccent: const Color(0xFFF8FAFC),
          uiOnAccent: const Color(0xFF0D0F14),
          blockSwatches: okabeItoSwatches,
        );
    }
  }

  /// Opacity applied when rendering board grid lines (`1.0` in High Contrast /
  /// Monochrome, `0.85` in standard palettes so `gridLine` vs `emptyCell`
  /// consistently meets WCAG >= 3.0:1 non-text contrast).
  double get gridLineOpacity =>
      (colorblindMode == ColorblindMode.highContrast ||
          themeId == KuboThemeId.monochrome)
      ? 1.0
      : 0.85;

  /// Deterministically maps `colorId` (`1..6`) to one of the 6 swatches.
  BlockSwatch swatchForColorId(int colorId) {
    final normalized =
        ((colorId - 1) % Tuning.colorCount + Tuning.colorCount) %
        Tuning.colorCount;
    return blockSwatches[normalized];
  }

  /// Deterministically maps `colorId` (`1..6`) to one of the 6 distinct glyphs.
  static BlockShapeGlyph glyphForColorId(int colorId) {
    final normalized =
        ((colorId - 1) % BlockShapeGlyph.values.length +
            BlockShapeGlyph.values.length) %
        BlockShapeGlyph.values.length;
    return BlockShapeGlyph.values[normalized];
  }

  /// Computes WCAG 2.1 relative luminance in `[0.0, 1.0]`.
  static double relativeLuminance(Color color) {
    double linearize(double channel) {
      if (channel <= 0.04045) return channel / 12.92;
      return math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
    }

    final r = linearize(color.r);
    final g = linearize(color.g);
    final b = linearize(color.b);
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  }

  /// Computes WCAG 2.1 contrast ratio in `[1.0, 21.0]`.
  static double contrastRatio(Color a, Color b) {
    final l1 = relativeLuminance(a);
    final l2 = relativeLuminance(b);
    final lighter = math.max(l1, l2);
    final darker = math.min(l1, l2);
    return (lighter + 0.05) / (darker + 0.05);
  }
}

/// Reusable, allocation-light renderer for beveled blocks and accessibility glyphs.
final class BlockCellPainter {
  final Paint _fillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _bevelPaint = Paint()..style = PaintingStyle.fill;
  final Paint _glyphFillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _glyphStrokePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  final Path _bevelPath = Path();
  final Path _glyphPath = Path();

  /// Renders a single beveled KuboSnap block cell inside [rect], optionally
  /// drawing its deterministic geometric [BlockShapeGlyph] when accessibility
  /// glyph mode is active.
  void drawBlock(
    Canvas canvas, {
    required Rect rect,
    required BlockSwatch swatch,
    required int colorId,
    required bool drawGlyph,
    double alpha = 1.0,
  }) {
    final clampedAlpha = alpha.clamp(0.0, 1.0);
    if (clampedAlpha <= 0.0) return;

    final radius = (rect.width * 0.18).clamp(2.0, 8.0);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    // Base block fill
    _fillPaint.color = swatch.fill.withValues(
      alpha: swatch.fill.a * clampedAlpha,
    );
    canvas.drawRRect(rrect, _fillPaint);

    // Subtle geometric bevel (top/left highlight, bottom/right shadow)
    final bevel = (rect.width * 0.14).clamp(1.5, 5.5);
    canvas.save();
    canvas.clipRRect(rrect);

    _bevelPath
      ..reset()
      ..moveTo(rect.left, rect.bottom)
      ..lineTo(rect.left, rect.top)
      ..lineTo(rect.right, rect.top)
      ..lineTo(rect.right - bevel, rect.top + bevel)
      ..lineTo(rect.left + bevel, rect.top + bevel)
      ..lineTo(rect.left + bevel, rect.bottom - bevel)
      ..close();
    _bevelPaint.color = swatch.highlight.withValues(alpha: 0.55 * clampedAlpha);
    canvas.drawPath(_bevelPath, _bevelPaint);

    _bevelPath
      ..reset()
      ..moveTo(rect.right, rect.top)
      ..lineTo(rect.right, rect.bottom)
      ..lineTo(rect.left, rect.bottom)
      ..lineTo(rect.left + bevel, rect.bottom - bevel)
      ..lineTo(rect.right - bevel, rect.bottom - bevel)
      ..lineTo(rect.right - bevel, rect.top + bevel)
      ..close();
    _bevelPaint.color = swatch.shadow.withValues(alpha: 0.65 * clampedAlpha);
    canvas.drawPath(_bevelPath, _bevelPaint);

    canvas.restore();

    if (drawGlyph) {
      drawShapeGlyph(
        canvas,
        center: rect.center,
        radius: rect.shortestSide * 0.24,
        glyph: KuboThemePalette.glyphForColorId(colorId),
        color: swatch.glyphColor.withValues(
          alpha: swatch.glyphColor.a * clampedAlpha,
        ),
      );
    }
  }

  /// Draws one of the 6 high-contrast geometric [BlockShapeGlyph] symbols
  /// centered at [center] with half-extent [radius].
  void drawShapeGlyph(
    Canvas canvas, {
    required Offset center,
    required double radius,
    required BlockShapeGlyph glyph,
    required Color color,
  }) {
    if (radius <= 0.5) return;
    _glyphFillPaint.color = color;
    _glyphStrokePaint
      ..color = color
      ..strokeWidth = (radius * 0.42).clamp(1.6, 3.6);

    switch (glyph) {
      case BlockShapeGlyph.circle:
        canvas.drawCircle(center, radius * 0.85, _glyphFillPaint);
      case BlockShapeGlyph.triangle:
        _glyphPath
          ..reset()
          ..moveTo(center.dx, center.dy - radius)
          ..lineTo(center.dx + radius * 0.95, center.dy + radius * 0.82)
          ..lineTo(center.dx - radius * 0.95, center.dy + radius * 0.82)
          ..close();
        canvas.drawPath(_glyphPath, _glyphFillPaint);
      case BlockShapeGlyph.square:
        final side = radius * 1.48;
        canvas.drawRect(
          Rect.fromCenter(center: center, width: side, height: side),
          _glyphFillPaint,
        );
      case BlockShapeGlyph.diamond:
        _glyphPath
          ..reset()
          ..moveTo(center.dx, center.dy - radius)
          ..lineTo(center.dx + radius * 0.92, center.dy)
          ..lineTo(center.dx, center.dy + radius)
          ..lineTo(center.dx - radius * 0.92, center.dy)
          ..close();
        canvas.drawPath(_glyphPath, _glyphFillPaint);
      case BlockShapeGlyph.star:
        _glyphPath.reset();
        const points = 5;
        final innerRadius = radius * 0.46;
        for (var i = 0; i < points * 2; i++) {
          final r = i.isEven ? radius * 1.05 : innerRadius;
          final angle = -math.pi / 2 + (i * math.pi / points);
          final px = center.dx + math.cos(angle) * r;
          final py = center.dy + math.sin(angle) * r;
          if (i == 0) {
            _glyphPath.moveTo(px, py);
          } else {
            _glyphPath.lineTo(px, py);
          }
        }
        _glyphPath.close();
        canvas.drawPath(_glyphPath, _glyphFillPaint);
      case BlockShapeGlyph.cross:
        final arm = radius * 0.88;
        canvas.drawLine(
          Offset(center.dx - arm, center.dy - arm),
          Offset(center.dx + arm, center.dy + arm),
          _glyphStrokePaint,
        );
        canvas.drawLine(
          Offset(center.dx + arm, center.dy - arm),
          Offset(center.dx - arm, center.dy + arm),
          _glyphStrokePaint,
        );
    }
  }
}
