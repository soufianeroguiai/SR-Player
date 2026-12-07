import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ffmpeg_kit_extended_flutter/ffmpeg_kit_extended_flutter.dart';
import 'package:path_provider/path_provider.dart';
import '../models/video_item.dart';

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
