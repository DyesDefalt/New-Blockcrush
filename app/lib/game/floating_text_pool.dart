import 'package:flutter/painting.dart';

/// Mutable slot pre-allocated inside [FloatingTextPool].
final class FloatingTextSlot {
  bool active = false;
  String text = '';
  double x = 0.0;
  double y = 0.0;
  double riseSpeed = 56.0;
  double age = 0.0;
  double lifetime = 0.32;
  Color color = const Color(0xFFFFFFFF);
  Color outlineColor = const Color(0xFF090D16);
  double fontSize = 22.0;

  final TextPainter _fillPainter = TextPainter(
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
  );
  final TextPainter _strokePainter = TextPainter(
    textDirection: TextDirection.ltr,
    textAlign: TextAlign.center,
  );

  bool _needsLayout = false;
  double _halfWidth = 0.0;
  double _halfHeight = 0.0;

  void _layoutIfNeeded() {
    if (!_needsLayout) return;
    _needsLayout = false;

    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeJoin = StrokeJoin.round
      ..color = outlineColor;

    _strokePainter
      ..text = TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
          foreground: strokePaint,
        ),
      )
      ..layout();

    _fillPainter
      ..text = TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
          color: color,
        ),
      )
      ..layout();

    _halfWidth = _fillPainter.width * 0.5;
    _halfHeight = _fillPainter.height * 0.5;
  }
}

/// Pre-allocated 16-slot floating popup pool for `COMBO xN`, `STREAK N`,
/// `PERFECT!`, `NEW BEST!`, and `+score` popups (80–420ms, never blocking input).
final class FloatingTextPool {
  static const int maxSlots = 16;
  static const double minDurationSeconds = 0.08;
  static const double maxDurationSeconds = 0.42;

  final List<FloatingTextSlot> _slots = List<FloatingTextSlot>.generate(
    maxSlots,
    (_) => FloatingTextSlot(),
    growable: false,
  );

  final Paint _layerPaint = Paint();

  int _activeCount = 0;
  int _nextSearchIndex = 0;

  int get capacity => maxSlots;
  int get activeCount => _activeCount;

  /// Active popup labels currently alive (useful for tests & inspection).
  List<String> get activeLabels => [
    for (final slot in _slots)
      if (slot.active) slot.text,
  ];

  /// Spawns a floating popup into a pre-allocated slot.
  ///
  /// Durations are clamped to `[0.08, 0.42]` seconds (`80–420ms`).
  /// When all 16 slots are busy, recycles the oldest slot cleanly.
  bool spawn({
    required String text,
    required double x,
    required double y,
    required Color color,
    Color outlineColor = const Color(0xFF090D16),
    double fontSize = 22.0,
    double lifetimeSeconds = 0.30,
    double riseSpeed = 54.0,
  }) {
    if (text.isEmpty) return false;
    final clampedLifetime = lifetimeSeconds.clamp(
      minDurationSeconds,
      maxDurationSeconds,
    );

    var chosenIndex = -1;
    if (_activeCount < maxSlots) {
      for (var i = 0; i < maxSlots; i++) {
        final idx = (_nextSearchIndex + i) % maxSlots;
        if (!_slots[idx].active) {
          chosenIndex = idx;
          _nextSearchIndex = (idx + 1) % maxSlots;
          break;
        }
      }
      if (chosenIndex < 0) return false;
      _activeCount++;
    } else {
      var oldestAge = -1.0;
      for (var i = 0; i < maxSlots; i++) {
        if (_slots[i].age > oldestAge) {
          oldestAge = _slots[i].age;
          chosenIndex = i;
        }
      }
      if (chosenIndex < 0) return false;
    }

    final slot = _slots[chosenIndex];
    slot
      ..active = true
      ..text = text
      ..x = x
      ..y = y
      ..riseSpeed = riseSpeed
      ..age = 0.0
      ..lifetime = clampedLifetime
      ..color = color
      ..outlineColor = outlineColor
      ..fontSize = fontSize
      .._needsLayout = true;
    return true;
  }

  /// Advances active floating text slots in place.
  void update(double dt) {
    if (_activeCount == 0 || dt <= 0.0) return;

    for (var i = 0; i < maxSlots; i++) {
      final slot = _slots[i];
      if (!slot.active) continue;

      slot.age += dt;
      if (slot.age >= slot.lifetime) {
        slot.active = false;
        _activeCount--;
        continue;
      }

      slot.y -= slot.riseSpeed * dt;
    }
  }

  /// Renders active popups with quick scale-in and smooth fade-out.
  void render(Canvas canvas) {
    if (_activeCount == 0) return;

    for (var i = 0; i < maxSlots; i++) {
      final slot = _slots[i];
      if (!slot.active) continue;

      slot._layoutIfNeeded();
      final progress = (slot.age / slot.lifetime).clamp(0.0, 1.0);

      // Quick pop scale over first 25%, then settle to 1.0.
      final scale = progress < 0.25
          ? 0.85 + (progress / 0.25) * 0.23
          : progress < 0.45
          ? 1.08 - ((progress - 0.25) / 0.20) * 0.08
          : 1.0;

      // Hold full opacity for first 60%, fade cleanly over remaining 40%.
      final alpha = progress < 0.60
          ? 1.0
          : (1.0 - (progress - 0.60) / 0.40).clamp(0.0, 1.0);
      if (alpha <= 0.01) continue;

      canvas.save();
      canvas.translate(slot.x, slot.y);
      canvas.scale(scale, scale);

      final drawOffset = Offset(-slot._halfWidth, -slot._halfHeight);
      if (alpha < 0.99) {
        _layerPaint.color = Color.fromRGBO(255, 255, 255, alpha);
        canvas.saveLayer(
          Rect.fromLTWH(
            -slot._halfWidth - 6.0,
            -slot._halfHeight - 6.0,
            slot._fillPainter.width + 12.0,
            slot._fillPainter.height + 12.0,
          ),
          _layerPaint,
        );
        slot._strokePainter.paint(canvas, drawOffset);
        slot._fillPainter.paint(canvas, drawOffset);
        canvas.restore();
      } else {
        slot._strokePainter.paint(canvas, drawOffset);
        slot._fillPainter.paint(canvas, drawOffset);
      }
      canvas.restore();
    }
  }

  /// Clears all active floating popups immediately without reallocating.
  void clear() {
    for (var i = 0; i < maxSlots; i++) {
      _slots[i].active = false;
    }
    _activeCount = 0;
    _nextSearchIndex = 0;
  }
}
