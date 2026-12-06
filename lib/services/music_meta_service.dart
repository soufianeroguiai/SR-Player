import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:ffmpeg_kit_extended_flutter/ffmpeg_kit_extended_flutter.dart';
import 'package:path_provider/path_provider.dart';

/// نتيجة قراءة وسوم أغنية.
class SongMeta {
  final String title;
  final String artist;
  final String album;
  final bool hasArt;
  const SongMeta({
    this.title = '',
    this.artist = '',
    this.album = '',
    this.hasArt = false,
  });
}

/// يقرأ وسوم الأغاني (العنوان/الفنان/الألبوم) ويستخرج الغلاف المدمج بواسطة
/// ffmpeg (نفس الحزمة المستعملة للصور المصغّرة). الأغلفة تُحفظ كملفات jpg
/// صغيرة في مجلد التطبيق ويُشار إليها من [artPathFor].
class MusicMetaService {
  MusicMetaService._();

  static String? _artDir;
  static String? _tmpDir;
  static Future<void>? _initFuture;

  /// جاهزة للاستعمال (مسار الأغلفة معروف).
  static bool get ready => _artDir != null;

  static Future<void> init() => _initFuture ??= _init();

  static Future<void> _init() async {
    try {
      final base = await getApplicationSupportDirectory();
      final d = Directory('${base.path}/music_art');
      if (!await d.exists()) await d.create(recursive: true);
      _artDir = d.path;
      _tmpDir = (await getTemporaryDirectory()).path;
    } catch (e) {
      debugPrint('MusicMetaService.init: $e');
      _initFuture = null;
    }
  }

  /// مسار ملف الغلاف المتوقّع للأغنية (قد لا يكون الملف موجوداً).
  static String? artPathFor(String songPath) {
    final d = _artDir;
    if (d == null) return null;
    return '$d/${_hash(songPath)}.jpg';
  }

  // دمج djb2 و sdbm (62 بت تقريباً) لتفادي تصادم أسماء الأغلفة.
  static String _hash(String s) {
    var a = 5381;
    var b = 0;
    for (final c in s.codeUnits) {
      a = ((a << 5) + a + c) & 0x7fffffff;
      b = (c + (b << 6) + (b << 16) - b) & 0x7fffffff;
    }
    return '${a.toRadixString(16)}${b.toRadixString(16)}';
  }

  /// يقرأ الوسوم ويستخرج الغلاف. يعيد null فقط إذا لم تكن الخدمة جاهزة
  /// (ليُعاد المحاولة لاحقاً)؛ أي فشل آخر يعني "لا وسوم" ولا يُعاد.
  static Future<SongMeta?> extract(String songPath, {bool art = true}) async {
    await init();
    final dir = _artDir;
    final tmp = _tmpDir;
    if (dir == null || tmp == null) return null;

    final input = songPath.replaceAll('"', r'\"');
    final h = _hash(songPath);

    var title = '';
    var artist = '';
    var album = '';

    final tagFile = File('$tmp/sr_meta_$h.txt');
    try {
      final ok = await _run('-y -i "$input" -f ffmetadata "${tagFile.path}"');
      if (ok && await tagFile.exists()) {
        final tags = _parseFfmetadata(await tagFile.readAsString());
        title = tags['title'] ?? '';
        artist = (tags['artist'] ?? tags['album_artist'] ?? '').trim();
        album = tags['album'] ?? '';
      }
    } catch (e) {
      debugPrint('MusicMetaService tags: $e');
    } finally {
      try {
        if (await tagFile.exists()) await tagFile.delete();
      } catch (_) {}
    }

    var hasArt = false;
    if (art) {
      final out = File(artPathFor(songPath)!);
      try {
        if (await out.exists() && await out.length() > 0) {
          hasArt = true;
        } else {
          final ok = await _run(
              '-y -i "$input" -an -vframes 1 -vf "scale=400:-2" -q:v 5 "${out.path}"');
          hasArt = ok && await out.exists() && await out.length() > 0;
          if (!hasArt && await out.exists()) await out.delete();
        }
      } catch (e) {
        debugPrint('MusicMetaService art: $e');
      }
    }

    return SongMeta(
      title: title.trim(),
      artist: artist.trim(),
      album: album.trim(),
      hasArt: hasArt,
    );
  }

  static Future<bool> _run(String cmd) async {
    final c = Completer<bool>();
    try {
      await FFmpegKit.executeAsync(
        cmd,
        onComplete: (session) async {
          try {
            final rc = await session.getReturnCode();
            if (!c.isCompleted) c.complete(ReturnCode.isSuccess(rc));
          } catch (_) {
            if (!c.isCompleted) c.complete(false);
          }
        },
      );
    } catch (e) {
      debugPrint('MusicMetaService ffmpeg: $e');
      return false;
    }
    return c.future.timeout(const Duration(seconds: 12), onTimeout: () => false);
  }

  /// يحلّل مخرجات `-f ffmetadata`: أسطر key=value (المفتاح بحروف صغيرة)،
  /// ويتوقف عند أول قسم [STREAM]/[CHAPTER].
  static Map<String, String> _parseFfmetadata(String text) {
    final map = <String, String>{};
    for (final raw in const LineSplitter().convert(text)) {
      if (raw.isEmpty || raw.startsWith(';') || raw.startsWith('#')) continue;
      if (raw.startsWith('[')) break;
      var eq = -1;
      for (var i = 0; i < raw.length; i++) {
        if (raw[i] == r'\') {
          i++;
          continue;
        }
        if (raw[i] == '=') {
          eq = i;
          break;
        }
      }
      if (eq <= 0) continue;
      final key = _unescape(raw.substring(0, eq)).toLowerCase();
      final value = _unescape(raw.substring(eq + 1));
      map.putIfAbsent(key, () => value);
    }
    return map;
  }

  static String _unescape(String s) =>
      s.replaceAllMapped(RegExp(r'\\(.)'), (m) => m.group(1)!);
}
