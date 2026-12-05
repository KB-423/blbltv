import 'package:flutter/services.dart';

import '../core/services/tv_ime_service.dart';

/// The sole Dart owner of the Android IME method-channel contract.
final class MethodChannelTvImeGateway implements TvImeGateway {
  const MethodChannelTvImeGateway();

  static const MethodChannel _channel = MethodChannel(
    'cloud.kitasaitamablues.bili_tv/ime',
  );

  @override
  Future<TvImeResult> show() async {
    try {
      final visible = await _channel.invokeMethod<bool>('showIme');
      return visible == true
          ? const TvImeShown()
          : const TvImeUnavailable(TvImeFailureCode.requestRejected);
    } on MissingPluginException {
      return const TvImeUnavailable(TvImeFailureCode.platformUnavailable);
    } on PlatformException {
      return const TvImeUnavailable(TvImeFailureCode.platformError);
    }
  }

  @override
  Future<TvImeResult> hide() async {
    try {
      final hidden = await _channel.invokeMethod<bool>('hideIme');
      return hidden == true
          ? const TvImeHidden()
          : const TvImeUnavailable(TvImeFailureCode.requestRejected);
    } on MissingPluginException {
      return const TvImeUnavailable(TvImeFailureCode.platformUnavailable);
    } on PlatformException {
      return const TvImeUnavailable(TvImeFailureCode.platformError);
    }
  }

  @override
  Future<TvImeResult> openDiagnostics() async {
    try {
      final opened = await _channel.invokeMethod<bool>('openImeDiagnostics');
      return opened == true
          ? const TvImeDiagnosticsOpened()
          : const TvImeUnavailable(TvImeFailureCode.requestRejected);
    } on MissingPluginException {
      return const TvImeUnavailable(TvImeFailureCode.platformUnavailable);
    } on PlatformException {
      return const TvImeUnavailable(TvImeFailureCode.platformError);
    }
  }
}
