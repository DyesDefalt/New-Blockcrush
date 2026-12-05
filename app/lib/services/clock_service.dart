import '../core/service_ports.dart';

/// Production [ClockPort] backed by the system wall clock.
final class SystemClockService implements ClockPort {
  const SystemClockService();

  @override
  DateTime get utcNow => DateTime.now().toUtc();

  @override
  DateTime get localNow => DateTime.now();
}

/// Deterministic, manually advanceable [ClockPort] for tests.
///
/// Defaults [localOffset] to UTC+7 (`Asia/Jakarta`) so daily reset and
/// Weekly League rollover tests run identically regardless of host timezone.
final class FakeClockService implements ClockPort {
  DateTime _utcNow;
  Duration _localOffset;

  FakeClockService({
    DateTime? initialUtc,
    this._localOffset = const Duration(hours: 7),
  }) : _utcNow = (initialUtc ?? DateTime.utc(2026, 12, 5, 12, 0, 0)).toUtc();

  @override
  DateTime get utcNow => _utcNow;

  @override
  DateTime get localNow {
    final shifted = _utcNow.add(_localOffset);
    return DateTime(
      shifted.year,
      shifted.month,
      shifted.day,
      shifted.hour,
      shifted.minute,
      shifted.second,
      shifted.millisecond,
      shifted.microsecond,
    );
  }

  /// Formats [localNow] as canonical `YYYY-MM-DD` for local daily counters.
  String get localDateString {
    final local = localNow;
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Advances both UTC and local clocks by [delta].
  void advance(Duration delta) {
    _utcNow = _utcNow.add(delta);
  }

  /// Sets the clock to an explicit UTC instant.
  void setUtc(DateTime utc) {
    _utcNow = utc.toUtc();
  }

  /// Updates the simulated local timezone offset.
  void setLocalOffset(Duration offset) {
    _localOffset = offset;
  }
}
