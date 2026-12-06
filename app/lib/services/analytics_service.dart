import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../core/service_ports.dart';
import '../core/tuning.dart';

/// Immutable scrubbed telemetry record held in the offline buffer or emitted.
final class AnalyticsEventRecord {
  final String name;
  final Map<String, Object> parameters;
  final DateTime recordedAtUtc;

  const AnalyticsEventRecord({
    required this.name,
    required this.parameters,
    required this.recordedAtUtc,
  });
}

/// Hard PII scrubber enforcing `docs/06` §9 & `docs/02` §7.2.
///
/// Drops sensitive keys (`email`, `phone`, `name`, `displayName`, `display_name`,
/// `advertisingId`, `adId`, `ip`, etc.) and email/IPv4 string values before any
/// event enters the buffer or leaves the device.
abstract final class AnalyticsPiiScrubber {
  static const Set<String> _blockedNormalizedKeys = {
    'email',
    'emailaddress',
    'phone',
    'phonenumber',
    'mobile',
    'name',
    'fullname',
    'firstname',
    'lastname',
    'displayname',
    'username',
    'advertisingid',
    'adid',
    'idfa',
    'gaid',
    'aaid',
    'ip',
    'ipaddress',
    'devicename',
    'deviceid',
    'imei',
    'macaddress',
    'ssn',
    'password',
    'purchasetoken',
    'receipt',
  };

  static final RegExp _emailValuePattern = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );
  static final RegExp _ipv4ValuePattern = RegExp(r'^(?:\d{1,3}\.){3}\d{1,3}$');

  static String _normalizeKey(String key) =>
      key.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  /// Returns true if [key] is disallowed as potential PII.
  static bool isBlockedKey(String key) {
    final normalized = _normalizeKey(key);
    return _blockedNormalizedKeys.contains(normalized);
  }

  /// Returns a new unmodifiable map with all PII keys, PII-shaped values, and
  /// nulls removed.
  static Map<String, Object> scrub(Map<String, Object?> raw) {
    final cleaned = <String, Object>{};
    raw.forEach((key, value) {
      if (value == null) return;
      if (isBlockedKey(key)) return;
      if (value is String) {
        final trimmed = value.trim();
        if (_emailValuePattern.hasMatch(trimmed) ||
            _ipv4ValuePattern.hasMatch(trimmed)) {
          return;
        }
        cleaned[key] = trimmed;
      } else if (value is num || value is bool) {
        cleaned[key] = value;
      } else {
        final str = value.toString();
        if (!_emailValuePattern.hasMatch(str) &&
            !_ipv4ValuePattern.hasMatch(str)) {
          cleaned[key] = str;
        }
      }
    });
    return Map<String, Object>.unmodifiable(cleaned);
  }
}

/// Shared base implementing PII scrubbing, standard context fields, and the
/// 50-event offline ring buffer (`Tuning.analyticsOfflineBufferMax`).
abstract base class BufferedAnalyticsService implements AnalyticsPort {
  final String sessionId;
  final String appVersion;
  final String platform;
  final int maxBufferSize;

  String _locale;
  bool _isOnline;
  bool _consentGranted;
  bool _isChildAccount;
  int _droppedEventCount = 0;

  final ListQueue<AnalyticsEventRecord> _buffer =
      ListQueue<AnalyticsEventRecord>();

  BufferedAnalyticsService({
    String? sessionId,
    this.appVersion = '1.0.0',
    String? platform,
    this._locale = 'id',
    this._isOnline = true,
    this._consentGranted = false,
    this._isChildAccount = false,
    this.maxBufferSize = Tuning.analyticsOfflineBufferMax,
  }) : sessionId = sessionId ?? _generateSessionId(),
       platform = platform ?? _detectPlatform();

  bool get isOnline => _isOnline;
  bool get consentGranted => _consentGranted;
  bool get isChildAccount => _isChildAccount;
  bool get isCollectionAllowed => _consentGranted && !_isChildAccount;
  String get locale => _locale;
  int get droppedEventCount => _droppedEventCount;
  List<AnalyticsEventRecord> get bufferedEvents =>
      List<AnalyticsEventRecord>.unmodifiable(_buffer);

  void setOnline(bool online) {
    _isOnline = online;
  }

  void setLocale(String locale) {
    _locale = locale;
  }

  @override
  void setConsentGranted(bool granted) {
    _consentGranted = granted;
  }

  @override
  void setChildAccount(bool isChild) {
    _isChildAccount = isChild;
    if (_isChildAccount) {
      _buffer.clear();
    }
  }

  @override
  void logEvent(String name, [Map<String, Object?> parameters = const {}]) {
    // Under-13 accounts never record or forward behavioral analytics.
    if (_isChildAccount) return;

    final scrubbed = AnalyticsPiiScrubber.scrub(parameters);
    final enriched = Map<String, Object>.unmodifiable({
      ...scrubbed,
      'session_id': sessionId,
      'app_version': appVersion,
      'platform': platform,
      'locale': _locale,
      'is_online': _isOnline,
      'consent_state': isCollectionAllowed ? 'granted' : 'denied',
    });

    final record = AnalyticsEventRecord(
      name: name,
      parameters: enriched,
      recordedAtUtc: DateTime.now().toUtc(),
    );

    if (_isOnline && isCollectionAllowed) {
      if (_buffer.isNotEmpty) {
        _enqueue(record);
        unawaited(flush());
      } else {
        unawaited(_emitWithFallback(record));
      }
    } else {
      _enqueue(record);
    }
  }

  @override
  Future<void> flush() async {
    if (!_isOnline || !isCollectionAllowed || _buffer.isEmpty) return;

    while (_buffer.isNotEmpty && _isOnline && isCollectionAllowed) {
      final next = _buffer.removeFirst();
      final sent = await emitRecord(next);
      if (!sent) {
        // Put failed item back at the front (respecting max buffer size) and stop.
        if (_buffer.length >= maxBufferSize) {
          _buffer.removeLast();
          _droppedEventCount++;
        }
        _buffer.addFirst(next);
        break;
      }
    }
  }

  Future<void> _emitWithFallback(AnalyticsEventRecord record) async {
    final sent = await emitRecord(record);
    if (!sent) {
      _enqueue(record);
    }
  }

  void _enqueue(AnalyticsEventRecord record) {
    if (maxBufferSize <= 0) {
      _droppedEventCount++;
      return;
    }
    while (_buffer.length >= maxBufferSize) {
      _buffer.removeFirst();
      _droppedEventCount++;
    }
    _buffer.addLast(record);
  }

  /// Subclasses deliver [record] to their sink and return `true` on success.
  Future<bool> emitRecord(AnalyticsEventRecord record);

  static String _generateSessionId() => generateSessionId();

  /// Generates a `dart2js`-safe 64-bit hex session ID using four 16-bit chunks
  /// (`1 << 16`) so Web builds never hit 32-bit JS shift truncation (`1 << 32 == 0`).
  static String generateSessionId([Random? random]) {
    final rng = random ?? Random();
    final buf = StringBuffer('sess_');
    for (var i = 0; i < 4; i++) {
      buf.write(rng.nextInt(1 << 16).toRadixString(16).padLeft(4, '0'));
    }
    return buf.toString();
  }

  static String _detectPlatform() {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform.name;
  }
}

/// Offline-safe Firebase Analytics adapter implementing [AnalyticsPort].
final class FirebaseAnalyticsService extends BufferedAnalyticsService {
  final FirebaseAnalytics? _injected;
  final void Function(Object error, StackTrace stack)? onError;

  FirebaseAnalytics? _client;

  FirebaseAnalyticsService({
    FirebaseAnalytics? analytics,
    super.sessionId,
    super.appVersion,
    super.platform,
    super.locale,
    super.isOnline,
    super.consentGranted,
    super.isChildAccount,
    super.maxBufferSize,
    this.onError,
  }) : _injected = analytics;

  FirebaseAnalytics? _resolveClient() {
    if (_client != null) return _client;
    if (_injected != null) {
      _client = _injected;
      return _client;
    }
    if (Firebase.apps.isEmpty) return null;
    try {
      _client = FirebaseAnalytics.instance;
      return _client;
    } catch (error, stack) {
      onError?.call(error, stack);
      return null;
    }
  }

  void _syncCollectionEnabled() {
    final client = _resolveClient();
    if (client != null) {
      unawaited(
        client.setAnalyticsCollectionEnabled(isCollectionAllowed).catchError((
          Object err,
          StackTrace st,
        ) {
          onError?.call(err, st);
        }),
      );
    }
  }

  @override
  void setConsentGranted(bool granted) {
    super.setConsentGranted(granted);
    _syncCollectionEnabled();
  }

  @override
  void setChildAccount(bool isChild) {
    super.setChildAccount(isChild);
    _syncCollectionEnabled();
  }

  @override
  Future<bool> emitRecord(AnalyticsEventRecord record) async {
    if (!isCollectionAllowed) return false;
    final client = _resolveClient();
    if (client == null) {
      // Offline / Firebase uninitialized: keep safely buffered without crashing.
      return false;
    }
    try {
      // Firebase Analytics accepts String and num parameter values (convert bool -> 1/0).
      final firebaseParams = <String, Object>{};
      record.parameters.forEach((k, v) {
        if (v is bool) {
          firebaseParams[k] = v ? 1 : 0;
        } else if (v is num || v is String) {
          firebaseParams[k] = v;
        } else {
          firebaseParams[k] = v.toString();
        }
      });
      await client.logEvent(name: record.name, parameters: firebaseParams);
      return true;
    } catch (error, stack) {
      onError?.call(error, stack);
      return false;
    }
  }
}

/// Deterministic [AnalyticsPort] for unit and integration testing.
final class FakeAnalyticsService extends BufferedAnalyticsService {
  final List<AnalyticsEventRecord> emittedEvents = [];

  FakeAnalyticsService({
    super.sessionId = 'sess_test_0001',
    super.appVersion = '1.0.0',
    super.platform = 'test',
    super.locale = 'id',
    super.isOnline = true,
    super.consentGranted = false,
    super.isChildAccount = false,
    super.maxBufferSize = Tuning.analyticsOfflineBufferMax,
  });

  @override
  Future<bool> emitRecord(AnalyticsEventRecord record) async {
    if (!isCollectionAllowed) return false;
    emittedEvents.add(record);
    return true;
  }

  void clearEmitted() => emittedEvents.clear();
}
