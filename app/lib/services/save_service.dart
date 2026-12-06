import 'dart:convert';

import '../core/save_data.dart';
import '../core/service_ports.dart';
import 'save_service_io.dart'
    if (dart.library.js_interop) 'save_service_web.dart'
    as platform;

export 'key_value_save_service.dart';
export 'save_service_io.dart'
    if (dart.library.js_interop) 'save_service_web.dart';

/// Creates the appropriate platform [SavePort] (`FileSaveService` on IO,
/// `WebSaveService` on Web).
SavePort createSaveService({String defaultDisplayName = 'Player-1000'}) {
  return platform.createPlatformSaveService(
    defaultDisplayName: defaultDisplayName,
  );
}

/// Deterministic in-memory [SavePort] for fast unit/widget tests.
///
/// Serializes payloads through JSON + [SaveData.fromJson] so schema migrations
/// and backup recovery paths behave identically to disk/web persistence.
final class InMemorySaveService implements SavePort {
  final String defaultDisplayName;

  String? _primaryJson;
  String? _backupJson;
  int saveCount = 0;
  int loadCount = 0;
  int deleteCount = 0;
  bool lastLoadRecoveredFromBackup = false;

  InMemorySaveService({
    SaveData? initialData,
    this.defaultDisplayName = 'Player-1000',
  }) {
    if (initialData != null) {
      _primaryJson = jsonEncode(initialData.toJson());
    }
  }

  /// Injects raw JSON directly into the primary slot (e.g. legacy v0 or corrupt data).
  void writeRawPrimaryForTesting(String rawJson) {
    _primaryJson = rawJson;
  }

  /// Injects raw JSON directly into the backup slot.
  void writeRawBackupForTesting(String rawJson) {
    _backupJson = rawJson;
  }

  @override
  Future<SaveData> load() async {
    loadCount++;
    lastLoadRecoveredFromBackup = false;

    final primary = _tryDecode(_primaryJson);
    if (primary != null) return primary;

    final backup = _tryDecode(_backupJson);
    if (backup != null) {
      lastLoadRecoveredFromBackup = true;
      return backup;
    }

    return SaveData.initial(defaultDisplayName: defaultDisplayName);
  }

  @override
  Future<void> save(SaveData data) async {
    saveCount++;
    if (_primaryJson != null) {
      _backupJson = _primaryJson;
    }
    _primaryJson = jsonEncode(data.toJson());
  }

  @override
  Future<void> delete() async {
    deleteCount++;
    _primaryJson = null;
    _backupJson = null;
  }

  SaveData? _tryDecode(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return SaveData.fromJson(
        decoded.map((k, v) => MapEntry(k.toString(), v)),
      );
    } catch (_) {
      return null;
    }
  }
}
