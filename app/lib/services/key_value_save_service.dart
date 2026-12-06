import 'dart:convert';

import '../core/save_data.dart';
import '../core/service_ports.dart';

/// Minimal synchronous key-value storage abstraction mirroring browser
/// `window.localStorage` so Web persistence logic can be verified on Dart VM.
abstract interface class KeyValueStorage {
  String? getItem(String key);
  void setItem(String key, String value);
  void removeItem(String key);
}

/// Resilient [SavePort] over a synchronous [KeyValueStorage] (e.g. Web
/// `localStorage`) with primary/backup keys and an in-memory fallback copy.
///
/// When storage writes throw (e.g. Safari private browsing or quota exceeded),
/// [save] records the error via [onError] without throwing and keeps the latest
/// serialized payload in memory so `boot()` never crashes or skips Age Gate /
/// Consent gates.
final class KeyValueSaveService implements SavePort {
  final KeyValueStorage storage;
  final String primaryKey;
  final String backupKey;
  final String defaultDisplayName;
  final void Function(Object error, StackTrace stack)? onError;

  String? _memoryPrimary;
  String? _memoryBackup;
  bool _lastLoadRecoveredFromBackup = false;
  bool _lastLoadFellBackToInitial = false;
  bool _lastSaveUsedMemoryFallback = false;

  KeyValueSaveService({
    required this.storage,
    this.primaryKey = 'kubosnap_save_v1',
    this.backupKey = 'kubosnap_save_v1_bak',
    this.defaultDisplayName = 'Player-1000',
    this.onError,
  });

  bool get lastLoadRecoveredFromBackup => _lastLoadRecoveredFromBackup;
  bool get lastLoadFellBackToInitial => _lastLoadFellBackToInitial;
  bool get lastSaveUsedMemoryFallback => _lastSaveUsedMemoryFallback;

  @override
  Future<SaveData> load() async {
    _lastLoadRecoveredFromBackup = false;
    _lastLoadFellBackToInitial = false;

    // If the latest save fell back to memory (storage quota / private mode),
    // prefer the fresher in-memory snapshot before reading stale storage.
    if (_lastSaveUsedMemoryFallback) {
      final memPrimary = _tryParse(_memoryPrimary);
      if (memPrimary != null) return memPrimary;
      final memBackup = _tryParse(_memoryBackup);
      if (memBackup != null) {
        _lastLoadRecoveredFromBackup = true;
        return memBackup;
      }
    }

    try {
      final primaryRaw = storage.getItem(primaryKey);
      final parsedPrimary = _tryParse(primaryRaw);
      if (parsedPrimary != null) {
        _memoryPrimary = primaryRaw;
        return parsedPrimary;
      }

      final backupRaw = storage.getItem(backupKey);
      final parsedBackup = _tryParse(backupRaw);
      if (parsedBackup != null) {
        _lastLoadRecoveredFromBackup = true;
        _memoryPrimary = backupRaw;
        return parsedBackup;
      }
    } catch (error, stack) {
      onError?.call(error, stack);
    }

    final memPrimary = _tryParse(_memoryPrimary);
    if (memPrimary != null) {
      return memPrimary;
    }
    final memBackup = _tryParse(_memoryBackup);
    if (memBackup != null) {
      _lastLoadRecoveredFromBackup = true;
      return memBackup;
    }

    _lastLoadFellBackToInitial = true;
    return SaveData.initial(defaultDisplayName: defaultDisplayName);
  }

  @override
  Future<void> save(SaveData data) async {
    final encoded = jsonEncode(data.toJson());
    if (_memoryPrimary != null && _memoryPrimary!.isNotEmpty) {
      _memoryBackup = _memoryPrimary;
    }
    _memoryPrimary = encoded;

    try {
      final existing = storage.getItem(primaryKey);
      if (existing != null && existing.isNotEmpty) {
        try {
          storage.setItem(backupKey, existing);
        } catch (backupError, backupStack) {
          onError?.call(backupError, backupStack);
        }
      }
      storage.setItem(primaryKey, encoded);
      _lastSaveUsedMemoryFallback = false;
    } catch (error, stack) {
      _lastSaveUsedMemoryFallback = true;
      onError?.call(error, stack);
    }
  }

  @override
  Future<void> delete() async {
    _memoryPrimary = null;
    _memoryBackup = null;
    _lastSaveUsedMemoryFallback = false;

    try {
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
