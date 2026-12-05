import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/service_ports.dart';

/// Production [HapticPort] using Flutter's [HapticFeedback] channels.
///
/// Respects the in-app haptics toggle and safely no-ops on Web or unsupported
/// desktop/test environments.
final class PlatformHapticService implements HapticPort {
  bool _enabled;

  PlatformHapticService({this._enabled = true});

  bool get isEnabled => _enabled;

  @override
  void setEnabled(bool enabled) {
    _enabled = enabled;
  }

  @override
  Future<void> trigger(HapticPattern pattern) async {
    if (!_enabled || kIsWeb) return;
    try {
      switch (pattern) {
        case HapticPattern.light:
          await HapticFeedback.lightImpact();
        case HapticPattern.medium:
          await HapticFeedback.mediumImpact();
        case HapticPattern.heavy:
          await HapticFeedback.heavyImpact();
        case HapticPattern.error:
          await HapticFeedback.vibrate();
      }
    } catch (_) {
      // Headless tests or devices without vibrator hardware: graceful no-op.
    }
  }
}

/// Deterministic [HapticPort] recording triggered patterns for verification.
final class FakeHapticService implements HapticPort {
  bool _enabled;
  final List<HapticPattern> triggeredPatterns = [];

  FakeHapticService({this._enabled = true});

  bool get isEnabled => _enabled;

  @override
  void setEnabled(bool enabled) {
    _enabled = enabled;
  }

  @override
  Future<void> trigger(HapticPattern pattern) async {
    if (!_enabled) return;
    triggeredPatterns.add(pattern);
  }

  void clear() => triggeredPatterns.clear();
}
