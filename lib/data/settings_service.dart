import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  static Future<SharedPreferences> get _p => SharedPreferences.getInstance();
  static Future<bool> darkMode() async => (await _p).getBool('dark') ?? false;
  static Future<void> setDarkMode(bool v) async => (await _p).setBool('dark', v);
  static Future<String> currencyCode() async => (await _p).getString('currency') ?? 'INR';
  static Future<void> setCurrencyCode(String v) async => (await _p).setString('currency', v);
  static Future<bool> onboardingDone() async => (await _p).getBool('onboardingDone') ?? false;
  static Future<void> setOnboardingDone() async => (await _p).setBool('onboardingDone', true);
  static Future<String?> pin() async => (await _p).getString('pin');
  static Future<void> setPin(String? v) async {
    final p = await _p;
    if (v == null) { await p.remove('pin'); } else { await p.setString('pin', v); }
  }
}
