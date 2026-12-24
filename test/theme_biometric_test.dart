import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/core/app_theme.dart';
import 'package:kharchabook/data/platform_services.dart';

void main() {
  group('theme presets (v2.1.1)', () {
    test('48 presets, unique ids and seeds, default is Kharcha Teal', () {
      expect(AppTheme.presets.length, 48);
      expect(AppTheme.presets.map((p) => p.id).toSet().length, 48);
      expect(AppTheme.presets.map((p) => p.seed).toSet().length, 48);
      expect(AppTheme.presets.first.id, 'kharcha_teal');
      expect(AppTheme.presets.first.seed, AppTheme.seed);
    });

    test('every preset builds light + dark Material 3 themes', () {
      for (final p in AppTheme.presets) {
        final light = AppTheme.light(p);
        final dark = AppTheme.dark(p);
        expect(light.useMaterial3, isTrue);
        expect(light.brightness, Brightness.light);
        expect(dark.brightness, Brightness.dark);
        // Seed actually drives the scheme (different seeds, different
        // primary colours from the default unless it IS the default).
        if (p.id != 'kharcha_teal') {
          expect(light.colorScheme.primary,
              isNot(AppTheme.light().colorScheme.primary));
        }
      }
    });

    test('unknown preset id falls back to default', () {
      expect(AppTheme.presetById('nope').id, 'kharcha_teal');
      expect(AppTheme.presetById(null).id, 'kharcha_teal');
      expect(AppTheme.presetById('royal_blue').name, 'Royal Blue');
    });
  });

  group('biometric error messages (v2.1.1)', () {
    test('known codes get user-readable reasons, never silent', () {
      for (final code in [
        'NotAvailable',
        'NotEnrolled',
        'PasscodeNotSet',
        'LockedOut',
        'PermanentlyLockedOut',
        'auth_in_progress',
        'something_else',
      ]) {
        final msg = PlatformServices.biometricErrorMessage(code, 'detail');
        expect(msg, isNotEmpty, reason: code);
      }
      expect(PlatformServices.biometricErrorMessage('NotEnrolled', null),
          contains('Settings'));
      expect(PlatformServices.biometricErrorMessage('LockedOut', null),
          contains('PIN'));
    });
  });
}
