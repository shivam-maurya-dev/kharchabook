import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App settings + PIN security. PIN is never stored in plain text:
/// only a random salt and sha256(salt:PIN) are kept. Legacy v1.0
/// plain-text PINs are migrated to a hash on first successful verify.
class SettingsService {
  static Future<SharedPreferences> get _p => SharedPreferences.getInstance();
  static Future<bool> darkMode() async => (await _p).getBool('dark') ?? false;
  static Future<void> setDarkMode(bool v) async => (await _p).setBool('dark', v);
  static Future<String> themePresetId() async =>
      (await _p).getString('themePreset') ?? 'kharcha_teal';
  static Future<void> setThemePresetId(String v) async =>
      (await _p).setString('themePreset', v);
  static Future<String> fontId() async =>
      (await _p).getString('fontId') ?? 'poppins';
  static Future<void> setFontId(String v) async =>
      (await _p).setString('fontId', v);
  static Future<String> uiStyleId() async =>
      (await _p).getString('uiStyle') ?? 'material';
  static Future<void> setUiStyleId(String v) async =>
      (await _p).setString('uiStyle', v);
  static Future<String> currencyCode() async => (await _p).getString('currency') ?? 'INR';
  static Future<void> setCurrencyCode(String v) async => (await _p).setString('currency', v);
  static Future<String> languageCode() async => (await _p).getString('language') ?? 'en';
  static Future<void> setLanguageCode(String v) async => (await _p).setString('language', v);
  /// Terms version the user accepted on the first-launch gate.
  /// Bump [currentTermsVersion] when the Terms change materially so
  /// the gate is shown again.
  static const currentTermsVersion = 1;
  static Future<int> termsAcceptedVersion() async =>
      (await _p).getInt('termsAcceptedVersion') ?? 0;
  static Future<void> setTermsAcceptedVersion(int v) async =>
      (await _p).setInt('termsAcceptedVersion', v);
  static Future<bool> onboardingDone() async => (await _p).getBool('onboardingDone') ?? false;
  static Future<void> setOnboardingDone() async => (await _p).setBool('onboardingDone', true);

  static Future<bool> hideBalances() async => (await _p).getBool('hideBalances') ?? false;
  static Future<void> setHideBalances(bool v) async => (await _p).setBool('hideBalances', v);
  static Future<bool> biometric() async => (await _p).getBool('biometric') ?? false;
  static Future<void> setBiometric(bool v) async => (await _p).setBool('biometric', v);
  static Future<int> autoLockMinutes() async => (await _p).getInt('autoLockMinutes') ?? 0;
  static Future<void> setAutoLockMinutes(int v) async => (await _p).setInt('autoLockMinutes', v);
  static Future<int> salaryDay() async => (await _p).getInt('salaryDay') ?? 1;
  static Future<void> setSalaryDay(int v) async => (await _p).setInt('salaryDay', v.clamp(1,28));
  static Future<bool> budgetRollover() async => (await _p).getBool('budgetRollover') ?? false;
  static Future<void> setBudgetRollover(bool v) async => (await _p).setBool('budgetRollover', v);
  static Future<String> voiceLocale() async =>
      (await _p).getString('voiceLocale') ?? 'en-IN';
  static Future<void> setVoiceLocale(String v) async =>
      (await _p).setString('voiceLocale', v);
  /// Prefer on-device recognition. Default OFF: most phones have no
  /// offline pack for en-IN/hi-IN/gu-IN, and forcing on-device made
  /// the recognizer fail with a misleading network error even with
  /// internet ON. Online recognition works out of the box; if the
  /// user turns this on and on-device fails, the sheet auto-retries
  /// online once.
  static Future<bool> voiceOfflineOnly() async =>
      (await _p).getBool('voiceOfflineOnly') ?? false;
  static Future<void> setVoiceOfflineOnly(bool v) async =>
      (await _p).setBool('voiceOfflineOnly', v);
  static Future<bool> voiceDisclosureSeen() async =>
      (await _p).getBool('voiceDisclosureSeen') ?? false;
  static Future<void> setVoiceDisclosureSeen() async =>
      (await _p).setBool('voiceDisclosureSeen', true);
  /// Draggable mic button position on Home, as 0..1 fractions of the
  /// usable width/height so it survives rotation and screen sizes.
  /// Null = never moved, use the default spot above the Add button.
  static Future<(double, double)?> voiceMicPosition() async {
    final p = await _p;
    final x = p.getDouble('voiceMicX');
    final y = p.getDouble('voiceMicY');
    if (x == null || y == null) return null;
    return (x.clamp(0, 1).toDouble(), y.clamp(0, 1).toDouble());
  }

  static Future<void> setVoiceMicPosition(double x, double y) async {
    final p = await _p;
    await p.setDouble('voiceMicX', x.clamp(0, 1).toDouble());
    await p.setDouble('voiceMicY', y.clamp(0, 1).toDouble());
  }

  // ---- v2.13 mega settings ----
  static Future<String> activeBook() async =>
      (await _p).getString('activeBook') ?? 'Personal';
  static Future<void> setActiveBook(String v) async =>
      (await _p).setString('activeBook', v.isEmpty ? 'Personal' : v);
  static Future<bool> lakhFormat() async =>
      (await _p).getBool('lakhFormat') ?? false;
  static Future<void> setLakhFormat(bool v) async =>
      (await _p).setBool('lakhFormat', v);
  static Future<bool> largeText() async =>
      (await _p).getBool('largeText') ?? false;
  static Future<void> setLargeText(bool v) async =>
      (await _p).setBool('largeText', v);
  /// Auto-backup reminder interval in days (0 = off). Default 7.
  static Future<int> autoBackupDays() async =>
      (await _p).getInt('autoBackupDays') ?? 7;
  static Future<void> setAutoBackupDays(int v) async =>
      (await _p).setInt('autoBackupDays', v.clamp(0, 365));
  /// ISO timestamp of the last successful backup, '' = never.
  static Future<String> lastBackupAt() async =>
      (await _p).getString('lastBackupAt') ?? '';
  static Future<void> setLastBackupAt(String v) async =>
      (await _p).setString('lastBackupAt', v);

  static Future<String> upiId() async => (await _p).getString('upiId') ?? '';
  static Future<void> setUpiId(String v) async => (await _p).setString('upiId', v);
  static const maxPinAttempts = 5;
  static const lockoutDuration = Duration(minutes: 5);
  static String _hash(String salt, String pin) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  static Future<bool> hasPin() async {
    final p = await _p;
    return p.getString('pinHash') != null || p.getString('pin') != null;
  }

  /// Compatibility marker only; never returns the actual PIN.
  static Future<String?> pin() async => (await hasPin()) ? 'set' : null;

  static Future<void> setPin(String? pin) async {
    final p = await _p;
    await p.remove('pin');
    if (pin == null) {
      await p.remove('pinHash');
      await p.remove('pinSalt');
      await p.remove('pinAttempts');
      await p.remove('pinLockoutUntil');
      return;
    }
    final rng = Random.secure();
    final salt = base64UrlEncode(List<int>.generate(16, (_) => rng.nextInt(256)));
    await p.setString('pinSalt', salt);
    await p.setString('pinHash', _hash(salt, pin));
    await p.remove('pinAttempts');
    await p.remove('pinLockoutUntil');
  }

  static Future<int> pinLockoutSeconds() async {
    final until = (await _p).getInt('pinLockoutUntil') ?? 0;
    final left = until - DateTime.now().millisecondsSinceEpoch;
    return left <= 0 ? 0 : (left / 1000).ceil();
  }

  static Future<int> pinAttemptsLeft() async =>
      maxPinAttempts - ((await _p).getInt('pinAttempts') ?? 0);

  static Future<bool> verifyPin(String pin) async {
    final p = await _p;
    if (await pinLockoutSeconds() > 0) return false;
    final salt = p.getString('pinSalt');
    final hash = p.getString('pinHash');
    bool ok;
    if (salt != null && hash != null) {
      ok = _hash(salt, pin) == hash;
    } else {
      ok = p.getString('pin') != null && p.getString('pin') == pin;
      if (ok) await setPin(pin); // migrate legacy plain text to hash
    }
    if (ok) {
      await p.remove('pinAttempts');
      await p.remove('pinLockoutUntil');
    } else {
      final attempts = (p.getInt('pinAttempts') ?? 0) + 1;
      await p.setInt('pinAttempts', attempts);
      if (attempts >= maxPinAttempts) {
        await p.setInt('pinLockoutUntil',
            DateTime.now().add(lockoutDuration).millisecondsSinceEpoch);
        await p.setInt('pinAttempts', 0);
      }
    }
    return ok;
  }

  /// Recovery: removes PIN only, data is kept. Callers must warn first.
  static Future<void> resetPin() => setPin(null);
}
