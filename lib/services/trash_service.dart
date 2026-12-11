import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import '../models/trash_item.dart';
import '../models/video_item.dart';
import 'media_delete.dart';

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
    final r = await moveManyToTrash([video]);
    return r.isEmpty ? null : r.first;
  }

  /// ينقل عدة ملفات إلى سلة التطبيق. على أندرويد 11+ لا يستطيع التطبيق حذف
  /// ملفات تطبيقات أخرى مباشرة، فنحفظ نسخة في السلة ثم نطلب من النظام حذف
  /// الأصول كلها بنافذة تأكيد واحدة. الملفات التي لم يُحذف أصلها تُزال نسختها.
  Future<List<TrashItem>> moveManyToTrash(List<VideoItem> videos) async {
    await ensureLoaded();
    final done = <TrashItem>[];
    final pending = <TrashItem>[];
    final dir = await _getTrashDir();

    for (final video in videos) {
      File? dst;
      try {
        final src = File(video.path);
        if (!await src.exists()) continue;

        final id =
            '${DateTime.now().microsecondsSinceEpoch}_${done.length + pending.length}';
        final safeName = _sanitizeName(video.name);
        final dotIdx = safeName.lastIndexOf('.');
        final baseName = dotIdx > 0 ? safeName.substring(0, dotIdx) : safeName;
        final ext = dotIdx > 0 ? safeName.substring(dotIdx) : '';
        dst = File('${dir.path}/${id}_$baseName$ext');

        var renamed = false;
        try {
          await src.rename(dst.path);
          renamed = true;
        } on FileSystemException {
          await src.copy(dst.path);
        }
        if (!await dst.exists()) continue;

        var originalGone = renamed;
        if (!renamed) {
          try {
            await src.delete();
          } on FileSystemException {
            // لا صلاحية لحذف الملف مباشرة: سنطلبه من النظام لاحقاً
          }
          originalGone = !await src.exists();
        }

        final item = TrashItem(
          id: id,
          originalPath: video.path,
          trashPath: dst.path,
          name: video.name,
          size: await dst.length(),
          deletedAt: DateTime.now(),
          folder: video.folder,
        );
        (originalGone ? done : pending).add(item);
      } catch (e) {
        debugPrint('TrashService.moveManyToTrash: $e');
        try {
          if (dst != null && await dst.exists()) await dst.delete();
        } catch (_) {}
      }
    }

    if (pending.isNotEmpty) {
      await MediaDelete.request(pending.map((i) => i.originalPath).toList());
      for (final item in pending) {
        if (!await File(item.originalPath).exists()) {
          done.add(item);
        } else {
          // رفض المستخدم أو فشل الحذف: لا نترك نسخة يتيمة في السلة
          try {
            await File(item.trashPath).delete();
          } catch (_) {}
        }
      }
    }

    if (done.isNotEmpty) {
      _items.insertAll(0, done);
      await _saveIndex();
    }
    return done;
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
        try {
          await src.copy(targetPath);
          await src.delete();
        } on FileSystemException {
          // المجلد الأصلي غير قابل للكتابة (أندرويد 11+): نحفظه في المعرض
          final asset = await PhotoManager.editor
              .saveVideo(src, title: item.name);
          if (asset == null) return false;
          try {
            await src.delete();
          } catch (_) {}
        }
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