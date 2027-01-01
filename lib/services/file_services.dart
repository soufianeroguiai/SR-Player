import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';

// ───────── natural sort ─────────

/// مقارنة طبيعية للأسماء: "Ep2" قبل "Ep10" ولا تتأثر بحالة الأحرف.
int naturalCompare(String a, String b) {
  final re = RegExp(r'\d+|\D+');
  final ta = re.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
  final tb = re.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
  final n = ta.length < tb.length ? ta.length : tb.length;
  for (var i = 0; i < n; i++) {
    final x = ta[i], y = tb[i];
    final xd = x.codeUnitAt(0) >= 48 && x.codeUnitAt(0) <= 57;
    final yd = y.codeUnitAt(0) >= 48 && y.codeUnitAt(0) <= 57;
    int r;
    if (xd && yd) {
      final xs = x.replaceFirst(RegExp(r'^0+'), '');
      final ys = y.replaceFirst(RegExp(r'^0+'), '');
      r = xs.length != ys.length
          ? xs.length.compareTo(ys.length)
          : xs.compareTo(ys);
    } else {
      r = x.compareTo(y);
    }
    if (r != 0) return r;
  }
  return ta.length.compareTo(tb.length);
}

// ───────── media delete ─────────

/// طلب حذف ملفات وسائط من النظام (أندرويد 11+): يُظهر نافذة تأكيد من النظام
/// ثم يحذف الملفات حتى لو كانت تعود لتطبيق آخر (مثل كاميرا أو تيك توك).
class MediaDelete {
  static const MethodChannel _ch = MethodChannel('com.splayer.app/pip');

  /// يعيد true إن وافق المستخدم (أو لم يلزم طلب). يُتحقق من وجود الملفات بعدها.
  static Future<bool> request(List<String> paths) async {
    if (paths.isEmpty) return true;
    try {
      return (await _ch.invokeMethod<bool>('requestDeleteFiles', {'paths': paths})) ??
          false;
    } catch (_) {
      return false;
    }
  }
}

// ───────── trash service ─────────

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

// ───────── batch rename service ─────────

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

// ───────── smart rename service ─────────

enum RenameOperationType {
  addPrefix,
  addSuffix,
  replace,
  remove,
  insert,
  numbering,
  changeCase,
  trimSpaces,
  regex,
  metadataTokens,
  dateAndTime,
  tvSeries,
}

enum CaseStyle { upper, lower, title, sentence }
enum NumberPosition { suffix, prefix }
enum DateSourceMode { fileModified, currentDate, currentDateTime }
enum BatchSortField { name, size, date, duration }

class RenameOperationRule {
  final String id;
  final RenameOperationType type;
  bool enabled;

  String text;
  String replacement;
  int insertIndex;
  bool fromEnd;
  bool caseSensitive;
  bool useRegex;

  int startNumber;
  int digits;
  String separator;
  NumberPosition numberPosition;

  CaseStyle caseStyle;

  bool collapseMultipleSpaces;
  bool replaceDotsAndUnderscores;

  String pattern;
  DateSourceMode dateMode;

  String seriesName;
  int seasonNumber;
  int startEpisode;
  bool extractExistingEpisode;
  String seriesFormat;

  RenameOperationRule({
    required this.id,
    required this.type,
    this.enabled = true,
    this.text = '',
    this.replacement = '',
    this.insertIndex = 0,
    this.fromEnd = false,
    this.caseSensitive = false,
    this.useRegex = false,
    this.startNumber = 1,
    this.digits = 2,
    this.separator = ' - ',
    this.numberPosition = NumberPosition.suffix,
    this.caseStyle = CaseStyle.title,
    this.collapseMultipleSpaces = true,
    this.replaceDotsAndUnderscores = false,
    this.pattern = '{name}',
    this.dateMode = DateSourceMode.fileModified,
    this.seriesName = '',
    this.seasonNumber = 1,
    this.startEpisode = 1,
    this.extractExistingEpisode = true,
    this.seriesFormat = 'S01E01',
  });

  RenameOperationRule copyWith({
    String? id,
    RenameOperationType? type,
    bool? enabled,
    String? text,
    String? replacement,
    int? insertIndex,
    bool? fromEnd,
    bool? caseSensitive,
    bool? useRegex,
    int? startNumber,
    int? digits,
    String? separator,
    NumberPosition? numberPosition,
    CaseStyle? caseStyle,
    bool? collapseMultipleSpaces,
    bool? replaceDotsAndUnderscores,
    String? pattern,
    DateSourceMode? dateMode,
    String? seriesName,
    int? seasonNumber,
    int? startEpisode,
    bool? extractExistingEpisode,
    String? seriesFormat,
  }) {
    return RenameOperationRule(
      id: id ?? this.id,
      type: type ?? this.type,
      enabled: enabled ?? this.enabled,
      text: text ?? this.text,
      replacement: replacement ?? this.replacement,
      insertIndex: insertIndex ?? this.insertIndex,
      fromEnd: fromEnd ?? this.fromEnd,
      caseSensitive: caseSensitive ?? this.caseSensitive,
      useRegex: useRegex ?? this.useRegex,
      startNumber: startNumber ?? this.startNumber,
      digits: digits ?? this.digits,
      separator: separator ?? this.separator,
      numberPosition: numberPosition ?? this.numberPosition,
      caseStyle: caseStyle ?? this.caseStyle,
      collapseMultipleSpaces:
          collapseMultipleSpaces ?? this.collapseMultipleSpaces,
      replaceDotsAndUnderscores:
          replaceDotsAndUnderscores ?? this.replaceDotsAndUnderscores,
      pattern: pattern ?? this.pattern,
      dateMode: dateMode ?? this.dateMode,
      seriesName: seriesName ?? this.seriesName,
      seasonNumber: seasonNumber ?? this.seasonNumber,
      startEpisode: startEpisode ?? this.startEpisode,
      extractExistingEpisode:
          extractExistingEpisode ?? this.extractExistingEpisode,
      seriesFormat: seriesFormat ?? this.seriesFormat,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'enabled': enabled,
        'text': text,
        'replacement': replacement,
        'insertIndex': insertIndex,
        'fromEnd': fromEnd,
        'caseSensitive': caseSensitive,
        'useRegex': useRegex,
        'startNumber': startNumber,
        'digits': digits,
        'separator': separator,
        'numberPosition': numberPosition.name,
        'caseStyle': caseStyle.name,
        'collapseMultipleSpaces': collapseMultipleSpaces,
        'replaceDotsAndUnderscores': replaceDotsAndUnderscores,
        'pattern': pattern,
        'dateMode': dateMode.name,
        'seriesName': seriesName,
        'seasonNumber': seasonNumber,
        'startEpisode': startEpisode,
        'extractExistingEpisode': extractExistingEpisode,
        'seriesFormat': seriesFormat,
      };

  factory RenameOperationRule.fromJson(Map<String, dynamic> json) {
    RenameOperationType parseType(String? raw) {
      return RenameOperationType.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => RenameOperationType.addPrefix,
      );
    }

    return RenameOperationRule(
      id: (json['id'] as String?) ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      type: parseType(json['type'] as String?),
      enabled: (json['enabled'] as bool?) ?? true,
      text: (json['text'] as String?) ?? '',
      replacement: (json['replacement'] as String?) ?? '',
      insertIndex: (json['insertIndex'] as int?) ?? 0,
      fromEnd: (json['fromEnd'] as bool?) ?? false,
      caseSensitive: (json['caseSensitive'] as bool?) ?? false,
      useRegex: (json['useRegex'] as bool?) ?? false,
      startNumber: (json['startNumber'] as int?) ?? 1,
      digits: (json['digits'] as int?) ?? 2,
      separator: (json['separator'] as String?) ?? ' - ',
      numberPosition: NumberPosition.values.firstWhere(
        (e) => e.name == json['numberPosition'],
        orElse: () => NumberPosition.suffix,
      ),
      caseStyle: CaseStyle.values.firstWhere(
        (e) => e.name == json['caseStyle'],
        orElse: () => CaseStyle.title,
      ),
      collapseMultipleSpaces: (json['collapseMultipleSpaces'] as bool?) ?? true,
      replaceDotsAndUnderscores:
          (json['replaceDotsAndUnderscores'] as bool?) ?? false,
      pattern: (json['pattern'] as String?) ?? '{name}',
      dateMode: DateSourceMode.values.firstWhere(
        (e) => e.name == json['dateMode'],
        orElse: () => DateSourceMode.fileModified,
      ),
      seriesName: (json['seriesName'] as String?) ?? '',
      seasonNumber: (json['seasonNumber'] as int?) ?? 1,
      startEpisode: (json['startEpisode'] as int?) ?? 1,
      extractExistingEpisode: (json['extractExistingEpisode'] as bool?) ?? true,
      seriesFormat: (json['seriesFormat'] as String?) ?? 'S01E01',
    );
  }
}

class RenamePreset {
  final String id;
  final String name;
  final bool builtIn;
  final List<RenameOperationRule> rules;

  const RenamePreset({
    required this.id,
    required this.name,
    this.builtIn = false,
    required this.rules,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'builtIn': builtIn,
        'rules': rules.map((r) => r.toJson()).toList(),
      };

  factory RenamePreset.fromJson(Map<String, dynamic> json) => RenamePreset(
        id: json['id'] as String,
        name: json['name'] as String,
        builtIn: (json['builtIn'] as bool?) ?? false,
        rules: ((json['rules'] as List<dynamic>?) ?? const [])
            .map((e) => RenameOperationRule.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class VideoRenamePreviewItem {
  final VideoItem video;
  final String originalBaseName;
  final String newBaseName;
  final String extension;
  final String oldFileName;
  final String newFileName;
  final String newPath;
  final bool hasDuplicateInBatch;
  final bool existsOnDisk;
  final String? validationError;

  const VideoRenamePreviewItem({
    required this.video,
    required this.originalBaseName,
    required this.newBaseName,
    required this.extension,
    required this.oldFileName,
    required this.newFileName,
    required this.newPath,
    this.hasDuplicateInBatch = false,
    this.existsOnDisk = false,
    this.validationError,
  });

  bool get isChanged => newFileName != oldFileName;
  bool get hasConflict =>
      validationError != null || hasDuplicateInBatch || existsOnDisk;
  bool get canExecute => isChanged && !hasConflict;
}

class VideoRenameExecutionResult {
  final List<({VideoItem oldVideo, VideoItem newVideo})> renamedItems;
  final List<String> errors;

  const VideoRenameExecutionResult({
    required this.renamedItems,
    required this.errors,
  });

  int get successCount => renamedItems.length;
  int get failedCount => errors.length;
  bool get allSucceeded => errors.isEmpty;
}

class SmartRenameService {
  static final RegExp _invalidCharsRegex = RegExp(r'[\\/:*?"<>|\x00-\x1F]');

  static List<RenamePreset> get defaultPresets => const [];

  static Future<List<RenamePreset>> loadPresets() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('rename_presets_v1');
    final custom = <RenamePreset>[];
    if (raw != null) {
      try {
        final list = jsonDecode(raw) as List<dynamic>;
        for (final item in list) {
          final p = RenamePreset.fromJson(item as Map<String, dynamic>);
          if (!p.builtIn) custom.add(p);
        }
      } catch (_) {}
    }
    return [...defaultPresets, ...custom];
  }

  static Future<void> saveCustomPreset(
      String name, List<RenameOperationRule> rules) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final current = await loadPresets();
    final custom = current.where((p) => !p.builtIn).toList();
    custom.add(
      RenamePreset(
        id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
        name: trimmed,
        builtIn: false,
        rules: rules.map((r) => r.copyWith()).toList(),
      ),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'rename_presets_v1',
      jsonEncode(custom.map((e) => e.toJson()).toList()),
    );
  }

  static Future<void> deleteCustomPreset(String presetId) async {
    final current = await loadPresets();
    final remaining =
        current.where((p) => !p.builtIn && p.id != presetId).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'rename_presets_v1',
      jsonEncode(remaining.map((e) => e.toJson()).toList()),
    );
  }

  static String? validateBaseName(String baseName) {
    final trimmed = baseName.trim();
    if (trimmed.isEmpty) {
      return 'اسم الملف لا يمكن أن يكون فارغاً.';
    }
    if (trimmed == '.' || trimmed == '..') {
      return 'اسم الملف غير صالح.';
    }
    if (_invalidCharsRegex.hasMatch(trimmed)) {
      return 'يحتوي الاسم على رموز غير مسموحة (\\ / : * ? " < > |).';
    }
    if (trimmed.length > 220) {
      return 'اسم الملف طويل جداً.';
    }
    return null;
  }

  static int? extractEpisodeNumber(String source) {
    final patterns = [
      RegExp(r'[Ss]\d{1,3}[\s._\-]*[Ee](\d{1,3})'),
      RegExp(r'\d{1,2}[xX](\d{1,3})'),
      RegExp(
          r'(?:^|[\s._\-\[\(])(?:ep|episode|e)[.\s_-]*(\d{1,3})(?:$|[\s._\-\]\)\[])',
          caseSensitive: false),
      RegExp(r'第\s*(\d{1,3})\s*[集话話]'),
      RegExp(r'(?:^|[\s._\-\[\(])(\d{1,3})(?:$|[\s._\-\]\)\[])'),
    ];
    for (final rx in patterns) {
      final match = rx.firstMatch(source);
      if (match != null) {
        final parsed = int.tryParse(match.group(1)!);
        if (parsed != null && parsed >= 0) return parsed;
      }
    }
    return null;
  }

  /// ✅ تم تحديث هذه الدالة لدعم الوسوم الجديدة
  static String applySeriesFormat(String format, int season, int episode) {
    if (format.trim().isEmpty) {
      return 'S${season.toString().padLeft(2, '0')}'
          'E${episode.toString().padLeft(2, '0')}';
    }

    var result = format;

    // 1. استبدال الوسوم الجديدة (Tags)
    result = result.replaceAll('<Season>', 'S${season.toString().padLeft(2, '0')}');
    result = result.replaceAll('<Episode>', 'E${episode.toString().padLeft(2, '0')}');
    result = result.replaceAll('<Inc Nr>', episode.toString().padLeft(2, '0'));
    result = result.replaceAll('<Num Files>', ''); // يمكنك تطويرها لاحقاً
    result = result.replaceAll('<Text>', ' '); 
    
    // 2. استبدال الصيغ التقليدية (S01, E01) للتوافق مع الإصدارات السابقة
    if (RegExp(r'[Ss]\d+').hasMatch(result)) {
      result = result.replaceAllMapped(
        RegExp(r'([Ss])(\d+)'),
        (m) =>
            '${m.group(1)}${season.toString().padLeft(m.group(2)!.length, '0')}',
      );
    }

    if (RegExp(r'[Ee]\d+').hasMatch(result)) {
      result = result.replaceAllMapped(
        RegExp(r'([Ee])(\d+)'),
        (m) =>
            '${m.group(1)}${episode.toString().padLeft(m.group(2)!.length, '0')}',
      );
    }

    // 3. دعم NxN أو رقم فقط
    if (!RegExp(r'[Ss]\d+|[Ee]\d+').hasMatch(format)) {
      final nxMatch = RegExp(r'^(\d+)[xX](\d+)$').firstMatch(result);
      if (nxMatch != null) {
        final sLen = nxMatch.group(1)!.length;
        final eLen = nxMatch.group(2)!.length;
        result = '${season.toString().padLeft(sLen, '0')}'
            'x${episode.toString().padLeft(eLen, '0')}';
      } else if (RegExp(r'^\d+$').hasMatch(result)) {
        result = episode.toString().padLeft(result.length, '0');
      }
    }

    return result;
  }

  static List<String> buildSmartSuggestions(VideoItem video) {
    final suggestions = <String>{};
    final originalBase = _extractBaseName(video);

    final cleaned = originalBase
        .replaceAll(RegExp(r'[._]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isNotEmpty && cleaned != originalBase) {
      suggestions.add(cleaned);
    }

    final strippedTags = cleaned
        .replaceAll(RegExp(r'\[[^\]]*\]|\([^\)]*\)'), ' ')
        .replaceAll(
          RegExp(
            r'\b(1080p|720p|2160p|4k|x264|x265|hevc|10bit|8bit|bluray|web-dl|webrip|hdtv|aac|ddp5\.1|flac)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (strippedTags.isNotEmpty &&
        strippedTags != originalBase &&
        strippedTags != cleaned) {
      suggestions.add(strippedTags);
    }

    final seMatch =
        RegExp(r'^(.*?)[\s._\-]*[Ss](\d{1,2})[\s._\-]*[Ee](\d{1,3})')
            .firstMatch(cleaned);
    if (seMatch != null) {
      final show = seMatch.group(1)!.trim();
      final sNum = int.parse(seMatch.group(2)!).toString().padLeft(2, '0');
      final eNum = int.parse(seMatch.group(3)!).toString().padLeft(2, '0');
      if (show.isNotEmpty) {
        suggestions.add('$show - S${sNum}E$eNum');
      }
    }

    return suggestions.take(4).toList();
  }

  static String _extractBaseName(VideoItem video) {
    final raw = video.name.trim();
    if (raw.isNotEmpty) {
      final lastDot = raw.lastIndexOf('.');
      if (lastDot > 0) return raw.substring(0, lastDot);
      return raw;
    }
    final fileName = video.path.split('/').last;
    final dot = fileName.lastIndexOf('.');
    return dot > 0 ? fileName.substring(0, dot) : fileName;
  }

  static String _extractExtension(VideoItem video) {
    final raw = video.name.trim();
    final lastDot = raw.lastIndexOf('.');
    if (lastDot > 0 && lastDot < raw.length - 1) {
      return raw.substring(lastDot + 1).toLowerCase();
    }
    final ext = video.extension.trim();
    return ext.isNotEmpty ? ext : 'mp4';
  }

  static String _applyCase(String input, CaseStyle style) {
    switch (style) {
      case CaseStyle.upper:
        return input.toUpperCase();
      case CaseStyle.lower:
        return input.toLowerCase();
      case CaseStyle.title:
        return input
            .split(RegExp(r'(\s+)'))
            .map((part) {
              if (part.trim().isEmpty) return part;
              if (part.length == 1) return part.toUpperCase();
              return '${part[0].toUpperCase()}${part.substring(1).toLowerCase()}';
            })
            .join();
      case CaseStyle.sentence:
        final trimmed = input.trimLeft();
        if (trimmed.isEmpty) return input;
        final firstUpper =
            '${trimmed[0].toUpperCase()}${trimmed.substring(1)}';
        return input.replaceFirst(trimmed, firstUpper);
    }
  }

  static String _formatDatePart(DateTime dt, DateSourceMode mode) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    if (mode == DateSourceMode.currentDateTime) {
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      return '$y-$m-${d}_$hh-$mm';
    }
    return '$y-$m-$d';
  }

  static String _applyRule({
    required String currentBase,
    required RenameOperationRule rule,
    required VideoItem video,
    required int index,
    void Function(String msg)? errorCollectorSink,
  }) {
    if (!rule.enabled) return currentBase;

    switch (rule.type) {
      case RenameOperationType.addPrefix:
        return '${rule.text}$currentBase';

      case RenameOperationType.addSuffix:
        return '$currentBase${rule.text}';

      case RenameOperationType.replace:
        if (rule.text.isEmpty) return currentBase;
        if (rule.caseSensitive) {
          return currentBase.replaceAll(rule.text, rule.replacement);
        }
        final escaped = RegExp.escape(rule.text);
        return currentBase.replaceAll(
          RegExp(escaped, caseSensitive: false),
          rule.replacement,
        );

      case RenameOperationType.remove:
        if (rule.text.isEmpty) return currentBase;
        if (rule.caseSensitive) {
          return currentBase.replaceAll(rule.text, '');
        }
        final escaped = RegExp.escape(rule.text);
        return currentBase.replaceAll(
          RegExp(escaped, caseSensitive: false),
          '',
        );

      case RenameOperationType.insert:
        if (rule.text.isEmpty) return currentBase;
        final pos = rule.fromEnd
            ? (currentBase.length - rule.insertIndex)
                .clamp(0, currentBase.length)
            : rule.insertIndex.clamp(0, currentBase.length);
        return '${currentBase.substring(0, pos)}${rule.text}${currentBase.substring(pos)}';

      case RenameOperationType.numbering:
        final numVal = rule.startNumber + index;
        final width = rule.digits.clamp(1, 6);
        final formattedNum = numVal.toString().padLeft(width, '0');
        if (rule.numberPosition == NumberPosition.prefix) {
          return '$formattedNum${rule.separator}$currentBase';
        }
        return '$currentBase${rule.separator}$formattedNum';

      case RenameOperationType.changeCase:
        return _applyCase(currentBase, rule.caseStyle);

      case RenameOperationType.trimSpaces:
        var res = currentBase;
        if (rule.replaceDotsAndUnderscores) {
          res = res.replaceAll(RegExp(r'[._]+'), ' ');
        }
        if (rule.collapseMultipleSpaces) {
          res = res.replaceAll(RegExp(r'\s+'), ' ');
        }
        return res.trim();

      case RenameOperationType.regex:
        if (rule.text.isEmpty) return currentBase;
        try {
          final rx = RegExp(rule.text, caseSensitive: rule.caseSensitive);
          return currentBase.replaceAll(rx, rule.replacement);
        } catch (_) {
          errorCollectorSink?.call('تعبير Regex غير صالح: ${rule.text}');
          return currentBase;
        }

      case RenameOperationType.metadataTokens:
        final ext = _extractExtension(video);
        final ep = extractEpisodeNumber(currentBase);
        final sMatch = RegExp(r'[Ss](\d{1,3})').firstMatch(currentBase);
        var out = rule.pattern;
        out = out.replaceAll('{name}', currentBase);
        out = out.replaceAll('{ext}', ext);
        out = out.replaceAll('{folder}', video.folder);
        out = out.replaceAll('{size}', video.formattedSize);
        out = out.replaceAll('{date}', video.formattedDate);
        out = out.replaceAll('{duration}', video.formattedDuration);
        out = out.replaceAll(
          '{season}',
          sMatch != null ? 'S${sMatch.group(1)!.padLeft(2, '0')}' : '',
        );
        out = out.replaceAll(
          '{episode}',
          ep != null ? 'E${ep.toString().padLeft(2, '0')}' : '',
        );
        return out.replaceAll(RegExp(r'\s+'), ' ').trim();

      case RenameOperationType.dateAndTime:
        final dt = rule.dateMode == DateSourceMode.fileModified
            ? video.modified
            : DateTime.now();
        final stamp = _formatDatePart(dt, rule.dateMode);
        final sep = rule.separator.isEmpty ? ' - ' : rule.separator;
        if (rule.numberPosition == NumberPosition.prefix) {
          return '$stamp$sep$currentBase';
        }
        return '$currentBase$sep$stamp';

      case RenameOperationType.tvSeries:
        final showTitle = rule.seriesName.trim().isNotEmpty
            ? rule.seriesName.trim()
            : currentBase
                .replaceAll(RegExp(r'[._]+'), ' ')
                .replaceAll(RegExp(r'\s+'), ' ')
                .trim();
        final extractedEp = rule.extractExistingEpisode
            ? extractEpisodeNumber(currentBase)
            : null;
        final epNum = extractedEp ?? (rule.startEpisode + index);
        final formatted = applySeriesFormat(
            rule.seriesFormat, rule.seasonNumber, epNum);
        return '$showTitle - $formatted';
    }
  }

  static List<VideoRenamePreviewItem> buildBatchPreview({
    required List<VideoItem> videos,
    required List<RenameOperationRule> rules,
  }) {
    final existingLowerPaths = <String>{};
    final selectedOriginalPaths =
        videos.map((v) => v.path.toLowerCase()).toSet();

    for (final v in videos) {
      final parentPath = _parentPathOf(v.path);
      if (parentPath.isEmpty) continue;
      try {
        final dir = Directory(parentPath);
        if (dir.existsSync()) {
          for (final entity in dir.listSync(followLinks: false)) {
            if (entity is File) {
              existingLowerPaths.add(entity.path.toLowerCase());
            }
          }
        }
      } catch (_) {}
    }

    final batchTargetLowerPaths = <String>{};
    final items = <VideoRenamePreviewItem>[];

    for (var i = 0; i < videos.length; i++) {
      final video = videos[i];
      final originalBase = _extractBaseName(video);
      final ext = _extractExtension(video);
      final oldFileName = video.name.isNotEmpty
          ? video.name
          : '$originalBase.$ext';

      var base = originalBase;
      String? ruleError;
      for (final rule in rules) {
        base = _applyRule(
          currentBase: base,
          rule: rule,
          video: video,
          index: i,
          errorCollectorSink: (msg) => ruleError = msg,
        );
      }

      final trimmedBase = base.trim();
      final newFileName = '$trimmedBase.$ext';
      final parent = _parentPathOf(video.path);
      final newPath = parent.isNotEmpty ? '$parent/$newFileName' : newFileName;

      final validationError = ruleError ?? validateBaseName(trimmedBase);
      final isChanged = newFileName != oldFileName;
      final lowerNewPath = newPath.toLowerCase();

      final duplicateInBatch =
          isChanged && batchTargetLowerPaths.contains(lowerNewPath);
      final existsOnDisk = isChanged &&
          !selectedOriginalPaths.contains(lowerNewPath) &&
          existingLowerPaths.contains(lowerNewPath);

      if (isChanged && validationError == null) {
        batchTargetLowerPaths.add(lowerNewPath);
      }

      items.add(
        VideoRenamePreviewItem(
          video: video,
          originalBaseName: originalBase,
          newBaseName: trimmedBase,
          extension: ext,
          oldFileName: oldFileName,
          newFileName: newFileName,
          newPath: newPath,
          hasDuplicateInBatch: duplicateInBatch,
          existsOnDisk: existsOnDisk,
          validationError: validationError,
        ),
      );
    }

    return items;
  }

  static Future<VideoRenameExecutionResult> executeBatch(
    List<VideoRenamePreviewItem> previews,
  ) async {
    final executable = previews.where((p) => p.canExecute).toList();
    if (executable.isEmpty) {
      return const VideoRenameExecutionResult(renamedItems: [], errors: []);
    }

    final errors = <String>[];
    final staged = <({VideoRenamePreviewItem item, String tempPath})>[];

    for (var i = 0; i < executable.length; i++) {
      final item = executable[i];
      final oldFile = File(item.video.path);
      if (!await oldFile.exists()) {
        errors.add('${item.oldFileName}: الملف غير موجود.');
        continue;
      }
      final parent = _parentPathOf(item.video.path);
      final tempName =
          '.sr_rename_tmp_${DateTime.now().microsecondsSinceEpoch}_$i.${item.extension}';
      final tempPath = '$parent/$tempName';
      try {
        await oldFile.rename(tempPath);
        staged.add((item: item, tempPath: tempPath));
      } catch (e) {
        errors.add('${item.oldFileName}: تعذّر بدء إعادة التسمية ($e)');
      }
    }

    final renamedItems = <({VideoItem oldVideo, VideoItem newVideo})>[];
    for (final entry in staged) {
      final item = entry.item;
      final tempFile = File(entry.tempPath);
      try {
        await tempFile.rename(item.newPath);
        final parts = item.newPath.split('/');
        final newFolder =
            parts.length > 1 ? parts[parts.length - 2] : item.video.folder;
        final updatedVideo = item.video.copyWith(
          id: item.video.id == item.video.path ? item.newPath : item.video.id,
          path: item.newPath,
          name: item.newFileName,
          folder: newFolder,
        );
        renamedItems.add((oldVideo: item.video, newVideo: updatedVideo));
      } catch (e) {
        try {
          if (await tempFile.exists()) {
            await tempFile.rename(item.video.path);
          }
        } catch (_) {}
        errors.add('${item.oldFileName} → ${item.newFileName}: $e');
      }
    }

    return VideoRenameExecutionResult(
      renamedItems: renamedItems,
      errors: errors,
    );
  }

  static Future<({bool ok, String message, VideoItem? newVideo})>
      renameSingleVideo({
    required VideoItem video,
    required String newBaseName,
    String? forcedExtension,
  }) async {
    final trimmedBase = newBaseName.trim();
    final err = validateBaseName(trimmedBase);
    if (err != null) {
      return (ok: false, message: err, newVideo: null);
    }

    final ext = (forcedExtension ?? _extractExtension(video)).toLowerCase();
    final newFileName = '$trimmedBase.$ext';
    final oldFileName = video.name.isNotEmpty
        ? video.name
        : '${_extractBaseName(video)}.$ext';

    if (newFileName == oldFileName) {
      return (
        ok: false,
        message: 'الاسم الجديد مطابق للاسم الحالي.',
        newVideo: null,
      );
    }

    final parent = _parentPathOf(video.path);
    if (parent.isEmpty) {
      return (ok: false, message: 'مسار الملف غير صالح.', newVideo: null);
    }

    final newPath = '$parent/$newFileName';
    final sourceFile = File(video.path);
    if (!await sourceFile.exists()) {
      return (
        ok: false,
        message: 'تعذّر العثور على الملف الأصلي أو الوصول إليه.',
        newVideo: null,
      );
    }

    final targetFile = File(newPath);
    if (newPath.toLowerCase() != video.path.toLowerCase() &&
        await targetFile.exists()) {
      return (
        ok: false,
        message: 'يوجد ملف آخر بنفس الاسم ($newFileName) في هذا المجلد.',
        newVideo: null,
      );
    }

    try {
      await sourceFile.rename(newPath);
      final parts = newPath.split('/');
      final newFolder =
          parts.length > 1 ? parts[parts.length - 2] : video.folder;
      final updated = video.copyWith(
        id: video.id == video.path ? newPath : video.id,
        path: newPath,
        name: newFileName,
        folder: newFolder,
      );
      return (ok: true, message: 'تمت إعادة التسمية بنجاح.', newVideo: updated);
    } on FileSystemException catch (e) {
      return (
        ok: false,
        message:
            'تعذّر إعادة التسمية (تحقق من صلاحيات التخزين أو أن الملف غير مقفل): ${e.message}',
        newVideo: null,
      );
    } catch (e) {
      return (ok: false, message: 'فشلت إعادة التسمية: $e', newVideo: null);
    }
  }

  static String _parentPathOf(String path) {
    final idx = path.lastIndexOf('/');
    return idx > 0 ? path.substring(0, idx) : '';
  }
}

// ───────── folder scan service ─────────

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

// ───────── backup service ─────────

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

// ───────── pin hasher ─────────

class PinHasher {
  static String generateSalt() {
    final r = Random.secure();
    final bytes = List<int>.generate(16, (_) => r.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String hashPin(String pin, String salt) {
    final input = '$salt:$pin:$salt';
    var h1 = 0x811c9dc5;
    var h2 = 0x01000193;
    var h3 = 0x12345678;
    var h4 = 0x9e3779b9;
    for (final c in input.codeUnits) {
      h1 = ((h1 ^ c) * 16777619) & 0xFFFFFFFF;
      h2 = ((h2 + c) * 2654435761) & 0xFFFFFFFF;
      h3 = ((h3 ^ (c << 3)) * 2166136261) & 0xFFFFFFFF;
      h4 = ((h4 + (c << 7)) * 1103515245 + 12345) & 0xFFFFFFFF;
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}'
        '${h2.toRadixString(16).padLeft(8, '0')}'
        '${h3.toRadixString(16).padLeft(8, '0')}'
        '${h4.toRadixString(16).padLeft(8, '0')}';
  }

  static bool verify(String pin, String salt, String expectedHash) {
    return hashPin(pin, salt) == expectedHash;
  }
}
