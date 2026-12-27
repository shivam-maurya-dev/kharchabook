import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';
import 'package:local_auth/local_auth.dart';
import 'package:quick_actions/quick_actions.dart';

/// Result of a biometric check/unlock. [error] is a user-readable reason
/// whenever [ok] is false because of setup/hardware — never fail silently.
class BiometricResult {
  final bool ok;
  final String? error;
  const BiometricResult(this.ok, [this.error]);
}

/// Biometric, home-screen widget, app shortcuts.
class PlatformServices {
  static final _auth = LocalAuthentication();
  static bool _authInProgress = false;

  /// Map a local_auth PlatformException code to a user-readable message.
  static String biometricErrorMessage(String code, String? message) {
    switch (code) {
      case 'NotAvailable':
        return 'Fingerprint/face unlock is not available on this phone.';
      case 'NotEnrolled':
        return 'No fingerprint or face is set up on this phone. '
            'Add it in phone Settings > Security, then try again.';
      case 'PasscodeNotSet':
        return 'Set a screen lock (PIN/pattern) on this phone first, '
            'then add your fingerprint in phone Settings > Security.';
      case 'LockedOut':
        return 'Too many fingerprint attempts. Wait a few seconds and '
            'try again, or enter your PIN.';
      case 'PermanentlyLockedOut':
        return 'Fingerprint is locked on this phone. Unlock the phone '
            'with its PIN/pattern once, then try again.';
      case 'auth_in_progress':
        return 'Fingerprint check is already running.';
      default:
        return 'Fingerprint unlock failed'
            '${message == null || message.isEmpty ? '' : ': $message'}. '
            'Enter your PIN instead.';
    }
  }

  /// Is a fingerprint/face actually enrolled and usable?
  /// canCheckBiometrics alone is not enough, and isDeviceSupported()
  /// only says a device credential exists — both caused silent failure.
  static Future<BiometricResult> biometricStatus() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final enrolled = await _auth.getAvailableBiometrics();
      if (!canCheck || enrolled.isEmpty) {
        final supported = await _auth.isDeviceSupported();
        return BiometricResult(
            false,
            supported
                ? biometricErrorMessage('NotEnrolled', null)
                : biometricErrorMessage('NotAvailable', null));
      }
      return const BiometricResult(true);
    } on PlatformException catch (e) {
      return BiometricResult(false, biometricErrorMessage(e.code, e.message));
    } catch (e) {
      debugPrint('Biometric status failed: $e');
      return BiometricResult(
          false, biometricErrorMessage('unknown', e.toString()));
    }
  }

  static Future<bool> biometricAvailable() async =>
      (await biometricStatus()).ok;

  /// Show the fingerprint/face prompt. biometricOnly: true — the app PIN
  /// on the same screen is the fallback, so the system prompt must not
  /// divert to the device PIN/password (which hid the fingerprint option
  /// on some phones, and fails outright with no device lock set).
  static Future<BiometricResult> biometricUnlock() async {
    if (_authInProgress) {
      return BiometricResult(
          false, biometricErrorMessage('auth_in_progress', null));
    }
    final status = await biometricStatus();
    if (!status.ok) return status;
    _authInProgress = true;
    try {
      final ok = await _auth.authenticate(
        localizedReason: 'Unlock KharchaBook with fingerprint',
        options: const AuthenticationOptions(
            biometricOnly: true, stickyAuth: true),
      );
      return ok
          ? const BiometricResult(true)
          : const BiometricResult(false,
              'Fingerprint not recognised or cancelled. Try again, or enter your PIN.');
    } on PlatformException catch (e) {
      debugPrint('Biometric failed: ${e.code} ${e.message}');
      return BiometricResult(false, biometricErrorMessage(e.code, e.message));
    } catch (e) {
      debugPrint('Biometric failed: $e');
      return BiometricResult(
          false, biometricErrorMessage('unknown', e.toString()));
    } finally {
      _authInProgress = false;
    }
  }

  /// Home-screen widget data. When [hidden] is true (hide-balances
  /// on, or app PIN-locked) every amount is masked here as well as in
  /// the widget provider, so real figures never reach the widget.
  static Future<void> updateWidget(String balance, String monthExpense,
      {String today = '', String safe = '', bool hidden = false}) async {
    try {
      const mask = '₹ ••••';
      await HomeWidget.saveWidgetData<String>(
          'balance', hidden ? mask : balance);
      await HomeWidget.saveWidgetData<String>(
          'month_expense', hidden ? mask : monthExpense);
      await HomeWidget.saveWidgetData<String>(
          'today_expense', hidden ? mask : today);
      await HomeWidget.saveWidgetData<String>(
          'safe_to_spend', hidden ? mask : safe);
      await HomeWidget.saveWidgetData<String>(
          'hidden', hidden ? 'true' : 'false');
      await HomeWidget.updateWidget(
          name: 'KharchaWidgetProvider', androidName: 'KharchaWidgetProvider');
    } catch (e) {
      debugPrint('Widget update failed: $e');
    }
  }

  static void initShortcuts(void Function(String) onAction) {
    try {
      const QuickActions().initialize(onAction);
      const QuickActions().setShortcutItems(const [
        ShortcutItem(type: 'add_expense', localizedTitle: 'Add expense'),
        ShortcutItem(type: 'add_income', localizedTitle: 'Add income'),
        ShortcutItem(type: 'voice_entry', localizedTitle: 'Voice entry'),
        ShortcutItem(type: 'mega_hub', localizedTitle: 'All features'),
        ShortcutItem(type: 'udhaar', localizedTitle: 'Lent & Borrowed'),
      ]);
    } catch (e) {
      debugPrint('Shortcuts failed: $e');
    }
  }
}
