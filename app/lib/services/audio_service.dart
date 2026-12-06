import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/service_ports.dart';

/// Maps [SfxId] and music layers to KuboSnap's original WAV assets under `assets/audio/`.
abstract final class AudioAssetCatalog {
  static const String bgmBase = 'audio/bgm_base.wav';
  static const String bgmIntense = 'audio/bgm_intense.wav';

  static String sfxPath(SfxId id) {
    return switch (id) {
      SfxId.pick => 'audio/pick.wav',
      SfxId.snap => 'audio/snap.wav',
      SfxId.invalid => 'audio/invalid.wav',
      SfxId.clear1 => 'audio/clear_1.wav',
      SfxId.clear2 => 'audio/clear_2.wav',
      SfxId.clear3 => 'audio/clear_3.wav',
      SfxId.clear4 => 'audio/clear_4.wav',
      SfxId.comboImpact => 'audio/combo_impact.wav',
      SfxId.perfectFanfare => 'audio/perfect_fanfare.wav',
      SfxId.gameOver => 'audio/game_over.wav',
      SfxId.newBest => 'audio/new_best.wav',
    };
  }
}

/// Production [AudioPort] backed by `audioplayers ^6.8.1`.
///
/// Features:
/// - Separate music and SFX toggles (`setMusicEnabled` / `setSfxEnabled`).
/// - Dual-layer seamless BGM loop switching between `bgm_base.wav` and
///   `bgm_intense.wav` when `highIntensity == true`.
/// - 4-player round-robin SFX pool so simultaneous `snap` + `clear` +
///   `comboImpact` + `newBest` never clip each other.
/// - Web autoplay resilience: never permanently disables audio on playback
///   errors (only on [MissingPluginException] / [UnsupportedError]), defers Web
///   BGM start until the first user gesture, and retries automatically.
final class AudioPlayersAudioService implements AudioPort {
  static const int defaultSfxPoolSize = 4;

  final double musicVolume;
  final double sfxVolume;
  final int _configuredSfxPoolSize;
  final void Function(Object error, StackTrace stack)? onError;
  final AudioPlayer Function(String playerId)? _playerFactory;
  final bool? _isWebOverride;

  AudioPlayer? _bgmBasePlayer;
  AudioPlayer? _bgmIntensePlayer;
  final List<AudioPlayer> _sfxPool = [];
  int _sfxNextIndex = 0;

  bool _initialized = false;
  bool _backendAvailable = true;
  bool _musicEnabled;
  bool _sfxEnabled;
  bool _highIntensity = false;
  bool _musicPaused = false;
  bool _bgmStarted = false;
  bool _pendingWebBgm = false;

  AudioPlayersAudioService({
    this._musicEnabled = true,
    this._sfxEnabled = true,
    this.musicVolume = 0.45,
    this.sfxVolume = 0.85,
    int sfxPoolSize = defaultSfxPoolSize,
    this.onError,
    this._playerFactory,
    this._isWebOverride,
  }) : _configuredSfxPoolSize = sfxPoolSize < 1 ? 1 : sfxPoolSize;

  bool get _isWeb => _isWebOverride ?? kIsWeb;

  bool get isInitialized => _initialized;
  bool get isBackendAvailable => _backendAvailable;
  bool get musicEnabled => _musicEnabled;
  bool get sfxEnabled => _sfxEnabled;
  bool get isHighIntensity => _highIntensity;
  bool get isMusicPaused => _musicPaused;
  bool get bgmStarted => _bgmStarted;
  bool get pendingWebBgm => _pendingWebBgm;
  int get sfxPoolSize => _sfxPool.length;

  AudioPlayer _createPlayer(String playerId) =>
      _playerFactory?.call(playerId) ?? AudioPlayer(playerId: playerId);

  bool _isPermanentBackendError(Object error) =>
      error is MissingPluginException || error is UnsupportedError;

  void _handleError(Object error, StackTrace stack) {
    if (_isPermanentBackendError(error)) {
      _backendAvailable = false;
    }
    onError?.call(error, stack);
  }

  @override
  Future<void> initialize() async {
    if (_initialized || !_backendAvailable) return;

    try {
      _bgmBasePlayer ??= _createPlayer('kubosnap_bgm_base');
      _bgmIntensePlayer ??= _createPlayer('kubosnap_bgm_intense');
      if (_sfxPool.isEmpty) {
        for (var i = 0; i < _configuredSfxPoolSize; i++) {
          _sfxPool.add(_createPlayer('kubosnap_sfx_$i'));
        }
      }

      await _bgmBasePlayer!.setReleaseMode(ReleaseMode.loop);
      await _bgmIntensePlayer!.setReleaseMode(ReleaseMode.loop);
      for (final player in _sfxPool) {
        await player.setReleaseMode(ReleaseMode.stop);
        if (!_isWeb) {
          await player.setPlayerMode(PlayerMode.lowLatency);
        }
      }
      _initialized = true;
    } catch (error, stack) {
      _handleError(error, stack);
      if (!_backendAvailable) {
        _initialized = true;
      }
      return;
    }

    if (_musicEnabled && !_musicPaused) {
      if (_isWeb) {
        // Defer Web BGM start until the first user gesture so browser autoplay
        // policy never rejects startup playback before interaction.
        _pendingWebBgm = true;
      } else {
        await _ensureBgmRunning();
      }
    }
  }

  @override
  void setMusicEnabled(bool enabled) {
    _musicEnabled = enabled;
    if (!_backendAvailable) return;
    if (!enabled) {
      _pendingWebBgm = false;
      if (_initialized) {
        unawaited(_pauseBgmPlayers());
      }
      return;
    }
    if (!_musicPaused) {
      if (!_initialized) {
        unawaited(_initializeAndEnsureBgm());
      } else {
        _pendingWebBgm = false;
        unawaited(_ensureBgmRunning());
      }
    }
  }

  Future<void> _initializeAndEnsureBgm() async {
    await initialize();
    if (_backendAvailable && _musicEnabled && !_musicPaused) {
      _pendingWebBgm = false;
      await _ensureBgmRunning();
    }
  }

  @override
  void setSfxEnabled(bool enabled) {
    _sfxEnabled = enabled;
  }

  @override
  Future<void> playSfx(SfxId id) async {
    if (!_backendAvailable) return;
    final needsWebBgmUnlock =
        _isWeb &&
        _musicEnabled &&
        !_musicPaused &&
        (_pendingWebBgm || !_bgmStarted);
    if (!_sfxEnabled && !needsWebBgmUnlock) return;

    if (!_initialized) {
      await initialize();
    }
    if (!_backendAvailable) return;

    // First user-triggered SFX interaction unlocks deferred/blocked Web BGM.
    if (_isWeb &&
        _musicEnabled &&
        !_musicPaused &&
        (_pendingWebBgm || !_bgmStarted)) {
      _pendingWebBgm = false;
      await _ensureBgmRunning();
    }

    if (!_sfxEnabled || !_backendAvailable || _sfxPool.isEmpty) return;

    final player = _sfxPool[_sfxNextIndex];
    _sfxNextIndex = (_sfxNextIndex + 1) % _sfxPool.length;

    try {
      await player.stop();
      await player.play(
        AssetSource(AudioAssetCatalog.sfxPath(id)),
        volume: sfxVolume,
      );
    } catch (error, stack) {
      _handleError(error, stack);
    }
  }

  @override
  Future<void> setMusicIntensity({required bool highIntensity}) async {
    _highIntensity = highIntensity;
    if (!_initialized || !_backendAvailable || !_musicEnabled || _musicPaused) {
      return;
    }
    if (_isWeb && _pendingWebBgm && !_bgmStarted) {
      // Wait for user gesture before starting BGM on Web; intensity volume is
      // applied automatically once BGM starts.
      return;
    }
    await _ensureBgmRunning();
    if (_bgmStarted) {
      await _syncBgmLayerVolumes();
    }
  }

  @override
  Future<void> pauseMusic() async {
    _musicPaused = true;
    if (!_initialized || !_backendAvailable) return;
    await _pauseBgmPlayers();
  }

  @override
  Future<void> resumeMusic() async {
    _musicPaused = false;
    if (!_backendAvailable || !_musicEnabled) return;
    if (!_initialized) {
      await initialize();
    }
    if (!_backendAvailable || !_musicEnabled || _musicPaused) return;
    _pendingWebBgm = false;
    await _ensureBgmRunning();
  }

  Future<void> _ensureBgmRunning() async {
    if (!_backendAvailable ||
        _bgmBasePlayer == null ||
        _bgmIntensePlayer == null) {
      return;
    }
    try {
      if (!_bgmStarted) {
        await _bgmBasePlayer!.play(
          AssetSource(AudioAssetCatalog.bgmBase),
          volume: _highIntensity ? 0.0 : musicVolume,
        );
        await _bgmIntensePlayer!.play(
          AssetSource(AudioAssetCatalog.bgmIntense),
          volume: _highIntensity ? musicVolume : 0.0,
        );
        _bgmStarted = true;
        _pendingWebBgm = false;
      } else {
        await _bgmBasePlayer!.resume();
        await _bgmIntensePlayer!.resume();
        await _syncBgmLayerVolumes();
        _pendingWebBgm = false;
      }
    } catch (error, stack) {
      _handleError(error, stack);
      if (_backendAvailable && _isWeb && _musicEnabled && !_musicPaused) {
        // Keep retryable on the next user gesture (e.g. Web NotAllowedError).
        _pendingWebBgm = true;
      }
    }
  }

  Future<void> _syncBgmLayerVolumes() async {
    try {
      await _bgmBasePlayer?.setVolume(_highIntensity ? 0.0 : musicVolume);
      await _bgmIntensePlayer?.setVolume(_highIntensity ? musicVolume : 0.0);
    } catch (error, stack) {
      _handleError(error, stack);
    }
  }

  Future<void> _pauseBgmPlayers() async {
    try {
      await _bgmBasePlayer?.pause();
      await _bgmIntensePlayer?.pause();
    } catch (error, stack) {
      _handleError(error, stack);
    }
  }

  Future<void> dispose() async {
    try {
      await _bgmBasePlayer?.dispose();
      await _bgmIntensePlayer?.dispose();
      for (final player in _sfxPool) {
        await player.dispose();
      }
    } catch (_) {
      // Ignore disposal errors in headless environments.
    }
    _bgmBasePlayer = null;
    _bgmIntensePlayer = null;
    _sfxPool.clear();
    _sfxNextIndex = 0;
    _bgmStarted = false;
    _pendingWebBgm = false;
  }
}

/// Deterministic [AudioPort] recording music state and SFX playback calls.
final class FakeAudioService implements AudioPort {
  bool initialized = false;
  bool musicEnabled;
  bool sfxEnabled;
  bool highIntensity = false;
  bool musicPaused = false;
  final List<SfxId> playedSfx = [];

  FakeAudioService({this.musicEnabled = true, this.sfxEnabled = true});

  @override
  Future<void> initialize() async {
    initialized = true;
  }

  @override
  void setMusicEnabled(bool enabled) {
    musicEnabled = enabled;
  }

  @override
  void setSfxEnabled(bool enabled) {
    sfxEnabled = enabled;
  }

  @override
  Future<void> playSfx(SfxId id) async {
    if (!sfxEnabled) return;
    playedSfx.add(id);
  }

  @override
  Future<void> setMusicIntensity({required bool highIntensity}) async {
    this.highIntensity = highIntensity;
  }

  @override
  Future<void> pauseMusic() async {
    musicPaused = true;
  }

  @override
  Future<void> resumeMusic() async {
    musicPaused = false;
  }

  void clear() => playedSfx.clear();
}
