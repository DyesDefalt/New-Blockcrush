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
  final bool isChildAccount;
  final Duration timeout;
  final void Function(Object error, StackTrace stack)? onError;

  ConsentStatus _status;

  UmpConsentService({
    this.isChildAccount = false,
    this.timeout = const Duration(seconds: 8),
    ConsentStatus initialStatus = ConsentStatus.unknown,
    this.onError,
  }) : _status = initialStatus;

  bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  ConsentStatus get status => _status;

  @override
  bool get isAdSdkAllowed =>
      _status == ConsentStatus.personalizedGranted ||
      _status == ConsentStatus.nonPersonalizedOnly;

  @override
  bool get useNonPersonalizedAds =>
      isChildAccount || _status != ConsentStatus.personalizedGranted;

  @override
  Future<ConsentStatus> requestConsentIfRequired() async {
    if (!_isMobilePlatform) {
      _status = ConsentStatus.nonPersonalizedOnly;
      return _status;
    }

    try {
      final params = gma.ConsentRequestParameters(
        tagForUnderAgeOfConsent: isChildAccount,
      );

      final infoCompleter = Completer<void>();
      runZonedGuarded(
        () {
          gma.ConsentInformation.instance.requestConsentInfoUpdate(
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

      final formCompleter = Completer<gma.FormError?>();
      await gma.ConsentForm.loadAndShowConsentFormIfRequired((
        gma.FormError? formError,
      ) {
        if (!formCompleter.isCompleted) {
          formCompleter.complete(formError);
        }
      }).timeout(timeout);
      await formCompleter.future.timeout(timeout);

      _status = await _resolveStatusFromUmp();
      return _status;
    } catch (error, stack) {
      onError?.call(error, stack);
      // Safe fallback: non-personalized ads only; never block core gameplay.
      _status = ConsentStatus.nonPersonalizedOnly;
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
      final completer = Completer<gma.FormError?>();
      await gma.ConsentForm.showPrivacyOptionsForm((gma.FormError? formError) {
        if (!completer.isCompleted) {
          completer.complete(formError);
        }
      });
      await completer.future;
      _status = await _resolveStatusFromUmp();
      return _status;
    } catch (error, stack) {
      onError?.call(error, stack);
      if (_status == ConsentStatus.unknown) {
        _status = ConsentStatus.nonPersonalizedOnly;
      }
      return _status;
    }
  }

  Future<ConsentStatus> _resolveStatusFromUmp() async {
    final canRequest = await gma.ConsentInformation.instance.canRequestAds();
    final umpStatus = await gma.ConsentInformation.instance.getConsentStatus();

    if (isChildAccount) {
      return canRequest
          ? ConsentStatus.nonPersonalizedOnly
          : ConsentStatus.denied;
    }
    if (!canRequest) {
      return ConsentStatus.denied;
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
  final bool isChildAccount;

  int requestCount = 0;
  int privacyOptionsCount = 0;

  FakeConsentService({
    ConsentStatus initialStatus = ConsentStatus.unknown,
    this.nextRequestResult = ConsentStatus.personalizedGranted,
    this.nextPrivacyOptionsResult,
    this.isChildAccount = false,
  }) : _status = initialStatus;

  void setStatus(ConsentStatus value) {
    _status = value;
  }

  @override
  ConsentStatus get status => _status;

  @override
  bool get isAdSdkAllowed =>
      _status == ConsentStatus.personalizedGranted ||
      _status == ConsentStatus.nonPersonalizedOnly;

  @override
  bool get useNonPersonalizedAds =>
      isChildAccount || _status != ConsentStatus.personalizedGranted;

  @override
  Future<ConsentStatus> requestConsentIfRequired() async {
    requestCount++;
    _status =
        isChildAccount && nextRequestResult == ConsentStatus.personalizedGranted
        ? ConsentStatus.nonPersonalizedOnly
        : nextRequestResult;
    return _status;
  }

  @override
  Future<ConsentStatus> openPrivacyOptions() async {
    privacyOptionsCount++;
    final target = nextPrivacyOptionsResult ?? _status;
    _status = isChildAccount && target == ConsentStatus.personalizedGranted
        ? ConsentStatus.nonPersonalizedOnly
        : target;
    return _status;
  }
}
