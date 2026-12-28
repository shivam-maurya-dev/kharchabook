import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kharchabook/core/app_fonts.dart';
import 'package:kharchabook/core/app_theme.dart';
import 'package:kharchabook/data/platform_services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Fonts download at runtime on a real phone; tests must not fetch.
  GoogleFonts.config.allowRuntimeFetching = false;
  group('real themes (v2.2.0)', () {
    test('20 themes = 10 families x 2 variants, unique ids', () {
      expect(AppTheme.presets.length, 20);
      expect(AppTheme.presets.map((p) => p.id).toSet().length, 20);
      expect(AppTheme.families.length, 10);
      for (final family in AppTheme.families) {
        expect(
            AppTheme.presets.where((p) => p.family == family).length, 2,
            reason: family);
      }
      expect(AppTheme.presets.first.id, 'kharcha_teal');
      expect(AppTheme.presets.first.seed, AppTheme.seed);
    });

    test('families really differ in design, not only colour', () {
      final byFamily = {
        for (final f in AppTheme.families)
          f: AppTheme.presets.firstWhere((p) => p.family == f)
      };
      // Card radius, button radius and density vary across families.
      expect(byFamily.values.map((p) => p.cardRadius).toSet().length,
          greaterThanOrEqualTo(6));
      expect(byFamily.values.map((p) => p.buttonRadius).toSet().length,
          greaterThanOrEqualTo(5));
      expect(byFamily.values.map((p) => p.density).toSet().length,
          greaterThanOrEqualTo(3));
      expect(byFamily.values.any((p) => p.coloredAppBar), isTrue);
      expect(byFamily.values.any((p) => p.cardElevation > 0), isTrue);
      expect(byFamily.values.any((p) => p.cardBorderWidth > 0), isTrue);
      expect(byFamily.values.any((p) => p.filledInputs), isTrue);
      // Built themes carry the family design.
      final paper = AppTheme.light(byFamily['Paper Notebook']);
      final colorful = AppTheme.light(byFamily['Colorful']);
      expect(paper.scaffoldBackgroundColor, const Color(0xFFFBF6EC));
      expect(colorful.cardTheme.elevation, 3);
      expect(paper.cardTheme.elevation, 0);
      expect(colorful.floatingActionButtonTheme.shape,
          isA<CircleBorder>()); // pill button family
    });

    test('Dark Premium and Neon stay dark in light mode too', () {
      for (final id in ['premium_gold', 'premium_silver', 'neon_cyan', 'neon_lime']) {
        final p = AppTheme.presetById(id);
        expect(AppTheme.light(p).brightness, Brightness.dark, reason: id);
        expect(AppTheme.dark(p).brightness, Brightness.dark, reason: id);
      }
      final clean = AppTheme.presetById('kharcha_teal');
      expect(AppTheme.light(clean).brightness, Brightness.light);
      expect(AppTheme.dark(clean).brightness, Brightness.dark);
    });

    test('every theme builds light + dark Material 3', () {
      for (final p in AppTheme.presets) {
        expect(AppTheme.light(p).useMaterial3, isTrue, reason: p.id);
        expect(AppTheme.dark(p).useMaterial3, isTrue, reason: p.id);
      }
    });

    test('old colour-preset ids migrate to nearest theme', () {
      expect(AppTheme.presetById('royal_blue').id, 'clean_blue');
      expect(AppTheme.presetById('golden').id, 'premium_gold');
      expect(AppTheme.presetById('coffee').family, 'Paper Notebook');
      expect(AppTheme.presetById('nope').id, 'kharcha_teal');
      expect(AppTheme.presetById(null).id, 'kharcha_teal');
    });
  });

  group('text designs / fonts (v2.2.0)', () {
    test('Default + 20 fonts, unique ids and families', () {
      expect(AppFonts.choices.length, 21);
      expect(AppFonts.choices.first.id, 'default');
      expect(AppFonts.choices.map((f) => f.id).toSet().length, 21);
      // Default is original Poppins, so 20 unique families.
      expect(AppFonts.choices.map((f) => f.family).toSet().length, 20);
      expect(AppFonts.defaultChoice.family, 'Poppins');
    });

    test('most fonts carry Hindi or Gujarati glyphs', () {
      expect(AppFonts.choices.where((f) => f.devanagari).length,
          greaterThanOrEqualTo(10));
      expect(AppFonts.choices.where((f) => f.gujarati).length,
          greaterThanOrEqualTo(5));
    });

    test('unknown font id falls back to default', () {
      expect(AppFonts.byId('nope').id, AppFonts.choices.first.id);
      expect(AppFonts.byId(null).id, AppFonts.choices.first.id);
      expect(AppFonts.byId('baloo2').family, 'Baloo 2');
    });

    test('theme text carries chosen font + Hindi/Gujarati fallback', () {
      final font = AppFonts.byId('caveat'); // Latin-only display font
      final theme = AppTheme.light(AppTheme.presets.first, font);
      final body = theme.textTheme.bodyMedium!;
      expect(body.fontFamily, contains('Caveat'));
      expect(body.fontFamilyFallback,
          containsAll(['Noto Sans Devanagari', 'Noto Sans Gujarati']));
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
