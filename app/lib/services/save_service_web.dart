import 'dart:convert';

// ignore: depend_on_referenced_packages
import 'package:web/web.dart' as web;

import '../core/save_data.dart';
import '../core/service_ports.dart';

/// Web persistence implementing [SavePort] over `window.localStorage` with
/// primary and backup keys for corrupt-payload recovery.
final class WebSaveService implements SavePort {
  final String primaryKey;
  final String backupKey;
  final String defaultDisplayName;
  final void Function(Object error, StackTrace stack)? onError;

  bool _lastLoadRecoveredFromBackup = false;
  bool _lastLoadFellBackToInitial = false;

  WebSaveService({
    this.primaryKey = 'kubosnap_save_v1',
    this.backupKey = 'kubosnap_save_v1_bak',
    this.defaultDisplayName = 'Player-1000',
    this.onError,
  });

  bool get lastLoadRecoveredFromBackup => _lastLoadRecoveredFromBackup;
  bool get lastLoadFellBackToInitial => _lastLoadFellBackToInitial;

  @override
  Future<SaveData> load() async {
    _lastLoadRecoveredFromBackup = false;
    _lastLoadFellBackToInitial = false;

    try {
      final storage = web.window.localStorage;
      final primaryRaw = storage.getItem(primaryKey);
      final parsedPrimary = _tryParse(primaryRaw);
      if (parsedPrimary != null) {
        return parsedPrimary;
      }

      final backupRaw = storage.getItem(backupKey);
      final parsedBackup = _tryParse(backupRaw);
      if (parsedBackup != null) {
        _lastLoadRecoveredFromBackup = true;
        return parsedBackup;
      }
    } catch (error, stack) {
      onError?.call(error, stack);
    }

    _lastLoadFellBackToInitial = true;
    return SaveData.initial(defaultDisplayName: defaultDisplayName);
  }

  @override
  Future<void> save(SaveData data) async {
    try {
      final storage = web.window.localStorage;
      final existing = storage.getItem(primaryKey);
      if (existing != null && existing.isNotEmpty) {
        storage.setItem(backupKey, existing);
      }
      storage.setItem(primaryKey, jsonEncode(data.toJson()));
    } catch (error, stack) {
      onError?.call(error, stack);
      rethrow;
    }
  }

  @override
  Future<void> delete() async {
    try {
      final storage = web.window.localStorage;
      storage.removeItem(primaryKey);
      storage.removeItem(backupKey);
    } catch (error, stack) {
      onError?.call(error, stack);
    }
  }

  SaveData? _tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = decoded.map((k, v) => MapEntry(k.toString(), v));
      return SaveData.fromJson(map);
    } catch (error, stack) {
      onError?.call(error, stack);
      return null;
    }
  }
}

/// Platform factory resolved on Flutter Web targets.
SavePort createPlatformSaveService({
  String defaultDisplayName = 'Player-1000',
}) {
  return WebSaveService(defaultDisplayName: defaultDisplayName);
}
