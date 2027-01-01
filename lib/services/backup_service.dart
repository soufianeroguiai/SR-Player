import 'package:shared_preferences/shared_preferences.dart';

/// Library data kept outside SettingsProvider, as stored in SharedPreferences.
class BackupService {
  static const _strings = ['playlists_v2', 'bookmarks_json', 'music_playlists'];
  static const _lists = [
    'favorite_paths',
    'hidden_paths',
    'recent_paths',
    'music_favorites',
  ];
  static const _positionPrefix = 'pos_';

  static Future<Map<String, dynamic>> collectLibrary() async {
    final p = await SharedPreferences.getInstance();
    return {
      for (final k in _strings)
        if (p.getString(k) != null) k: p.getString(k),
      for (final k in _lists)
        if (p.getStringList(k) != null) k: p.getStringList(k),
      for (final k in p.getKeys())
        if (k.startsWith(_positionPrefix)) k: p.getInt(k),
    };
  }

  /// Replaces the keys present in [data]; anything absent is left as it is.
  static Future<void> restoreLibrary(Map<String, dynamic> data) async {
    // Convert everything first so a damaged file changes nothing.
    final strings = <String, String>{};
    final lists = <String, List<String>>{};
    final positions = <String, int>{};
    for (final e in data.entries) {
      if (_strings.contains(e.key)) {
        strings[e.key] = e.value as String;
      } else if (_lists.contains(e.key)) {
        lists[e.key] = List<String>.from(e.value as List);
      } else if (e.key.startsWith(_positionPrefix)) {
        positions[e.key] = (e.value as num).toInt();
      }
    }
    final p = await SharedPreferences.getInstance();
    for (final e in strings.entries) {
      await p.setString(e.key, e.value);
    }
    for (final e in lists.entries) {
      await p.setStringList(e.key, e.value);
    }
    for (final e in positions.entries) {
      await p.setInt(e.key, e.value);
    }
  }
}
