import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/save_data.dart';
import '../core/service_ports.dart';

/// Native (Android / iOS / Desktop) atomic JSON persistence implementing [SavePort].
///
/// Write sequence (`docs/06` §8):
/// 1. Write UTF-8 JSON to `save.json.tmp` and `flush()` to storage.
/// 2. Backup existing `save.json` atomically to `save.bak` (via `save.bak.tmp`).
/// 3. Atomically rename `save.json.tmp` -> `save.json`.
///
/// Read sequence:
/// 1. Try `save.json` -> decode & migrate via [SaveData.fromJson].
/// 2. If missing or corrupt, fall back to `save.bak`.
/// 3. If both are missing or corrupt, return [SaveData.initial] safely without crashing.
final class FileSaveService implements SavePort {
  static const String primaryFileName = 'save.json';
  static const String tempFileName = 'save.json.tmp';
  static const String backupFileName = 'save.bak';
  static const String backupTempFileName = 'save.bak.tmp';

  final Future<Directory> Function() _directoryProvider;
  final String defaultDisplayName;
  final void Function(Object error, StackTrace stack)? onError;

  bool _lastLoadRecoveredFromBackup = false;
  bool _lastLoadFellBackToInitial = false;

  FileSaveService({
    Future<Directory> Function()? directoryProvider,
    Directory? directory,
    this.defaultDisplayName = 'Player-1000',
    this.onError,
  }) : _directoryProvider = directory != null
           ? (() async => directory)
           : (directoryProvider ?? getApplicationDocumentsDirectory);

  /// Whether the most recent [load] recovered data from `save.bak`.
  bool get lastLoadRecoveredFromBackup => _lastLoadRecoveredFromBackup;

  /// Whether the most recent [load] fell back to a fresh [SaveData.initial].
  bool get lastLoadFellBackToInitial => _lastLoadFellBackToInitial;

  Future<File> _file(String name) async {
    final dir = await _directoryProvider();
    final sep = Platform.pathSeparator;
    final base = dir.path.endsWith(sep) ? dir.path : '${dir.path}$sep';
    return File('$base$name');
  }

  @override
  Future<SaveData> load() async {
    _lastLoadRecoveredFromBackup = false;
    _lastLoadFellBackToInitial = false;

    try {
      final primary = await _file(primaryFileName);
      final parsedPrimary = await _tryReadSaveFile(primary);
      if (parsedPrimary != null) {
        return parsedPrimary;
      }

      final backup = await _file(backupFileName);
      final parsedBackup = await _tryReadSaveFile(backup);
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
    final dir = await _directoryProvider();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final encoded = jsonEncode(data.toJson());
    final primary = await _file(primaryFileName);
    final temp = await _file(tempFileName);
    final backup = await _file(backupFileName);
    final backupTemp = await _file(backupTempFileName);

    // 1. Write & flush new payload to temp file.
    await _writeAndFlush(temp, encoded);

    // 2. If an existing primary save exists, preserve it in save.bak before replacement.
    if (await primary.exists()) {
      try {
        final existingBytes = await primary.readAsBytes();
        await _writeBytesAndFlush(backupTemp, existingBytes);
        await backupTemp.rename(backup.path);
      } catch (error, stack) {
        onError?.call(error, stack);
        // Do not abort saving new state solely because backup copy failed.
      }
    }

    // 3. Atomically replace save.json with flushed temp file.
    await temp.rename(primary.path);
  }

  @override
  Future<void> delete() async {
    for (final name in const [
      primaryFileName,
      backupFileName,
      tempFileName,
      backupTempFileName,
    ]) {
      try {
        final f = await _file(name);
        if (await f.exists()) {
          await f.delete();
        }
      } catch (error, stack) {
        onError?.call(error, stack);
      }
    }
  }

  Future<SaveData?> _tryReadSaveFile(File file) async {
    if (!await file.exists()) return null;
    try {
      final rawText = await file.readAsString();
      if (rawText.trim().isEmpty) return null;
      final decoded = jsonDecode(rawText);
      if (decoded is! Map) return null;
      final map = decoded.map((k, v) => MapEntry(k.toString(), v));
      return SaveData.fromJson(map);
    } catch (error, stack) {
      onError?.call(error, stack);
      return null;
    }
  }

  Future<void> _writeAndFlush(File target, String content) async {
    final bytes = utf8.encode(content);
    await _writeBytesAndFlush(target, bytes);
  }

  Future<void> _writeBytesAndFlush(File target, List<int> bytes) async {
    final raf = await target.open(mode: FileMode.writeOnly);
    try {
      await raf.writeFrom(bytes);
      await raf.flush();
    } finally {
      await raf.close();
    }
  }
}

/// Platform factory resolved on native VM/mobile/desktop targets.
SavePort createPlatformSaveService({
  String defaultDisplayName = 'Player-1000',
}) {
  return FileSaveService(defaultDisplayName: defaultDisplayName);
}
