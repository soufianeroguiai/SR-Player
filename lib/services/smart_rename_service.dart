import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/video_item.dart';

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

enum CaseStyle {
  upper,
  lower,
  title,
  sentence,
}

enum NumberPosition {
  suffix,
  prefix,
}

enum DateSourceMode {
  fileModified,
  currentDate,
  currentDateTime,
}

enum BatchSortField {
  name,
  size,
  date,
  duration,
}

class RenameOperationRule {
  final String id;
  final RenameOperationType type;
  bool enabled;

  // Add Prefix / Add Suffix / Insert / Remove / Replace / Regex
  String text;
  String replacement;
  int insertIndex;
  bool fromEnd;
  bool caseSensitive;
  bool useRegex;

  // Numbering
  int startNumber;
  int digits;
  String separator;
  NumberPosition numberPosition;

  // Change Case
  CaseStyle caseStyle;

  // Trim Spaces
  bool collapseMultipleSpaces;
  bool replaceDotsAndUnderscores;

  // Metadata Tokens & Date/Time
  String pattern;
  DateSourceMode dateMode;

  // TV Series (e.g. Breaking Bad - S01E01)
  String seriesName;
  int seasonNumber;
  int startEpisode;
  bool extractExistingEpisode;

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

  static List<RenamePreset> get defaultPresets => [
        RenamePreset(
          id: 'preset_anime',
          name: 'Anime',
          builtIn: true,
          rules: [
            RenameOperationRule(
              id: 'anime_clean',
              type: RenameOperationType.trimSpaces,
              collapseMultipleSpaces: true,
              replaceDotsAndUnderscores: true,
            ),
            RenameOperationRule(
              id: 'anime_series',
              type: RenameOperationType.tvSeries,
              seasonNumber: 1,
              startEpisode: 1,
              extractExistingEpisode: true,
            ),
          ],
        ),
        RenamePreset(
          id: 'preset_tv',
          name: 'TV Series',
          builtIn: true,
          rules: [
            RenameOperationRule(
              id: 'tv_clean',
              type: RenameOperationType.trimSpaces,
              collapseMultipleSpaces: true,
              replaceDotsAndUnderscores: true,
            ),
            RenameOperationRule(
              id: 'tv_series',
              type: RenameOperationType.tvSeries,
              seasonNumber: 1,
              startEpisode: 1,
              extractExistingEpisode: true,
            ),
          ],
        ),
        RenamePreset(
          id: 'preset_movies',
          name: 'Movies',
          builtIn: true,
          rules: [
            RenameOperationRule(
              id: 'movie_clean',
              type: RenameOperationType.trimSpaces,
              collapseMultipleSpaces: true,
              replaceDotsAndUnderscores: true,
            ),
            RenameOperationRule(
              id: 'movie_case',
              type: RenameOperationType.changeCase,
              caseStyle: CaseStyle.title,
            ),
          ],
        ),
      ];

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

  /// يتحقق من صلاحية اسم الملف (بدون امتداد) ويعيد رسالة خطأ واضحة إن وُجدت.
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

  /// يستخرج رقم الحلقة الموجود فعلاً في اسم الملف دون اختلاق قيم.
  static int? extractEpisodeNumber(String source) {
    final patterns = [
      RegExp(r'[Ss]\d{1,3}[\s._\-]*[Ee](\d{1,3})'),
      RegExp(r'\d{1,2}[xX](\d{1,3})'),
      RegExp(r'(?:^|[\s._\-\[\(])(?:ep|episode|e)[.\s_-]*(\d{1,3})(?:$|[\s._\-\]\)\[])',
          caseSensitive: false),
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

  /// يولّد اقتراحات ذكية لملف واحد بالاعتماد فقط على بيانات الملف الحالية.
  static List<String> buildSmartSuggestions(VideoItem video) {
    final suggestions = <String>{};
    final originalBase = _extractBaseName(video);

    // 1. تنظيف الفواصل المتكررة والمسافات
    final cleaned = originalBase
        .replaceAll(RegExp(r'[._]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isNotEmpty && cleaned != originalBase) {
      suggestions.add(cleaned);
    }

    // 2. إزالة الوسوم التقنية الشائعة بين الأقواس أو بعدها فقط إن بقيت نصاً واضحاً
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

    // 3. تنسيق نمط الحلقة إذا وُجدت SxxExx أو الحلقة بوضوح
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
    String? errorCollectorSink(String msg)?,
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
            ? (currentBase.length - rule.insertIndex).clamp(0, currentBase.length)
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
        final seasonStr =
            rule.seasonNumber.clamp(1, 999).toString().padLeft(2, '0');
        final extractedEp =
            rule.extractExistingEpisode ? extractEpisodeNumber(currentBase) : null;
        final epNum = extractedEp ?? (rule.startEpisode + index);
        final epStr = epNum.toString().padLeft(2, '0');
        return '$showTitle - S${seasonStr}E$epStr';
    }
  }

  /// يبني معاينة كاملة لجميع الفيديوهات المحددة دون لمس نظام الملفات.
  static List<VideoRenamePreviewItem> buildBatchPreview({
    required List<VideoItem> videos,
    required List<RenameOperationRule> rules,
  }) {
    final existingLowerPaths = <String>{};
    final selectedOriginalPaths = videos.map((v) => v.path.toLowerCase()).toSet();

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

  /// ينفذ إعادة التسمية بشكل آمن على مرحلتين لتجنب تعارض الأسماء المتبادلة.
  static Future<VideoRenameExecutionResult> executeBatch(
    List<VideoRenamePreviewItem> previews,
  ) async {
    final executable = previews.where((p) => p.canExecute).toList();
    if (executable.isEmpty) {
      return const VideoRenameExecutionResult(renamedItems: [], errors: []);
    }

    final errors = <String>[];
    final staged = <({VideoRenamePreviewItem item, String tempPath})>[];

    // المرحلة 1: نقل إلى أسماء مؤقتة داخل نفس المجلد لتفادي الحلقات أو التعارضات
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

    // المرحلة 2: نقل من الاسم المؤقت إلى الاسم النهائي
    final renamedItems = <({VideoItem oldVideo, VideoItem newVideo})>[];
    for (final entry in staged) {
      final item = entry.item;
      final tempFile = File(entry.tempPath);
      try {
        await tempFile.rename(item.newPath);
        final parts = item.newPath.split('/');
        final newFolder = parts.length > 1 ? parts[parts.length - 2] : item.video.folder;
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

  /// ينفذ إعادة تسمية ملف واحد بأمان مع الحفاظ على الامتداد الأصلي افتراضياً.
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
      return (ok: false, message: 'الاسم الجديد مطابق للاسم الحالي.', newVideo: null);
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
