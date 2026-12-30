import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/core/app_theme.dart';
import 'package:kharchabook/core/app_version.dart';
import 'package:kharchabook/core/ui_style.dart';
import 'package:kharchabook/data/profile_service.dart';
import 'package:kharchabook/data/update_service.dart';
import 'package:kharchabook/presentation/state/app_state.dart';
import 'package:kharchabook/presentation/widgets/profile_avatar.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('version compare', () {
    test('parses tags and build numbers', () {
      expect(parseVersionParts('v2.20.0'), [2, 20, 0]);
      expect(parseVersionParts('2.20.0+33'), [2, 20, 0]);
      expect(parseVersionParts('2.20'), [2, 20]);
      expect(parseVersionParts('nonsense'), isNull);
      expect(parseVersionParts(''), isNull);
    });

    test('compares numerically, missing parts are zero', () {
      expect(compareVersions('2.20.0', '2.19.0'), greaterThan(0));
      expect(compareVersions('2.19.0', '2.20.0'), lessThan(0));
      expect(compareVersions('v2.20.0', '2.20.0'), 0);
      expect(compareVersions('2.20', '2.20.0'), 0);
      expect(compareVersions('2.9.0', '2.10.0'), lessThan(0));
      expect(compareVersions('3.0.0', '2.99.99'), greaterThan(0));
      expect(isNewerVersion('2.20.1', kAppVersion), isTrue);
      expect(isNewerVersion(kAppVersion, kAppVersion), isFalse);
      expect(isNewerVersion('garbage', kAppVersion), isFalse);
    });

    test('current version matches pubspec', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('version: $kAppVersion+'));
    });
  });

  group('update check parsing', () {
    String releaseJson(String tag, {bool withApk = true}) => jsonEncode({
          'tag_name': tag,
          'html_url':
              'https://github.com/shivam-maurya-dev/kharchabook/releases/tag/$tag',
          'assets': withApk
              ? [
                  {
                    'name': 'KharchaBook-$tag.apk',
                    'browser_download_url':
                        'https://github.com/shivam-maurya-dev/kharchabook/releases/download/$tag/KharchaBook-$tag.apk',
                  }
                ]
              : [],
        });

    test('newer release returns APK download URL', () {
      final info = UpdateService.parseLatestRelease(releaseJson('v2.21.0'));
      expect(info, isNotNull);
      expect(info!.version, '2.21.0');
      expect(info.downloadUrl, endsWith('KharchaBook-v2.21.0.apk'));
    });

    test('same or older release returns null', () {
      expect(
          UpdateService.parseLatestRelease(releaseJson('v$kAppVersion')),
          isNull);
      expect(UpdateService.parseLatestRelease(releaseJson('v2.19.0')),
          isNull);
    });

    test('no APK asset falls back to release page', () {
      final info = UpdateService.parseLatestRelease(
          releaseJson('v9.0.0', withApk: false));
      expect(info!.downloadUrl, contains('/releases/tag/v9.0.0'));
    });

    test('bad JSON returns null, never throws', () {
      expect(UpdateService.parseLatestRelease('not json'), isNull);
      expect(UpdateService.parseLatestRelease('{}'), isNull);
      expect(UpdateService.parseLatestRelease('[]'), isNull);
    });
  });

  group('profile store', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('name saves, trims and reloads', () async {
      expect(await ProfileService.name(), '');
      await ProfileService.setName('  Test User  ');
      expect(await ProfileService.name(), 'Test User');
    });

    test('photo path null when unset or file missing', () async {
      expect(await ProfileService.photoPath(), isNull);
      SharedPreferences.setMockInitialValues(
          {'profilePhotoPath': '/nonexistent/profile_photo.png'});
      expect(await ProfileService.photoPath(), isNull);
    });

    test('initials', () {
      expect(ProfileService.initials('Asha Verma'), 'AV');
      expect(ProfileService.initials('asha'), 'A');
      expect(ProfileService.initials('  '), '');
      expect(ProfileService.initials('A B C'), 'AC');
    });

    test('AppState profile setters persist + notify', () async {
      final state = AppState();
      var notified = 0;
      state.addListener(() => notified++);
      await state.setProfileName('Test User');
      expect(state.profileName, 'Test User');
      expect(await ProfileService.name(), 'Test User');
      expect(notified, greaterThan(0));
    });
  });

  group('profile header widget', () {
    Widget header(ThemeData theme, String name) => MaterialApp(
          theme: theme,
          home: Scaffold(
            appBar: AppBar(
              leading: const Icon(Icons.menu),
              titleSpacing: 0,
              title: Row(children: [
                ProfileAvatar(name: name, photoPath: null, radius: 19),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Hello,'),
                      Text(name.isEmpty ? 'KharchaBook' : name,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ]),
            ),
            body: const SizedBox(),
          ),
        );

    testWidgets('shows Hello + name in every style, light and dark',
        (tester) async {
      for (final style in UiStyles.all) {
        for (final dark in [false, true]) {
          final theme = dark
              ? AppTheme.dark(null, null, style)
              : AppTheme.light(null, null, style);
          await tester.pumpWidget(header(theme, 'Test User'));
          await tester.pump();
          expect(tester.takeException(), isNull,
              reason: '${style.id} dark=$dark');
          expect(find.text('Hello,'), findsOneWidget);
          expect(find.text('Test User'), findsOneWidget);
          expect(find.text('TU'), findsOneWidget); // initials avatar
        }
      }
    });

    testWidgets('falls back to KharchaBook + person icon when unset',
        (tester) async {
      await tester.pumpWidget(
          header(AppTheme.light(null, null, UiStyles.byId('soft_ui')), ''));
      await tester.pump();
      expect(find.text('KharchaBook'), findsOneWidget);
      expect(find.byIcon(Icons.person), findsOneWidget);
    });
  });
}
