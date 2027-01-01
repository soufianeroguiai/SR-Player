import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';
import 'package:ffmpeg_kit_extended_flutter/ffmpeg_kit_extended_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit/src/player/native/player/real.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import '../models/models.dart';
import '../screens/player/player_controls.dart';

// ───────── thumbnail service ─────────

/// مولّد الصور المصغّرة للفيديوهات.
///
/// المسار السريع: استخراج الإطار على أندرويد عبر MediaMetadataRetriever
/// (مرمّز الجهاز، وفك بحجم مصغّر مباشرة) — عادةً أجزاء من الثانية للصورة.
/// الاحتياط: FFmpeg (بحد أقصى مهمتين بالتوازي) إذا فشل المسار الأصلي.
///
/// طابور ذكي:
/// • ما يظهر على الشاشة يُعالَج أولاً (الأحدث طلباً أولاً)، وما يُمرَّر عنه
///   بالتمرير يُلغى إن لم يبدأ بعد.
/// • بعد مسح المكتبة تُولَّد باقي الصور في الخلفية ([warmUp]) إلى القرص فقط.
///
/// ذاكرة: LRU في الرام + ملفات JPEG على القرص (مفتاحها المسار + الحجم + وقت
/// التعديل، فاستبدال الملف يُنتج صورة جديدة).
class ThumbnailService {
  static final ThumbnailService _instance = ThumbnailService._internal();
  factory ThumbnailService() => _instance;
  ThumbnailService._internal();

  // نفس قناة PiP (MainActivity)، كبقية الخدمات.
  static const MethodChannel _channel = MethodChannel('com.splayer.app/pip');

  /// الضلع الأطول بالبكسل (يكفي لبطاقات الشبكة على شاشات 3x).
  static const int _maxSide = 480;
  static const int _maxConcurrent = 4;
  static const int _maxFfmpegSlots = 2;
  static const int _maxMemoryEntries = 250;
  static const int _maxNotifierCacheSize = 400;
  static const int _maxAttempts = 3;

  // ───────────────────────── الذاكرة ─────────────────────────

  /// LRU: الأحدث استعمالاً في آخر القائمة.
  final LinkedHashMap<String, Uint8List> _memory =
      LinkedHashMap<String, Uint8List>();

  Uint8List? _memoryGet(String path) {
    final v = _memory.remove(path);
    if (v != null) _memory[path] = v;
    return v;
  }

  void _memoryPut(String path, Uint8List bytes) {
    _memory.remove(path);
    _memory[path] = bytes;
    while (_memory.length > _maxMemoryEntries) {
      _memory.remove(_memory.keys.first);
    }
  }

  final Map<String, ValueNotifier<Uint8List?>> _notifiers = {};
  final Map<String, ValueNotifier<String?>> _errors = {};
  final Map<String, int> _attempts = {};

  // ───────────────────────── الطابور ─────────────────────────

  final List<_Task> _fg = []; // الظاهر على الشاشة: LIFO
  final Set<String> _queuedFg = {}; // الحذف الكسول: ما ليس هنا ملغى
  final List<_Task> _bg = []; // الخلفية: FIFO
  int _bgIndex = 0;
  final Set<String> _running = {};
  int _active = 0;
  bool _drainScheduled = false;

  // ───────────────────────── الواجهة العامة ─────────────────────────

  /// يطلب الصورة (يُستدعى من initState في الودجت). يعيد notifier يمتلئ بالصورة.
  ValueNotifier<Uint8List?> request(VideoItem video) {
    final path = video.path;
    final n = _notifiers.putIfAbsent(path, () {
      _evictOldNotifiersIfNeeded();
      return ValueNotifier<Uint8List?>(null);
    });
    _errors.putIfAbsent(path, () => ValueNotifier<String?>(null));
    if (n.value != null) return n;

    final cached = _memoryGet(path);
    if (cached != null) {
      n.value = cached;
      return n;
    }
    if ((_attempts[path] ?? 0) >= _maxAttempts) return n;
    if (_running.contains(path) || _queuedFg.contains(path)) return n;

    _queuedFg.add(path);
    _fg.add(_Task(video));
    _scheduleDrain();
    return n;
  }

  /// يُلغي طلب صورة لم يبدأ بعد (الودجت خرج من الشاشة).
  void cancel(VideoItem video) {
    _queuedFg.remove(video.path);
  }

  // توافق مع الشيفرة القديمة.
  ValueNotifier<Uint8List?> getNotifier(VideoItem video) => request(video);
  void prioritize(VideoItem video) => request(video);

  ValueNotifier<String?> getErrorNotifier(VideoItem video) =>
      _errors.putIfAbsent(video.path, () => ValueNotifier<String?>(null));

  /// يملأ كاش القرص لكل الفيديوهات في الخلفية (بأولوية أدنى من الظاهر).
  void warmUp(List<VideoItem> videos) {
    _bg.clear();
    _bgIndex = 0;
    for (final v in videos) {
      _bg.add(_Task(v, background: true));
    }
    _scheduleDrain();
  }

  void _evictOldNotifiersIfNeeded() {
    if (_notifiers.length < _maxNotifierCacheSize) return;
    final removable = _notifiers.keys
        .where((p) =>
            !_notifiers[p]!.hasListeners &&
            !_running.contains(p) &&
            !_queuedFg.contains(p))
        .take(_notifiers.length - _maxNotifierCacheSize + 1)
        .toList();
    for (final path in removable) {
      _notifiers.remove(path)?.dispose();
      _errors.remove(path)?.dispose();
    }
  }

  void _scheduleDrain() {
    if (_drainScheduled) return;
    _drainScheduled = true;
    scheduleMicrotask(() {
      _drainScheduled = false;
      _drain();
    });
  }

  void _drain() {
    while (_active < _maxConcurrent) {
      final task = _nextTask();
      if (task == null) break;
      final path = task.video.path;
      _active++;
      _running.add(path);
      _generate(task).whenComplete(() {
        _running.remove(path);
        _active--;
        _drain();
      });
    }
  }

  _Task? _nextTask() {
    while (_fg.isNotEmpty) {
      final t = _fg.removeLast();
      final path = t.video.path;
      if (!_queuedFg.remove(path)) continue; // أُلغي
      if (_running.contains(path)) continue;
      return t;
    }
    while (_bgIndex < _bg.length) {
      final t = _bg[_bgIndex++];
      final path = t.video.path;
      if (_running.contains(path) ||
          _queuedFg.contains(path) ||
          _memory.containsKey(path)) {
        continue;
      }
      if (_bgIndex > 512) {
        _bg.removeRange(0, _bgIndex);
        _bgIndex = 0;
      }
      return t;
    }
    if (_bgIndex >= _bg.length && _bg.isNotEmpty) {
      _bg.clear();
      _bgIndex = 0;
    }
    return null;
  }

  // ───────────────────────── التوليد ─────────────────────────

  Future<void> _generate(_Task task) async {
    final video = task.video;
    final path = video.path;
    try {
      if (task.background) {
        await _generateBackground(video);
        return;
      }

      final mem = _memoryGet(path);
      if (mem != null) {
        _notifiers[path]?.value = mem;
        return;
      }

      final file = await _cacheFile(video);
      final disk = await _readDisk(file) ?? await _readDisk(await _legacyFile(video));
      if (disk != null) {
        _memoryPut(path, disk);
        _notifiers[path]?.value = disk;
        _errors[path]?.value = null;
        return;
      }

      // 1) المسار الأصلي السريع.
      Uint8List? bytes = await _nativeThumb(video);
      var fromFfmpeg = false;
      // 2) الاحتياط: FFmpeg.
      if (bytes == null) {
        bytes = await _ffmpegThumb(video, file.path);
        fromFfmpeg = bytes != null;
      }

      if (bytes != null && bytes.isNotEmpty) {
        _memoryPut(path, bytes);
        _notifiers[path]?.value = bytes;
        _errors[path]?.value = null;
        if (!fromFfmpeg) {
          // نكتب للقرص دون تأخير ظهور الصورة.
          unawaited(file.writeAsBytes(bytes).then<void>((_) {}).catchError((_) {}));
        }
      } else {
        _attempts[path] = (_attempts[path] ?? 0) + 1;
        _errors[path]?.value ??= 'extract_failed';
      }
    } catch (e) {
      debugPrint('ThumbnailService: $e');
      _attempts[path] = (_attempts[path] ?? 0) + 1;
      _errors[path]?.value = 'exception';
    }
  }

  /// توليد الخلفية: يكتب للقرص فقط (لا ذاكرة ولا إشعارات) ويستعمل المسار
  /// الأصلي الخفيف فقط (بلا FFmpeg) حتى لا يستهلك البطارية.
  Future<void> _generateBackground(VideoItem video) async {
    final file = await _cacheFile(video);
    if (await file.exists() && await file.length() > 0) return;
    if (await (await _legacyFile(video)).exists()) return;
    final bytes = await _nativeThumb(video);
    if (bytes != null && bytes.isNotEmpty) {
      await file.writeAsBytes(bytes);
    }
  }

  Future<Uint8List?> _readDisk(File f) async {
    try {
      if (!await f.exists()) return null;
      final bytes = await f.readAsBytes();
      if (bytes.isNotEmpty) return bytes;
      await f.delete();
    } catch (_) {}
    return null;
  }

  // ───────────────────────── المسار الأصلي (أندرويد) ─────────────────────────

  Future<Uint8List?> _nativeThumb(VideoItem video) async {
    try {
      final timeMs = video.duration.inMilliseconds > 0
          ? (video.duration.inMilliseconds * 0.10).round()
          : 0;
      final res = await _channel
          .invokeMethod<Uint8List>('getVideoThumbnail', {
        'path': video.path,
        'maxSide': _maxSide,
        'timeMs': timeMs,
      }).timeout(const Duration(seconds: 6));
      if (res != null && res.isNotEmpty) return res;
    } on MissingPluginException {
      // منصة بلا تنفيذ أصلي: ننتقل للاحتياط.
    } catch (e) {
      debugPrint('ThumbnailService native: $e');
    }
    return null;
  }

  // ───────────────────────── FFmpeg (احتياط) ─────────────────────────

  int _ffRunning = 0;
  final List<Completer<void>> _ffWaiters = [];

  Future<T> _withFfmpegSlot<T>(Future<T> Function() body) async {
    if (_ffRunning >= _maxFfmpegSlots) {
      final c = Completer<void>();
      _ffWaiters.add(c);
      await c.future;
    }
    _ffRunning++;
    try {
      return await body();
    } finally {
      _ffRunning--;
      if (_ffWaiters.isNotEmpty) _ffWaiters.removeAt(0).complete();
    }
  }

  Future<Uint8List?> _ffmpegThumb(VideoItem video, String savePath) {
    return _withFfmpegSlot(() => _ffmpegThumbInner(video, savePath));
  }

  Future<Uint8List?> _ffmpegThumbInner(VideoItem video, String savePath) async {
    final videoPath = video.path;
    if (!await File(videoPath).exists()) {
      _errors[videoPath]?.value = 'file_not_found';
      return null;
    }

    String inputPath = videoPath;
    Link? symlink;
    if (videoPath.length > 200) {
      try {
        final tmp = await getTemporaryDirectory();
        final linkPath = '${tmp.path}/sv_${_shortHash(videoPath)}.vid';
        symlink = Link(linkPath);
        if (!await symlink.exists()) await symlink.create(videoPath);
        inputPath = linkPath;
      } catch (_) {}
    }

    try {
      final secs = video.duration.inSeconds;
      // محاولات: 10% من المدة، ثم بداية الفيديو (للفيديوهات القصيرة جداً
      // كان البحث يتجاوز النهاية فيفشل بلا إطار).
      final seeks = <int>[
        if (secs > 4) (secs * 0.1).round().clamp(1, 99999) else 0,
        if (secs > 4) 0,
      ];
      for (final s in seeks) {
        final bytes = await _runFfmpeg(inputPath, savePath, s);
        if (bytes != null) return bytes;
      }
      _errors[videoPath]?.value = 'ffmpeg_failed';
      return null;
    } catch (e) {
      debugPrint('ThumbnailService: $e');
      _errors[videoPath]?.value = 'exception';
      return null;
    } finally {
      if (symlink != null) {
        try {
          await symlink.delete();
        } catch (_) {}
      }
    }
  }

  Future<Uint8List?> _runFfmpeg(String input, String out, int seekSec) async {
    final cmd = '-y -ss $seekSec -noaccurate_seek -i "$input"'
        ' -frames:v 1 -vf "scale=$_maxSide:-2" -q:v 6 -an -sn -dn "$out"';
    final completer = Completer<Uint8List?>();
    try {
      await FFmpegKit.executeAsync(
        cmd,
        onComplete: (session) async {
          try {
            final rc = await session.getReturnCode();
            if (ReturnCode.isSuccess(rc)) {
              final f = File(out);
              if (await f.exists()) {
                final bytes = await f.readAsBytes();
                if (bytes.isNotEmpty) {
                  if (!completer.isCompleted) completer.complete(bytes);
                  return;
                }
              }
            }
          } catch (_) {}
          if (!completer.isCompleted) completer.complete(null);
        },
      );
    } catch (_) {
      return null;
    }
    return completer.future
        .timeout(const Duration(seconds: 12), onTimeout: () => null);
  }

  // ───────────────────────── كاش القرص ─────────────────────────

  Future<Directory>? _thumbDirFuture;

  Future<Directory> _thumbDir() => _thumbDirFuture ??= () async {
        final dir = await getApplicationDocumentsDirectory();
        final d = Directory('${dir.path}/thumbnails');
        if (!await d.exists()) await d.create(recursive: true);
        return d;
      }();

  /// المفتاح يضم المسار والحجم ووقت التعديل: ملف مستبدل = صورة جديدة.
  Future<File> _cacheFile(VideoItem v) async {
    final d = await _thumbDir();
    final key =
        '${_hash(v.path, 5381)}${_hash(v.path, 7)}_${v.size}_${v.modified.millisecondsSinceEpoch ~/ 1000}';
    return File('${d.path}/$key.jpg');
  }

  /// اسم الملف في الإصدارات السابقة: نقرؤه إن وُجد لنتجنب إعادة التوليد.
  Future<File> _legacyFile(VideoItem v) async {
    final d = await _thumbDir();
    return File('${d.path}/${_shortHash(v.path)}.jpg');
  }

  String _hash(String s, int seed) {
    var h = seed;
    for (final c in s.codeUnits) {
      h = ((h << 5) + h + c) & 0x7FFFFFFF;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }

  String _shortHash(String input) {
    int h = 5381;
    for (int i = 0; i < input.length; i++) {
      h = ((h << 5) + h + input.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }

  /// الحجم الإجمالي (بالبايت) لملفات الصور المصغّرة على القرص.
  Future<int> getCacheSizeBytes() async {
    try {
      final d = await _thumbDir();
      if (!await d.exists()) return 0;
      var total = 0;
      await for (final e in d.list()) {
        if (e is File) total += await e.length();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  Future<void> clearCache() async {
    _memory.clear();
    _fg.clear();
    _queuedFg.clear();
    _bg.clear();
    _bgIndex = 0;
    _attempts.clear();
    // ما له مستمعون (ظاهر الآن) نُفرغ قيمته فقط؛ والباقي نتخلص منه.
    for (final path in _notifiers.keys.toList()) {
      final n = _notifiers[path]!;
      if (n.hasListeners) {
        n.value = null;
        _errors[path]?.value = null;
      } else {
        _notifiers.remove(path)?.dispose();
        _errors.remove(path)?.dispose();
      }
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final d = Directory('${dir.path}/thumbnails');
      if (await d.exists()) await d.delete(recursive: true);
      _thumbDirFuture = null;
    } catch (_) {}
  }
}

class _Task {
  final VideoItem video;
  final bool background;
  _Task(this.video, {this.background = false});
}

// ───────── video info service ─────────

class VideoInfo {
  final int width;
  final int height;
  final double fps;
  final String codec;
  final String pixelFormat;
  final String primaries;
  final String gamma;
  final String colorMatrix;
  final String light;
  final String chromaLocation;
  final String aspect;
  final bool isHDR;
  final bool isHEVC;
  final bool isAV1;
  final bool isVP9;
  final bool isH264;

  const VideoInfo({
    required this.width,
    required this.height,
    required this.fps,
    required this.codec,
    required this.pixelFormat,
    required this.primaries,
    required this.gamma,
    required this.colorMatrix,
    required this.light,
    required this.chromaLocation,
    required this.aspect,
    required this.isHDR,
    required this.isHEVC,
    required this.isAV1,
    required this.isVP9,
    required this.isH264,
  });

  String get resolutionText {
    if (is4K) return '4K Ultra HD';
    if (is2K) return '2K QHD';
    if (is1080p) return '1080p FHD';
    if (is720p) return '720p HD';
    return '${height}p';
  }

  bool get is480p => height <= 480;
  bool get is720p => height > 480 && height <= 720;
  bool get is1080p => height > 720 && height <= 1080;
  bool get is2K => height > 1080 && height <= 1440;
  bool get is4K => height > 1440;
}

class VideoInfoService {
  static Future<VideoInfo> read(Player player) async {
    final native = player.platform as NativePlayer;

    Future<String> safeGet(String property) async {
      try {
        final res = await native.getProperty(property);
        return res?.trim() ?? '';
      } catch (_) {
        return '';
      }
    }

    final results = await Future.wait([
      safeGet('video-codec'),
      safeGet('video-params/gamma'),
      safeGet('video-params/primaries'),
      safeGet('video-params/w'),
      safeGet('video-params/h'),
      safeGet('container-fps'),
      safeGet('video-params/pixelformat'),
      safeGet('video-params/colormatrix'),
      safeGet('video-params/light'),
      safeGet('video-params/chroma-location'),
      safeGet('video-params/aspect'),
    ]);

    final codec = results[0].toLowerCase();
    final gamma = results[1].toLowerCase();
    final primaries = results[2].toLowerCase();
    final width = int.tryParse(results[3]) ?? 0;
    final height = int.tryParse(results[4]) ?? 0;
    final fps = double.tryParse(results[5]) ?? 0;
    final pixelFormat = results[6].toLowerCase();
    final colorMatrix = results[7];
    final light = results[8];
    final chroma = results[9];
    final aspect = results[10];

    final is10bit = pixelFormat.contains('p10') || pixelFormat.contains('10bit');
    final hdr = primaries.contains('bt.2020') ||
        gamma.contains('pq') ||
        gamma.contains('hlg') ||
        (is10bit && (light.toLowerCase().contains('hdr') || gamma.contains('bt.2100')));

    return VideoInfo(
      width: width,
      height: height,
      fps: fps,
      codec: codec,
      pixelFormat: pixelFormat,
      primaries: primaries,
      gamma: gamma,
      colorMatrix: colorMatrix,
      light: light,
      chromaLocation: chroma,
      aspect: aspect,
      isHDR: hdr,
      isHEVC: codec.contains('hevc') || codec.contains('h265'),
      isAV1: codec.contains('av1'),
      isVP9: codec.contains('vp9'),
      isH264: codec.contains('h264') || codec.contains('avc'),
    );
  }
}

// ───────── clip export service ─────────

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

// ───────── video layout calculator ─────────

class VideoLayoutCalculator {
  static Rect calculate({
    required Size videoSize,
    required Size screenSize,
    required VideoFitMode fitMode,
  }) {
    if (videoSize.isEmpty || screenSize.isEmpty) {
      return Rect.fromLTWH(0, 0, screenSize.width, screenSize.height);
    }

    switch (fitMode) {
      case VideoFitMode.stretch:
      case VideoFitMode.fill:
        return Rect.fromLTWH(0, 0, screenSize.width, screenSize.height);
      case VideoFitMode.cover:
        return _calculateCover(videoSize, screenSize);
      case VideoFitMode.contain:
      default:
        return _calculateContain(videoSize, screenSize);
    }
  }

  static Rect _calculateContain(Size video, Size screen) {
    final double videoAspect = video.width / video.height;
    final double screenAspect = screen.width / screen.height;
    double width, height;
    if (videoAspect > screenAspect) {
      width = screen.width;
      height = width / videoAspect;
    } else {
      height = screen.height;
      width = height * videoAspect;
    }
    final left = (screen.width - width) / 2;
    final top = (screen.height - height) / 2;
    return Rect.fromLTWH(left, top, width, height);
  }

  static Rect _calculateCover(Size video, Size screen) {
    final double videoAspect = video.width / video.height;
    final double screenAspect = screen.width / screen.height;
    double width, height;
    if (videoAspect > screenAspect) {
      height = screen.height;
      width = height * videoAspect;
    } else {
      width = screen.width;
      height = width / videoAspect;
    }
    final left = (screen.width - width) / 2;
    final top = (screen.height - height) / 2;
    return Rect.fromLTWH(left, top, width, height);
  }
}

// ───────── audio tools ─────────

/// جسر Dart ↔ أندرويد لحفظ الصوتيات في مكتبة الجهاز وتعيين النغمات.
class AudioTools {
  static const MethodChannel _ch = MethodChannel('com.splayer.app/pip');

  static Future<bool> canWriteSettings() async {
    try {
      return (await _ch.invokeMethod<bool>('canWriteSettings')) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// يفتح شاشة منح إذن "تعديل إعدادات النظام" للتطبيق.
  static Future<void> requestWriteSettings() async {
    try {
      await _ch.invokeMethod('requestWriteSettings');
    } catch (_) {}
  }

  /// ينسخ [path] إلى مكتبة الجهاز. [kind]: music | ringtone | notification | alarm.
  /// [folder]: Music/SR Player أو Ringtones أو Notifications أو Alarms.
  /// يعيد content:// uri أو null عند الفشل.
  static Future<String?> saveToStore({
    required String path,
    required String displayName,
    required String mime,
    required String folder,
    required String kind,
  }) async {
    try {
      return await _ch.invokeMethod<String>('saveAudioToStore', {
        'path': path,
        'displayName': displayName,
        'mime': mime,
        'folder': folder,
        'kind': kind,
      });
    } catch (_) {
      return null;
    }
  }

  static Future<bool> setDefaultRingtone(String uri, String kind) async {
    try {
      return (await _ch.invokeMethod<bool>(
              'setDefaultRingtone', {'uri': uri, 'kind': kind})) ??
          false;
    } catch (_) {
      return false;
    }
  }
}

// ───────── nav drag relay ─────────

/// يسلّم سحب الإصبع من شريط التنقل في الإعدادات إلى شريط الرئيسية
/// بعد إغلاق الإعدادات، فيستمر التبديل الحي بين التبويبات دون رفع الإصبع.
///
/// الإعدادات تستدعي [begin] لحظة عبور الإصبع إلى تبويب آخر، ثم تُغلق نفسها.
/// الرئيسية تضبط [onMove] و[onEnd] في initState.
class NavDragRelay {
  NavDragRelay._();

  static void Function(Offset global)? onMove;
  static VoidCallback? onEnd;

  /// صحيح من لحظة التسليم حتى رفع الإصبع.
  static bool active = false;

  static void begin(int pointer, Offset globalPosition) {
    if (onMove == null) return; // لا أحد يستقبل: يعود السلوك العادي.
    final router = GestureBinding.instance.pointerRouter;
    active = true;
    late PointerRoute route;
    route = (PointerEvent e) {
      if (e is PointerMoveEvent) {
        onMove?.call(e.position);
      } else if (e is PointerUpEvent || e is PointerCancelEvent) {
        router.removeRoute(pointer, route);
        active = false;
        onEnd?.call();
      }
    };
    router.addRoute(pointer, route);
    onMove!(globalPosition);
  }
}
