import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import '../models/subtitle_settings.dart';
import 'clip_export_service.dart';
import 'subtitle_service.dart';

/// دمج ملف ترجمة مع فيديو: كمسار ترجمة داخل الحاوية (سريع بلا فقد جودة)
/// أو محروقة على الصورة (إعادة ترميز).
class SubtitleMergeService {
  /// يقرأ ملف الترجمة بالترميز المحدد (بدون معالجة RTL كي لا تنعكس الحروف).
  static Future<List<SubtitleEntry>> parse(
      String path, String encoding, SubtitleSettings settings) async {
    try {
      final bytes = await File(path).readAsBytes();
      final ext = path.split('.').last.toLowerCase();
      return await compute(parseSubtitleContent, {
        'bytes': bytes,
        'ext': ext,
        'encoding': encoding,
        'ignoreAssFonts': settings.ignoreAssFonts,
        'ignoreAssEffects': true,
        'hideWhenNoDialog': false,
        'fullUnicodeRtlSupport': false,
      });
    } catch (_) {
      return [];
    }
  }

  static String _t(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final ms = d.inMilliseconds < 0 ? 0 : d.inMilliseconds;
    final h = ms ~/ 3600000;
    final m = (ms % 3600000) ~/ 60000;
    final s = (ms % 60000) ~/ 1000;
    final r = (ms % 1000).toString().padLeft(3, '0');
    return '${two(h)}:${two(m)}:${two(s)},$r';
  }

  /// يكتب SRT بترميز UTF-8 مع إزاحة زمنية اختيارية.
  static String toSrt(List<SubtitleEntry> entries, Duration offset) {
    final b = StringBuffer();
    var i = 1;
    for (final e in entries) {
      final st = e.start + offset;
      final en = e.end + offset;
      if (en <= Duration.zero) continue;
      b.writeln(i++);
      b.writeln('${_t(st)} --> ${_t(en)}');
      b.writeln(e.text.trim());
      b.writeln();
    }
    return b.toString();
  }

  /// يجهّز مجلد خطوط صغير (عربي + لاتيني) من خطوط النظام لـ libass.
  static Future<String?> _prepareFonts(String tmpDir) async {
    try {
      final src = Directory('/system/fonts');
      if (!await src.exists()) return null;
      final files = src.listSync().whereType<File>().toList();
      File? pick(RegExp re) {
        for (final f in files) {
          if (re.hasMatch(f.path.split('/').last)) return f;
        }
        return null;
      }

      final ar = pick(RegExp(r'^(NotoNaskhArabic|NotoSansArabic)(UI)?-Regular\.ttf$',
              caseSensitive: false)) ??
          pick(RegExp(r'DroidSansArabic', caseSensitive: false)) ??
          pick(RegExp(r'Arabic.*Regular', caseSensitive: false));
      final la = pick(RegExp(r'^(Roboto|NotoSans|DroidSans)-Regular\.ttf$',
              caseSensitive: false)) ??
          pick(RegExp(r'^DroidSans\.ttf$', caseSensitive: false));
      final dir = Directory('$tmpDir/sr_fonts');
      await dir.create(recursive: true);
      var n = 0;
      for (final f in [ar, la]) {
        if (f != null) {
          await f.copy('${dir.path}/${f.path.split('/').last}');
          n++;
        }
      }
      return n > 0 ? dir.path : null;
    } catch (_) {
      return null;
    }
  }

  /// [burnIn] = false: مسار ترجمة (mp4/mov_text أو mkv/srt) بلا إعادة ترميز للصورة.
  /// [lang]: رمز اللغة (ara / eng / fra) لمسار الترجمة.
  static Future<bool> merge({
    required String videoPath,
    required String videoName,
    required List<SubtitleEntry> entries,
    required Duration offset,
    required bool burnIn,
    String lang = 'ara',
  }) async {
    final tmp = <String>[];
    Directory? fontsDir;
    try {
      final dir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final srt = '${dir.path}/sr_sub_$ts.srt';
      await File(srt).writeAsString(toSrt(entries, offset), flush: true);
      tmp.add(srt);

      final srcExt = (!videoPath.contains('?') && videoPath.contains('.'))
          ? videoPath.split('.').last.toLowerCase()
          : '';
      String? out;
      String? outExt;

      Future<bool> attempt(String ext, String args) async {
        final o = '${dir.path}/sr_merge_${ts}_${tmp.length}.$ext';
        tmp.add(o);
        final ok = await ClipExportService.run('-y $args "$o"');
        if (ok && await ClipExportService.fileOk(o)) {
          out = o;
          outExt = ext;
          return true;
        }
        return false;
      }

      var success = false;
      if (!burnIn) {
        final mp4 = const {'mp4', 'm4v', 'mov'}.contains(srcExt);
        final ext = mp4 ? 'mp4' : 'mkv';
        final codec = mp4 ? 'mov_text' : 'srt';
        final meta = '-metadata:s:s:0 language=$lang -disposition:s:0 default';
        // 1) نحتفظ بترجمات الفيديو الأصلية (الجديدة أولاً وافتراضية)
        success = await attempt(
            ext,
            '-i "$videoPath" -i "$srt" -map 0:v -map 0:a? -map 1:0 -map 0:s?'
            ' -c copy -c:s $codec $meta');
        // 2) بدون الترجمات الأصلية (قد تكون صورية لا تُحوَّل)
        if (!success) {
          success = await attempt(
              ext,
              '-i "$videoPath" -i "$srt" -map 0:v -map 0:a? -map 1:0'
              ' -c copy -c:s $codec $meta');
        }
        // 3) mp4 لا يقبل بعض الأصوات: نعيد بحاوية mkv
        if (!success && mp4) {
          success = await attempt(
              'mkv',
              '-i "$videoPath" -i "$srt" -map 0:v -map 0:a? -map 1:0'
              ' -c copy -c:s srt $meta');
        }
      } else {
        fontsDir = null;
        final fonts = await _prepareFonts(dir.path);
        if (fonts != null) fontsDir = Directory(fonts);
        final fd = fonts == null ? '' : ":fontsdir='$fonts'";
        final vf = '-vf "subtitles=filename=\'$srt\'$fd'
            ':force_style=\'FontSize=22,Outline=2,Shadow=0,MarginV=24\'"';
        success = await attempt(
            'mp4',
            '-i "$videoPath" $vf -map 0:v:0 -map 0:a? -sn'
            ' -c:v libx264 -preset veryfast -crf 23 -c:a aac -b:a 160k');
        if (!success) {
          success = await attempt(
              'mp4',
              '-i "$videoPath" $vf -map 0:v:0 -map 0:a? -sn'
              ' -c:v mpeg4 -q:v 3 -c:a aac -b:a 160k');
        }
      }
      if (!success || out == null || outExt == null) return false;

      final base = ClipExportService.safeBase(videoName);
      final title = 'SR_${base}_sub_${ts % 100000}';
      final AssetEntity? asset = await PhotoManager.editor
          .saveVideo(File(out!), title: '$title.$outExt');
      return asset != null;
    } catch (e) {
      debugPrint('فشل دمج الترجمة: $e');
      return false;
    } finally {
      for (final f in tmp) {
        try {
          await File(f).delete();
        } catch (_) {}
      }
      try {
        await fontsDir?.delete(recursive: true);
      } catch (_) {}
    }
  }
}
