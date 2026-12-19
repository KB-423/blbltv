import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/services/tv_ime_service.dart';

/// The sole Dart owner of the Android IME method-channel contract.
final class MethodChannelTvImeGateway implements TvImeGateway {
  const MethodChannelTvImeGateway();

  static const MethodChannel _channel = MethodChannel(
    'cloud.kitasaitamablues.bili_tv/ime',
  );

  static final StreamController<TvInlineImeEvent> _inlineController =
      StreamController<TvInlineImeEvent>.broadcast();
  static bool _handlerRegistered = false;

  static void _ensureHandler() {
    if (_handlerRegistered) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onInlineTextChanged':
          _inlineController.add(
            TvInlineImeTextChanged((call.arguments as String?) ?? ''),
          );
        case 'onInlineSubmit':
          _inlineController.add(
            TvInlineImeSubmitted((call.arguments as String?) ?? ''),
          );
        case 'onInlineExit':
          _inlineController.add(
            TvInlineImeExited((call.arguments as String?) ?? 'back'),
          );
      }
    });
  }

  @override
  Stream<TvInlineImeEvent> get inlineEvents {
    _ensureHandler();
    return _inlineController.stream;
  }

  @override
  Future<TvImeResult> startInline({String initialText = ''}) async {
    _ensureHandler();
    try {
      final started = await _channel.invokeMethod<bool>(
        'startInlineIme',
        <String, dynamic>{'initialText': initialText},
      );
      return started == true
          ? const TvImeShown()
          : const TvImeUnavailable(TvImeFailureCode.requestRejected);
    } on MissingPluginException {
      return const TvImeUnavailable(TvImeFailureCode.platformUnavailable);
    } on PlatformException {
      return const TvImeUnavailable(TvImeFailureCode.platformError);
    }
  }

  @override
  Future<void> stopInline() async {
    try {
      await _channel.invokeMethod<bool>('stopInlineIme');
    } catch (e) {
      debugPrint('[TvImeGateway] stopInlineIme 调用异常: $e');
    }
  }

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
