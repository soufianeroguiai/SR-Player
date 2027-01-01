import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

// ───────── folder file ─────────

enum FolderFileKind { video, subtitle, other }

class FolderFile {
  final String path;
  final String name;
  final String baseName;
  final String ext;
  final FolderFileKind kind;
  final int size;
  final DateTime modified;

  const FolderFile({
    required this.path,
    required this.name,
    required this.baseName,
    required this.ext,
    required this.kind,
    required this.size,
    required this.modified,
  });

  String get parentDir {
    final i = path.lastIndexOf('/');
    return i > 0 ? path.substring(0, i) : path;
  }

  bool get isVideo => kind == FolderFileKind.video;
  bool get isSubtitle => kind == FolderFileKind.subtitle;

  /// يعيد نسخة بمسار/اسم جديدين (يُستخدم بعد إعادة التسمية).
  FolderFile copyWithRename({required String newBaseName}) {
    final newName = '$newBaseName.$ext';
    final newPath = '$parentDir/$newName';
    return FolderFile(
      path: newPath,
      name: newName,
      baseName: newBaseName,
      ext: ext,
      kind: kind,
      size: size,
      modified: modified,
    );
  }

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(0)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}

// ───────── trash item ─────────

class TrashItem {
  final String id;
  final String originalPath;
  final String trashPath;
  final String name;
  final int size;
  final DateTime deletedAt;
  final String folder;

  const TrashItem({
    required this.id,
    required this.originalPath,
    required this.trashPath,
    required this.name,
    required this.size,
    required this.deletedAt,
    required this.folder,
  });

  String get formattedSize {
    if (size < 1024 * 1024) {
      return '${(size / 1024).toStringAsFixed(0)} KB';
    }
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  String get formattedDate {
    return '${deletedAt.year}-${deletedAt.month.toString().padLeft(2, '0')}-${deletedAt.day.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'originalPath': originalPath,
        'trashPath': trashPath,
        'name': name,
        'size': size,
        'deletedAt': deletedAt.millisecondsSinceEpoch,
        'folder': folder,
      };

  factory TrashItem.fromJson(Map<String, dynamic> j) => TrashItem(
        id: j['id'] as String,
        originalPath: j['originalPath'] as String,
        trashPath: j['trashPath'] as String,
        name: (j['name'] as String?) ?? '',
        size: (j['size'] as int?) ?? 0,
        deletedAt: DateTime.fromMillisecondsSinceEpoch(
            (j['deletedAt'] as int?) ?? 0),
        folder: (j['folder'] as String?) ?? '',
      );
}

// ───────── video item ─────────

/// يمثل ملف فيديو واحد في مكتبة التطبيق.
class VideoItem {
  final String id;
  final String path;
  final String name;
  final int size;
  final DateTime modified;
  final String folder;
  final Duration duration;
  String? thumbnailPath;
  List<String> subtitleTypes;

  /// يُحدَّث عند اكتشاف مسارات ترجمة مدمجة داخل الفيديو (SRT/ASS/SSA/VTT).
  late final ValueNotifier<List<String>> subtitlesNotifier;

  VideoItem({
    required this.id,
    required this.path,
    required this.name,
    required this.size,
    required this.modified,
    required this.folder,
    required this.duration,
    this.thumbnailPath,
    this.subtitleTypes = const [],
  }) {
    subtitlesNotifier = ValueNotifier(subtitleTypes);
  }

  String get extension => path.split('.').last.toLowerCase();

  String get baseName {
    final lastDot = name.lastIndexOf('.');
    if (lastDot > 0) return name.substring(0, lastDot);
    return name;
  }

  String get parentDir {
    final lastSlash = path.lastIndexOf('/');
    return lastSlash > 0 ? path.substring(0, lastSlash) : path;
  }

  String get formattedSize {
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(0)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  String get formattedDuration {
    final h = duration.inHours;
    final m = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  String get formattedDate {
    return '${modified.year}-${modified.month.toString().padLeft(2, '0')}-${modified.day.toString().padLeft(2, '0')}';
  }

  VideoItem copyWith({
    String? id,
    String? path,
    String? name,
    int? size,
    DateTime? modified,
    String? folder,
    Duration? duration,
    String? thumbnailPath,
    List<String>? subtitleTypes,
  }) {
    return VideoItem(
      id: id ?? this.id,
      path: path ?? this.path,
      name: name ?? this.name,
      size: size ?? this.size,
      modified: modified ?? this.modified,
      folder: folder ?? this.folder,
      duration: duration ?? this.duration,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
      subtitleTypes: subtitleTypes ?? this.subtitleTypes,
    );
  }

  factory VideoItem.fromPath({
    required String path,
    required int size,
    required DateTime modified,
  }) {
    final parts = path.split('/');
    return VideoItem(
      id: path,
      path: path,
      name: parts.last,
      size: size,
      modified: modified,
      folder: parts.length > 1 ? parts[parts.length - 2] : '',
      duration: Duration.zero,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'path': path,
      'name': name,
      'size': size,
      'modified': modified.millisecondsSinceEpoch,
      'folder': folder,
      'duration': duration.inMilliseconds,
      'thumbnailPath': thumbnailPath,
      'subtitleTypes': subtitleTypes,
    };
  }

  factory VideoItem.fromJson(Map<String, dynamic> json) {
    return VideoItem(
      id: json['id'] as String,
      path: json['path'] as String,
      name: json['name'] as String,
      size: json['size'] as int,
      modified: DateTime.fromMillisecondsSinceEpoch(json['modified'] as int),
      folder: json['folder'] as String,
      duration: Duration(milliseconds: json['duration'] as int),
      thumbnailPath: json['thumbnailPath'] as String?,
      subtitleTypes: (json['subtitleTypes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }
}

// ───────── subtitle settings ─────────

enum SubtitlePosition { top, center, bottom }
enum SubtitleAlignment { right, center, left }
enum SubtitleScaleMode { fixed, byResolution, byWindow, smart }
enum SubtitleBgShape { rectangle, rounded, capsule }

class SubtitleSettings {
  final double fontSize;
  final double subtitleScale;
  final String fontFamily;
  final Color textColor;
  final double textOpacity;
  final int fontWeightIndex;
  final Color outlineColor;
  final double outlineWidth;
  final double outlineScale;
  final bool shadowEnabled;
  final Color shadowColor;
  final double shadowOpacity;
  final double shadowOffsetX;
  final double shadowOffsetY;
  final double shadowBlurRadius;
  final Color bgColor;
  final double bgOpacity;
  final double bgBorderRadius;
  final Color bgBorderColor;
  final double bgBorderWidth;
  final double bgPadding;
  final SubtitleBgShape bgShape;
  final double letterSpacing;
  final double wordSpacing;
  final double lineHeight;
  final double lineSpacing;
  final bool autoWrap;
  final int maxLines;
  final SubtitlePosition position;
  final double bottomMargin;
  final SubtitleAlignment alignment;
  final double horizontalMargin;
  final double verticalMargin;
  final double safeAreaPadding;
  final bool respectNotch;
  final bool keepInsideVideo;
  final SubtitleScaleMode scaleMode;
  final bool autoShow;
  final String autoLanguage;
  final bool loadLastUsed;
  final bool hideWhenNoDialog;
  final bool improveAnimation;
  final bool complexTextRendering;
  final bool improveSsaAss;
  final bool ignoreAssFonts;
  final bool ignoreAssEffects;
  final bool fullUnicodeRtlSupport;
  final bool improveAntiAliasing;
  final bool hdrSupport;
  final bool italic;

  SubtitleSettings({
    this.fontSize = 30.0,
    this.subtitleScale = 1.0,
    this.fontFamily = 'Roboto',
    this.textColor = const Color(0xFFFFFFFF),
    this.textOpacity = 1.0,
    this.fontWeightIndex = 2,
    this.outlineColor = const Color(0xFF000000),
    this.outlineWidth = 2.0,
    this.outlineScale = 1.0,
    this.shadowEnabled = false,
    this.shadowColor = const Color(0xFF000000),
    this.shadowOpacity = 0.5,
    this.shadowOffsetX = 2.0,
    this.shadowOffsetY = 2.0,
    this.shadowBlurRadius = 4.0,
    this.bgColor = const Color(0xFF000000),
    this.bgOpacity = 0.0,
    this.bgBorderRadius = 4.0,
    this.bgBorderColor = const Color(0xFFFFFFFF),
    this.bgBorderWidth = 0.0,
    this.bgPadding = 8.0,
    this.bgShape = SubtitleBgShape.rounded,
    this.letterSpacing = 0.0,
    this.wordSpacing = 0.0,
    this.lineHeight = 1.2,
    this.lineSpacing = 1.0,
    this.autoWrap = true,
    this.maxLines = 2,
    this.position = SubtitlePosition.bottom,
    this.bottomMargin = 48.0,
    this.alignment = SubtitleAlignment.center,
    this.horizontalMargin = 24.0,
    this.verticalMargin = 24.0,
    this.safeAreaPadding = 20.0,
    this.respectNotch = true,
    this.keepInsideVideo = true,
    this.scaleMode = SubtitleScaleMode.smart,
    this.autoShow = true,
    this.autoLanguage = 'ara',
    this.loadLastUsed = true,
    this.hideWhenNoDialog = false,
    this.improveAnimation = true,
    this.complexTextRendering = true,
    this.improveSsaAss = true,
    this.ignoreAssFonts = false,
    this.ignoreAssEffects = false,
    this.fullUnicodeRtlSupport = true,
    this.improveAntiAliasing = true,
    this.hdrSupport = false,
    this.italic = false,
  });

  SubtitleSettings copyWith({
    double? fontSize,
    double? subtitleScale,
    String? fontFamily,
    Color? textColor,
    double? textOpacity,
    int? fontWeightIndex,
    Color? outlineColor,
    double? outlineWidth,
    double? outlineScale,
    bool? shadowEnabled,
    Color? shadowColor,
    double? shadowOpacity,
    double? shadowOffsetX,
    double? shadowOffsetY,
    double? shadowBlurRadius,
    Color? bgColor,
    double? bgOpacity,
    double? bgBorderRadius,
    Color? bgBorderColor,
    double? bgBorderWidth,
    double? bgPadding,
    SubtitleBgShape? bgShape,
    double? letterSpacing,
    double? wordSpacing,
    double? lineHeight,
    double? lineSpacing,
    bool? autoWrap,
    int? maxLines,
    SubtitlePosition? position,
    double? bottomMargin,
    SubtitleAlignment? alignment,
    double? horizontalMargin,
    double? verticalMargin,
    double? safeAreaPadding,
    bool? respectNotch,
    bool? keepInsideVideo,
    SubtitleScaleMode? scaleMode,
    bool? autoShow,
    String? autoLanguage,
    bool? loadLastUsed,
    bool? hideWhenNoDialog,
    bool? improveAnimation,
    bool? complexTextRendering,
    bool? improveSsaAss,
    bool? ignoreAssFonts,
    bool? ignoreAssEffects,
    bool? fullUnicodeRtlSupport,
    bool? improveAntiAliasing,
    bool? hdrSupport,
    bool? italic,
  }) {
    return SubtitleSettings(
      fontSize: fontSize ?? this.fontSize,
      subtitleScale: subtitleScale ?? this.subtitleScale,
      fontFamily: fontFamily ?? this.fontFamily,
      textColor: textColor ?? this.textColor,
      textOpacity: textOpacity ?? this.textOpacity,
      fontWeightIndex: fontWeightIndex ?? this.fontWeightIndex,
      outlineColor: outlineColor ?? this.outlineColor,
      outlineWidth: outlineWidth ?? this.outlineWidth,
      outlineScale: outlineScale ?? this.outlineScale,
      shadowEnabled: shadowEnabled ?? this.shadowEnabled,
      shadowColor: shadowColor ?? this.shadowColor,
      shadowOpacity: shadowOpacity ?? this.shadowOpacity,
      shadowOffsetX: shadowOffsetX ?? this.shadowOffsetX,
      shadowOffsetY: shadowOffsetY ?? this.shadowOffsetY,
      shadowBlurRadius: shadowBlurRadius ?? this.shadowBlurRadius,
      bgColor: bgColor ?? this.bgColor,
      bgOpacity: bgOpacity ?? this.bgOpacity,
      bgBorderRadius: bgBorderRadius ?? this.bgBorderRadius,
      bgBorderColor: bgBorderColor ?? this.bgBorderColor,
      bgBorderWidth: bgBorderWidth ?? this.bgBorderWidth,
      bgPadding: bgPadding ?? this.bgPadding,
      bgShape: bgShape ?? this.bgShape,
      letterSpacing: letterSpacing ?? this.letterSpacing,
      wordSpacing: wordSpacing ?? this.wordSpacing,
      lineHeight: lineHeight ?? this.lineHeight,
      lineSpacing: lineSpacing ?? this.lineSpacing,
      autoWrap: autoWrap ?? this.autoWrap,
      maxLines: maxLines ?? this.maxLines,
      position: position ?? this.position,
      bottomMargin: bottomMargin ?? this.bottomMargin,
      alignment: alignment ?? this.alignment,
      horizontalMargin: horizontalMargin ?? this.horizontalMargin,
      verticalMargin: verticalMargin ?? this.verticalMargin,
      safeAreaPadding: safeAreaPadding ?? this.safeAreaPadding,
      respectNotch: respectNotch ?? this.respectNotch,
      keepInsideVideo: keepInsideVideo ?? this.keepInsideVideo,
      scaleMode: scaleMode ?? this.scaleMode,
      autoShow: autoShow ?? this.autoShow,
      autoLanguage: autoLanguage ?? this.autoLanguage,
      loadLastUsed: loadLastUsed ?? this.loadLastUsed,
      hideWhenNoDialog: hideWhenNoDialog ?? this.hideWhenNoDialog,
      improveAnimation: improveAnimation ?? this.improveAnimation,
      complexTextRendering: complexTextRendering ?? this.complexTextRendering,
      improveSsaAss: improveSsaAss ?? this.improveSsaAss,
      ignoreAssFonts: ignoreAssFonts ?? this.ignoreAssFonts,
      ignoreAssEffects: ignoreAssEffects ?? this.ignoreAssEffects,
      fullUnicodeRtlSupport:
          fullUnicodeRtlSupport ?? this.fullUnicodeRtlSupport,
      improveAntiAliasing: improveAntiAliasing ?? this.improveAntiAliasing,
      hdrSupport: hdrSupport ?? this.hdrSupport,
      italic: italic ?? this.italic,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fontSize': fontSize,
      'subtitleScale': subtitleScale,
      'fontFamily': fontFamily,
      'textColor': textColor.toARGB32(),
      'textOpacity': textOpacity,
      'fontWeightIndex': fontWeightIndex,
      'outlineColor': outlineColor.toARGB32(),
      'outlineWidth': outlineWidth,
      'outlineScale': outlineScale,
      'shadowEnabled': shadowEnabled,
      'shadowColor': shadowColor.toARGB32(),
      'shadowOpacity': shadowOpacity,
      'shadowOffsetX': shadowOffsetX,
      'shadowOffsetY': shadowOffsetY,
      'shadowBlurRadius': shadowBlurRadius,
      'bgColor': bgColor.toARGB32(),
      'bgOpacity': bgOpacity,
      'bgBorderRadius': bgBorderRadius,
      'bgBorderColor': bgBorderColor.toARGB32(),
      'bgBorderWidth': bgBorderWidth,
      'bgPadding': bgPadding,
      'bgShape': bgShape.index,
      'letterSpacing': letterSpacing,
      'wordSpacing': wordSpacing,
      'lineHeight': lineHeight,
      'lineSpacing': lineSpacing,
      'autoWrap': autoWrap,
      'maxLines': maxLines,
      'position': position.index,
      'bottomMargin': bottomMargin,
      'alignment': alignment.index,
      'horizontalMargin': horizontalMargin,
      'verticalMargin': verticalMargin,
      'safeAreaPadding': safeAreaPadding,
      'respectNotch': respectNotch,
      'keepInsideVideo': keepInsideVideo,
      'scaleMode': scaleMode.index,
      'autoShow': autoShow,
      'autoLanguage': autoLanguage,
      'loadLastUsed': loadLastUsed,
      'hideWhenNoDialog': hideWhenNoDialog,
      'improveAnimation': improveAnimation,
      'complexTextRendering': complexTextRendering,
      'improveSsaAss': improveSsaAss,
      'ignoreAssFonts': ignoreAssFonts,
      'ignoreAssEffects': ignoreAssEffects,
      'fullUnicodeRtlSupport': fullUnicodeRtlSupport,
      'improveAntiAliasing': improveAntiAliasing,
      'hdrSupport': hdrSupport,
      'italic': italic,
    };
  }

  static T _enumAt<T>(List<T> values, dynamic index, T fallback) {
    if (index is int && index >= 0 && index < values.length) {
      return values[index];
    }
    return fallback;
  }

  factory SubtitleSettings.fromMap(Map<String, dynamic> map) {
    return SubtitleSettings(
      fontSize: (map['fontSize'] ?? 30.0).toDouble(),
      subtitleScale: (map['subtitleScale'] ?? 1.0).toDouble(),
      fontFamily: map['fontFamily'] ?? 'Roboto',
      textColor: Color(map['textColor'] ?? 0xFFFFFFFF),
      textOpacity: (map['textOpacity'] ?? 1.0).toDouble(),
      fontWeightIndex: map['fontWeightIndex'] ?? 2,
      outlineColor: Color(map['outlineColor'] ?? 0xFF000000),
      outlineWidth: (map['outlineWidth'] ?? 2.0).toDouble(),
      outlineScale: (map['outlineScale'] ?? 1.0).toDouble(),
      shadowEnabled: map['shadowEnabled'] ?? false,
      shadowColor: Color(map['shadowColor'] ?? 0xFF000000),
      shadowOpacity: (map['shadowOpacity'] ?? 0.5).toDouble(),
      shadowOffsetX: (map['shadowOffsetX'] ?? 2.0).toDouble(),
      shadowOffsetY: (map['shadowOffsetY'] ?? 2.0).toDouble(),
      shadowBlurRadius: (map['shadowBlurRadius'] ?? 4.0).toDouble(),
      bgColor: Color(map['bgColor'] ?? 0xFF000000),
      bgOpacity: (map['bgOpacity'] ?? 0.0).toDouble(),
      bgBorderRadius: (map['bgBorderRadius'] ?? 4.0).toDouble(),
      bgBorderColor: Color(map['bgBorderColor'] ?? 0xFFFFFFFF),
      bgBorderWidth: (map['bgBorderWidth'] ?? 0.0).toDouble(),
      bgPadding: (map['bgPadding'] ?? 8.0).toDouble(),
      bgShape: _enumAt(SubtitleBgShape.values, map['bgShape'],
          SubtitleBgShape.rounded),
      letterSpacing: (map['letterSpacing'] ?? 0.0).toDouble(),
      wordSpacing: (map['wordSpacing'] ?? 0.0).toDouble(),
      lineHeight: (map['lineHeight'] ?? 1.2).toDouble(),
      lineSpacing: (map['lineSpacing'] ?? 1.0).toDouble(),
      autoWrap: map['autoWrap'] ?? true,
      maxLines: map['maxLines'] ?? 2,
      position: _enumAt(SubtitlePosition.values, map['position'],
          SubtitlePosition.bottom),
      bottomMargin: (map['bottomMargin'] ?? 48.0).toDouble(),
      alignment: _enumAt(SubtitleAlignment.values, map['alignment'],
          SubtitleAlignment.center),
      horizontalMargin: (map['horizontalMargin'] ?? 24.0).toDouble(),
      verticalMargin: (map['verticalMargin'] ?? 24.0).toDouble(),
      safeAreaPadding: (map['safeAreaPadding'] ?? 20.0).toDouble(),
      respectNotch: map['respectNotch'] ?? true,
      keepInsideVideo: map['keepInsideVideo'] ?? true,
      scaleMode: _enumAt(SubtitleScaleMode.values, map['scaleMode'],
          SubtitleScaleMode.smart),
      autoShow: map['autoShow'] ?? true,
      autoLanguage: map['autoLanguage'] ?? 'ara',
      loadLastUsed: map['loadLastUsed'] ?? true,
      hideWhenNoDialog: map['hideWhenNoDialog'] ?? false,
      improveAnimation: map['improveAnimation'] ?? true,
      complexTextRendering: map['complexTextRendering'] ?? true,
      improveSsaAss: map['improveSsaAss'] ?? true,
      ignoreAssFonts: map['ignoreAssFonts'] ?? false,
      ignoreAssEffects: map['ignoreAssEffects'] ?? false,
      fullUnicodeRtlSupport: map['fullUnicodeRtlSupport'] ?? true,
      improveAntiAliasing: map['improveAntiAliasing'] ?? true,
      hdrSupport: map['hdrSupport'] ?? false,
      italic: map['italic'] ?? false,
    );
  }
}
