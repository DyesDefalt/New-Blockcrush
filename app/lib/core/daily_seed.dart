import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'bitmask64.dart';
import 'tuning.dart';

/// Deterministic Daily Challenge seed and UTC+7 calendar utilities.
abstract final class DailySeed {
  static const Duration utcPlus7Offset = Duration(hours: 7);

  /// Converts [utcNow] to the canonical `YYYY-MM-DD` date string in UTC+7 (`Asia/Jakarta`).
  static String utcPlus7DateString(DateTime utcNow) {
    final wib = utcNow.toUtc().add(utcPlus7Offset);
    final year = wib.year.toString().padLeft(4, '0');
    final month = wib.month.toString().padLeft(2, '0');
    final day = wib.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Computes the deterministic 64-bit Daily Challenge seed from
  /// `SHA-256("$salt$dateYyyyMmDd")` taking the first 8 bytes big-endian.
  static BitMask64 computeDailySeed(
    String dateYyyyMmDd, {
    String salt = Tuning.dailySalt,
  }) {
    final input = utf8.encode('$salt$dateYyyyMmDd');
    final digest = sha256.convert(input).bytes;
    return BitMask64.fromBigEndianBytes(digest, 0);
  }

  /// Computes the ISO 8601 week season identifier (`"YYYY-Www"`) in UTC+7.
  ///
  /// Weekly seasons run Monday 00:00 through Sunday 23:59 UTC+7 (`docs/10` §3.1).
  static String utcPlus7SeasonId(DateTime utcNow) {
    final wib = utcNow.toUtc().add(utcPlus7Offset);
    final dateOnly = DateTime.utc(wib.year, wib.month, wib.day);
    // ISO week date: Thursday of the current week determines the ISO week-year.
    final thursday = dateOnly.add(Duration(days: 4 - dateOnly.weekday));
    final isoYear = thursday.year;
    final jan1 = DateTime.utc(isoYear, 1, 1);
    final dayOfYear = thursday.difference(jan1).inDays + 1;
    final weekNumber = ((dayOfYear - 1) ~/ 7) + 1;
    final yearStr = isoYear.toString().padLeft(4, '0');
    final weekStr = weekNumber.toString().padLeft(2, '0');
    return '$yearStr-W$weekStr';
  }

  /// Returns the UTC timestamp of the next Monday 00:00 UTC+7 rollover.
  static DateTime nextSeasonResetUtc(DateTime utcNow) {
    final wib = utcNow.toUtc().add(utcPlus7Offset);
    final daysUntilMonday = (8 - wib.weekday) % 7;
    final addDays = daysUntilMonday == 0 ? 7 : daysUntilMonday;
    final nextMondayWib = DateTime.utc(wib.year, wib.month, wib.day + addDays);
    return nextMondayWib.subtract(utcPlus7Offset);
  }
}

/// Top-level convenience matching spec naming.
String utcPlus7DateString(DateTime utcNow) =>
    DailySeed.utcPlus7DateString(utcNow);

/// Top-level convenience matching spec naming.
BitMask64 computeDailySeed(
  String dateYyyyMmDd, {
  String salt = Tuning.dailySalt,
}) =>
    DailySeed.computeDailySeed(dateYyyyMmDd, salt: salt);
