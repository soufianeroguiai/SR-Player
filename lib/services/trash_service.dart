import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../models/trash_item.dart';
import '../models/video_item.dart';

class TrashService {
  TrashService._();
  static final TrashService instance = TrashService._();

  static const int maxAgeDays = 30;

  Directory? _trashDir;
  List<TrashItem> _items = [];
  bool _loaded = false;
  Future<void>? _loading;

  List<TrashItem> get items => List.unmodifiable(_items);
  int get count => _items.length;
  bool get isEmpty => _items.isEmpty;
  int get totalSize => _items.fold(0, (s, item) => s + item.size);

  Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loading ??= _load();
    await _loading;
  }

  Future<Directory> _getTrashDir() async {
    if (_trashDir != null) return _trashDir!;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/trash');
    if (!await dir.exists()) await dir.create(recursive: true);
    _trashDir = dir;
    return dir;
  }

  Future<File> _getIndexFile() async {
    final base = await getApplicationDocumentsDirectory();
    return File('${base.path}/trash_index.json');
  }

  Future<void> _load() async {
    try {
      await _getTrashDir();
      final f = await _getIndexFile();
      if (await f.exists()) {
        final raw = await f.readAsString();
        final list = (jsonDecode(raw) as List)
            .map((e) => TrashItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        _items = list
            .where((item) => File(item.trashPath).existsSync())
            .toList();
      }
      await _cleanupOld();
    } catch (e) {
      debugPrint('TrashService._load: $e');
    }
    _loaded = true;
    _loading = null;
  }

  Future<void> _cleanupOld() async {
    final cutoff =
        DateTime.now().subtract(const Duration(days: maxAgeDays));
    final toRemove = <TrashItem>[];
    for (final item in _items) {
      if (item.deletedAt.isBefore(cutoff)) {
        try {
          final f = File(item.trashPath);
          if (await f.exists()) await f.delete();
        } catch (_) {}
        toRemove.add(item);
      }
    }
    if (toRemove.isNotEmpty) {
      _items.removeWhere((item) => toRemove.contains(item));
      await _saveIndex();
    }
  }

  Future<void> _saveIndex() async {
    try {
      final f = await _getIndexFile();
      final data = _items.map((e) => e.toJson()).toList();
      await f.writeAsString(jsonEncode(data));
    } catch (e) {
      debugPrint('TrashService._saveIndex: $e');
    }
  }

  String _sanitizeName(String name) {
    return name.replaceAll(RegExp(r'[^\w\-. ]'), '_');
  }

  Future<TrashItem?> moveToTrash(VideoItem video) async {
    await ensureLoaded();
    try {
      final src = File(video.path);
      if (!await src.exists()) return null;

      final dir = await _getTrashDir();
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      final safeName = _sanitizeName(video.name);
      final dotIdx = safeName.lastIndexOf('.');
      final baseName = dotIdx > 0 ? safeName.substring(0, dotIdx) : safeName;
      final ext = dotIdx > 0 ? safeName.substring(dotIdx) : '';
      final trashName = '${id}_$baseName$ext';
      final dst = File('${dir.path}/$trashName');

      try {
        await src.rename(dst.path);
      } on FileSystemException {
        await src.copy(dst.path);
        await src.delete();
      }

      if (!await dst.exists()) return null;

      final item = TrashItem(
        id: id,
        originalPath: video.path,
        trashPath: dst.path,
        name: video.name,
        size: await dst.length(),
        deletedAt: DateTime.now(),
        folder: video.folder,
      );

      _items.insert(0, item);
      await _saveIndex();
      return item;
    } catch (e) {
      debugPrint('TrashService.moveToTrash: $e');
      return null;
    }
  }

  Future<bool> restoreItem(TrashItem item) async {
    await ensureLoaded();
    try {
      final src = File(item.trashPath);
      if (!await src.exists()) return false;

      final originalDir = Directory(File(item.originalPath).parent.path);
      String targetPath = item.originalPath;

      if (!await originalDir.exists()) {
        try {
          await originalDir.create(recursive: true);
        } catch (_) {}
      }

      if (await File(targetPath).exists()) {
        final dot = item.name.lastIndexOf('.');
        final base = dot > 0 ? item.name.substring(0, dot) : item.name;
        final ext = dot > 0 ? item.name.substring(dot) : '';
        final dirPath = File(item.originalPath).parent.path;
        final ts = DateTime.now().millisecondsSinceEpoch;
        targetPath = '$dirPath/${base}_restored_$ts$ext';
      }

      try {
        await src.rename(targetPath);
      } on FileSystemException {
        await src.copy(targetPath);
        await src.delete();
      }

      _items.removeWhere((e) => e.id == item.id);
      await _saveIndex();
      return true;
    } catch (e) {
      debugPrint('TrashService.restoreItem: $e');
      return false;
    }
  }

  Future<bool> permanentlyDelete(TrashItem item) async {
    await ensureLoaded();
    try {
      final f = File(item.trashPath);
      if (await f.exists()) await f.delete();
      _items.removeWhere((e) => e.id == item.id);
      await _saveIndex();
      return true;
    } catch (e) {
      debugPrint('TrashService.permanentlyDelete: $e');
      return false;
    }
  }

  Future<int> emptyTrash() async {
    await ensureLoaded();
    var deleted = 0;
    for (final item in List<TrashItem>.from(_items)) {
      try {
        final f = File(item.trashPath);
        if (await f.exists()) {
          await f.delete();
          deleted++;
        }
      } catch (_) {}
    }
    _items.clear();
    await _saveIndex();
    return deleted;
  }
}