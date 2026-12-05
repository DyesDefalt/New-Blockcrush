import 'dart:math' as math;
import 'dart:ui';

/// Mutable slot pre-allocated inside [ParticlePool].
final class ParticleSlot {
  bool active = false;
  double x = 0.0;
  double y = 0.0;
  double vx = 0.0;
  double vy = 0.0;
  double gravity = 320.0;
  double size = 6.0;
  double aspectRatio = 1.0;
  double angle = 0.0;
  double angularVelocity = 0.0;
  double age = 0.0;
  double lifetime = 0.35;
  Color color = const Color(0xFFFFFFFF);
}

/// Fixed-capacity object-pooled particle system with a hard cap of 120 active
/// particles (`docs/01` §6) and zero per-frame object allocations in
/// [update] / [render].
final class ParticlePool {
  static const int maxParticles = 120;

  static const Rect _unitRect = Rect.fromLTWH(-0.5, -0.5, 1.0, 1.0);

  final List<ParticleSlot> _slots = List<ParticleSlot>.generate(
    maxParticles,
    (_) => ParticleSlot(),
    growable: false,
  );

  final Paint _paint = Paint()..style = PaintingStyle.fill;

  int _activeCount = 0;
  int _nextSearchIndex = 0;
  int _rngState = 0x517CC1B7;

  int get capacity => maxParticles;
  int get activeCount => _activeCount;

  /// Spawns a particle into a pre-allocated slot.
  ///
  /// Never allocates a [ParticleSlot] and never exceeds [maxParticles].
  /// When the pool is full, recycles the oldest aged slot if one has already
  /// advanced past `age == 0`, otherwise drops cleanly and returns `false`.
  bool spawn({
    required double x,
    required double y,
    required double vx,
    required double vy,
    required Color color,
    double size = 6.0,
    double aspectRatio = 1.0,
    double lifetime = 0.35,
    double gravity = 340.0,
    double angle = 0.0,
    double angularVelocity = 0.0,
  }) {
    final safeLifetime = lifetime <= 0.01 ? 0.01 : lifetime;
    var chosenIndex = -1;

    if (_activeCount < maxParticles) {
      for (var i = 0; i < maxParticles; i++) {
        final idx = (_nextSearchIndex + i) % maxParticles;
        if (!_slots[idx].active) {
          chosenIndex = idx;
          _nextSearchIndex = (idx + 1) % maxParticles;
          break;
        }
      }
      if (chosenIndex < 0) return false;
      _activeCount++;
    } else {
      // Pool is at hard cap (120): recycle oldest aged slot if available,
      // otherwise drop cleanly without allocating.
      var oldestAge = 0.0;
      for (var i = 0; i < maxParticles; i++) {
        final slot = _slots[i];
        if (slot.age > oldestAge) {
          oldestAge = slot.age;
          chosenIndex = i;
        }
      }
      if (chosenIndex < 0) return false;
    }

    final slot = _slots[chosenIndex];
    slot
      ..active = true
      ..x = x
      ..y = y
      ..vx = vx
      ..vy = vy
      ..gravity = gravity
      ..size = size
      ..aspectRatio = aspectRatio
      ..angle = angle
      ..angularVelocity = angularVelocity
      ..age = 0.0
      ..lifetime = safeLifetime
      ..color = color;
    return true;
  }

  /// Spawns a radial burst of square block chips centered at `(centerX, centerY)`.
  void spawnCellBurst({
    required double centerX,
    required double centerY,
    required Color color,
    int count = 5,
    double baseSpeed = 140.0,
    double size = 6.0,
    double lifetime = 0.32,
  }) {
    for (var i = 0; i < count; i++) {
      final angle = _nextDouble() * math.pi * 2.0;
      final speed = baseSpeed * (0.45 + _nextDouble() * 0.75);
      final ok = spawn(
        x: centerX + (_nextDouble() - 0.5) * 10.0,
        y: centerY + (_nextDouble() - 0.5) * 10.0,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed - 45.0,
        color: color,
        size: size * (0.7 + _nextDouble() * 0.55),
        lifetime: lifetime * (0.8 + _nextDouble() * 0.35),
        gravity: 360.0,
        angle: _nextDouble() * math.pi,
        angularVelocity: (_nextDouble() - 0.5) * 10.0,
      );
      if (!ok) break;
    }
  }

  /// Spawns celebratory confetti ribbons across [spreadWidth].
  void spawnConfettiBurst({
    required double centerX,
    required double centerY,
    required List<Color> colors,
    int count = 36,
    double spreadWidth = 140.0,
  }) {
    if (colors.isEmpty) return;
    for (var i = 0; i < count; i++) {
      final color = colors[i % colors.length];
      final ok = spawn(
        x: centerX + (_nextDouble() - 0.5) * spreadWidth,
        y: centerY + (_nextDouble() - 0.5) * 28.0,
        vx: (_nextDouble() - 0.5) * 200.0,
        vy: -140.0 - _nextDouble() * 140.0,
        color: color,
        size: 5.5 + _nextDouble() * 3.5,
        aspectRatio: 1.75,
        lifetime: 0.36 + _nextDouble() * 0.14,
        gravity: 420.0,
        angle: _nextDouble() * math.pi,
        angularVelocity: (_nextDouble() - 0.5) * 14.0,
      );
      if (!ok) break;
    }
  }

  /// Advances all active particles in place with zero allocations.
  void update(double dt) {
    if (_activeCount == 0 || dt <= 0.0) return;

    for (var i = 0; i < maxParticles; i++) {
      final slot = _slots[i];
      if (!slot.active) continue;

      slot.age += dt;
      if (slot.age >= slot.lifetime) {
        slot.active = false;
        _activeCount--;
        continue;
      }

      slot.vy += slot.gravity * dt;
      slot.x += slot.vx * dt;
      slot.y += slot.vy * dt;
      slot.angle += slot.angularVelocity * dt;
    }
  }

  /// Renders all active particles using pre-allocated [_paint] and [_unitRect].
  void render(Canvas canvas) {
    if (_activeCount == 0) return;

    for (var i = 0; i < maxParticles; i++) {
      final slot = _slots[i];
      if (!slot.active) continue;

      final progress = slot.age / slot.lifetime;
      final fade = progress >= 1.0 ? 0.0 : 1.0 - progress;
      final scale = slot.size * (0.45 + 0.55 * fade);
      if (scale <= 0.25 || fade <= 0.01) continue;

      _paint.color = slot.color.withValues(alpha: slot.color.a * fade);

      canvas.save();
      canvas.translate(slot.x, slot.y);
      if (slot.angle != 0.0) {
        canvas.rotate(slot.angle);
      }
      canvas.scale(scale * slot.aspectRatio, scale);
      canvas.drawRect(_unitRect, _paint);
      canvas.restore();
    }
  }

  /// Deactivates all particle slots immediately without reallocating.
  void clear() {
    for (var i = 0; i < maxParticles; i++) {
      _slots[i].active = false;
    }
    _activeCount = 0;
    _nextSearchIndex = 0;
  }

  double _nextDouble() {
    // Lightweight 32-bit xorshift PRNG with zero object allocations.
    var x = _rngState;
    x ^= (x << 13) & 0xFFFFFFFF;
    x ^= (x >>> 17) & 0xFFFFFFFF;
    x ^= (x << 5) & 0xFFFFFFFF;
    _rngState = x == 0 ? 0x517CC1B7 : x;
    return (_rngState & 0x00FFFFFF) / 16777216.0;
  }
}
