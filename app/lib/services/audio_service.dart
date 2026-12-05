import 'package:audioplayers/audioplayers.dart';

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
/// - Graceful no-op whenever native audio backend is unavailable (e.g. headless tests).
final class AudioPlayersAudioService implements AudioPort {
  final double musicVolume;
  final double sfxVolume;
  final void Function(Object error, StackTrace stack)? onError;

  AudioPlayer? _bgmBasePlayer;
  AudioPlayer? _bgmIntensePlayer;
  AudioPlayer? _sfxPlayer;

  bool _initialized = false;
  bool _backendAvailable = true;
  bool _musicEnabled;
  bool _sfxEnabled;
  bool _highIntensity = false;
  bool _musicPaused = false;
  bool _bgmStarted = false;

  AudioPlayersAudioService({
    this._musicEnabled = true,
    this._sfxEnabled = true,
    this.musicVolume = 0.45,
    this.sfxVolume = 0.85,
    this.onError,
  });

  bool get isInitialized => _initialized;
  bool get isBackendAvailable => _backendAvailable;
  bool get musicEnabled => _musicEnabled;
  bool get sfxEnabled => _sfxEnabled;
  bool get isHighIntensity => _highIntensity;
  bool get isMusicPaused => _musicPaused;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      _bgmBasePlayer = AudioPlayer(playerId: 'kubosnap_bgm_base');
      _bgmIntensePlayer = AudioPlayer(playerId: 'kubosnap_bgm_intense');
      _sfxPlayer = AudioPlayer(playerId: 'kubosnap_sfx');

      await _bgmBasePlayer!.setReleaseMode(ReleaseMode.loop);
      await _bgmIntensePlayer!.setReleaseMode(ReleaseMode.loop);
      await _sfxPlayer!.setReleaseMode(ReleaseMode.stop);
      await _sfxPlayer!.setPlayerMode(PlayerMode.lowLatency);

      if (_musicEnabled && !_musicPaused) {
        await _ensureBgmRunning();
      }
    } catch (error, stack) {
      _backendAvailable = false;
      onError?.call(error, stack);
    }
  }

  @override
  void setMusicEnabled(bool enabled) {
    _musicEnabled = enabled;
    if (!_initialized || !_backendAvailable) return;
    if (enabled && !_musicPaused) {
      _ensureBgmRunning();
    } else {
      _pauseBgmPlayers();
    }
  }

  @override
  void setSfxEnabled(bool enabled) {
    _sfxEnabled = enabled;
  }

  @override
  Future<void> playSfx(SfxId id) async {
    if (!_sfxEnabled || !_backendAvailable) return;
    if (!_initialized) {
      await initialize();
    }
    if (!_backendAvailable || _sfxPlayer == null) return;

    try {
      await _sfxPlayer!.stop();
      await _sfxPlayer!.play(
        AssetSource(AudioAssetCatalog.sfxPath(id)),
        volume: sfxVolume,
      );
    } catch (error, stack) {
      _backendAvailable = false;
      onError?.call(error, stack);
    }
  }

  @override
  Future<void> setMusicIntensity({required bool highIntensity}) async {
    _highIntensity = highIntensity;
    if (!_initialized || !_backendAvailable || !_musicEnabled || _musicPaused) {
      return;
    }
    await _ensureBgmRunning();
    await _syncBgmLayerVolumes();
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
    if (!_initialized || !_backendAvailable || !_musicEnabled) return;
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
      } else {
        await _bgmBasePlayer!.resume();
        await _bgmIntensePlayer!.resume();
        await _syncBgmLayerVolumes();
      }
    } catch (error, stack) {
      _backendAvailable = false;
      onError?.call(error, stack);
    }
  }

  Future<void> _syncBgmLayerVolumes() async {
    try {
      await _bgmBasePlayer?.setVolume(_highIntensity ? 0.0 : musicVolume);
      await _bgmIntensePlayer?.setVolume(_highIntensity ? musicVolume : 0.0);
    } catch (error, stack) {
      _backendAvailable = false;
      onError?.call(error, stack);
    }
  }

  Future<void> _pauseBgmPlayers() async {
    try {
      await _bgmBasePlayer?.pause();
      await _bgmIntensePlayer?.pause();
    } catch (error, stack) {
      _backendAvailable = false;
      onError?.call(error, stack);
    }
  }

  Future<void> dispose() async {
    try {
      await _bgmBasePlayer?.dispose();
      await _bgmIntensePlayer?.dispose();
      await _sfxPlayer?.dispose();
    } catch (_) {
      // Ignore disposal errors in headless environments.
    }
    _bgmBasePlayer = null;
    _bgmIntensePlayer = null;
    _sfxPlayer = null;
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
