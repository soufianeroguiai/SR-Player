import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import '../models/subtitle_settings.dart';
import 'clip_export_service.dart';
import 'subtitle_service.dart';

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