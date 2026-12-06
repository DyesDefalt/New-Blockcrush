import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'tuning.dart';

/// Weekly league tiers ordered from lowest to highest (`docs/10` §3.1).
enum LeagueTier {
  bronze,
  silver,
  gold,
  platinum,
  diamond;

  String get wireName => name;

  static LeagueTier fromWireName(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final tier in values) {
      if (tier.name == normalized) return tier;
    }
    return LeagueTier.bronze;
  }

  /// Initial tier placement after first 3 runs (`docs/10` §3.1).
  static LeagueTier placementForBestScore(int bestScore) {
    if (bestScore >= 50000) return LeagueTier.diamond;
    if (bestScore >= 30000) return LeagueTier.platinum;
    if (bestScore >= 15000) return LeagueTier.gold;
    if (bestScore >= 5000) return LeagueTier.silver;
    return LeagueTier.bronze;
  }

  LeagueTier promote() {
    if (index >= values.length - 1) return this;
    return values[index + 1];
  }

  LeagueTier demote() {
    if (index <= 0) return this;
    return values[index - 1];
  }
}

/// End-of-season league movement action (`docs/10` §3.3).
enum SeasonOutcomeAction { promote, stay, demote, inactive }

/// Replay validation state on server-backed leaderboard entries.
enum ReplayVerificationStatus {
  pending,
  verified,
  rejected;

  static ReplayVerificationStatus fromWireName(String raw) {
    for (final v in values) {
      if (v.name == raw.toLowerCase()) return v;
    }
    return ReplayVerificationStatus.pending;
  }
}

/// Single row in a Weekly League or Daily Challenge leaderboard.
final class LeaderboardEntry {
  final String uid;
  final String displayName;
  final int score;
  final DateTime submittedAtUtc;
  final int rescues;
  final int lines;
  final bool isBot;
  final bool optedOut;
  final bool banned;
  final ReplayVerificationStatus replayStatus;
  final String avatarId;
  final int? rank;

  const LeaderboardEntry({
    required this.uid,
    required this.displayName,
    required this.score,
    required this.submittedAtUtc,
    this.rescues = 0,
    this.lines = 0,
    this.isBot = false,
    this.optedOut = false,
    this.banned = false,
    this.replayStatus = ReplayVerificationStatus.verified,
    this.avatarId = 'geometric_0',
    this.rank,
  });

  /// Immutable bot disclosure label (`docs/10` §9.1 & §9.5).
  ///
  /// Always `'Pacer'` when [isBot] is true, and never configurable or removable.
  String? get botLabel => isBot ? Tuning.pacerLabel : null;

  LeaderboardEntry copyWith({
    String? displayName,
    int? score,
    DateTime? submittedAtUtc,
    int? rescues,
    int? lines,
    bool? optedOut,
    bool? banned,
    ReplayVerificationStatus? replayStatus,
    String? avatarId,
    int? rank,
  }) {
    return LeaderboardEntry(
      uid: uid,
      displayName: displayName ?? this.displayName,
      score: score ?? this.score,
      submittedAtUtc: submittedAtUtc ?? this.submittedAtUtc,
      rescues: rescues ?? this.rescues,
      lines: lines ?? this.lines,
      isBot: isBot,
      optedOut: optedOut ?? this.optedOut,
      banned: banned ?? this.banned,
      replayStatus: replayStatus ?? this.replayStatus,
      avatarId: avatarId ?? this.avatarId,
      rank: rank ?? this.rank,
    );
  }
}

/// 5-step deterministic tie-breaker comparator (`docs/10` §3.2):
/// 1. Score DESC
/// 2. Submitted timestamp ASC (earlier wins)
/// 3. Rescues ASC (fewer rescues wins)
/// 4. Lines cleared DESC (more lines wins)
/// 5. SHA-256(uid) ASC (stable tie-breaker)
int compareLeaderboardEntries(LeaderboardEntry a, LeaderboardEntry b) {
  final cmpScore = b.score.compareTo(a.score);
  if (cmpScore != 0) return cmpScore;

  final cmpTime = a.submittedAtUtc.toUtc().microsecondsSinceEpoch.compareTo(
    b.submittedAtUtc.toUtc().microsecondsSinceEpoch,
  );
  if (cmpTime != 0) return cmpTime;

  final cmpRescues = a.rescues.compareTo(b.rescues);
  if (cmpRescues != 0) return cmpRescues;

  final cmpLines = b.lines.compareTo(a.lines);
  if (cmpLines != 0) return cmpLines;

  final hashA = sha256.convert(utf8.encode(a.uid)).toString();
  final hashB = sha256.convert(utf8.encode(b.uid)).toString();
  return hashA.compareTo(hashB);
}

/// Sorts entries using [compareLeaderboardEntries] and assigns 1-based ranks.
List<LeaderboardEntry> rankLeaderboardEntries(
  Iterable<LeaderboardEntry> entries,
) {
  final sorted = [
    for (final e in entries)
      if (!e.banned && !e.optedOut) e,
  ]..sort(compareLeaderboardEntries);

  return List<LeaderboardEntry>.unmodifiable([
    for (var i = 0; i < sorted.length; i++) sorted[i].copyWith(rank: i + 1),
  ]);
}

/// Evaluates promotion/demotion outcome at season end (`docs/10` §3.3).
SeasonOutcomeAction evaluateSeasonAction({
  required int rank,
  required LeagueTier tier,
  required bool active,
}) {
  if (!active || rank <= 0) return SeasonOutcomeAction.inactive;
  if (rank <= Tuning.leaguePromoteRankMax) {
    return tier == LeagueTier.diamond
        ? SeasonOutcomeAction.stay
        : SeasonOutcomeAction.promote;
  }
  if (rank >= Tuning.leagueDemoteRankMin) {
    return tier == LeagueTier.bronze
        ? SeasonOutcomeAction.stay
        : SeasonOutcomeAction.demote;
  }
  return SeasonOutcomeAction.stay;
}

/// Computes next season tier given [rank], current [tier], and [active] status.
LeagueTier nextTierForSeasonOutcome({
  required int rank,
  required LeagueTier tier,
  required bool active,
}) {
  final action = evaluateSeasonAction(rank: rank, tier: tier, active: active);
  return switch (action) {
    SeasonOutcomeAction.promote => tier.promote(),
    SeasonOutcomeAction.demote => tier.demote(),
    SeasonOutcomeAction.stay || SeasonOutcomeAction.inactive => tier,
  };
}

/// Exact Weekly League coin reward table (`docs/10` §3.4).
///
/// Returns `0` for bots, opted-out players, inactive players, or out-of-range ranks.
int leagueCoinReward({
  required LeagueTier tier,
  required int rank,
  bool isBot = false,
  bool optedOut = false,
  bool active = true,
}) {
  if (isBot ||
      optedOut ||
      !active ||
      rank < 1 ||
      rank > Tuning.leagueCohortSize) {
    return 0;
  }
  final bucket = rank == 1
      ? 0
      : rank <= 3
      ? 1
      : rank <= 10
      ? 2
      : rank <= 40
      ? 3
      : 4;
  const table = <LeagueTier, List<int>>{
    LeagueTier.bronze: [150, 100, 75, 50, 25],
    LeagueTier.silver: [250, 175, 125, 75, 40],
    LeagueTier.gold: [400, 300, 200, 100, 50],
    LeagueTier.platinum: [600, 450, 300, 150, 75],
    LeagueTier.diamond: [900, 700, 450, 200, 100],
  };
  return table[tier]![bucket];
}

/// Computes player's top percentile (1..100) for Daily Challenge display.
int computeTopPercentile({required int rank, required int totalPlayers}) {
  if (totalPlayers <= 0 || rank <= 0) return 100;
  final clampedRank = rank.clamp(1, totalPlayers);
  final pct = ((clampedRank * 100) / totalPlayers).ceil();
  return pct.clamp(1, 100);
}

/// Validation result for player display names (`docs/10` §10).
final class DisplayNameValidationResult {
  final bool valid;
  final String sanitized;
  final String? reason;

  const DisplayNameValidationResult({
    required this.valid,
    required this.sanitized,
    this.reason,
  });
}

/// Display name validator and sanitizer enforcing `docs/10` §10 rules:
/// - Max 14 characters
/// - Blocks profanity (EN + ID), URLs, phone numbers, and impersonation
/// - Defaults to `Player-XXXX`
abstract final class DisplayNameValidator {
  static final RegExp _controlChars = RegExp(r'[\x00-\x1F\x7F]');
  static final RegExp _allowedChars = RegExp(r'^[A-Za-z0-9 _\-]+$');
  static final RegExp _urlPattern = RegExp(
    r'(https?://|www\.|\.(com|net|org|id|io|co|gg|me|xyz|tv|app)\b)',
    caseSensitive: false,
  );
  static final RegExp _phoneDigitsPattern = RegExp(r'(?:\D*\d){7,}');

  static const Set<String> _blockedTerms = {
    // Profanity (EN & ID)
    'fuck',
    'fack',
    'fck',
    'fuk',
    'fuq',
    'phuck',
    'shit',
    'bitch',
    'asshole',
    'cunt',
    'dick',
    'porn',
    'nazi',
    'rape',
    'pussy',
    'bastard',
    'slut',
    'whore',
    'nigger',
    'faggot',
    'anjing',
    'bangsat',
    'bajingan',
    'kontol',
    'memek',
    'ngentot',
    'jancok',
    'jancuk',
    'tolol',
    'goblok',
    'pantek',
    'brengsek',
    'kimak',
    'perek',
    'lonte',
    // Impersonation / official / pacer spoofing
    'admin',
    'moderator',
    'official',
    'staff',
    'support',
    'system',
    'kubosnap',
    'blockcrush',
    'developer',
    'gamemaster',
    'pacer',
  };

  static final RegExp _shortStaffRolePattern = RegExp(r'^(mod|dev|gm)$');

  /// Normalizes leetspeak substitutions (`0->o, 1->i, 3->e, 4->a, 5->s, 7->t,
  /// @->a, $->s`) and collapses separators/punctuation for profanity &
  /// impersonation matching (`RT-14`, parity with backend `moderation.ts`).
  static String normalizeForModeration(String raw) {
    final lower = raw.toLowerCase();
    final buffer = StringBuffer();
    for (var i = 0; i < lower.length; i++) {
      final ch = lower[i];
      final mapped = switch (ch) {
        '0' => 'o',
        '1' => 'i',
        '3' => 'e',
        '4' => 'a',
        '5' => 's',
        '7' => 't',
        '@' => 'a',
        r'$' => 's',
        _ => ch,
      };
      final code = mapped.codeUnitAt(0);
      if (code >= 97 && code <= 122) {
        buffer.write(mapped);
      }
    }
    return buffer.toString();
  }

  static String defaultAnonymousName(int fourDigitSeed) {
    final normalized = (fourDigitSeed >= 1000 && fourDigitSeed <= 9999)
        ? fourDigitSeed
        : (fourDigitSeed.abs() % 9000) + 1000;
    return 'Player-$normalized';
  }

  static DisplayNameValidationResult validate(String raw) {
    final trimmed = raw
        .replaceAll(_controlChars, '')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
    if (trimmed.isEmpty) {
      return const DisplayNameValidationResult(
        valid: false,
        sanitized: '',
        reason: 'EMPTY_NAME',
      );
    }
    if (trimmed.length > Tuning.displayNameMaxLength) {
      return DisplayNameValidationResult(
        valid: false,
        sanitized: trimmed.substring(0, Tuning.displayNameMaxLength),
        reason: 'TOO_LONG',
      );
    }
    if (_urlPattern.hasMatch(trimmed)) {
      return const DisplayNameValidationResult(
        valid: false,
        sanitized: '',
        reason: 'URL_BLOCKED',
      );
    }
    if (_phoneDigitsPattern.hasMatch(trimmed)) {
      return const DisplayNameValidationResult(
        valid: false,
        sanitized: '',
        reason: 'PHONE_BLOCKED',
      );
    }
    if (!_allowedChars.hasMatch(trimmed)) {
      return const DisplayNameValidationResult(
        valid: false,
        sanitized: '',
        reason: 'INVALID_CHARACTERS',
      );
    }
    final compactLower = trimmed.toLowerCase().replaceAll(
      RegExp(r'[\s_\-]'),
      '',
    );
    final leetNormalized = normalizeForModeration(trimmed);
    if (_shortStaffRolePattern.hasMatch(compactLower) ||
        _shortStaffRolePattern.hasMatch(leetNormalized)) {
      return const DisplayNameValidationResult(
        valid: false,
        sanitized: '',
        reason: 'BLOCKED_TERM',
      );
    }
    for (final term in _blockedTerms) {
      if (compactLower.contains(term) || leetNormalized.contains(term)) {
        return const DisplayNameValidationResult(
          valid: false,
          sanitized: '',
          reason: 'BLOCKED_TERM',
        );
      }
    }
    return DisplayNameValidationResult(valid: true, sanitized: trimmed);
  }

  static String sanitizeOrDefault(String raw, {int fallbackDigits = 1000}) {
    final res = validate(raw);
    return res.valid ? res.sanitized : defaultAnonymousName(fallbackDigits);
  }
}
