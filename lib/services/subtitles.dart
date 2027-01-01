import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/subtitle_settings.dart';

// ───────── subtitle encodings ─────────

class SubtitleEncodings {
  static const _supported = ['UTF-8', 'UTF-16', 'Windows-1256', 'ISO-8859-6'];

  static List<String> get supportedNames => _supported;

  static String decode(List<int> bytes, String encodingName) {
    switch (encodingName) {
      case 'UTF-16':
        return _decodeUtf16(bytes);
      case 'Windows-1256':
        return _decodeSingleByte(bytes, _windows1256Table);
      case 'ISO-8859-6':
        return _decodeSingleByte(bytes, _iso88596Table);
      case 'UTF-8':
      default:
        return utf8.decode(bytes, allowMalformed: true);
    }
  }

  static String _decodeUtf16(List<int> bytes) {
    final bytesList = Uint8List.fromList(bytes);
    if (bytesList.length >= 2 &&
        bytesList[0] == 0xFF &&
        bytesList[1] == 0xFE) {
      return String.fromCharCodes(_utf16LeCodeUnits(bytesList.sublist(2)));
    }
    if (bytesList.length >= 2 &&
        bytesList[0] == 0xFE &&
        bytesList[1] == 0xFF) {
      return String.fromCharCodes(_utf16BeCodeUnits(bytesList.sublist(2)));
    }
    return String.fromCharCodes(_utf16LeCodeUnits(bytesList));
  }

  static List<int> _utf16LeCodeUnits(Uint8List bytes) {
    final units = <int>[];
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      units.add(bytes[i] | (bytes[i + 1] << 8));
    }
    return units;
  }

  static List<int> _utf16BeCodeUnits(Uint8List bytes) {
    final units = <int>[];
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      units.add((bytes[i] << 8) | bytes[i + 1]);
    }
    return units;
  }

  static String _decodeSingleByte(List<int> bytes, List<int> table) {
    final buffer = StringBuffer();
    for (final b in bytes) {
      if (b < 0x80) {
        buffer.writeCharCode(b);
      } else {
        final mapped = table[b - 0x80];
        buffer.writeCharCode(mapped == 0 ? 0xFFFD : mapped);
      }
    }
    return buffer.toString();
  }

  static const List<int> _windows1256Table = [
    0x20AC, 0x067E, 0x201A, 0x0192, 0x201E, 0x2026, 0x2020, 0x2021,
    0x02C6, 0x2030, 0x0679, 0x2039, 0x0152, 0x0686, 0x0698, 0x0688,
    0x06AF, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
    0x06A9, 0x2122, 0x0691, 0x203A, 0x0153, 0x200C, 0x200D, 0x06BA,
    0x00A0, 0x060C, 0x00A2, 0x00A3, 0x00A4, 0x00A5, 0x00A6, 0x00A7,
    0x00A8, 0x00A9, 0x06BE, 0x00AB, 0x00AC, 0x00AD, 0x00AE, 0x00AF,
    0x00B0, 0x00B1, 0x00B2, 0x00B3, 0x00B4, 0x00B5, 0x00B6, 0x00B7,
    0x00B8, 0x00B9, 0x061B, 0x00BB, 0x00BC, 0x00BD, 0x00BE, 0x061F,
    0x06C1, 0x0621, 0x0622, 0x0623, 0x0624, 0x0625, 0x0626, 0x0627,
    0x0628, 0x0629, 0x062A, 0x062B, 0x062C, 0x062D, 0x062E, 0x062F,
    0x0630, 0x0631, 0x0632, 0x0633, 0x0634, 0x0635, 0x0636, 0x00D7,
    0x0637, 0x0638, 0x0639, 0x063A, 0x0640, 0x0641, 0x0642, 0x0643,
    0x00E0, 0x0644, 0x00E2, 0x0645, 0x0646, 0x0647, 0x0648, 0x00E7,
    0x00E8, 0x00E9, 0x00EA, 0x00EB, 0x0649, 0x064A, 0x00EE, 0x00EF,
    0x064B, 0x064C, 0x064D, 0x064E, 0x00F4, 0x064F, 0x0650, 0x00F7,
    0x0651, 0x00F9, 0x0652, 0x00FB, 0x00FC, 0x200E, 0x200F, 0x06D2,
  ];

  static const List<int> _iso88596Table = [
    0x0080, 0x0081, 0x0082, 0x0083, 0x0084, 0x0085, 0x0086, 0x0087,
    0x0088, 0x0089, 0x008A, 0x008B, 0x008C, 0x008D, 0x008E, 0x008F,
    0x0090, 0x0091, 0x0092, 0x0093, 0x0094, 0x0095, 0x0096, 0x0097,
    0x0098, 0x0099, 0x009A, 0x009B, 0x009C, 0x009D, 0x009E, 0x009F,
    0x00A0, 0, 0, 0, 0x00A4, 0, 0, 0,
    0, 0, 0, 0, 0x060C, 0x00AD, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0x061B, 0, 0, 0, 0x061F,
    0, 0x0621, 0x0622, 0x0623, 0x0624, 0x0625, 0x0626, 0x0627,
    0x0628, 0x0629, 0x062A, 0x062B, 0x062C, 0x062D, 0x062E, 0x062F,
    0x0630, 0x0631, 0x0632, 0x0633, 0x0634, 0x0635, 0x0636, 0x0637,
    0x0638, 0x0639, 0x063A, 0, 0, 0, 0, 0,
    0x0640, 0x0641, 0x0642, 0x0643, 0x0644, 0x0645, 0x0646, 0x0647,
    0x0648, 0x0649, 0x064A, 0x064B, 0x064C, 0x064D, 0x064E, 0x064F,
    0x0650, 0x0651, 0x0652, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0,
  ];
}

// ───────── subtitle parser ─────────

class SubtitleParser {
  static String clean(String? rawText, {bool ignoreAssEffects = false}) {
    if (rawText == null || rawText.trim().isEmpty) return '';

    String text = rawText;

    text = text.replaceAll(r'\N', '\n');

    if (ignoreAssEffects) {
      text = text.replaceAll(RegExp(r'\{.*?\}'), '');
    }

    text = text.replaceAll(RegExp(r'[\u200E\u200F\u202A-\u202E\u061C]'), '');

    return text.trim();
  }
}

// ───────── subtitle render service ─────────

class SubtitleRenderService {
  static String processText(
    String rawText, {
    required bool ignoreAssFonts,
    required bool ignoreAssEffects,
    required bool fullUnicodeRtlSupport,
  }) {
    if (rawText.trim().isEmpty) return '';

    String processed = rawText;

    processed = processed.replaceAll(RegExp(r'\\[Nn]'), '\n');

    if (ignoreAssEffects || ignoreAssFonts) {
      processed = _parseAssTags(processed, ignoreAssEffects, ignoreAssFonts);
    }

    if (ignoreAssEffects) {
      processed = processed.replaceAll(RegExp(r'\{.*?\}'), '');
    }

    processed = processed.replaceAll(RegExp(r'\{\s*\}'), '');

    processed = processed.replaceAll(RegExp(r'[\u200E\u200F\u202A-\u202E\u061C]'), '');

    if (fullUnicodeRtlSupport && _containsArabic(processed)) {
      processed = '\u2067$processed\u2069';
    }

    return processed.trim();
  }

  static String _parseAssTags(String text, bool ignoreEffects, bool ignoreFonts) {
    if (ignoreEffects) {
      return text.replaceAll(RegExp(r'\{[^}]*\}'), '');
    }

    String result = text;
    if (ignoreFonts) {
      result = result
          .replaceAll(RegExp(r'\\fn[^}\\]*'), '')
          .replaceAll(RegExp(r'\\fs\d+'), '')
          .replaceAll(RegExp(r'\\fsc[xy]?\d+'), '')
          .replaceAll(RegExp(r'\\fsp\d+'), '')
          .replaceAll(RegExp(r'\\bord\d+'), '')
          .replaceAll(RegExp(r'\\blur\d+'), '')
          .replaceAll(RegExp(r'\\be\d+'), '')
          .replaceAll(RegExp(r'\\shad\d+'), '')
          .replaceAll(RegExp(r'\\fr[xyz]?\d+'), '')
          .replaceAll(RegExp(r'\\c&H[^}&]+'), '')
          .replaceAll(RegExp(r'\\alpha&H[^}&]+'), '')
          .replaceAll(RegExp(r'\\move\([^}]*\)'), '')
          .replaceAll(RegExp(r'\\fade\([^}]*\)'), '')
          .replaceAll(RegExp(r'\\clip\([^}]*\)'), '')
          .replaceAll(RegExp(r'\\t\([^}]*\)'), '')
          .replaceAll(RegExp(r'\\q\d'), '')
          .replaceAll(RegExp(r'\\an\d'), '')
          .replaceAll(RegExp(r'\\pos\([^}]*\)'), '')
          .replaceAll(RegExp(r'\\org\([^}]*\)'), '')
          .replaceAll(RegExp(r'\\k[f]?\d+'), '')
          .replaceAll(RegExp(r'\\K\d+'), '')
          .replaceAll(RegExp(r'\\p\d+'), '')
          .replaceAll(RegExp(r'\\pbo\d+'), '');
    }
    return result;
  }

  static bool _containsArabic(String text) {
    return RegExp(r'[\u0600-\u06FF]').hasMatch(text);
  }
}

// ───────── subtitle service ─────────

class SubtitleEntry {
  final Duration start;
  final Duration end;
  final String text;
  SubtitleEntry({required this.start, required this.end, required this.text});
}

class SubtitleService {
  static const int _maxCacheSize = 30;
  static final Map<String, List<SubtitleEntry>> _cache = {};

  static String _cacheKey(
      String path, SubtitleSettings settings, String encoding) {
    int mtime = 0;
    try {
      mtime = File(path).lastModifiedSync().millisecondsSinceEpoch;
    } catch (_) {}
    return '$path|$encoding|$mtime'
        '|${settings.ignoreAssFonts}'
        '|${settings.ignoreAssEffects}'
        '|${settings.hideWhenNoDialog}'
        '|${settings.fullUnicodeRtlSupport}';
  }

  static String? findSrt(String videoPath, {String? extraFolder}) {
    const exts = ['.srt', '.SRT', '.ssa', '.SSA', '.ass', '.ASS'];
    final base = videoPath.replaceAll(RegExp(r'\.[^.]+$'), '');
    for (final ext in exts) {
      final f = File('$base$ext');
      if (f.existsSync()) return f.path;
    }
    if (extraFolder != null && extraFolder.isNotEmpty) {
      final name = base.split('/').last;
      final folder = extraFolder.endsWith('/')
          ? extraFolder.substring(0, extraFolder.length - 1)
          : extraFolder;
      for (final ext in exts) {
        final f = File('$folder/$name$ext');
        if (f.existsSync()) return f.path;
      }
    }
    return null;
  }

  static Future<List<SubtitleEntry>> load(
    String path, {
    required SubtitleSettings settings,
    String encoding = 'UTF-8',
  }) async {
    final key = _cacheKey(path, settings, encoding);
    final cached = _cache.remove(key);
    if (cached != null) {
      _cache[key] = cached;
      return cached;
    }

    try {
      final bytes = await File(path).readAsBytes();
      final ext = path.split('.').last.toLowerCase();

      final entries = await compute(parseSubtitleContent, {
        'bytes': bytes,
        'ext': ext,
        'encoding': encoding,
        'ignoreAssFonts': settings.ignoreAssFonts,
        'ignoreAssEffects': settings.ignoreAssEffects,
        'hideWhenNoDialog': settings.hideWhenNoDialog,
        'fullUnicodeRtlSupport': settings.fullUnicodeRtlSupport,
      });

      if (_cache.length >= _maxCacheSize) {
        _cache.remove(_cache.keys.first);
      }
      _cache[key] = entries;
      return entries;
    } catch (_) {
      return [];
    }
  }

  static int findCurrentEntryIndex(
      List<SubtitleEntry> entries, Duration position) {
    if (entries.isEmpty) return -1;
    int left = 0;
    int right = entries.length - 1;
    int result = -1;

    while (left <= right) {
      final mid = (left + right) ~/ 2;
      if (entries[mid].start <= position) {
        result = mid;
        left = mid + 1;
      } else {
        right = mid - 1;
      }
    }

    if (result != -1 && entries[result].end < position) {
      return -1;
    }
    return result;
  }

  static void clearCache() {
    _cache.clear();
  }
}

List<SubtitleEntry> parseSubtitleContent(Map<String, dynamic> params) {
  final bytes = params['bytes'] as List<int>;
  final ext = params['ext'] as String;
  final encodingName = params['encoding'] as String;

  final bool ignoreAssFonts = params['ignoreAssFonts'] ?? false;
  final bool ignoreAssEffects = params['ignoreAssEffects'] ?? false;
  final bool hideWhenNoDialog = params['hideWhenNoDialog'] ?? false;
  final bool fullUnicodeRtlSupport =
      params['fullUnicodeRtlSupport'] ?? true;

  final content = SubtitleEncodings.decode(bytes, encodingName);

  if (ext == 'ssa' || ext == 'ass') {
    return _parseSsa(content, ignoreAssFonts, ignoreAssEffects,
        hideWhenNoDialog, fullUnicodeRtlSupport);
  } else {
    return _parseSrt(content, fullUnicodeRtlSupport, ignoreAssEffects);
  }
}

List<SubtitleEntry> _parseSrt(
    String content, bool fullUnicodeRtlSupport, bool ignoreAssEffects) {
  final entries = <SubtitleEntry>[];
  final blocks = content.trim().split(RegExp(r'\r?\n\r?\n'));

  for (final block in blocks) {
    final lines = block.trim().split(RegExp(r'\r?\n'));
    if (lines.length < 3) continue;
    try {
      final timeLine = lines[1];
      final parts = timeLine.split(' --> ');
      if (parts.length != 2) continue;

      final start = _parseTime(parts[0].trim());
      final end = _parseTime(parts[1].trim().split(' ').first);

      String text = lines
          .sublist(2)
          .join('\n')
          .replaceAll(RegExp(r'<[^>]*>'), '')
          .trim();

      if (fullUnicodeRtlSupport) {
        text = SubtitleRenderService.processText(
          text,
          ignoreAssFonts: false,
          ignoreAssEffects: false,
          fullUnicodeRtlSupport: true,
        );
      }

      text = SubtitleParser.clean(text, ignoreAssEffects: ignoreAssEffects);

      if (text.isNotEmpty) {
        entries.add(SubtitleEntry(start: start, end: end, text: text));
      }
    } catch (_) {}
  }
  return entries;
}

List<SubtitleEntry> _parseSsa(
  String content,
  bool ignoreAssFonts,
  bool ignoreAssEffects,
  bool hideWhenNoDialog,
  bool fullUnicodeRtlSupport,
) {
  final entries = <SubtitleEntry>[];
  bool inEvents = false;
  final lines = content.split(RegExp(r'\r?\n'));
  int formatIndex = -1;

  for (final line in lines) {
    final trimmed = line.trim();
    if (trimmed.startsWith('[Events]')) {
      inEvents = true;
      continue;
    }
    if (trimmed.startsWith('[') && !trimmed.startsWith('[Events]')) {
      inEvents = false;
      continue;
    }
    if (!inEvents) continue;
    if (trimmed.startsWith('Format:')) {
      final fields =
          trimmed.substring(7).split(',').map((e) => e.trim()).toList();
      formatIndex = fields.indexOf('Text');
      continue;
    }
    if (trimmed.startsWith('Dialogue:')) {
      if (formatIndex < 0) continue;
      final parts = _splitDialogue(trimmed.substring(9));
      if (parts.length <= formatIndex) continue;
      try {
        final start = _parseSsaTime(parts[1]);
        final end = _parseSsaTime(parts[2]);
        final rawText = parts.sublist(formatIndex).join(',');

        String cleanText = SubtitleRenderService.processText(
          rawText,
          ignoreAssFonts: ignoreAssFonts,
          ignoreAssEffects: ignoreAssEffects,
          fullUnicodeRtlSupport: fullUnicodeRtlSupport,
        );

        cleanText = SubtitleParser.clean(cleanText,
            ignoreAssEffects: ignoreAssEffects);

        if (cleanText.isEmpty && hideWhenNoDialog) continue;
        if (cleanText.isNotEmpty) {
          entries.add(SubtitleEntry(start: start, end: end, text: cleanText));
        }
      } catch (_) {}
    }
  }
  return entries;
}

List<String> _splitDialogue(String line) {
  final parts = <String>[];
  int depth = 0;
  final current = StringBuffer();
  for (int i = 0; i < line.length; i++) {
    final char = line[i];
    if (char == '{') depth++;
    if (char == '}') depth--;
    if (char == ',' && depth == 0) {
      parts.add(current.toString().trim());
      current.clear();
    } else {
      current.write(char);
    }
  }
  parts.add(current.toString().trim());
  return parts;
}

Duration _parseSsaTime(String s) {
  s = s.trim();
  final parts = s.split(':');
  final hours = int.tryParse(parts[0]) ?? 0;
  final minutes = int.tryParse(parts[1]) ?? 0;
  final secParts = parts[2].split('.');
  final seconds = int.tryParse(secParts[0]) ?? 0;
  final centiseconds = int.tryParse(secParts[1]) ?? 0;
  return Duration(
      hours: hours,
      minutes: minutes,
      seconds: seconds,
      milliseconds: centiseconds * 10);
}

Duration _parseTime(String s) {
  final normalized = s.replaceAll(',', '.');
  final dotIndex = normalized.lastIndexOf('.');
  int ms = 0;
  String hms = normalized;
  if (dotIndex != -1) {
    ms = int.tryParse(normalized
            .substring(dotIndex + 1)
            .padRight(3, '0')
            .substring(0, 3)) ??
        0;
    hms = normalized.substring(0, dotIndex);
  }
  final parts = hms.split(':');
  final h = int.tryParse(parts[0]) ?? 0;
  final m = int.tryParse(parts[1]) ?? 0;
  final sec = int.tryParse(parts[2]) ?? 0;
  return Duration(hours: h, minutes: m, seconds: sec, milliseconds: ms);
}

// ───────── subtitle layout engine ─────────

class SubtitleLayoutResult {
  final Alignment alignment;
  final EdgeInsets padding;
  final double maxWidth;
  final double fontSize;
  final TextAlign textAlign;

  SubtitleLayoutResult({
    required this.alignment,
    required this.padding,
    required this.maxWidth,
    required this.fontSize,
    required this.textAlign,
  });
}

class SubtitleLayoutEngine {
  static SubtitleLayoutResult calculate({
    required SubtitleSettings settings,
    required Size videoSize,
    required Rect videoRect,
    required Size screenSize,
    required EdgeInsets safeArea,
  }) {
    // 1. مقياس التكبير بناءً على دقة الفيديو الأصلية
    double scaleFactor = 1.0;
    switch (settings.scaleMode) {
      case SubtitleScaleMode.fixed:
        scaleFactor = 1.0;
        break;
      case SubtitleScaleMode.byResolution:
        scaleFactor = (videoSize.height > 0 ? videoSize.height : 720.0) / 720.0;
        break;
      case SubtitleScaleMode.byWindow:
        scaleFactor = screenSize.height / 1280.0;
        break;
      case SubtitleScaleMode.smart:
        final videoRatio = (videoSize.height > 0 ? videoSize.height : 720.0) / 720.0;
        final screenRatio = screenSize.height / 1280.0;
        scaleFactor = (videoRatio + screenRatio) / 2.0;
        break;
    }
    scaleFactor = scaleFactor.clamp(0.5, 3.0);

    // 2. أقصى عرض
    double maxWidth;
    if (settings.keepInsideVideo) {
      maxWidth = videoRect.width;
    } else {
      maxWidth = screenSize.width;
    }
    if (maxWidth < 100) maxWidth = screenSize.width;

    // 3. حجم الخط
    final effectiveFontSize = settings.fontSize * settings.subtitleScale * scaleFactor;

    // 4. الهوامش الأفقية
    final horizontalPadding = settings.horizontalMargin;

    // 5. الحشوات العمودية واختيار المحاذاة
    final Alignment alignment;
    EdgeInsets padding;

    final topNotch = settings.respectNotch ? safeArea.top : 0.0;
    final bottomNotch = settings.respectNotch ? safeArea.bottom : 0.0;

    switch (settings.position) {
      case SubtitlePosition.top:
        alignment = Alignment.topCenter;
        padding = EdgeInsets.only(
          left: horizontalPadding,
          right: horizontalPadding,
          top: settings.verticalMargin + settings.safeAreaPadding + topNotch,
        );
        break;

      case SubtitlePosition.center:
        alignment = Alignment.center;
        padding = EdgeInsets.symmetric(horizontal: horizontalPadding);
        break;

      case SubtitlePosition.bottom:
        alignment = Alignment.bottomCenter;
        padding = EdgeInsets.only(
          left: horizontalPadding,
          right: horizontalPadding,
          bottom: settings.bottomMargin + settings.safeAreaPadding + bottomNotch,
        );
        break;
    }

    return SubtitleLayoutResult(
      alignment: alignment,
      padding: padding,
      maxWidth: maxWidth,
      fontSize: effectiveFontSize,
      textAlign: _getTextAlign(settings.alignment),
    );
  }

  static TextAlign _getTextAlign(SubtitleAlignment alignment) {
    switch (alignment) {
      case SubtitleAlignment.right:
        return TextAlign.right;
      case SubtitleAlignment.left:
        return TextAlign.left;
      case SubtitleAlignment.center:
      default:
        return TextAlign.center;
    }
  }
}

// ───────── online subtitle service ─────────

class SubtitleResult {
  final String id;
  final String fileName;
  final String language;
  final String downloadUrl;
  final double rating;
  final int downloadCount;

  SubtitleResult({
    required this.id,
    required this.fileName,
    required this.language,
    required this.downloadUrl,
    required this.rating,
    required this.downloadCount,
  });

  factory SubtitleResult.fromJson(Map<String, dynamic> json) {
    final attrs = json['attributes'];
    return SubtitleResult(
      id: json['id'],
      fileName: attrs['release'] ?? attrs['filename'] ?? 'unknown',
      language: attrs['language'] ?? 'unknown',
      downloadUrl: (attrs['files'] as List?)?.isNotEmpty == true
          ? attrs['files'][0]['file_url'] ?? ''
          : '',
      rating: (attrs['ratings']?.toDouble() ?? 0.0),
      downloadCount: attrs['download_count'] ?? 0,
    );
  }
}

/// يُرمى هذا الاستثناء عندما يحاول المستخدم البحث عن ترجمة أونلاين بدون
/// أن يكون قد أدخل مفتاح API الخاص به فالإعدادات بعد. الشاشة المستدعية
/// (player_subtitle_panel.dart) تلتقطه وتعرض رسالة توجّه المستخدم للإعدادات
/// بدل فشل صامت أو خطأ 401 غير مفهوم.
class MissingApiKeyException implements Exception {}

class OpenSubtitlesService {
  static const String _baseUrl = 'https://api.opensubtitles.com/api/v1';

  /// مفتاح OpenSubtitles الخاص بالمستخدم - يُمرَّر من SettingsProvider، لأن
  /// كل مستخدم خاصو يسجّل حساب مجاني على opensubtitles.com ويجيب مفتاحه
  /// الخاص (الخدمة ما كتسمحش بمفتاح واحد مشترك بين كل المستخدمين).
  final String apiKey;
  final http.Client _client;

  OpenSubtitlesService({required this.apiKey, http.Client? client})
      : _client = client ?? http.Client();

  Future<List<SubtitleResult>> search({
    required String query,
    String language = 'ar',
    int limit = 20,
  }) async {
    if (apiKey.trim().isEmpty) throw MissingApiKeyException();

    final uri = Uri.parse('$_baseUrl/subtitles');
    final headers = {
      'Api-Key': apiKey,
      'Content-Type': 'application/json',
    };
    final body = json.encode({
      'query': query,
      'languages': language,
      'limit': limit,
    });

    final response = await _client.post(uri, headers: headers, body: body);
    if (response.statusCode == 200) {
      final List<dynamic> data = json.decode(response.body)['data'];
      return data.map((e) => SubtitleResult.fromJson(e)).toList();
    } else {
      throw Exception('فشل البحث: ${response.statusCode}');
    }
  }

  Future<File> download(String downloadUrl, String fileName) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    final response = await _client.get(Uri.parse(downloadUrl));
    if (response.statusCode == 200) {
      await file.writeAsBytes(response.bodyBytes);
      return file;
    } else {
      throw Exception('فشل التنزيل: ${response.statusCode}');
    }
  }

  void dispose() {
    _client.close();
  }
}
