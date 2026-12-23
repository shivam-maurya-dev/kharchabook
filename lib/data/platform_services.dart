import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:local_auth/local_auth.dart';
import 'package:quick_actions/quick_actions.dart';

/// Biometric, home-screen widget, app shortcuts, notification capture.
class PlatformServices {
  static final _auth = LocalAuthentication();
  static const _capture = MethodChannel('kharchabook/capture');

  static Future<bool> biometricAvailable() async {
    try {
      return await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
    } catch (_) { return false; }
  }

  static Future<bool> biometricUnlock() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Unlock KharchaBook',
        options: const AuthenticationOptions(biometricOnly: false, stickyAuth: true),
      );
    } catch (e) { debugPrint('Biometric failed: $e'); return false; }
  }

  static Future<void> updateWidget(String balance, String monthExpense) async {
    try {
      await HomeWidget.saveWidgetData<String>('balance', balance);
      await HomeWidget.saveWidgetData<String>('month_expense', monthExpense);
      await HomeWidget.updateWidget(
          name: 'KharchaWidgetProvider', androidName: 'KharchaWidgetProvider');
    } catch (e) { debugPrint('Widget update failed: $e'); }
  }

  static void initShortcuts(void Function(String) onAction) {
    try {
      const QuickActions().initialize(onAction);
      const QuickActions().setShortcutItems(const [
        ShortcutItem(type: 'add_expense', localizedTitle: 'Add expense', icon: 'ic_launcher'),
        ShortcutItem(type: 'add_income', localizedTitle: 'Add income', icon: 'ic_launcher'),
        ShortcutItem(type: 'udhaar', localizedTitle: 'Udhaar', icon: 'ic_launcher'),
      ]);
    } catch (e) { debugPrint('Shortcuts failed: $e'); }
  }

  /// Open Android notification-access settings for UPI auto-capture.
  static Future<bool> openNotificationAccess() async {
    try {
      return await _capture.invokeMethod<bool>('openNotificationAccess') ?? false;
    } catch (_) { return false; }
  }

  static Future<bool> notificationAccessGranted() async {
    try {
      return await _capture.invokeMethod<bool>('isAccessGranted') ?? false;
    } catch (_) { return false; }
  }

  /// Raw captured payment notifications queued by the listener service.
  static Future<List<String>> drainCaptured() async {
    try {
      final list = await _capture.invokeListMethod<String>('drainCaptured');
      return list ?? [];
    } catch (_) { return []; }
  }
}
