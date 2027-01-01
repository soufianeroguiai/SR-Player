import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import '../models/subtitle_settings.dart';
import 'clip_export_service.dart';
import 'subtitles.dart';

// ───────── subtitle merge service ─────────

class SubtitleMergeService {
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

  static Duration _parseAssTime(String s) {
    final parts = s.split(':');
    if (parts.length != 3) return Duration.zero;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final secParts = parts[2].split('.');
    final s1 = int.tryParse(secParts[0]) ?? 0;
    final cs = secParts.length > 1
        ? (int.tryParse(secParts[1].padRight(2, '0').substring(0, 2)) ?? 0)
        : 0;
    return Duration(hours: h, minutes: m, seconds: s1, milliseconds: cs * 10);
  }

  static String _formatAssTime(Duration d) {
    final ms = d.inMilliseconds < 0 ? 0 : d.inMilliseconds;
    final h = ms ~/ 3600000;
    final m = (ms % 3600000) ~/ 60000;
    final s = (ms % 60000) ~/ 1000;
    final cs = (ms % 1000) ~/ 10;
    return '$h:${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}.${cs.toString().padLeft(2, '0')}';
  }

  static String shiftAssTimes(String content, Duration offset) {
    if (offset == Duration.zero) return content;
    final offMs = offset.inMilliseconds;
    final lines = content.split('\n');
    final out = StringBuffer();
    var inEvents = false;

    for (var raw in lines) {
      var line = raw;
      if (line.endsWith('\r')) line = line.substring(0, line.length - 1);
      final trimmed = line.trim();
      if (trimmed.startsWith('[')) {
        inEvents = trimmed.toLowerCase() == '[events]';
      }
      if (inEvents && trimmed.startsWith('Dialogue:')) {
        final after = line.substring(line.indexOf('Dialogue:') + 9);
        final parts = <String>[];
        var acc = StringBuffer();
        var commaCount = 0;
        for (var i = 0; i < after.length; i++) {
          final ch = after[i];
          if (ch == ',' && commaCount < 9) {
            parts.add(acc.toString());
            acc.clear();
            commaCount++;
          } else {
            acc.write(ch);
          }
        }
        parts.add(acc.toString());
        if (parts.length >= 10) {
          final startMs = _parseAssTime(parts[1].trim()).inMilliseconds + offMs;
          final endMs = _parseAssTime(parts[2].trim()).inMilliseconds + offMs;
          if (endMs > 0) {
            parts[1] = _formatAssTime(
                Duration(milliseconds: startMs < 0 ? 0 : startMs));
            parts[2] = _formatAssTime(Duration(milliseconds: endMs));
            out.writeln('Dialogue:${parts.join(',')}');
            continue;
          }
        }
      }
      out.writeln(line);
    }
    return out.toString();
  }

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

      final ar = pick(RegExp(
              r'^(NotoNaskhArabic|NotoSansArabic)(UI)?-Regular\.ttf$',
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

  static Future<({String path, String ext})?> _doMergeToTemp({
    required String videoPath,
    required String videoName,
    required List<SubtitleEntry> entries,
    required Duration offset,
    required bool burnIn,
    String lang = 'ara',
    bool preferCompat = false,
    String sourceExt = 'srt',
    String? sourcePath,
  }) async {
    Directory? workDir;
    try {
      final dir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      workDir = Directory('${dir.path}/sr_merge_$ts');
      await workDir.create(recursive: true);

      final isAss = sourceExt == 'ass' || sourceExt == 'ssa';
      final String subtitleFile;
      if (isAss && sourcePath != null) {
        final assContent = await File(sourcePath).readAsString();
        final shifted = shiftAssTimes(assContent, offset);
        final outPath =
            '${workDir.path}/sub.${sourceExt == 'ssa' ? 'ssa' : 'ass'}';
        await File(outPath).writeAsString(shifted, flush: true);
        subtitleFile = outPath;
      } else {
        final outPath = '${workDir.path}/sub.srt';
        await File(outPath).writeAsString(toSrt(entries, offset), flush: true);
        subtitleFile = outPath;
      }

      String? out;
      String? outExt;
      var attemptCounter = 0;

      Future<bool> attempt(String ext, String args) async {
        attemptCounter++;
        final o = '${workDir!.path}/out_$attemptCounter.$ext';
        final ok = await ClipExportService.run(
            '-sub_charenc UTF-8 -y $args "$o"');
        if (ok && await ClipExportService.fileOk(o)) {
          out = o;
          outExt = ext;
          return true;
        }
        try {
          await File(o).delete();
        } catch (_) {}
        return false;
      }

      const meta =
          '-metadata:s:s:0 title="SR Player" -disposition:s:0 default';

      if (!burnIn) {
        if (!preferCompat) {
          final subCodec = isAss ? 'copy' : 'srt';
          if (await attempt(
            'mkv',
            '-i "$videoPath" -i "$subtitleFile"'
            ' -map 0:v -map 0:a? -map 1:0 -map 0:s?'
            ' -map_chapters 0 -map_metadata 0'
            ' -c copy -c:s $subCodec -dn'
            ' -metadata:s:s:0 language=$lang $meta',
          )) {
          } else if (await attempt(
            'mkv',
            '-i "$videoPath" -i "$subtitleFile"'
            ' -map 0:v -map 0:a? -map 1:0 -map 0:s?'
            ' -c copy -c:s $subCodec -dn'
            ' -metadata:s:s:0 language=$lang $meta',
          )) {
          } else if (await attempt(
            'mkv',
            '-i "$videoPath" -i "$subtitleFile"'
            ' -map 0:v -map 0:a? -map 1:0'
            ' -c copy -c:s $subCodec -dn'
            ' -metadata:s:s:0 language=$lang $meta',
          )) {
          } else if (isAss && await attempt(
                'mkv',
                '-i "$videoPath" -i "$subtitleFile"'
                ' -map 0:v -map 0:a? -map 1:0'
                ' -c copy -c:s srt -dn'
                ' -metadata:s:s:0 language=$lang $meta',
              )) {
          }
        } else {
          if (await attempt(
            'mp4',
            '-i "$videoPath" -i "$subtitleFile"'
            ' -map 0:v -map 0:a? -map 1:0 -map 0:s?'
            ' -map_chapters 0 -map_metadata 0'
            ' -c copy -c:s mov_text -dn'
            ' -metadata:s:s:0 language=$lang $meta'
            ' -movflags +faststart',
          )) {
          } else if (await attempt(
            'mp4',
            '-i "$videoPath" -i "$subtitleFile"'
            ' -map 0:v -map 0:a? -map 1:0'
            ' -c copy -c:s mov_text -dn'
            ' -metadata:s:s:0 language=$lang $meta'
            ' -movflags +faststart',
          )) {
          } else {
            final subCodec = isAss ? 'copy' : 'srt';
            await attempt(
              'mkv',
              '-i "$videoPath" -i "$subtitleFile"'
              ' -map 0:v -map 0:a? -map 1:0'
              ' -c copy -c:s $subCodec -dn'
              ' -metadata:s:s:0 language=$lang $meta',
            );
          }
        }
      } else {
        final fonts = await _prepareFonts(workDir.path);
        final fd = fonts == null ? '' : ":fontsdir='$fonts'";
        const style = 'FontName=Noto Naskh Arabic,FontSize=22,'
            'PrimaryColour=&H00FFFFFF,OutlineColour=&H00000000,'
            'BorderStyle=1,Outline=2,Shadow=0,MarginV=24,'
            'Alignment=2,Encoding=178';
        final vf = '-vf "subtitles=filename=\'$subtitleFile\'$fd'
            ':force_style=\'$style\'"';

        if (await attempt(
          'mp4',
          '-i "$videoPath" $vf -map 0:v:0 -map 0:a? -sn -dn'
          ' -c:v libx264 -preset veryfast -crf 23 -c:a copy'
          ' -movflags +faststart -pix_fmt yuv420p',
        )) {
        } else if (await attempt(
          'mp4',
          '-i "$videoPath" $vf -map 0:v:0 -map 0:a? -sn -dn'
          ' -c:v libx264 -preset veryfast -crf 23 -c:a aac -b:a 192k'
          ' -movflags +faststart -pix_fmt yuv420p',
        )) {
        } else if (await attempt(
          'mkv',
          '-i "$videoPath" $vf -map 0:v:0 -map 0:a? -sn -dn'
          ' -c:v libx264 -preset veryfast -crf 23 -c:a copy',
        )) {
        } else if (await attempt(
          'mkv',
          '-i "$videoPath" $vf -map 0:v:0 -map 0:a? -sn -dn'
          ' -c:v mpeg4 -q:v 3 -c:a copy',
        )) {
        }
      }

      if (out != null && outExt != null) {
        final stableTmp = '${dir.path}/sr_merge_out_${ts}.$outExt';
        await File(out!).copy(stableTmp);
        return (path: stableTmp, ext: outExt!);
      }
      return null;
    } catch (e) {
      debugPrint('SubtitleMergeService._doMergeToTemp: $e');
      return null;
    } finally {
      try {
        await workDir?.delete(recursive: true);
      } catch (_) {}
    }
  }

  static Future<bool> merge({
    required String videoPath,
    required String videoName,
    required List<SubtitleEntry> entries,
    required Duration offset,
    required bool burnIn,
    String lang = 'ara',
    bool preferCompat = false,
    String sourceExt = 'srt',
    String? sourcePath,
  }) async {
    final r = await _doMergeToTemp(
      videoPath: videoPath,
      videoName: videoName,
      entries: entries,
      offset: offset,
      burnIn: burnIn,
      lang: lang,
      preferCompat: preferCompat,
      sourceExt: sourceExt,
      sourcePath: sourcePath,
    );
    if (r == null) return false;
    try {
      return await _saveToGallery(r.path, r.ext, videoName, lang);
    } finally {
      try {
        await File(r.path).delete();
      } catch (_) {}
    }
  }

  static Future<String?> mergeToFile({
    required String videoPath,
    required String videoName,
    required List<SubtitleEntry> entries,
    required Duration offset,
    required bool burnIn,
    required String outputBasePath,
    String lang = 'ara',
    bool preferCompat = false,
    String sourceExt = 'srt',
    String? sourcePath,
  }) async {
    final r = await _doMergeToTemp(
      videoPath: videoPath,
      videoName: videoName,
      entries: entries,
      offset: offset,
      burnIn: burnIn,
      lang: lang,
      preferCompat: preferCompat,
      sourceExt: sourceExt,
      sourcePath: sourcePath,
    );
    if (r == null) return null;
    try {
      final outDir = Directory(outputBasePath).parent;
      if (!await outDir.exists()) {
        await outDir.create(recursive: true);
      }
      var candidate = '$outputBasePath.${r.ext}';
      var n = 2;
      while (File(candidate).existsSync()) {
        candidate = '${outputBasePath}_$n.${r.ext}';
        n++;
      }
      await File(r.path).copy(candidate);
      return candidate;
    } catch (e) {
      debugPrint('SubtitleMergeService.mergeToFile: $e');
      return null;
    } finally {
      try {
        await File(r.path).delete();
      } catch (_) {}
    }
  }

  static Future<bool> _saveToGallery(
    String path,
    String ext,
    String videoName,
    String lang,
  ) async {
    try {
      final base = ClipExportService.safeBase(videoName);
      final title =
          'SR_${base}_${lang}_${DateTime.now().millisecondsSinceEpoch % 100000}';
      final AssetEntity? asset = await PhotoManager.editor
          .saveVideo(File(path), title: '$title.$ext');
      return asset != null;
    } catch (e) {
      debugPrint('SubtitleMergeService._saveToGallery: $e');
      return false;
    }
  }

  /// يلغي عمليات FFmpeg النشطة (للاستخدام من شاشة الدمج الدفعي).
  static Future<void> cancelCurrent() => ClipExportService.cancelAll();
}

// ───────── subtitle studio service ─────────

/// مسار ترجمة واحد مضاف إلى فيديو.
class StudioTrack {
  final String path;
  final String ext; // srt / ass / ssa / vtt
  String encoding;
  List<SubtitleEntry> entries;
  String lang; // رمز ISO 639-2: ara / eng / fra ...
  String title;
  bool isDefault;
  bool forced;

  StudioTrack({
    required this.path,
    required this.ext,
    required this.encoding,
    required this.entries,
    required this.lang,
    this.title = '',
    this.isDefault = false,
    this.forced = false,
  });

  String get fileName => path.split('/').last;
  bool get isAss => ext == 'ass' || ext == 'ssa';
}

/// نمط الترجمة المحروقة.
class StudioStyle {
  double fontSize = 22;
  int colorValue = 0xFFFFFFFF;
  double outline = 2;
  bool shadow = false;
  bool box = false;
  double boxOpacity = 0.6;
  bool top = false;
  double marginV = 24;
  bool arabicFont = true;
}

class StudioOptions {
  bool burn = false;
  String container = 'mkv'; // mkv | mp4 (للدمج الناعم)
  bool keepOriginalSubs = true;
  Duration delay = Duration.zero;
  int quality = 1; // 0 عالية · 1 متوازنة · 2 أصغر حجماً
  bool x264 = true; // false = MPEG-4 (أوسع توافقاً مع بناء ffmpeg الصغير)
  final StudioStyle style = StudioStyle();
}

class StudioResult {
  final bool ok;
  final String? error; // cancelled | ffmpeg | save | verify
  final String? savedPath;
  final int outBytes;
  final String? ext;
  final bool containerChanged;
  const StudioResult.fail(this.error)
      : ok = false,
        savedPath = null,
        outBytes = 0,
        ext = null,
        containerChanged = false;
  const StudioResult.success(
      {this.savedPath,
      required this.outBytes,
      required this.ext,
      this.containerChanged = false})
      : ok = true,
        error = null;
}

class SubtitleStudioService {
  static bool _cancelled = false;
  static void resetCancel() => _cancelled = false;
  static Future<void> cancel() async {
    _cancelled = true;
    await ClipExportService.cancelAll();
  }

  // ───────────────────────── تحميل مسار ─────────────────────────

  /// يقرأ ملف الترجمة ويكتشف ترميزه (UTF-8 ثم windows-1256 للعربية) ولغته.
  static Future<StudioTrack?> loadTrack(
      String path, SubtitleSettings settings, String preferredEncoding) async {
    final ext = path.split('.').last.toLowerCase();
    final encs = <String>{preferredEncoding, 'UTF-8', 'windows-1256'}.toList();
    StudioTrack? fallback;
    for (final enc in encs) {
      final entries = await SubtitleMergeService.parse(path, enc, settings);
      if (entries.isEmpty) continue;
      final t = StudioTrack(
          path: path,
          ext: ext,
          encoding: enc,
          entries: entries,
          lang: guessLang(entries));
      if (_looksGood(entries)) return t;
      fallback ??= t;
    }
    return fallback;
  }

  static Future<void> reparse(
      StudioTrack t, String encoding, SubtitleSettings settings) async {
    final entries = await SubtitleMergeService.parse(t.path, encoding, settings);
    if (entries.isNotEmpty) {
      t.entries = entries;
      t.encoding = encoding;
      t.lang = guessLang(entries);
    }
  }

  static bool _looksGood(List<SubtitleEntry> entries) {
    final sample = entries.take(60).map((e) => e.text).join(' ');
    if (sample.isEmpty) return false;
    final bad = '\uFFFD'.allMatches(sample).length +
        RegExp('[ØÙÃÐ]').allMatches(sample).length;
    return bad <= sample.length * 0.01;
  }

  static String guessLang(List<SubtitleEntry> entries) {
    final sample = entries.take(80).map((e) => e.text).join(' ');
    var ar = 0, lat = 0, cyr = 0, cjk = 0, kana = 0, hang = 0, fr = 0;
    for (final r in sample.runes) {
      if (r >= 0x0600 && r <= 0x06FF) {
        ar++;
      } else if (r >= 0x0400 && r <= 0x04FF) {
        cyr++;
      } else if (r >= 0x4E00 && r <= 0x9FFF) {
        cjk++;
      } else if (r >= 0x3040 && r <= 0x30FF) {
        kana++;
      } else if (r >= 0xAC00 && r <= 0xD7AF) {
        hang++;
      } else if ((r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A)) {
        lat++;
      } else if ('éèêàâçùûôîëïœ'.runes.contains(r)) {
        fr++;
        lat++;
      }
    }
    final total = ar + lat + cyr + cjk + kana + hang;
    if (total == 0) return 'und';
    if (ar / total > 0.35) return 'ara';
    if (cyr / total > 0.35) return 'rus';
    if (kana > 5) return 'jpn';
    if (hang / total > 0.35) return 'kor';
    if (cjk / total > 0.35) return 'zho';
    if (lat > 0 && fr / lat > 0.012) return 'fra';
    return 'eng';
  }

  // ───────────────────────── مساحة التخزين ─────────────────────────

  static Future<int?> freeBytes() async {
    try {
      final dir = await getTemporaryDirectory();
      final r = await Process.run('df', ['-k', dir.path]);
      if (r.exitCode != 0) return null;
      final lines = (r.stdout as String).trim().split('\n');
      final cols = lines.last.trim().split(RegExp(r'\s+'));
      if (cols.length < 4) return null;
      final avail = int.tryParse(cols[3]);
      return avail == null ? null : avail * 1024;
    } catch (_) {
      return null;
    }
  }

  // ───────────────────────── الدمج ─────────────────────────

  static String _safe(String s) => s.replaceAll(RegExp(r'["\\\n\r]'), ' ').trim();

  static String _assColor(int argb, {int alpha = 0}) {
    final r = (argb >> 16) & 0xFF, g = (argb >> 8) & 0xFF, b = argb & 0xFF;
    String h(int v) => v.toRadixString(16).padLeft(2, '0').toUpperCase();
    return '&H${h(alpha)}${h(b)}${h(g)}${h(r)}';
  }

  static String forceStyle(StudioStyle st) {
    final font = st.arabicFont ? 'Noto Naskh Arabic' : 'Roboto';
    final boxAlpha = ((1 - st.boxOpacity) * 255).round().clamp(0, 255);
    return 'FontName=$font,FontSize=${st.fontSize.round()},'
        'PrimaryColour=${_assColor(st.colorValue)},'
        'OutlineColour=${_assColor(0xFF000000)},'
        'BackColour=${_assColor(0xFF000000, alpha: boxAlpha)},'
        'BorderStyle=${st.box ? 3 : 1},Outline=${st.outline.round()},'
        'Shadow=${st.shadow ? 1 : 0},MarginV=${st.marginV.round()},'
        'Alignment=${st.top ? 8 : 2},Encoding=178';
  }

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

      final ar = pick(RegExp(
              r'^(NotoNaskhArabic|NotoSansArabic)(UI)?-Regular\.ttf$',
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

  static Future<StudioResult> mergeJob({
    required String videoPath,
    required int videoBytes,
    required List<StudioTrack> tracks,
    required StudioOptions opt,
    required String outBase,
    void Function(double progress)? onProgress,
  }) async {
    Directory? work;
    Timer? poll;
    String? currentOut;
    try {
      final tmp = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      work = Directory('${tmp.path}/sr_studio_$ts');
      await work.create(recursive: true);

      final mp4 = !opt.burn && opt.container == 'mp4';

      // ── كتابة ملفات الترجمة بعد تطبيق التأخير ──
      Future<List<String>> writeSubs({required bool forceSrt}) async {
        final files = <String>[];
        for (var i = 0; i < tracks.length; i++) {
          final t = tracks[i];
          final keepAss = t.isAss &&
              !forceSrt &&
              !mp4 &&
              t.encoding.toUpperCase().replaceAll('-', '') == 'UTF8';
          if (keepAss) {
            final content = await File(t.path).readAsString();
            final p = '${work!.path}/sub$i.${t.ext == 'ssa' ? 'ssa' : 'ass'}';
            await File(p).writeAsString(
                SubtitleMergeService.shiftAssTimes(content, opt.delay),
                flush: true);
            files.add(p);
          } else {
            final p = '${work!.path}/sub$i.srt';
            await File(p).writeAsString(
                SubtitleMergeService.toSrt(t.entries, opt.delay),
                flush: true);
            files.add(p);
          }
        }
        return files;
      }

      // ── تقدّم تقريبي: حجم الملف الناتج مقابل الحجم المتوقع ──
      final expected = (opt.burn
              ? videoBytes * const [1.2, 0.9, 0.6][opt.quality]
              : videoBytes * 1.0)
          .clamp(1.0, double.infinity);
      poll = Timer.periodic(const Duration(milliseconds: 600), (_) {
        final p = currentOut;
        if (p == null) return;
        try {
          final len = File(p).lengthSync();
          onProgress?.call((len / expected).clamp(0.0, 0.97));
        } catch (_) {}
      });

      // مهلة كبيرة: الحرق قد يستغرق وقتاً طويلاً
      const timeout = Duration(hours: 6);
      var attemptNo = 0;
      String? outPath;
      String? outExt;

      Future<bool> attempt(String ext, String args) async {
        if (_cancelled) return false;
        attemptNo++;
        final o = '${work!.path}/out_$attemptNo.$ext';
        currentOut = o;
        final ok = await ClipExportService.run('-y $args "$o"', timeout: timeout);
        if (ok && await ClipExportService.fileOk(o)) {
          outPath = o;
          outExt = ext;
          return true;
        }
        try {
          await File(o).delete();
        } catch (_) {}
        return false;
      }

      var containerChanged = false;

      if (!opt.burn) {
        String metaFor(int i, StudioTrack t) {
          final disp = t.isDefault
              ? (t.forced ? 'default+forced' : 'default')
              : (t.forced ? 'forced' : '0');
          final title = _safe(t.title);
          return ' -metadata:s:s:$i language=${t.lang}'
              '${title.isEmpty ? '' : ' -metadata:s:s:$i title="$title"'}'
              ' -disposition:s:$i $disp';
        }

        Future<bool> soft(String ext, {required bool keepOrig, required bool forceSrt}) async {
          final subs = await writeSubs(forceSrt: forceSrt);
          final inputs = StringBuffer('-i "$videoPath"');
          for (final f in subs) {
            inputs.write(' -i "$f"');
          }
          final maps = StringBuffer('-map 0:v -map 0:a?');
          for (var i = 0; i < subs.length; i++) {
            maps.write(' -map ${i + 1}:0');
          }
          if (keepOrig) maps.write(' -map 0:s?');
          final codecs = StringBuffer();
          final meta = StringBuffer();
          for (var i = 0; i < subs.length; i++) {
            final isAssFile = subs[i].endsWith('.ass') || subs[i].endsWith('.ssa');
            final c = ext == 'mp4' ? 'mov_text' : (isAssFile ? 'copy' : 'srt');
            codecs.write(' -c:s:$i $c');
            meta.write(metaFor(i, tracks[i]));
          }
          return attempt(
              ext,
              '$inputs $maps -map_chapters 0 -map_metadata 0 -c copy$codecs -dn'
              '$meta${ext == 'mp4' ? ' -movflags +faststart' : ''}');
        }

        final ext = mp4 ? 'mp4' : 'mkv';
        var ok = false;
        if (opt.keepOriginalSubs) {
          ok = await soft(ext, keepOrig: true, forceSrt: false);
        }
        if (!ok) ok = await soft(ext, keepOrig: false, forceSrt: false);
        if (!ok && !mp4) ok = await soft('mkv', keepOrig: false, forceSrt: true);
        if (!ok && mp4) {
          ok = await soft('mkv', keepOrig: false, forceSrt: false);
          containerChanged = ok;
        }
        if (!ok) {
          return _cancelled
              ? const StudioResult.fail('cancelled')
              : const StudioResult.fail('ffmpeg');
        }
      } else {
        // الحرق: المسار الافتراضي (أو الأول) فقط
        final burnTrack = tracks.firstWhere((t) => t.isDefault,
            orElse: () => tracks.first);
        final subs = await writeSubs(forceSrt: false);
        final subFile = subs[tracks.indexOf(burnTrack)];
        final fonts = await _prepareFonts(work.path);
        final fd = fonts == null ? '' : ":fontsdir='$fonts'";
        final isAssFile = subFile.endsWith('.ass') || subFile.endsWith('.ssa');
        final style = isAssFile ? '' : ":force_style='${forceStyle(opt.style)}'";
        final vf = '-vf "subtitles=filename=\'$subFile\'$fd$style"';
        final crf = const [18, 23, 28][opt.quality];
        final q = const [2, 3, 5][opt.quality];
        var ok = false;
        if (opt.x264) {
          ok = await attempt(
              'mp4',
              '-i "$videoPath" $vf -map 0:v:0 -map 0:a? -sn -dn'
              ' -c:v libx264 -preset veryfast -crf $crf -c:a copy'
              ' -movflags +faststart -pix_fmt yuv420p');
          if (!ok) {
            ok = await attempt(
                'mp4',
                '-i "$videoPath" $vf -map 0:v:0 -map 0:a? -sn -dn'
                ' -c:v libx264 -preset veryfast -crf $crf -c:a aac -b:a 192k'
                ' -movflags +faststart -pix_fmt yuv420p');
          }
        }
        if (!ok) {
          ok = await attempt(
              'mkv',
              '-i "$videoPath" $vf -map 0:v:0 -map 0:a? -sn -dn'
              ' -c:v mpeg4 -q:v $q -c:a copy');
        }
        if (!ok) {
          return _cancelled
              ? const StudioResult.fail('cancelled')
              : const StudioResult.fail('ffmpeg');
        }
      }

      poll.cancel();
      final out = outPath!;
      final ext = outExt!;
      final size = await File(out).length();
      // تحقق مبدئي: النسخ المباشر لا يُنتج ملفاً أصغر بكثير من الأصل
      if (!opt.burn && videoBytes > 0 && size < videoBytes * 0.5) {
        return const StudioResult.fail('verify');
      }
      onProgress?.call(0.98);

      final AssetEntity? asset = await PhotoManager.editor
          .saveVideo(File(out), title: '$outBase.$ext');
      if (asset == null) return const StudioResult.fail('save');
      String? savedPath;
      try {
        savedPath = (await asset.originFile)?.path;
      } catch (_) {}
      onProgress?.call(1);
      return StudioResult.success(
          savedPath: savedPath,
          outBytes: size,
          ext: ext,
          containerChanged: containerChanged);
    } catch (e) {
      debugPrint('SubtitleStudioService.mergeJob: $e');
      return _cancelled
          ? const StudioResult.fail('cancelled')
          : const StudioResult.fail('ffmpeg');
    } finally {
      poll?.cancel();
      try {
        await work?.delete(recursive: true);
      } catch (_) {}
    }
  }
}
