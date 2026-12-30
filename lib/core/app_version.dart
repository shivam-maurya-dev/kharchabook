/// Current app version. Keep in sync with pubspec.yaml `version:`
/// (the build number after `+` is not part of update comparison).
const String kAppVersion = '2.20.0';

/// Parse a version tag like `v2.20.0`, `2.20.0+33` or `2.20` into
/// numeric parts. Returns null when nothing numeric is found.
List<int>? parseVersionParts(String raw) {
  var s = raw.trim();
  if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
  s = s.split('+').first.split('-').first.trim();
  if (s.isEmpty) return null;
  final parts = <int>[];
  for (final piece in s.split('.')) {
    final n = int.tryParse(piece.trim());
    if (n == null) return null;
    parts.add(n);
  }
  return parts.isEmpty ? null : parts;
}

/// Compare two version strings: negative when [a] < [b], 0 when
/// equal, positive when [a] > [b]. Missing parts count as 0, so
/// `2.20` == `2.20.0`. Unparseable input compares as equal (0) so a
/// malformed release tag never triggers a bogus update prompt.
int compareVersions(String a, String b) {
  final pa = parseVersionParts(a);
  final pb = parseVersionParts(b);
  if (pa == null || pb == null) return 0;
  final len = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < len; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  return 0;
}

/// True when [latest] is strictly newer than [current].
bool isNewerVersion(String latest, String current) =>
    compareVersions(latest, current) > 0;
