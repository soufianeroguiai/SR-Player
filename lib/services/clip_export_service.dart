import 'dart:async';
import 'dart:io';
import 'package:ffmpeg_kit_extended_flutter/ffmpeg_kit_extended_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

class ClipExportService {
  static String _sec(Duration d) =>
      (d.inMilliseconds / 1000).toStringAsFixed(3);

  static Future<bool> _run(String cmd,
      {Duration timeout = const Duration(minutes: 10)}) async {
    final done = Completer<bool>();
    try {
      final started = await FFmpegKit.executeAsync(cmd, onComplete: (session) async {
        _active.remove(session);
        try {
          final rc = await session.getReturnCode();
          if (!done.isCompleted) done.complete(ReturnCode.isSuccess(rc));
        } catch (_) {
          if (!done.isCompleted) done.complete(false);
        }
      });
      if (!done.isCompleted) _active.add(started);
    } catch (_) {
      return false;
    }
    return done.future
        .timeout(timeout, onTimeout: () => false);
  }

  /// الجلسات النشطة التي بدأتها هذه الخدمة (لإلغائها لاحقاً).
  static final Set<FFmpegSession> _active = {};

  static Future<bool> run(String cmd,
          {Duration timeout = const Duration(minutes: 10)}) =>
      _run(cmd, timeout: timeout);

  /// يلغي كل جلسات FFmpeg النشطة. تُستخدم من شاشة الدمج الدفعي.
  /// ملاحظة: هذا يلغي أي عملية FFmpeg أخرى نشطة (thumbnail / music meta).
  static Future<void> cancelAll() async {
    try {
      for (final s in _active.toList()) {
        s.cancel();
      }
      _active.clear();
    } catch (e) {
      debugPrint('ClipExportService.cancelAll: $e');
    }
  }

  static Future<bool> fileOk(String path) => _fileOk(path);

  static Future<bool> _fileOk(String path) async {
    final f = File(path);
    return await f.exists() && await f.length() > 0;
  }

  static String safeBase(String name) => name
      .replaceAll(RegExp(r'\.[^.]+$'), '')
      .replaceAll(RegExp(r'[^\w\-\u0600-\u06FF ]'), '_');

  static const _audioCopyExt = {'mp3', 'm4a', 'aac', 'ogg', 'opus', 'wav', 'flac'};

  static String audioMime(String ext) {
    switch (ext) {
      case 'mp3':
        return 'audio/mpeg';
      case 'aac':
        return 'audio/aac';
      case 'ogg':
        return 'audio/ogg';
      case 'opus':
        return 'audio/ogg';
      case 'wav':
        return 'audio/x-wav';
      case 'flac':
        return 'audio/flac';
      default:
        return 'audio/mp4';
    }
  }

  static Future<({String path, String ext})?> cutAudio({
    required String input,
    required Duration start,
    required Duration length,
    int kbps = 192,
    bool preferCopy = false,
  }) async {
    try {
      final dir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final srcExt = (!input.contains('?') && input.contains('.'))
          ? input.split('.').last.toLowerCase()
          : '';
      final ss = _sec(start);
      final t = _sec(length);

      if (preferCopy && _audioCopyExt.contains(srcExt)) {
        final out = '${dir.path}/sr_audio_$ts.$srcExt';
        if (await _run('-y -ss $ss -i "$input" -t $t -vn -map 0:a:0 -c:a copy "$out"') &&
            await _fileOk(out)) {
          return (path: out, ext: srcExt);
        }
        try {
          await File(out).delete();
        } catch (_) {}
      }

      final out = '${dir.path}/sr_audio_${ts}_aac.m4a';
      if (await _run('-y -ss $ss -i "$input" -t $t -vn -map 0:a:0 -c:a aac -b:a ${kbps}k "$out"') &&
          await _fileOk(out)) {
        return (path: out, ext: 'm4a');
      }
      try {
        await File(out).delete();
      } catch (_) {}
      return null;
    } catch (e) {
      debugPrint('فشل قص الصوت: $e');
      return null;
    }
  }

  static Future<bool> export({
    required String input,
    required String name,
    required Duration start,
    required Duration length,
    required bool gif,
    int gifFps = 12,
    int gifWidth = 480,
    bool accurate = false,
  }) async {
    final tmpFiles = <String>[];
    try {
      final dir = await getTemporaryDirectory();
      final ts = DateTime.now().millisecondsSinceEpoch;
      final rawExt = (!input.contains('?') && input.contains('.'))
          ? input.split('.').last.toLowerCase()
          : '';
      const copyable = {'mp4', 'mkv', 'mov', 'webm', 'm4v', 'ts'};
      final vExt = copyable.contains(rawExt) ? rawExt : 'mkv';

      final ss = _sec(start);
      final t = _sec(length);
      String? outPath;

      Future<bool> attempt(String ext, String args) async {
        final out = '${dir.path}/sr_clip_${ts}_${tmpFiles.length}.$ext';
        tmpFiles.add(out);
        final ok = await _run('-y -ss $ss -i "$input" -t $t $args "$out"');
        if (ok && await _fileOk(out)) {
          outPath = out;
          return true;
        }
        return false;
      }

      var success = false;
      if (gif) {
        success = await attempt(
            'gif',
            '-vf "fps=$gifFps,scale=$gifWidth:-1:flags=lanczos,split[s0][s1];'
                '[s0]palettegen=max_colors=128[p];[s1][p]paletteuse=dither=bayer"'
                ' -loop 0');
      } else {
        const maps = '-map 0:v:0 -map 0:a? -sn -dn';
        if (!accurate) {
          success = await attempt('$vExt',
              '$maps -c copy -avoid_negative_ts make_zero');
        }
        if (!success) {
          success = await attempt('mp4',
              '$maps -c:v libx264 -preset veryfast -crf 23 -c:a aac -b:a 128k');
        }
        if (!success) {
          success = await attempt(
              'mp4', '$maps -c:v mpeg4 -q:v 3 -c:a aac -b:a 128k');
        }
      }
      if (!success || outPath == null) return false;

      final base = safeBase(name);
      final title = 'SR_${base}_clip_${ts % 100000}';
      final ext = outPath!.split('.').last;
      final AssetEntity? asset = gif
          ? await PhotoManager.editor
              .saveImageWithPath(outPath!, title: '$title.gif')
          : await PhotoManager.editor
              .saveVideo(File(outPath!), title: '$title.$ext');
      return asset != null;
    } catch (e) {
      debugPrint('فشل تصدير المقطع: $e');
      return false;
    } finally {
      for (final f in tmpFiles) {
        try {
          await File(f).delete();
        } catch (_) {}
      }
    }
  }
}