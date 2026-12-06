import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' as gma;

import '../core/service_ports.dart';

/// Production Google UMP [ConsentPort] (`docs/06` §11.3, GDPR / EEA / UU PDP).
///
/// Must run before initializing any Ad SDK. Guarded for `!kIsWeb` and falls back
/// safely to [ConsentStatus.nonPersonalizedOnly] on Web, desktop, or UMP error
/// so core gameplay always remains playable.
final class UmpConsentService implements ConsentPort {
  final Duration timeout;
  final void Function(Object error, StackTrace stack)? onError;
  final gma.ConsentInformation? _injectedUmp;
  final Future<gma.FormError?> Function()? _loadAndShowFormOverride;
  final Future<gma.FormError?> Function()? _showPrivacyOptionsOverride;
  final bool? _isMobilePlatformOverride;

  bool _isChildAccount;
  bool _personalizedAdsAllowed;
  ConsentStatus _status;

  UmpConsentService({
    bool isChildAccount = false,
    bool personalizedAdsAllowed = false,
    this.timeout = const Duration(seconds: 8),
    ConsentStatus initialStatus = ConsentStatus.unknown,
    this.onError,
    gma.ConsentInformation? consentInformation,
    this._loadAndShowFormOverride,
    this._showPrivacyOptionsOverride,
    this._isMobilePlatformOverride,
  }) : _isChildAccount = isChildAccount,
       _personalizedAdsAllowed = isChildAccount
           ? false
           : personalizedAdsAllowed,
       _status = initialStatus,
       _injectedUmp = consentInformation;

  gma.ConsentInformation get _ump =>
      _injectedUmp ?? gma.ConsentInformation.instance;

  bool get _isMobilePlatform =>
      _isMobilePlatformOverride ??
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS));

  @override
  bool get isChildAccount => _isChildAccount;

  @override
  bool get personalizedAdsAllowed => _personalizedAdsAllowed;

  @override
  ConsentStatus get status => _status;

  @override
  bool get isAdSdkAllowed =>
      _status == ConsentStatus.personalizedGranted ||
      _status == ConsentStatus.nonPersonalizedOnly;

  @override
  bool get useNonPersonalizedAds =>
      _isChildAccount ||
      !_personalizedAdsAllowed ||
      _status != ConsentStatus.personalizedGranted;

  @override
  Future<void> setChildAccount(bool isChild) async {
    _isChildAccount = isChild;
    if (_isChildAccount) {
      _personalizedAdsAllowed = false;
      if (_status == ConsentStatus.personalizedGranted) {
        _status = ConsentStatus.nonPersonalizedOnly;
      }
    }
  }

  @override
  Future<void> setPersonalizedAdsAllowed(bool allowed) async {
    _personalizedAdsAllowed = _isChildAccount ? false : allowed;
    if (!_personalizedAdsAllowed &&
        _status == ConsentStatus.personalizedGranted) {
      _status = ConsentStatus.nonPersonalizedOnly;
    }
  }

  Future<bool> _safeCanRequestAds() async {
    try {
      return await _ump.canRequestAds();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<ConsentStatus> requestConsentIfRequired() async {
    if (!_isMobilePlatform) {
      _status = ConsentStatus.nonPersonalizedOnly;
      return _status;
    }

    try {
      final params = gma.ConsentRequestParameters(
        tagForUnderAgeOfConsent: _isChildAccount,
      );

      final infoCompleter = Completer<void>();
      runZonedGuarded(
        () {
          _ump.requestConsentInfoUpdate(
            params,
            () {
              if (!infoCompleter.isCompleted) infoCompleter.complete();
            },
            (gma.FormError error) {
              if (!infoCompleter.isCompleted) {
                infoCompleter.completeError(
                  StateError(
                    'UMP info update failed (${error.errorCode}): ${error.message}',
                  ),
                );
              }
            },
          );
        },
        (Object error, StackTrace stack) {
          if (!infoCompleter.isCompleted) {
            infoCompleter.completeError(error, stack);
          }
        },
      );
      await infoCompleter.future.timeout(timeout);

      if (_loadAndShowFormOverride != null) {
        await _loadAndShowFormOverride().timeout(timeout);
      } else {
        final formCompleter = Completer<gma.FormError?>();
        await gma.ConsentForm.loadAndShowConsentFormIfRequired((
          gma.FormError? formError,
        ) {
          if (!formCompleter.isCompleted) {
            formCompleter.complete(formError);
          }
        }).timeout(timeout);
        await formCompleter.future.timeout(timeout);
      }

      _status = await _resolveStatusFromUmp();
      return _status;
    } catch (error, stack) {
      onError?.call(error, stack);
      // Fail closed if UMP has not verified canRequestAds().
      final canRequest = await _safeCanRequestAds();
      _status = canRequest
          ? ConsentStatus.nonPersonalizedOnly
          : ConsentStatus.denied;
      return _status;
    }
  }

  @override
  Future<ConsentStatus> openPrivacyOptions() async {
    if (!_isMobilePlatform) {
      if (_status == ConsentStatus.unknown) {
        _status = ConsentStatus.nonPersonalizedOnly;
      }
      return _status;
    }

    try {
      if (_showPrivacyOptionsOverride != null) {
        await _showPrivacyOptionsOverride();
      } else {
        final completer = Completer<gma.FormError?>();
        await gma.ConsentForm.showPrivacyOptionsForm((
          gma.FormError? formError,
        ) {
          if (!completer.isCompleted) {
            completer.complete(formError);
          }
        });
        await completer.future;
      }
      _status = await _resolveStatusFromUmp();
      return _status;
    } catch (error, stack) {
      onError?.call(error, stack);
      final canRequest = await _safeCanRequestAds();
      if (!canRequest) {
        _status = ConsentStatus.denied;
      } else if (_status == ConsentStatus.unknown) {
        _status = ConsentStatus.nonPersonalizedOnly;
      }
      return _status;
    }
  }

  @override
  Future<void> resetConsent() async {
    _status = ConsentStatus.unknown;
    _personalizedAdsAllowed = false;
    if (!_isMobilePlatform && _injectedUmp == null) {
      return;
    }
    try {
      await _ump.reset();
    } catch (error, stack) {
      onError?.call(error, stack);
    }
  }

  Future<ConsentStatus> _resolveStatusFromUmp() async {
    final canRequest = await _ump.canRequestAds();
    final umpStatus = await _ump.getConsentStatus();

    if (!canRequest) {
      return ConsentStatus.denied;
    }
    if (_isChildAccount || !_personalizedAdsAllowed) {
      return ConsentStatus.nonPersonalizedOnly;
    }
    switch (umpStatus) {
      case gma.ConsentStatus.obtained:
      case gma.ConsentStatus.notRequired:
        return ConsentStatus.personalizedGranted;
      case gma.ConsentStatus.required:
      case gma.ConsentStatus.unknown:
        return ConsentStatus.nonPersonalizedOnly;
    }
  }
}

/// Deterministic [ConsentPort] for unit, widget, and web testing.
final class FakeConsentService implements ConsentPort {
  ConsentStatus _status;
  ConsentStatus nextRequestResult;
  ConsentStatus? nextPrivacyOptionsResult;
  bool _isChildAccount;
  bool _personalizedAdsAllowed;

  int requestCount = 0;
  int privacyOptionsCount = 0;
  int resetCount = 0;

  FakeConsentService({
    ConsentStatus initialStatus = ConsentStatus.unknown,
    this.nextRequestResult = ConsentStatus.personalizedGranted,
    this.nextPrivacyOptionsResult,
    bool isChildAccount = false,
    bool? personalizedAdsAllowed,
  }) : _status = initialStatus,
       _isChildAccount = isChildAccount,
       _personalizedAdsAllowed = isChildAccount
           ? false
           : (personalizedAdsAllowed ??
                 nextRequestResult == ConsentStatus.personalizedGranted);

  void setStatus(ConsentStatus value) {
    if (_isChildAccount && value == ConsentStatus.personalizedGranted) {
      _status = ConsentStatus.nonPersonalizedOnly;
      _personalizedAdsAllowed = false;
      return;
    }
    _status = value;
    if (value == ConsentStatus.personalizedGranted) {
      _personalizedAdsAllowed = true;
    } else if (value == ConsentStatus.nonPersonalizedOnly ||
        value == ConsentStatus.denied) {
      _personalizedAdsAllowed = false;
    }
  }

  @override
  bool get isChildAccount => _isChildAccount;

  @override
  bool get personalizedAdsAllowed => _personalizedAdsAllowed;

  @override
  ConsentStatus get status => _status;

  @override
  bool get isAdSdkAllowed =>
      _status == ConsentStatus.personalizedGranted ||
      _status == ConsentStatus.nonPersonalizedOnly;

  @override
  bool get useNonPersonalizedAds =>
      _isChildAccount ||
      !_personalizedAdsAllowed ||
      _status != ConsentStatus.personalizedGranted;

  @override
  Future<void> setChildAccount(bool isChild) async {
    _isChildAccount = isChild;
    if (_isChildAccount) {
      _personalizedAdsAllowed = false;
      if (_status == ConsentStatus.personalizedGranted) {
        _status = ConsentStatus.nonPersonalizedOnly;
      }
    }
  }

  @override
  Future<void> setPersonalizedAdsAllowed(bool allowed) async {
    _personalizedAdsAllowed = _isChildAccount ? false : allowed;
    if (!_personalizedAdsAllowed &&
        _status == ConsentStatus.personalizedGranted) {
      _status = ConsentStatus.nonPersonalizedOnly;
    }
  }

  @override
  Future<ConsentStatus> requestConsentIfRequired() async {
    requestCount++;
    _status =
        (_isChildAccount || !_personalizedAdsAllowed) &&
            nextRequestResult == ConsentStatus.personalizedGranted
        ? ConsentStatus.nonPersonalizedOnly
        : nextRequestResult;
    return _status;
  }

  @override
  Future<ConsentStatus> openPrivacyOptions() async {
    privacyOptionsCount++;
    final target = nextPrivacyOptionsResult ?? _status;
    _status =
        (_isChildAccount || !_personalizedAdsAllowed) &&
            target == ConsentStatus.personalizedGranted
        ? ConsentStatus.nonPersonalizedOnly
        : target;
    return _status;
  }

  @override
  Future<void> resetConsent() async {
    resetCount++;
    _status = ConsentStatus.unknown;
    _personalizedAdsAllowed = false;
  }
}
