import 'dart:io';
import '../models/folder_file.dart';

/// نتيجة عملية إعادة تسمية.
class BatchRenameResult {
  final int success;
  final int failed;
  final List<String> errors;

  const BatchRenameResult({
    required this.success,
    required this.failed,
    required this.errors,
  });

  bool get allOk => failed == 0;
}

/// معاينة تغيير واحد (قبل التنفيذ).
class RenamePreview {
  final FolderFile file;
  final String newBaseName;
  final String newName;
  final bool conflict;
  final String? error;

  const RenamePreview({
    required this.file,
    required this.newBaseName,
    required this.newName,
    this.conflict = false,
    this.error,
  });

  bool get canRename => !conflict && error == null && newName != file.name;
}

class BatchRenameService {
  // ─────────────────────────── أنماط ───────────────────────────

  /// ينسخ نمطاً إلى اسم. المتغيرات المدعومة:
  /// `{name}`       : الاسم الأصلي (baseName)
  /// `{n}`          : الرقم التسلسلي (يبدأ من 1)
  /// `{n:03d}`      : رقم مع padding (01, 02, ...)
  /// `{ext}`        : الامتداد الحالي (بدون النقطة)
  /// `{season}`     : يُستخرج من الاسم مثل S01
  /// `{episode}`    : يُستخرج من الاسم مثل E05
  static String formatName({
    required String pattern,
    required String originalBase,
    required int index, // 0-based
    required String ext,
  }) {
    var out = pattern;

    // {n:03d} أو {n}
    out = out.replaceAllMapped(
      RegExp(r'\{n(?::0(\d+)d)?\}'),
      (m) {
        final width = m.group(1) != null ? int.parse(m.group(1)!) : null;
        final num = index + 1;
        return width != null
            ? num.toString().padLeft(width, '0')
            : '$num';
      },
    );

    // {name} = الاسم الأصلي
    out = out.replaceAll('{name}', originalBase);

    // {ext} = الامتداد
    out = out.replaceAll('{ext}', ext);

    // {season} = S01 (إن وُجد)
    final seasonMatch =
        RegExp(r'[Ss](\d{1,3})').firstMatch(originalBase);
    out = out.replaceAll(
        '{season}', seasonMatch != null ? 'S${seasonMatch.group(1)}' : '');

    // {episode} = E05 (إن وُجد)
    final epMatch =
        RegExp(r'[Ee](\d{1,3})').firstMatch(originalBase);
    out = out.replaceAll('{episode}',
        epMatch != null ? 'E${epMatch.group(1)!.padLeft(2, '0')}' : '');

    return out.trim();
  }

  // ─────────────────────── معاينة (dry run) ───────────────────────

  /// يبني معاينة كاملة دون لمس القرص.
  /// [nameBuilder] يستقبل (file, index) ويعيد الاسم الجديد (بدون امتداد).
  static List<RenamePreview> preview({
    required List<FolderFile> files,
    required String Function(FolderFile file, int index) nameBuilder,
  }) {
    final results = <RenamePreview>[];

    // مجموعة أسماء موجودة بالفعل في المجلد (لتفادي التعارض)
    final existingNames = <String>{};
    if (files.isNotEmpty) {
      try {
        final dir = Directory(files.first.parentDir);
        if (dir.existsSync()) {
          for (final e in dir.listSync()) {
            if (e is File) {
              existingNames.add(e.path.split('/').last.toLowerCase());
            }
          }
        }
      } catch (_) {}
    }

    // أسماء سيتم إنشاؤها في هذه الدفعة (لتفادي تعارض داخلي)
    final willCreate = <String>{};

    for (var i = 0; i < files.length; i++) {
      final file = files[i];
      final newBase = nameBuilder(file, i).trim();
      final newName = '$newBase.${file.ext}';

      if (newBase.isEmpty) {
        results.add(RenamePreview(
          file: file,
          newBaseName: newBase,
          newName: file.name,
          error: 'empty_name',
        ));
        continue;
      }

      if (newName == file.name) {
        results.add(RenamePreview(
          file: file,
          newBaseName: newBase,
          newName: newName,
        ));
        continue;
      }

      final lower = newName.toLowerCase();
      final conflictWithExisting =
          existingNames.contains(lower) && lower != file.name.toLowerCase();
      final conflictWithBatch = willCreate.contains(lower);

      willCreate.add(lower);
      results.add(RenamePreview(
        file: file,
        newBaseName: newBase,
        newName: newName,
        conflict: conflictWithExisting || conflictWithBatch,
      ));
    }

    return results;
  }

  // ─────────────────────── تنفيذ إعادة التسمية ───────────────────────

  /// ينفذ إعادة التسمية.
  ///
  /// استراتيجية آمنة:
  /// 1) كل الملفات تُنقل إلى أسماء مؤقتة أولاً (.srtmp_uuid)
  /// 2) ثم من الاسم المؤقت إلى الاسم النهائي
  /// هذا يمنع التعارضات إذا كان A يريد اسم B و B يريد اسم A (cycle).
  static Future<BatchRenameResult> renameBatch(
      List<RenamePreview> previews) async {
    final toRename =
        previews.where((p) => p.canRename).toList();
    if (toRename.isEmpty) {
      return const BatchRenameResult(success: 0, failed: 0, errors: []);
    }

    final errors = <String>[];
    var success = 0;

    // المرحلة 1: نقل إلى أسماء مؤقتة
    final tempPaths = <String, String>{}; // originalPath → tempPath
    for (var i = 0; i < toRename.length; i++) {
      final p = toRename[i];
      final tempName =
          '${p.file.baseName}.srtmp_${DateTime.now().microsecondsSinceEpoch}_$i.${p.file.ext}';
      final tempPath = '${p.file.parentDir}/$tempName';
      try {
        await File(p.file.path).rename(tempPath);
        tempPaths[p.file.path] = tempPath;
      } catch (e) {
        errors.add('${p.file.name}: $e');
      }
    }

    // المرحلة 2: من الاسم المؤقت إلى الاسم النهائي
    for (final p in toRename) {
      final tempPath = tempPaths[p.file.path];
      if (tempPath == null) continue;
      final finalPath = '${p.file.parentDir}/${p.newName}';
      try {
        await File(tempPath).rename(finalPath);
        success++;
      } catch (e) {
        // محاولة الرجوع للاسم الأصلي
        try {
          await File(tempPath).rename(p.file.path);
        } catch (_) {}
        errors.add('${p.file.name} → ${p.newName}: $e');
      }
    }

    return BatchRenameResult(
      success: success,
      failed: toRename.length - success,
      errors: errors,
    );
  }

  // ─────────────────────── ربط تلقائي ───────────────────────

  /// يقترح إعادة تسمية للترجمات لتطابق أسماء فيديوهاتها المرتبطة.
  /// مثال:
  ///   video: "Episode 01.mkv"
  ///   sub:   "sub_ar_01.ass"
  ///   → sub يُعاد تسميته إلى "Episode 01.ass"
  static List<RenamePreview> autoPairPreviews(
      List<({FolderFile video, FolderFile subtitle})> pairs) {
    final previews = <RenamePreview>[];
    final willCreate = <String>{};

    for (final pair in pairs) {
      final newBase = pair.video.baseName;
      final newName = '$newBase.${pair.subtitle.ext}';
      final lower = newName.toLowerCase();

      if (lower == pair.subtitle.name.toLowerCase()) {
        // لا تغيير مطلوب
        continue;
      }

      final conflict = willCreate.contains(lower);
      willCreate.add(lower);

      previews.add(RenamePreview(
        file: pair.subtitle,
        newBaseName: newBase,
        newName: newName,
        conflict: conflict,
      ));
    }

    return previews;
  }
}