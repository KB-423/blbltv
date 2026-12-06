import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Stable reasons for an IME operation that could not be completed.
enum TvImeFailureCode { platformUnavailable, requestRejected, platformError }

/// Result of controlling the platform input method editor.
sealed class TvImeResult {
  const TvImeResult();
}

/// The platform IME window is visible or inline native proxy started.
final class TvImeShown extends TvImeResult {
  const TvImeShown();
}

/// The platform accepted the request to hide the IME.
final class TvImeHidden extends TvImeResult {
  const TvImeHidden();
}

/// The native IME diagnostics page was handed to Android successfully.
final class TvImeDiagnosticsOpened extends TvImeResult {
  const TvImeDiagnosticsOpened();
}

/// The platform could not complete the request.
final class TvImeUnavailable extends TvImeResult {
  const TvImeUnavailable(this.code);

  final TvImeFailureCode code;
}

/// Events emitted by the invisible Android-native inline EditText proxy.
sealed class TvInlineImeEvent {
  const TvInlineImeEvent();
}

final class TvInlineImeTextChanged extends TvInlineImeEvent {
  const TvInlineImeTextChanged(this.text);

  final String text;
}

final class TvInlineImeSubmitted extends TvInlineImeEvent {
  const TvInlineImeSubmitted(this.text);

  final String text;
}

final class TvInlineImeExited extends TvInlineImeEvent {
  const TvInlineImeExited(this.direction);

  final String direction;
}

/// Capability boundary for showing and hiding the platform IME.
abstract interface class TvImeGateway {
  /// Requests the platform IME and reports whether it became visible.
  Future<TvImeResult> show();

  /// Requests the platform IME be hidden.
  Future<TvImeResult> hide();

  /// Opens the Android-native keyboard diagnostics page.
  Future<TvImeResult> openDiagnostics();

  /// Stream of live text, submit, and directional-exit events from the invisible native EditText.
  Stream<TvInlineImeEvent> get inlineEvents;

  /// Starts the invisible native EditText IME session without showing any extra popup UI.
  Future<TvImeResult> startInline({String initialText = ''});

  /// Stops the invisible native EditText IME session and returns focus to FlutterView.
  Future<void> stopInline();
}

/// Injected platform IME boundary. The composition root supplies the live impl.
final tvImeGatewayProvider = Provider<TvImeGateway>(
  (ref) => throw UnimplementedError(
    'override tvImeGatewayProvider in the application composition root',
  ),
);
