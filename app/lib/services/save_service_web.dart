// ignore: depend_on_referenced_packages
import 'package:web/web.dart' as web;

import '../core/save_data.dart';
import '../core/service_ports.dart';
import 'key_value_save_service.dart';

final class _BrowserLocalStorage implements KeyValueStorage {
  const _BrowserLocalStorage();

  @override
  String? getItem(String key) => web.window.localStorage.getItem(key);

  @override
  void setItem(String key, String value) =>
      web.window.localStorage.setItem(key, value);

  @override
  void removeItem(String key) => web.window.localStorage.removeItem(key);
}

/// Web persistence implementing [SavePort] over `window.localStorage` with
/// primary/backup keys and an in-memory fallback copy when `localStorage`
/// throws (e.g. Safari private mode or storage quota errors).
final class WebSaveService implements SavePort {
  final String primaryKey;
  final String backupKey;
  final String defaultDisplayName;
  final void Function(Object error, StackTrace stack)? onError;

  final KeyValueSaveService _delegate;

  WebSaveService({
    this.primaryKey = 'kubosnap_save_v1',
    this.backupKey = 'kubosnap_save_v1_bak',
    this.defaultDisplayName = 'Player-1000',
    this.onError,
    KeyValueStorage? storage,
  }) : _delegate = KeyValueSaveService(
         storage: storage ?? const _BrowserLocalStorage(),
         primaryKey: primaryKey,
         backupKey: backupKey,
         defaultDisplayName: defaultDisplayName,
         onError: onError,
       );

  bool get lastLoadRecoveredFromBackup => _delegate.lastLoadRecoveredFromBackup;
  bool get lastLoadFellBackToInitial => _delegate.lastLoadFellBackToInitial;
  bool get lastSaveUsedMemoryFallback => _delegate.lastSaveUsedMemoryFallback;

  @override
  Future<SaveData> load() => _delegate.load();

  @override
  Future<void> save(SaveData data) => _delegate.save(data);

  @override
  Future<void> delete() => _delegate.delete();
}

/// Platform factory resolved on Flutter Web targets.
SavePort createPlatformSaveService({
  String defaultDisplayName = 'Player-1000',
}) {
  return WebSaveService(defaultDisplayName: defaultDisplayName);
}
