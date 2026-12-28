import 'package:flutter/services.dart';

/// Real app restart (v2.18.2).
///
/// Talks to MainActivity over a method channel: Android queues a
/// fresh launch intent for this app (clearing the task, so it opens
/// on Home — PIN gate first if a PIN is set), finishes the current
/// activity and exits the process. The app therefore actually
/// closes and auto-reopens, instead of only rebuilding the widget
/// root in the same process.
///
/// Returns false when the native side is unavailable (non-Android,
/// tests, or an old build without the channel) so the caller can
/// fall back to recreating the app root.
class AppRestartService {
  AppRestartService._();

  static const channelName = 'kharchabook/app_restart';
  static const methodName = 'restartApp';
  static const MethodChannel _channel = MethodChannel(channelName);

  static Future<bool> restartApp() async {
    try {
      final ok = await _channel.invokeMethod<bool>(methodName);
      return ok ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
