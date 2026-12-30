import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local user profile: display name + photo, set by the user in
/// Settings and shown on Home / in the drawer. Everything stays on
/// the phone — name in shared_preferences, cropped photo as a PNG
/// in the app documents folder. Nothing is hardcoded.
class ProfileService {
  static const _nameKey = 'profileName';
  static const _photoKey = 'profilePhotoPath';
  static const _photoFileName = 'profile_photo.png';

  static Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  static Future<String> name() async =>
      ((await _p).getString(_nameKey) ?? '').trim();

  static Future<void> setName(String value) async =>
      (await _p).setString(_nameKey, value.trim());

  /// Saved photo path, or null when no photo is set / file is gone.
  static Future<String?> photoPath() async {
    final path = (await _p).getString(_photoKey);
    if (path == null || path.isEmpty) return null;
    return File(path).existsSync() ? path : null;
  }

  /// Save cropped photo bytes and remember the path. Returns path.
  static Future<String> savePhoto(Uint8List pngBytes) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$_photoFileName');
    await file.writeAsBytes(pngBytes, flush: true);
    // Cache-bust: same filename each time, so callers key the image
    // by file mtime/length to force a reload after a change.
    await (await _p).setString(_photoKey, file.path);
    return file.path;
  }

  static Future<void> removePhoto() async {
    final p = await _p;
    final path = p.getString(_photoKey);
    await p.remove(_photoKey);
    if (path != null && path.isNotEmpty) {
      try {
        final file = File(path);
        if (file.existsSync()) await file.delete();
      } catch (_) {
        // A leftover file is harmless; the pref is already cleared.
      }
    }
  }

  /// Up-to-two-letter initials for the fallback avatar, e.g.
  /// "Asha Verma" -> "AV", "asha" -> "A", "" -> "".
  static String initials(String name) {
    final words =
        name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '';
    final first = words.first[0].toUpperCase();
    if (words.length == 1) return first;
    return '$first${words.last[0].toUpperCase()}';
  }
}
