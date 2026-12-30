import 'dart:convert';
import 'dart:io';

import '../core/app_version.dart';

/// A newer release found on GitHub.
class UpdateInfo {
  final String version; // e.g. 2.21.0 (no leading v)
  final String downloadUrl; // APK asset URL (or release page)
  final String releaseUrl;
  const UpdateInfo({
    required this.version,
    required this.downloadUrl,
    required this.releaseUrl,
  });
}

/// Checks GitHub Releases for a newer KharchaBook version.
///
/// Privacy: this only GETs the public latest-release JSON. No user
/// data, device info or identifiers are sent. Any failure (offline,
/// timeout, rate limit, bad JSON) returns null so the app simply
/// carries on as normal.
class UpdateService {
  static const _latestUrl =
      'https://api.github.com/repos/shivam-maurya-dev/kharchabook/releases/latest';

  /// Returns [UpdateInfo] when a strictly newer version exists,
  /// otherwise null. Never throws.
  static Future<UpdateInfo?> checkForUpdate({
    String currentVersion = kAppVersion,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = timeout;
      final request = await client.getUrl(Uri.parse(_latestUrl)).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader,
          'application/vnd.github+json');
      request.headers.set(HttpHeaders.userAgentHeader, 'KharchaBook');
      final response = await request.close().timeout(timeout);
      if (response.statusCode != 200) return null;
      final body = await response.transform(utf8.decoder).join().timeout(timeout);
      return parseLatestRelease(body, currentVersion: currentVersion);
    } catch (_) {
      return null; // offline / timeout / anything: stay silent
    } finally {
      client?.close(force: true);
    }
  }

  /// Parse the GitHub "latest release" JSON. Split out for tests.
  static UpdateInfo? parseLatestRelease(
    String body, {
    String currentVersion = kAppVersion,
  }) {
    try {
      final data = jsonDecode(body);
      if (data is! Map) return null;
      final tag = (data['tag_name'] ?? '').toString();
      if (tag.isEmpty || !isNewerVersion(tag, currentVersion)) return null;
      final version = tag.startsWith('v') || tag.startsWith('V')
          ? tag.substring(1)
          : tag;
      final releaseUrl = (data['html_url'] ?? '').toString();
      var downloadUrl = releaseUrl;
      final assets = data['assets'];
      if (assets is List) {
        for (final asset in assets) {
          if (asset is Map &&
              (asset['name'] ?? '').toString().toLowerCase().endsWith('.apk')) {
            final url = (asset['browser_download_url'] ?? '').toString();
            if (url.isNotEmpty) {
              downloadUrl = url;
              break;
            }
          }
        }
      }
      if (downloadUrl.isEmpty) return null;
      return UpdateInfo(
        version: version,
        downloadUrl: downloadUrl,
        releaseUrl: releaseUrl,
      );
    } catch (_) {
      return null;
    }
  }
}
