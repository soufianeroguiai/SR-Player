import 'dart:io';
import '../models/folder_file.dart';

class FolderScanService {
  static const _videoExts = {
    'mp4', 'mkv', 'avi', 'mov', 'webm', 'm4v', 'ts', 'flv', 'wmv',
    'mpg', 'mpeg', '3gp', 'm2ts', 'mts', 'ogv',
  };
  static const _subExts = {
    'srt', 'ass', 'ssa', 'vtt', 'sub', 'idx', 'smi',
  };

  /// يمسح مجلداً ويعيد كل الفيديوهات + الترجمات (والملفات الأخرى اختيارياً).
  static Future<List<FolderFile>> scan(
    String folderPath, {
    bool includeOtherFiles = false,
  }) async {
    try {
      final dir = Directory(folderPath);
      if (!await dir.exists()) return [];

      final result = <FolderFile>[];
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.path.split('/').last;
        final dot = name.lastIndexOf('.');
        final baseName = dot > 0 ? name.substring(0, dot) : name;
        final ext = dot > 0 ? name.substring(dot + 1).toLowerCase() : '';

        FolderFileKind kind;
        if (_videoExts.contains(ext)) {
          kind = FolderFileKind.video;
        } else if (_subExts.contains(ext)) {
          kind = FolderFileKind.subtitle;
        } else if (includeOtherFiles) {
          kind = FolderFileKind.other;
        } else {
          continue;
        }

        try {
          final stat = await entity.stat();
          result.add(FolderFile(
            path: entity.path,
            name: name,
            baseName: baseName,
            ext: ext,
            kind: kind,
            size: stat.size,
            modified: stat.modified,
          ));
        } catch (e) {
          // ✅ تم إضافة طباعة الخطأ هنا لمساعدتك إذا استمرت المشكلة في الصلاحيات
          print('خطأ في قراءة الملف: ${entity.path}');
          print('السبب: $e');
        }
      }

      result.sort((a, b) {
        // فيديوهات أولاً، ثم ترجمات، ثم أخرى. داخل كل نوع: أبجدياً.
        final kindCmp = a.kind.index.compareTo(b.kind.index);
        if (kindCmp != 0) return kindCmp;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

      return result;
    } catch (e) {
      print('خطأ في مسح المجلد: $e');
      return [];
    }
  }

  /// يبني خريطة {baseName → subtitleFile} لمساعدة "الربط التلقائي".
  static Map<String, FolderFile> subtitleByBaseName(List<FolderFile> files) {
    final map = <String, FolderFile>{};
    for (final f in files) {
      if (f.isSubtitle) {
        map.putIfAbsent(f.baseName.toLowerCase(), () => f);
      }
    }
    return map;
  }

  /// يقترح أزواج (فيديو ↔ ترجمة) بناءً على:
  /// 1) تطابق الاسم الدقيق
  /// 2) تطابق بعد إزالة الرموز الخاصة
  /// 3) ترتيب متطابق (إذا الأعداد متساوية)
  static List<VideoSubtitlePair> pairVideosAndSubtitles(
      List<FolderFile> files, {bool allowOrderFallback = true}) {
    final videos = files.where((f) => f.isVideo).toList();
    final subs = files.where((f) => f.isSubtitle).toList();

    final usedSubs = <String>{};
    final pairs = <VideoSubtitlePair>[];

    String normalize(String s) =>
        s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]'), '');

    // المرحلة 1: تطابق الاسم الدقيق
    for (final v in videos) {
      final match = subs.firstWhere(
        (s) =>
            s.baseName.toLowerCase() == v.baseName.toLowerCase() &&
            !usedSubs.contains(s.path),
        orElse: () => FolderFile(
          path: '', name: '', baseName: '', ext: '',
          kind: FolderFileKind.subtitle, size: 0,
          modified: DateTime.fromMillisecondsSinceEpoch(0),
        ),
      );
      if (match.path.isNotEmpty) {
        usedSubs.add(match.path);
        pairs.add(VideoSubtitlePair(video: v, subtitle: match));
      }
    }

    // المرحلة 2: تطابق بعد التطبيع
    for (final v in videos) {
      if (pairs.any((p) => p.video.path == v.path)) continue;
      final nv = normalize(v.baseName);
      final match = subs.firstWhere(
        (s) => normalize(s.baseName) == nv && !usedSubs.contains(s.path),
        orElse: () => FolderFile(
          path: '', name: '', baseName: '', ext: '',
          kind: FolderFileKind.subtitle, size: 0,
          modified: DateTime.fromMillisecondsSinceEpoch(0),
        ),
      );
      if (match.path.isNotEmpty) {
        usedSubs.add(match.path);
        pairs.add(VideoSubtitlePair(video: v, subtitle: match));
      }
    }

    // المرحلة 3: ترتيب متطابق (fallback) — فقط إذا الأعداد متساوية
    final remainingVideos =
        videos.where((v) => !pairs.any((p) => p.video.path == v.path)).toList();
    final remainingSubs =
        subs.where((s) => !usedSubs.contains(s.path)).toList();
    if (allowOrderFallback &&
        remainingVideos.length == remainingSubs.length &&
        remainingVideos.isNotEmpty) {
      for (var i = 0; i < remainingVideos.length; i++) {
        pairs.add(VideoSubtitlePair(
          video: remainingVideos[i],
          subtitle: remainingSubs[i],
        ));
      }
    }

    return pairs;
  }
}

class VideoSubtitlePair {
  final FolderFile video;
  final FolderFile subtitle;
  const VideoSubtitlePair({required this.video, required this.subtitle});
}