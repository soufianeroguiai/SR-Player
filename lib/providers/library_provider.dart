import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:ffmpeg_kit_extended_flutter/ffmpeg_kit_extended_flutter.dart';
import '../models/video_item.dart';
import '../models/playlist.dart';
import '../services/thumbnail_service.dart';

enum LibraryError { none, permissionDenied, scanFailed }

class RenameHistoryEntry {
  final String oldPath;
  final String newPath;
  final String oldName;
  final String newName;
  final DateTime timestamp;

  const RenameHistoryEntry({
    required this.oldPath,
    required this.newPath,
    required this.oldName,
    required this.newName,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'oldPath': oldPath,
        'newPath': newPath,
        'oldName': oldName,
        'newName': newName,
        'timestamp': timestamp.millisecondsSinceEpoch,
      };

  factory RenameHistoryEntry.fromJson(Map<String, dynamic> json) =>
      RenameHistoryEntry(
        oldPath: json['oldPath'] as String,
        newPath: json['newPath'] as String,
        oldName: json['oldName'] as String,
        newName: json['newName'] as String,
        timestamp: DateTime.fromMillisecondsSinceEpoch(
            (json['timestamp'] as int?) ?? 0),
      );
}

class LibraryProvider extends ChangeNotifier {
  List<VideoItem> _videos = [];
  List<String> _recentPaths = [];
  Set<String> _hiddenPaths = {};
  Set<String> _favoritePaths = {};
  List<Playlist> _playlists = [];
  List<RenameHistoryEntry> _renameHistory = [];
  bool _loading = false;
  String? _error;
  LibraryError _errorType = LibraryError.none;

  final Map<String, int> _positions = {};
  Map<String, List<int>> _bookmarks = {};

  List<VideoItem>? _visibleVideosCache;

  List<VideoItem> get videos {
    return _visibleVideosCache ??=
        _videos.where((v) => !_hiddenPaths.contains(v.path)).toList();
  }

  List<VideoItem> get allVideos => _videos;
  List<String> get recentPaths => _recentPaths;
  Set<String> get hiddenPaths => _hiddenPaths;
  Set<String> get favoritePaths => _favoritePaths;
  List<Playlist> get playlists => _playlists;
  List<RenameHistoryEntry> get renameHistory =>
      List.unmodifiable(_renameHistory);
  bool get loading => _loading;
  String? get error => _error;
  LibraryError get errorType => _errorType;

  @override
  void notifyListeners() {
    _visibleVideosCache = null;
    super.notifyListeners();
  }

  Map<String, List<VideoItem>> get byFolder {
    final map = <String, List<VideoItem>>{};
    for (final v in videos) {
      map.putIfAbsent(v.folder, () => []).add(v);
    }
    return map;
  }

  Duration? getCachedPosition(String path) {
    final ms = _positions[path];
    if (ms == null || ms <= 0) return null;
    return Duration(milliseconds: ms);
  }

  Future<Duration?> getPosition(String path) async {
    final p = await SharedPreferences.getInstance();
    final ms = p.getInt('pos_$path');
    if (ms != null && ms > 0) {
      _positions[path] = ms;
      return Duration(milliseconds: ms);
    }
    return null;
  }

  /// [notify] = false للحفظ الدوري أثناء التشغيل: يتجنّب إعادة بناء الشاشات
  /// التي تراقب المكتبة (مثل شاشة المشغّل) كل بضع ثوانٍ.
  Future<void> savePosition(String path, Duration position,
      {bool notify = true}) async {
    _positions[path] = position.inMilliseconds;
    final p = await SharedPreferences.getInstance();
    await p.setInt('pos_$path', position.inMilliseconds);
    if (notify) notifyListeners();
  }

  Future<void> clearPosition(String path) async {
    _positions.remove(path);
    final p = await SharedPreferences.getInstance();
    await p.remove('pos_$path');
    notifyListeners();
  }

  List<Duration> getBookmarks(String path) {
    final list = _bookmarks[path] ?? const <int>[];
    return list.map((ms) => Duration(milliseconds: ms)).toList();
  }

  Future<void> loadBookmarks() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('bookmarks_json');
    if (raw != null) {
      try {
        final Map<String, dynamic> decoded = json.decode(raw);
        _bookmarks =
            decoded.map((k, v) => MapEntry(k, List<int>.from(v as List)));
      } catch (_) {
        _bookmarks = {};
      }
    }
    notifyListeners();
  }

  Future<void> _saveBookmarks() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('bookmarks_json', json.encode(_bookmarks));
  }

  Future<void> addBookmark(String path, Duration position) async {
    final list = _bookmarks.putIfAbsent(path, () => []);
    final ms = position.inMilliseconds;
    if (list.any((e) => (e - ms).abs() < 2000)) return;
    list.add(ms);
    list.sort();
    await _saveBookmarks();
    notifyListeners();
  }

  Future<void> removeBookmark(String path, Duration position) async {
    final list = _bookmarks[path];
    if (list == null) return;
    list.remove(position.inMilliseconds);
    if (list.isEmpty) _bookmarks.remove(path);
    await _saveBookmarks();
    notifyListeners();
  }

  Future<void> clearBookmarks(String path) async {
    _bookmarks.remove(path);
    await _saveBookmarks();
    notifyListeners();
  }

  Future<void> loadHidden() async {
    final p = await SharedPreferences.getInstance();
    _hiddenPaths = Set<String>.from(p.getStringList('hidden_paths') ?? []);
    notifyListeners();
  }

  Future<void> hideVideo(String path) async {
    _hiddenPaths.add(path);
    final p = await SharedPreferences.getInstance();
    await p.setStringList('hidden_paths', _hiddenPaths.toList());
    notifyListeners();
  }

  Future<void> unhideVideo(String path) async {
    _hiddenPaths.remove(path);
    final p = await SharedPreferences.getInstance();
    await p.setStringList('hidden_paths', _hiddenPaths.toList());
    notifyListeners();
  }

  Future<void> clearHidden() async {
    _hiddenPaths.clear();
    final p = await SharedPreferences.getInstance();
    await p.remove('hidden_paths');
    notifyListeners();
  }

  bool isFavorite(String path) => _favoritePaths.contains(path);

  Future<void> loadFavorites() async {
    final p = await SharedPreferences.getInstance();
    _favoritePaths = Set<String>.from(p.getStringList('favorite_paths') ?? []);
    notifyListeners();
  }

  Future<void> toggleFavorite(String path) async {
    if (_favoritePaths.contains(path)) {
      _favoritePaths.remove(path);
    } else {
      _favoritePaths.add(path);
    }
    final p = await SharedPreferences.getInstance();
    await p.setStringList('favorite_paths', _favoritePaths.toList());
    notifyListeners();
  }

  bool isInPlaylist(String path) =>
      _playlists.any((pl) => pl.videoPaths.contains(path));

  List<Playlist> playlistsContaining(String path) =>
      _playlists.where((pl) => pl.videoPaths.contains(path)).toList();

  Playlist? playlistById(String id) {
    try {
      return _playlists.firstWhere((pl) => pl.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<void> loadPlaylist() async {
    final p = await SharedPreferences.getInstance();
    final stored = p.getString('playlists_v2');

    if (stored != null) {
      try {
        final list = jsonDecode(stored) as List;
        _playlists = list
            .map((e) => Playlist.fromJson(e as Map<String, dynamic>))
            .toList();
        notifyListeners();
        return;
      } catch (_) {}
    }

    final oldPaths = p.getStringList('playlist_paths') ?? [];
    if (oldPaths.isNotEmpty) {
      _playlists = [
        Playlist(id: _newPlaylistId(), name: 'قائمتي', videoPaths: oldPaths),
      ];
      await _savePlaylists();
      await p.remove('playlist_paths');
    } else {
      _playlists = [];
    }
    notifyListeners();
  }

  Future<void> _savePlaylists() async {
    final p = await SharedPreferences.getInstance();
    final encoded = jsonEncode(_playlists.map((pl) => pl.toJson()).toList());
    await p.setString('playlists_v2', encoded);
  }

  String _newPlaylistId() => DateTime.now().microsecondsSinceEpoch.toString();

  Future<Playlist> createPlaylist(String name) async {
    final playlist = Playlist(id: _newPlaylistId(), name: name.trim());
    _playlists.add(playlist);
    await _savePlaylists();
    notifyListeners();
    return playlist;
  }

  Future<void> renamePlaylist(String id, String newName) async {
    final playlist = playlistById(id);
    if (playlist == null || newName.trim().isEmpty) return;
    playlist.name = newName.trim();
    await _savePlaylists();
    notifyListeners();
  }

  Future<void> deletePlaylist(String id) async {
    _playlists.removeWhere((pl) => pl.id == id);
    await _savePlaylists();
    notifyListeners();
  }

  Future<bool> addToPlaylist(String playlistId, String videoPath) async {
    final playlist = playlistById(playlistId);
    if (playlist == null) return false;
    if (playlist.videoPaths.contains(videoPath)) return false;
    playlist.videoPaths.add(videoPath);
    await _savePlaylists();
    notifyListeners();
    return true;
  }

  Future<void> removeFromPlaylist(String playlistId, String videoPath) async {
    final playlist = playlistById(playlistId);
    if (playlist == null) return;
    playlist.videoPaths.remove(videoPath);
    await _savePlaylists();
    notifyListeners();
  }

  Future<void> reorderPlaylistItems(
      String playlistId, int oldIndex, int newIndex) async {
    final playlist = playlistById(playlistId);
    if (playlist == null) return;
    if (newIndex > oldIndex) newIndex -= 1;
    final path = playlist.videoPaths.removeAt(oldIndex);
    playlist.videoPaths.insert(newIndex, path);
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> setPlaylistOrder(
      String playlistId, List<String> orderedPaths) async {
    final playlist = playlistById(playlistId);
    if (playlist == null) return;
    final existing = playlist.videoPaths.toSet();
    final reordered = orderedPaths.where(existing.contains).toList();
    for (final p in playlist.videoPaths) {
      if (!reordered.contains(p)) reordered.add(p);
    }
    playlist.videoPaths
      ..clear()
      ..addAll(reordered);
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> loadRenameHistory() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('rename_history_v1');
    if (raw == null) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      _renameHistory = list
          .map((e) => RenameHistoryEntry.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _saveRenameHistory() async {
    final p = await SharedPreferences.getInstance();
    if (_renameHistory.length > 60) {
      _renameHistory = _renameHistory.sublist(0, 60);
    }
    await p.setString(
      'rename_history_v1',
      jsonEncode(_renameHistory.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> recordRename({
    required String oldPath,
    required String newPath,
    required String oldName,
    required String newName,
  }) async {
    _renameHistory.insert(
      0,
      RenameHistoryEntry(
        oldPath: oldPath,
        newPath: newPath,
        oldName: oldName,
        newName: newName,
        timestamp: DateTime.now(),
      ),
    );
    await _saveRenameHistory();
    notifyListeners();
  }

  /// يرحّل كل المراجع المرتبطة بالمسار القديم إلى المسار الجديد دون فقدان بيانات المستخدم.
  Future<VideoItem?> migratePath(
    String oldPath,
    String newPath, {
    VideoItem? updatedItem,
    bool recordHistory = true,
  }) async {
    if (oldPath == newPath) return updatedItem;

    final prefs = await SharedPreferences.getInstance();
    final newFileName = newPath.split('/').last;
    final parts = newPath.split('/');
    final newFolder = parts.length > 1 ? parts[parts.length - 2] : '';

    VideoItem? migratedVideo;
    bool foundInVideos = false;

    _videos = _videos.map((v) {
      if (v.path != oldPath) return v;
      foundInVideos = true;
      final next = (updatedItem ?? v).copyWith(
        id: v.id == oldPath ? newPath : v.id,
        path: newPath,
        name: newFileName,
        folder: newFolder.isNotEmpty ? newFolder : v.folder,
      );
      migratedVideo = next;
      return next;
    }).toList();

    if (!foundInVideos && updatedItem != null) {
      migratedVideo = updatedItem.copyWith(
        id: updatedItem.id == oldPath ? newPath : updatedItem.id,
        path: newPath,
        name: newFileName,
        folder: newFolder.isNotEmpty ? newFolder : updatedItem.folder,
      );
      _videos.add(migratedVideo!);
    }

    // 1. سجل المشاهدة الأخيرة
    bool recentChanged = false;
    _recentPaths = _recentPaths.map((p) {
      if (p == oldPath) {
        recentChanged = true;
        return newPath;
      }
      return p;
    }).toList();
    if (recentChanged) {
      await prefs.setStringList('recent_paths', _recentPaths);
    }

    // 2. الملفات المخفية / الخاصة
    if (_hiddenPaths.remove(oldPath)) {
      _hiddenPaths.add(newPath);
      await prefs.setStringList('hidden_paths', _hiddenPaths.toList());
    }

    // 3. المفضلة
    if (_favoritePaths.remove(oldPath)) {
      _favoritePaths.add(newPath);
      await prefs.setStringList('favorite_paths', _favoritePaths.toList());
    }

    // 4. قوائم التشغيل
    bool playlistsChanged = false;
    for (final pl in _playlists) {
      for (var i = 0; i < pl.videoPaths.length; i++) {
        if (pl.videoPaths[i] == oldPath) {
          pl.videoPaths[i] = newPath;
          playlistsChanged = true;
        }
      }
    }
    if (playlistsChanged) {
      await _savePlaylists();
    }

    // 5. موضع الاستئناف
    final cachedPos = _positions.remove(oldPath);
    final prefPos = prefs.getInt('pos_$oldPath');
    final effectivePos = cachedPos ?? prefPos;
    if (effectivePos != null && effectivePos > 0) {
      _positions[newPath] = effectivePos;
      await prefs.setInt('pos_$newPath', effectivePos);
    }
    if (prefPos != null) {
      await prefs.remove('pos_$oldPath');
    }

    // 6. الإشارات المرجعية
    final savedBookmarks = _bookmarks.remove(oldPath);
    if (savedBookmarks != null && savedBookmarks.isNotEmpty) {
      _bookmarks[newPath] = savedBookmarks;
      await _saveBookmarks();
    }

    if (recordHistory) {
      final oldName = oldPath.split('/').last;
      await recordRename(
        oldPath: oldPath,
        newPath: newPath,
        oldName: oldName,
        newName: newFileName,
      );
    }

    await _saveVideosToCache();
    notifyListeners();
    return migratedVideo;
  }

  /// يحاول التراجع عن عملية إعادة تسمية مسجلة بإرجاع الملف لمساره السابق وترحيل المراجع.
  Future<({bool ok, String message, String? restoredPath})> undoRenameEntry(
      RenameHistoryEntry entry) async {
    final currentFile = File(entry.newPath);
    if (!await currentFile.exists()) {
      return (
        ok: false,
        message: 'الملف الحالي غير موجود على المسار المتوقع.',
        restoredPath: null,
      );
    }
    final targetFile = File(entry.oldPath);
    if (await targetFile.exists()) {
      return (
        ok: false,
        message: 'يوجد ملف بالفعل بالاسم الأصلي (${entry.oldName}).',
        restoredPath: null,
      );
    }

    try {
      await currentFile.rename(entry.oldPath);
      await migratePath(entry.newPath, entry.oldPath, recordHistory: false);
      _renameHistory.remove(entry);
      await _saveRenameHistory();
      notifyListeners();
      return (
        ok: true,
        message: 'تمت استعادة الاسم الأصلي: ${entry.oldName}',
        restoredPath: entry.oldPath,
      );
    } catch (e) {
      return (
        ok: false,
        message: 'تعذّر التراجع عن التسمية: $e',
        restoredPath: null,
      );
    }
  }

  Future<void> loadCachedVideos() async {
    try {
      await _loadAllSavedPositions();
      await loadHidden();
      await loadFavorites();
      await loadPlaylist();
      await loadRecent();
      await loadBookmarks();
      await loadRenameHistory();
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/video_cache.json');
      if (await file.exists()) {
        final jsonString = await file.readAsString();
        final List<dynamic> jsonList = json.decode(jsonString);
        _videos = jsonList
            .map((e) => VideoItem.fromJson(e as Map<String, dynamic>))
            .where((v) => File(v.path).existsSync())
            .toList();
      }
      notifyListeners();
    } catch (e) {
      debugPrint('فشل تحميل الذاكرة المؤقتة: $e');
    }
  }

  Future<void> _loadAllSavedPositions() async {
    final p = await SharedPreferences.getInstance();
    final keys = p.getKeys();
    for (final key in keys) {
      if (key.startsWith('pos_')) {
        final path = key.substring(4);
        final ms = p.getInt(key);
        if (ms != null && ms > 0) {
          _positions[path] = ms;
        }
      }
    }
    notifyListeners();
  }

  Future<void> _saveVideosToCache() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/video_cache.json');
      final jsonList = _videos.map((v) => v.toJson()).toList();
      await file.writeAsString(json.encode(jsonList));
    } catch (e) {
      debugPrint('فشل حفظ الذاكرة المؤقتة: $e');
    }
  }

  Future<Duration> _getDurationWithFFprobe(String path) async {
    try {
      final session = await FFprobeKit.getMediaInformationAsync(
        path,
        onComplete: (_) {},
      );
      if (session == null) return Duration.zero;
      final info = session.getMediaInformation();
      if (info == null) return Duration.zero;
      final durationStr = info.duration;
      final seconds = double.tryParse(durationStr ?? '') ?? 0.0;
      return Duration(milliseconds: (seconds * 1000).round());
    } catch (_) {
      return Duration.zero;
    }
  }

  Future<VideoItem?> _buildVideoItem(
      AssetEntity asset, String albumName) async {
    try {
      final file = await asset.file;
      if (file == null) return null;

      String name = asset.title ?? '';
      if (name.isEmpty || name.length < 2) {
        name = file.path.split('/').last;
        final dotIndex = name.lastIndexOf('.');
        if (dotIndex != -1) {
          name = name.substring(0, dotIndex);
        }
        if (name.length < 2) {
          name = '$albumName ${asset.id}';
        }
      }

      Duration videoDuration = asset.videoDuration;
      if (videoDuration == Duration.zero) {
        videoDuration = await _getDurationWithFFprobe(file.path);
      }

      return VideoItem(
        id: asset.id,
        path: file.path,
        name: name,
        size: file.lengthSync(),
        modified: asset.modifiedDateTime,
        folder: albumName,
        duration: videoDuration,
        subtitleTypes: const [],
      );
    } catch (e) {
      debugPrint('خطأ في بناء عنصر الفيديو: $e');
      return null;
    }
  }

  Future<void> scan() async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final ps = await PhotoManager.requestPermissionExtend();
      if (!ps.isAuth && !ps.hasAccess) {
        _error = 'لم يتم منح الإذن للوصول إلى الوسائط.';
        _errorType = LibraryError.permissionDenied;
        _loading = false;
        notifyListeners();
        return;
      }

      final albums =
          await PhotoManager.getAssetPathList(type: RequestType.video);
      final List<VideoItem> result = [];

      const batchSize = 12;
      for (final album in albums) {
        if (album.name == 'Recent') continue;

        final count = await album.assetCountAsync;
        final assets = await album.getAssetListRange(start: 0, end: count);

        for (var i = 0; i < assets.length; i += batchSize) {
          final batch = assets.skip(i).take(batchSize);
          final items = await Future.wait(
            batch.map((asset) => _buildVideoItem(asset, album.name)),
          );
          result.addAll(items.whereType<VideoItem>());
        }
      }

      final Map<String, VideoItem> deduped = {};
      for (final v in result) {
        deduped[v.path] = v;
      }
      final uniqueResult = deduped.values.toList();

      uniqueResult.sort((a, b) => b.modified.compareTo(a.modified));
      _videos = uniqueResult;
      await _saveVideosToCache();
      await _loadAllSavedPositions();
      ThumbnailService().warmUp(uniqueResult);
    } catch (e) {
      _error = 'فشل المسح: $e';
      _errorType = LibraryError.scanFailed;
    }

    _loading = false;
    notifyListeners();
  }

  Future<void> loadRecent() async {
    final p = await SharedPreferences.getInstance();
    _recentPaths = p.getStringList('recent_paths') ?? [];
    notifyListeners();
  }

  Future<void> addRecent(String path) async {
    _recentPaths.remove(path);
    _recentPaths.insert(0, path);
    if (_recentPaths.length > 30) {
      _recentPaths = _recentPaths.sublist(0, 30);
    }
    final p = await SharedPreferences.getInstance();
    await p.setStringList('recent_paths', _recentPaths);
    notifyListeners();
  }

  Future<void> clearRecent() async {
    _recentPaths.clear();
    final p = await SharedPreferences.getInstance();
    await p.remove('recent_paths');
    notifyListeners();
  }
}
