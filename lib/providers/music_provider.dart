import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/audio_item.dart';
import '../services/background_playback_service.dart';

enum MusicRepeat { off, all, one }

enum MusicSort { title, date, duration }

/// مكتبة الموسيقى + مشغّل الصوت. له Player مستقل تماماً عن مشغّل الفيديو
/// (PlayerProvider)، وكل واحد منهما يوقف الآخر عند بدء التشغيل.
class MusicProvider extends ChangeNotifier {
  /// مرجع عام يستخدمه PlayerProvider لإيقاف الموسيقى عند فتح فيديو.
  static MusicProvider? instance;

  MusicProvider() {
    instance = this;
  }

  /// تُضبط من HomeScreen: إيقاف الفيديو عند بدء الموسيقى.
  VoidCallback? pauseVideo;

  /// تُضبط من HomeScreen: هل الفيديو يعمل الآن؟ تمنع المشغّلين من إيقاف الخدمة
  /// الأمامية المشتركة بينهما أثناء تبديل أحدهما بالآخر.
  bool Function()? isVideoPlaying;

  // ───────────────────────── المكتبة ─────────────────────────

  List<AudioItem> _songs = const [];
  List<AudioItem> _view = const [];
  bool _loading = false;
  bool _loaded = false;
  bool _permissionDenied = false;
  bool _prefsLoaded = false;
  String? _error;
  final Set<String> _favorites = {};
  MusicSort _sort = MusicSort.title;

  List<AudioItem> get songs => _view;
  bool get loading => _loading;
  bool get loaded => _loaded;
  bool get permissionDenied => _permissionDenied;
  String? get error => _error;
  MusicSort get sort => _sort;

  /// يُستدعى عند فتح تبويب الموسيقى (تحميل كسول: لا يُطلب إذن الصوت إلا حينها).
  Future<void> init() async {
    if (_prefsLoaded) {
      if (!_loaded && !_loading) await scan();
      return;
    }
    _prefsLoaded = true;
    final p = await SharedPreferences.getInstance();
    _favorites
      ..clear()
      ..addAll(p.getStringList('music_favorites') ?? const []);
    _sort = MusicSort.values[
        (p.getInt('music_sort') ?? 0).clamp(0, MusicSort.values.length - 1)];
    shuffle = p.getBool('music_shuffle') ?? false;
    repeat = MusicRepeat.values[
        (p.getInt('music_repeat') ?? 0).clamp(0, MusicRepeat.values.length - 1)];

    final cached = p.getString('music_cache');
    if (cached != null) {
      try {
        _songs = (jsonDecode(cached) as List)
            .map((e) => AudioItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
        _loaded = true;
        _resort();
      } catch (_) {}
    }
    notifyListeners();
    await scan();
  }

  Future<void> scan() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    _permissionDenied = false;
    notifyListeners();
    try {
      final ps = await PhotoManager.requestPermissionExtend(
        requestOption: const PermissionRequestOption(
          androidPermission:
              AndroidPermission(type: RequestType.audio, mediaLocation: false),
        ),
      );
      if (!ps.isAuth && !ps.hasAccess) {
        _permissionDenied = true;
        _loading = false;
        notifyListeners();
        return;
      }

      final albums =
          await PhotoManager.getAssetPathList(type: RequestType.audio);
      // ألبوم "Recent" يضم كل شيء: نعالجه أخيراً حتى تُنسب الأغاني لمجلداتها.
      albums.sort((a, b) =>
          (a.name == 'Recent' ? 1 : 0) - (b.name == 'Recent' ? 1 : 0));

      final byPath = <String, AudioItem>{};
      const batch = 16;
      for (final album in albums) {
        final count = await album.assetCountAsync;
        if (count == 0) continue;
        final assets = await album.getAssetListRange(start: 0, end: count);
        for (var i = 0; i < assets.length; i += batch) {
          final items = await Future.wait(
            assets.skip(i).take(batch).map((a) => _buildItem(a, album.name)),
          );
          for (final it in items) {
            if (it != null) byPath.putIfAbsent(it.path, () => it);
          }
        }
      }
      _songs = byPath.values.toList();
      _loaded = true;
      _resort();
      await _saveCache();
    } catch (e) {
      _error = '$e';
    }
    _loading = false;
    notifyListeners();
  }

  Future<AudioItem?> _buildItem(AssetEntity a, String album) async {
    try {
      final file = await a.originFile;
      if (file == null) return null;
      final raw = a.title ?? file.uri.pathSegments.last;
      final dot = raw.lastIndexOf('.');
      final title = dot > 0 ? raw.substring(0, dot) : raw;
      final parent =
          file.parent.path.split('/').where((e) => e.isNotEmpty).lastOrNull;
      return AudioItem(
        path: file.path,
        title: title,
        folder: album == 'Recent' ? (parent ?? '') : album,
        duration: Duration(seconds: a.duration),
        modified: a.modifiedDateTime,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveCache() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
          'music_cache', jsonEncode(_songs.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  void _resort() {
    final l = List<AudioItem>.from(_songs);
    switch (_sort) {
      case MusicSort.title:
        l.sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
        break;
      case MusicSort.date:
        l.sort((a, b) => b.modified.compareTo(a.modified));
        break;
      case MusicSort.duration:
        l.sort((a, b) => b.duration.compareTo(a.duration));
        break;
    }
    _view = l;
  }

  Future<void> setSort(MusicSort s) async {
    _sort = s;
    _resort();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt('music_sort', s.index);
  }

  bool isFavorite(String path) => _favorites.contains(path);

  Future<void> toggleFavorite(String path) async {
    if (!_favorites.remove(path)) _favorites.add(path);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setStringList('music_favorites', _favorites.toList());
  }

  // ───────────────────────── التشغيل ─────────────────────────

  Player? _player;
  final List<StreamSubscription> _subs = [];
  List<AudioItem> _queue = [];
  List<AudioItem> _originalQueue = [];
  int _index = -1;
  bool _playing = false;
  bool _advancing = false;
  int _errorStreak = 0;

  bool shuffle = false;
  MusicRepeat repeat = MusicRepeat.off;

  /// موضع ومدة الأغنية الحالية (منفصلان حتى لا تُعاد بناء الواجهة كلها).
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> duration = ValueNotifier(Duration.zero);

  AudioItem? get current =>
      (_index >= 0 && _index < _queue.length) ? _queue[_index] : null;
  bool get isPlaying => _playing;
  List<AudioItem> get queue => List.unmodifiable(_queue);
  int get currentIndex => _index;

  Player _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final p = Player();
    _player = p;
    _subs.addAll([
      p.stream.playing.listen((v) {
        _playing = v;
        final song = current;
        if (v && song != null) {
          BackgroundPlaybackService.update(song.title);
        } else if (!v && !(isVideoPlaying?.call() ?? false)) {
          BackgroundPlaybackService.stop();
        }
        notifyListeners();
      }),
      p.stream.position.listen((v) => position.value = v),
      p.stream.duration.listen((v) {
        if (v > Duration.zero) duration.value = v;
      }),
      p.stream.completed.listen((done) {
        if (done) _onCompleted();
      }),
      p.stream.error.listen(_onError),
    ]);
    return p;
  }

  List<AudioItem> _shuffledWithFirst(List<AudioItem> list, AudioItem first) {
    final rest = list.where((e) => e != first).toList()..shuffle();
    return [first, ...rest];
  }

  /// يبدأ تشغيل [list] من [startIndex]. إن كان [shuffled] مفعّلاً يُفعَّل
  /// التشغيل العشوائي أيضاً.
  Future<void> playQueue(List<AudioItem> list, int startIndex,
      {bool shuffled = false}) async {
    if (list.isEmpty) return;
    pauseVideo?.call();
    _originalQueue = List.of(list);
    final start = list[startIndex.clamp(0, list.length - 1)];
    if (shuffled) shuffle = true;
    if (shuffle) {
      _queue = _shuffledWithFirst(list, start);
      _index = 0;
    } else {
      _queue = List.of(list);
      _index = _queue.indexOf(start);
    }
    _errorStreak = 0;
    await _openCurrent();
    _persistModes();
  }

  Future<void> playAll(List<AudioItem> list, {bool shuffled = false}) async {
    if (list.isEmpty) return;
    final start = shuffled ? Random().nextInt(list.length) : 0;
    await playQueue(list, start, shuffled: shuffled);
  }

  Future<void> _openCurrent() async {
    final song = current;
    if (song == null) return;
    final p = _ensurePlayer();
    position.value = Duration.zero;
    duration.value = song.duration;
    notifyListeners();
    try {
      await p.setPlaylistMode(
          repeat == MusicRepeat.one ? PlaylistMode.single : PlaylistMode.none);
      await p.open(Media(song.path), play: true);
    } catch (e) {
      _onError('$e');
    }
  }

  Future<void> togglePlay() async {
    final p = _player;
    if (p == null || current == null) return;
    if (_playing) {
      await p.pause();
      return;
    }
    pauseVideo?.call();
    final end = duration.value;
    if (end > Duration.zero &&
        position.value >= end - const Duration(milliseconds: 500)) {
      await p.seek(Duration.zero);
    }
    await p.play();
  }

  Future<void> pause() async {
    await _player?.pause();
  }

  Future<void> seek(Duration d) async {
    await _player?.seek(d);
  }

  Future<void> next() async {
    if (_queue.isEmpty) return;
    if (_index < _queue.length - 1) {
      _index++;
      await _openCurrent();
    } else if (repeat == MusicRepeat.all) {
      _index = 0;
      await _openCurrent();
    }
  }

  Future<void> previous() async {
    if (_queue.isEmpty) return;
    if (position.value > const Duration(seconds: 3) || _index == 0) {
      await seek(Duration.zero);
    } else {
      _index--;
      await _openCurrent();
    }
  }

  void _onCompleted() {
    if (repeat == MusicRepeat.one || _advancing) return;
    _advancing = true;
    () async {
      try {
        if (_index < _queue.length - 1) {
          _index++;
          await _openCurrent();
        } else if (repeat == MusicRepeat.all && _queue.isNotEmpty) {
          _index = 0;
          await _openCurrent();
        } else {
          // انتهت القائمة
          await _player?.pause();
          position.value = duration.value;
          notifyListeners();
        }
      } finally {
        _advancing = false;
      }
    }();
  }

  void _onError(String message) {
    debugPrint('خطأ فتشغيل الموسيقى: $message');
    // خطأ حقيقي = فشل فتح الملف (الموضع قرب الصفر)؛ نتجاهل غير ذلك.
    if (position.value > const Duration(seconds: 1)) return;
    _errorStreak++;
    if (_errorStreak <= 3 && _index < _queue.length - 1) {
      _index++;
      _openCurrent();
    } else {
      _errorStreak = 0;
      _player?.pause();
    }
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    final cur = current;
    if (_queue.isNotEmpty && cur != null) {
      if (shuffle) {
        _queue = _shuffledWithFirst(_queue, cur);
        _index = 0;
      } else {
        _queue = List.of(_originalQueue.isEmpty ? _queue : _originalQueue);
        final i = _queue.indexOf(cur);
        _index = i < 0 ? 0 : i;
      }
    }
    _persistModes();
    notifyListeners();
  }

  void cycleRepeat() {
    repeat = MusicRepeat.values[(repeat.index + 1) % MusicRepeat.values.length];
    _player?.setPlaylistMode(
        repeat == MusicRepeat.one ? PlaylistMode.single : PlaylistMode.none);
    _persistModes();
    notifyListeners();
  }

  Future<void> _persistModes() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('music_shuffle', shuffle);
    await p.setInt('music_repeat', repeat.index);
  }

  // ───────────────────────── قائمة الانتظار ─────────────────────────

  Future<void> enqueue(AudioItem song) async {
    if (_queue.isEmpty) {
      await playQueue([song], 0);
      return;
    }
    _queue.add(song);
    _originalQueue.add(song);
    notifyListeners();
  }

  Future<void> playNextItem(AudioItem song) async {
    if (_queue.isEmpty) {
      await playQueue([song], 0);
      return;
    }
    _queue.insert(_index + 1, song);
    _originalQueue.add(song);
    notifyListeners();
  }

  Future<void> jumpTo(int i) async {
    if (i < 0 || i >= _queue.length) return;
    _index = i;
    await _openCurrent();
  }

  void removeFromQueue(int i) {
    if (i < 0 || i >= _queue.length || i == _index) return;
    final removed = _queue.removeAt(i);
    _originalQueue.remove(removed);
    if (i < _index) _index--;
    notifyListeners();
  }

  Future<void> stopAll() async {
    await _player?.stop();
    _queue = [];
    _originalQueue = [];
    _index = -1;
    _playing = false;
    position.value = Duration.zero;
    duration.value = Duration.zero;
    BackgroundPlaybackService.stop();
    notifyListeners();
  }

  // ───────────────────────── مؤقت النوم ─────────────────────────

  Timer? _sleepTimer;
  DateTime? _sleepEnd;

  bool get hasSleepTimer => _sleepEnd != null;

  Duration? get sleepRemaining {
    final end = _sleepEnd;
    if (end == null) return null;
    final d = end.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  void setSleepTimer(Duration? d) {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepEnd = null;
    if (d != null) {
      _sleepEnd = DateTime.now().add(d);
      _sleepTimer = Timer(d, () {
        _sleepEnd = null;
        _sleepTimer = null;
        pause();
        notifyListeners();
      });
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _sleepTimer?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _player?.dispose();
    position.dispose();
    duration.dispose();
    if (identical(instance, this)) instance = null;
    super.dispose();
  }
}
