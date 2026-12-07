import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart'
    show WidgetsBinding, WidgetsBindingObserver, AppLifecycleState;
import 'package:media_kit/media_kit.dart';
import 'package:media_kit/src/player/native/player/real.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/audio_item.dart';
import '../services/background_playback_service.dart';
import '../services/music_meta_service.dart';
import '../services/pip_service.dart';

enum MusicRepeat { off, all, one }

enum MusicSort { title, date, duration }

/// تقدّم المسح (meta=false) أو قراءة الوسوم (meta=true).
typedef MusicProgress = ({int done, int total, bool meta});

// دوال أعلى المستوى لتنفيذها في Isolate منفصل (compute).
List<Map<String, dynamic>> _decodeSongs(String s) => (jsonDecode(s) as List)
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();
String _encodeSongs(List<Map<String, dynamic>> l) => jsonEncode(l);

/// مكتبة الموسيقى + مشغّل الصوت. له Player مستقل تماماً عن مشغّل الفيديو
/// (PlayerProvider)، وكل واحد منهما يوقف الآخر عند بدء التشغيل.
///
/// يتضمن: تركيز الصوت (مكالمات/فصل السماعة)، MediaSession للإشعار وشاشة
/// القفل، استعادة آخر جلسة، قوائم تشغيل، فنانون/ألبومات (وسوم ffmpeg)،
/// معادل وسرعة، ومؤقت نوم (بما فيه "حتى نهاية الأغنية").
class MusicProvider extends ChangeNotifier with WidgetsBindingObserver {
  /// مرجع عام يستخدمه PlayerProvider لإيقاف الموسيقى عند فتح فيديو.
  static MusicProvider? instance;

  MusicProvider() {
    instance = this;
    PipService.onMediaAction = _onMediaAction;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_ensureLocalLoaded());
  }

  /// تُضبط من HomeScreen: إيقاف الفيديو عند بدء الموسيقى.
  VoidCallback? pauseVideo;

  /// تُضبط من HomeScreen: هل الفيديو يعمل الآن؟ تمنع المشغّلين من إيقاف الخدمة
  /// الأمامية المشتركة بينهما أثناء تبديل أحدهما بالآخر.
  bool Function()? isVideoPlaying;

  // ───────────────────────── التخزين المحلي ─────────────────────────

  String? _supportDir;

  Future<File> _file(String name) async {
    _supportDir ??= (await getApplicationSupportDirectory()).path;
    return File('$_supportDir/$name');
  }

  Future<void>? _localLoad;
  Future<void> _ensureLocalLoaded() => _localLoad ??= _loadLocal();

  Future<void> _loadLocal() async {
    try {
      await MusicMetaService.init();
      final p = await SharedPreferences.getInstance();
      _favorites
        ..clear()
        ..addAll(p.getStringList('music_favorites') ?? const []);
      _sort = MusicSort.values[
          (p.getInt('music_sort') ?? 0).clamp(0, MusicSort.values.length - 1)];
      shuffle = p.getBool('music_shuffle') ?? false;
      repeat = MusicRepeat.values[(p.getInt('music_repeat') ?? 0)
          .clamp(0, MusicRepeat.values.length - 1)];
      speed = p.getDouble('music_speed') ?? 1.0;
      eqPreset = p.getString('music_eq_preset') ?? 'off';
      final bands = p.getStringList('music_eq_bands');
      if (bands != null && bands.length == eqBands.length) {
        eqBands = bands.map((e) => double.tryParse(e) ?? 0.0).toList();
      }
      _loadPlaylists(p);
      await _loadLibraryCache(p);
      notifyListeners();
      await _restoreSession();
    } catch (e) {
      debugPrint('MusicProvider._loadLocal: $e');
    }
  }

  Future<void> _loadLibraryCache(SharedPreferences p) async {
    try {
      final f = await _file('music_library.json');
      String? raw;
      if (await f.exists()) {
        raw = await f.readAsString();
      } else {
        // ترحيل الكاش القديم من SharedPreferences إلى ملف.
        raw = p.getString('music_cache');
        if (raw != null) await f.writeAsString(raw);
      }
      if (p.containsKey('music_cache') && await f.exists()) {
        await p.remove('music_cache');
      }
      if (raw == null) return;
      final maps = await compute(_decodeSongs, raw);
      _songs = maps.map(AudioItem.fromJson).toList();
      _loaded = true;
      _libChanged();
    } catch (e) {
      debugPrint('MusicProvider cache: $e');
    }
  }

  Future<void> _saveChain = Future.value();

  Future<void> _saveLibrary() {
    _saveChain = _saveChain.then((_) async {
      try {
        final f = await _file('music_library.json');
        final s = await compute(
            _encodeSongs, _songs.map((e) => e.toJson()).toList());
        await f.writeAsString(s);
      } catch (e) {
        debugPrint('MusicProvider save cache: $e');
      }
    });
    return _saveChain;
  }

  // ───────────────────────── المكتبة ─────────────────────────

  List<AudioItem> _songs = [];
  List<AudioItem> _view = const [];
  final Map<String, int> _songIndex = {};
  final Map<String, AudioItem> _byPath = {};
  int _libVersion = 0;
  bool _loading = false;
  bool _loaded = false;
  bool _scanned = false;
  bool _permissionDenied = false;
  String? _error;
  final Set<String> _favorites = {};
  MusicSort _sort = MusicSort.title;

  /// تقدّم المسح / قراءة الوسوم (null = لا عملية جارية).
  final ValueNotifier<MusicProgress?> progress = ValueNotifier(null);

  List<AudioItem> get songs => _view;
  bool get loading => _loading;
  bool get loaded => _loaded;
  bool get permissionDenied => _permissionDenied;
  String? get error => _error;
  MusicSort get sort => _sort;

  void _libChanged() {
    _libVersion++;
    _songIndex.clear();
    _byPath.clear();
    for (var i = 0; i < _songs.length; i++) {
      _songIndex[_songs[i].path] = i;
      _byPath[_songs[i].path] = _songs[i];
    }
    _resort();
  }

  // تجميع الفنانين/الألبومات/المجلدات (يُحسب مرة لكل تغيير في المكتبة).
  int _groupsVersion = -1;
  Map<String, List<AudioItem>> _artists = {};
  Map<String, List<AudioItem>> _albums = {};
  Map<String, List<AudioItem>> _folders = {};

  void _ensureGroups() {
    if (_groupsVersion == _libVersion) return;
    _groupsVersion = _libVersion;
    _artists = {};
    _albums = {};
    _folders = {};
    for (final s in _view) {
      _artists.putIfAbsent(s.artist.trim(), () => []).add(s);
      _albums.putIfAbsent(s.album.trim(), () => []).add(s);
      _folders.putIfAbsent(s.folder, () => []).add(s);
    }
  }

  /// المفتاح الفارغ = غير معروف.
  Map<String, List<AudioItem>> get artistGroups {
    _ensureGroups();
    return _artists;
  }

  Map<String, List<AudioItem>> get albumGroups {
    _ensureGroups();
    return _albums;
  }

  Map<String, List<AudioItem>> get folderGroups {
    _ensureGroups();
    return _folders;
  }

  /// يُستدعى عند فتح تبويب الموسيقى (تحميل كسول: لا يُطلب إذن الصوت إلا حينها).
  Future<void> init() async {
    await _ensureLocalLoaded();
    if (_scanned) {
      if (!_loaded && !_loading) await scan();
      return;
    }
    _scanned = true;
    await scan();
  }

  Future<void> scan() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    _permissionDenied = false;
    _enrichToken++; // يوقف أي قراءة وسوم جارية
    progress.value = (done: 0, total: 0, meta: false);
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
        progress.value = null;
        notifyListeners();
        return;
      }

      final albums =
          await PhotoManager.getAssetPathList(type: RequestType.audio);
      // ألبوم "Recent" يضم كل شيء: نعالجه أخيراً حتى تُنسب الأغاني لمجلداتها.
      albums.sort((a, b) =>
          (a.name == 'Recent' ? 1 : 0) - (b.name == 'Recent' ? 1 : 0));

      final counts = <int>[];
      var total = 0;
      for (final a in albums) {
        final c = await a.assetCountAsync;
        counts.add(c);
        if (c > total) total = c;
      }

      // إعادة استعمال الأغاني التي لم تتغيّر (نفس المعرّف ووقت التعديل)
      // بدل إعادة تحليلها — تسرّع إعادة المسح كثيراً.
      final cachedById = <String, AudioItem>{
        for (final s in _songs)
          if (s.id != null) s.id!: s,
      };
      final seen = <String>{};
      final byPath = <String, AudioItem>{};
      const batch = 24;
      var done = 0;

      for (var ai = 0; ai < albums.length; ai++) {
        final album = albums[ai];
        final count = counts[ai];
        if (count == 0) continue;
        final assets = await album.getAssetListRange(start: 0, end: count);
        // "Recent" يكرّر كل الأغاني: نتخطّى ما عولج مسبقاً.
        final fresh = assets.where((a) => !seen.contains(a.id)).toList();
        for (var i = 0; i < fresh.length; i += batch) {
          final slice = fresh.skip(i).take(batch).toList();
          final items = await Future.wait(
            slice.map((a) => _buildItem(a, album.name, cachedById[a.id])),
          );
          for (var k = 0; k < slice.length; k++) {
            seen.add(slice[k].id);
            final it = items[k];
            if (it != null) byPath.putIfAbsent(it.path, () => it);
          }
          done += slice.length;
          progress.value =
              (done: min(done, max(total, 1)), total: total, meta: false);
        }
      }

      _songs = byPath.values.toList();
      _loaded = true;
      _libChanged();

      // تنظيف المفضلة من ملفات حُذفت.
      if (_songs.isNotEmpty) {
        final before = _favorites.length;
        _favorites.removeWhere((p) => !_byPath.containsKey(p));
        if (_favorites.length != before) {
          final p = await SharedPreferences.getInstance();
          await p.setStringList('music_favorites', _favorites.toList());
        }
      }
      await _saveLibrary();
    } catch (e) {
      _error = '$e';
    }
    _loading = false;
    progress.value = null;
    notifyListeners();
    unawaited(_enrichAll());
  }

  Future<AudioItem?> _buildItem(
      AssetEntity a, String album, AudioItem? cached) async {
    try {
      if (cached != null &&
          cached.modified.millisecondsSinceEpoch ==
              a.modifiedDateTime.millisecondsSinceEpoch &&
          cached.duration.inSeconds == a.duration &&
          File(cached.path).existsSync()) {
        return cached;
      }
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
        id: a.id,
      );
    } catch (_) {
      return null;
    }
  }

  // ───────────────────── الوسوم والأغلفة (في الخلفية) ─────────────────────

  int _enrichToken = 0;

  void _applyMeta(String path, SongMeta meta) {
    final i = _songIndex[path];
    if (i == null) return;
    final old = _songs[i];
    final updated = old.copyWith(
      title: meta.title.isNotEmpty ? meta.title : null,
      artist: meta.artist,
      album: meta.album,
      metaDone: true,
      hasArt: meta.hasArt,
    );
    _songs[i] = updated;
    _byPath[path] = updated;
  }

  Future<void> _enrichAll() async {
    final token = ++_enrichToken;
    final todo = _songs.where((s) => !s.metaDone).map((s) => s.path).toList();
    if (todo.isEmpty) return;
    await Future.delayed(const Duration(seconds: 2));
    if (token != _enrichToken) return;

    var done = 0;
    var cursor = 0;
    var sinceSave = 0;
    progress.value = (done: 0, total: todo.length, meta: true);

    Future<void> worker() async {
      while (token == _enrichToken) {
        final i = cursor++;
        if (i >= todo.length) break;
        final path = todo[i];
        final meta = await MusicMetaService.extract(path);
        if (token != _enrichToken) break;
        if (meta != null) _applyMeta(path, meta);
        done++;
        sinceSave++;
        if (done % 15 == 0) {
          progress.value = (done: done, total: todo.length, meta: true);
          _libChanged();
          notifyListeners();
        }
        if (sinceSave >= 100) {
          sinceSave = 0;
          unawaited(_saveLibrary());
        }
      }
    }

    await Future.wait([worker(), worker()]);
    if (token != _enrichToken) return;
    _libChanged();
    progress.value = null;
    notifyListeners();
    await _saveLibrary();
    _pushSession();
  }

  /// يضمن قراءة وسوم/غلاف الأغنية الحالية فوراً (قبل بقية المكتبة).
  Future<void> _ensureMeta(AudioItem song) async {
    if (song.metaDone) return;
    final meta = await MusicMetaService.extract(song.path);
    if (meta == null) return;
    _applyMeta(song.path, meta);
    _libChanged();
    notifyListeners();
    _pushSession();
    unawaited(_saveLibrary());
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
    _libChanged();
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

  // ───────────────────────── قوائم التشغيل ─────────────────────────

  List<MusicPlaylist> _playlists = [];
  List<MusicPlaylist> get playlists => List.unmodifiable(_playlists);

  void _loadPlaylists(SharedPreferences p) {
    final raw = p.getString('music_playlists');
    if (raw == null) return;
    try {
      _playlists = (jsonDecode(raw) as List)
          .map((e) => MusicPlaylist.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {}
  }

  Future<void> _savePlaylists() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        'music_playlists', jsonEncode(_playlists.map((e) => e.toJson()).toList()));
  }

  MusicPlaylist? playlistById(String id) {
    for (final p in _playlists) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// أغاني القائمة (تُهمل الملفات المحذوفة).
  List<AudioItem> songsOfPlaylist(String id) {
    final pl = playlistById(id);
    if (pl == null) return const [];
    return [
      for (final path in pl.paths)
        if (_byPath[path] != null) _byPath[path]!,
    ];
  }

  Future<String> createPlaylist(String name,
      {Iterable<String> paths = const []}) async {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    _playlists.add(MusicPlaylist(
        id: id, name: name.trim(), paths: paths.toSet().toList()));
    notifyListeners();
    await _savePlaylists();
    return id;
  }

  Future<void> renamePlaylist(String id, String name) async {
    final pl = playlistById(id);
    if (pl == null || name.trim().isEmpty) return;
    pl.name = name.trim();
    notifyListeners();
    await _savePlaylists();
  }

  Future<void> deletePlaylist(String id) async {
    _playlists.removeWhere((e) => e.id == id);
    notifyListeners();
    await _savePlaylists();
  }

  /// يضيف الأغاني التي ليست في القائمة؛ يعيد عدد المُضاف فعلاً.
  Future<int> addToPlaylist(String id, Iterable<String> paths) async {
    final pl = playlistById(id);
    if (pl == null) return 0;
    var added = 0;
    for (final p in paths) {
      if (!pl.paths.contains(p)) {
        pl.paths.add(p);
        added++;
      }
    }
    if (added > 0) {
      notifyListeners();
      await _savePlaylists();
    }
    return added;
  }

  Future<void> removeFromPlaylist(String id, String path) async {
    final pl = playlistById(id);
    if (pl == null) return;
    pl.paths.remove(path);
    notifyListeners();
    await _savePlaylists();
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
  int _nextOffset = 0;
  int _openToken = 0;

  /// true بعد أن يبدأ المستخدم تشغيلاً في هذه الجلسة (لا نُظهر إشعاراً ولا
  /// نتخطّى ملفات تالفة أثناء استعادة الجلسة الصامتة عند فتح التطبيق).
  bool _sessionActive = false;

  bool shuffle = false;
  MusicRepeat repeat = MusicRepeat.off;
  double speed = 1.0;

  /// موضع ومدة الأغنية الحالية (منفصلان حتى لا تُعاد بناء الواجهة كلها).
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> duration = ValueNotifier(Duration.zero);

  AudioItem? get current {
    if (_index < 0 || _index >= _queue.length) return null;
    final q = _queue[_index];
    return _byPath[q.path] ?? q;
  }

  bool get isPlaying => _playing;

  // ── إخفاء المشغّل المصغّر بالسحب للأسفل مع مهلة "تراجع" ──
  bool _dismissed = false;
  bool _wasPlayingBeforeDismiss = false;
  Timer? _dismissTimer;

  /// المشغّل المصغّر مُخفى مؤقتاً (مهلة التراجع جارية).
  bool get dismissed => _dismissed;

  /// يوقف التشغيل مؤقتاً ويُخفي المشغّل؛ بعد 5 ثوانٍ دون تراجع يُوقَف نهائياً.
  void dismissPlayer() {
    if (current == null || _dismissed) return;
    _wasPlayingBeforeDismiss = _playing;
    _dismissed = true;
    _player?.pause();
    _dismissTimer?.cancel();
    _dismissTimer = Timer(const Duration(seconds: 5), () {
      _dismissTimer = null;
      stopAll();
    });
    notifyListeners();
  }

  /// يتراجع عن الإخفاء ويستأنف التشغيل إن كان شغّالاً قبله.
  void undoDismiss() {
    if (!_dismissed) return;
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _dismissed = false;
    notifyListeners();
    if (_wasPlayingBeforeDismiss) togglePlay();
  }

  void _clearDismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _dismissed = false;
  }
  List<AudioItem> get queue =>
      List.unmodifiable(_queue.map((e) => _byPath[e.path] ?? e));
  int get currentIndex => _index;
  bool get _hasNext =>
      _index < _queue.length - 1 || (repeat == MusicRepeat.all && _queue.isNotEmpty);

  Player _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final p = Player();
    _player = p;
    _subs.addAll([
      p.stream.playing.listen((v) {
        _playing = v;
        if (v) _sessionActive = true;
        if (_sessionActive) _pushSession();
        if (!v) unawaited(_saveSession());
        notifyListeners();
      }),
      p.stream.position.listen((v) {
        position.value = v;
        _maybeSaveSession();
      }),
      p.stream.duration.listen((v) {
        if (v > Duration.zero) duration.value = v;
      }),
      p.stream.completed.listen((done) {
        if (done) _onCompleted();
      }),
      p.stream.error.listen(_onError),
    ]);
    unawaited(_configurePlayer(p));
    return p;
  }

  Future<void> _configurePlayer(Player p) async {
    try {
      final native = p.platform as NativePlayer;
      // أغلفة الألبوم المدمجة تُعامَل كفيديو في mpv: لا حاجة لفك ترميزها.
      await native.setProperty('vid', 'no');
    } catch (_) {}
    try {
      if ((speed - 1.0).abs() > 0.01) await p.setRate(speed);
    } catch (_) {}
    await _applyEq();
  }

  void _applyPlaylistMode() {
    _player?.setPlaylistMode(
        repeat == MusicRepeat.one && !_sleepAfterSong
            ? PlaylistMode.single
            : PlaylistMode.none);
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
    _clearDismiss();
    pauseVideo?.call();
    _sessionActive = true;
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

  Future<void> _openCurrent({bool play = true, Duration? startAt}) async {
    final song = current;
    if (song == null) return;
    final token = ++_openToken;
    final p = _ensurePlayer();
    position.value = startAt ?? Duration.zero;
    duration.value = song.duration;
    _nextOffset = 0;
    notifyListeners();
    try {
      if (play) await _activateAudioFocus();
      _applyPlaylistMode();
      await p.open(Media(song.path), play: play);
      if (startAt != null && startAt > Duration.zero) {
        unawaited(_seekWhenReady(p, startAt, token));
      }
    } catch (e) {
      _onError('$e');
    }
    unawaited(_saveSession());
    _pushSession();
    unawaited(_ensureMeta(song));
  }

  Future<void> _seekWhenReady(Player p, Duration to, int token) async {
    try {
      if (p.state.duration <= Duration.zero) {
        await p.stream.duration
            .firstWhere((d) => d > Duration.zero)
            .timeout(const Duration(seconds: 4));
      }
      if (token != _openToken) return;
      await p.seek(to);
      position.value = to;
    } catch (_) {}
  }

  Future<void> togglePlay() async {
    final p = _player;
    if (p == null || current == null) return;
    if (_dismissed) {
      _clearDismiss();
      notifyListeners();
    }
    if (_playing) {
      await p.pause();
      return;
    }
    pauseVideo?.call();
    _sessionActive = true;
    await _activateAudioFocus();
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
    position.value = d;
    await _player?.seek(d);
    _pushSession();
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
    if (_sleepAfterSong) {
      // مؤقت "حتى نهاية الأغنية": نتوقف هنا ولا ننتقل للتالية.
      _sleepAfterSong = false;
      _applyPlaylistMode();
      _player?.pause();
      position.value = duration.value;
      notifyListeners();
      return;
    }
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
    // أثناء استعادة الجلسة الصامتة لا نتخطّى ولا نشغّل شيئاً.
    if (!_sessionActive) return;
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
    unawaited(_saveSession());
    _pushSession();
    notifyListeners();
  }

  void cycleRepeat() {
    repeat = MusicRepeat.values[(repeat.index + 1) % MusicRepeat.values.length];
    _applyPlaylistMode();
    _persistModes();
    _pushSession();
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
    unawaited(_saveSession());
    _pushSession();
    notifyListeners();
  }

  /// يضع الأغنية بعد الحالية، وعدة استدعاءات متتالية تحافظ على ترتيبها.
  Future<void> playNextItem(AudioItem song) async {
    if (_queue.isEmpty) {
      await playQueue([song], 0);
      return;
    }
    final at = (_index + 1 + _nextOffset).clamp(0, _queue.length);
    _queue.insert(at, song);
    _nextOffset++;
    _originalQueue.add(song);
    unawaited(_saveSession());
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
    _nextOffset = 0;
    unawaited(_saveSession());
    _pushSession();
    notifyListeners();
  }

  /// إعادة ترتيب بالسحب (دلالات ReorderableListView: newIndex قبل الإزالة).
  void moveInQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _queue.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    newIndex = newIndex.clamp(0, _queue.length - 1);
    if (newIndex == oldIndex) return;
    final cur = _index >= 0 && _index < _queue.length ? _queue[_index] : null;
    final item = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, item);
    if (cur != null) {
      // نتتبّع الأغنية الحالية بعد النقل.
      if (oldIndex == _index) {
        _index = newIndex;
      } else if (oldIndex < _index && newIndex >= _index) {
        _index--;
      } else if (oldIndex > _index && newIndex <= _index) {
        _index++;
      }
    }
    _nextOffset = 0;
    if (!shuffle) _originalQueue = List.of(_queue);
    unawaited(_saveSession());
    _pushSession();
    notifyListeners();
  }

  Future<void> stopAll() async {
    await _player?.stop();
    _queue = [];
    _originalQueue = [];
    _index = -1;
    _playing = false;
    _sessionActive = false;
    _clearDismiss();
    position.value = Duration.zero;
    duration.value = Duration.zero;
    _sessionDebounce?.cancel();
    BackgroundPlaybackService.stop();
    try {
      await _audioSession?.setActive(false);
    } catch (_) {}
    try {
      final f = await _file('music_session.json');
      if (await f.exists()) await f.delete();
    } catch (_) {}
    notifyListeners();
  }

  // ───────────────────────── تركيز الصوت (audio_session) ─────────────────────────

  AudioSession? _audioSession;
  bool _audioSessionInit = false;
  bool _resumeAfterInterruption = false;
  bool _ducked = false;

  Future<void> _ensureAudioSession() async {
    if (_audioSessionInit) return;
    _audioSessionInit = true;
    try {
      final s = await AudioSession.instance;
      await s.configure(AudioSessionConfiguration.music());
      _audioSession = s;
      _subs.add(s.interruptionEventStream.listen(_onInterruption));
      // سحب السماعة أو انقطاع البلوتوث: إيقاف مؤقت فوراً.
      _subs.add(s.becomingNoisyEventStream.listen((_) {
        if (_playing) pause();
      }));
    } catch (e) {
      debugPrint('audio_session: $e');
    }
  }

  Future<void> _activateAudioFocus() async {
    await _ensureAudioSession();
    try {
      await _audioSession?.setActive(true);
    } catch (_) {}
  }

  void _onInterruption(AudioInterruptionEvent e) {
    final p = _player;
    if (p == null) return;
    if (e.begin) {
      switch (e.type) {
        case AudioInterruptionType.duck:
          _ducked = true;
          p.setVolume(30);
          break;
        case AudioInterruptionType.pause:
          // مكالمة أو تطبيق مؤقت: نوقف ونستأنف عند انتهاء المقاطعة.
          if (_playing) {
            _resumeAfterInterruption = true;
            p.pause();
          }
          break;
        case AudioInterruptionType.unknown:
          // فقدان دائم للتركيز (تطبيق آخر بدأ تشغيلاً): نوقف بلا استئناف تلقائي.
          _resumeAfterInterruption = false;
          if (_playing) p.pause();
          break;
      }
    } else {
      switch (e.type) {
        case AudioInterruptionType.duck:
          if (_ducked) {
            _ducked = false;
            p.setVolume(100);
          }
          break;
        case AudioInterruptionType.pause:
          if (_resumeAfterInterruption) {
            _resumeAfterInterruption = false;
            p.play();
          }
          break;
        case AudioInterruptionType.unknown:
          _resumeAfterInterruption = false;
          break;
      }
    }
  }

  // ───────────────────────── جلسة الوسائط (إشعار / شاشة القفل) ─────────────────────────

  Timer? _sessionDebounce;

  void _pushSession() {
    if (!_sessionActive) return;
    _sessionDebounce?.cancel();
    _sessionDebounce = Timer(const Duration(milliseconds: 120), _pushSessionNow);
  }

  void _pushSessionNow() {
    final song = current;
    if (song == null || !_sessionActive) return;
    // الفيديو يشتغل: لا نستبدل إشعاره بإشعار موسيقى متوقفة.
    if (!_playing && (isVideoPlaying?.call() ?? false)) return;
    BackgroundPlaybackService.updateMedia(
      title: song.title,
      artist: song.artist,
      album: song.album,
      playing: _playing,
      positionMs: position.value.inMilliseconds,
      durationMs: duration.value.inMilliseconds > 0
          ? duration.value.inMilliseconds
          : song.duration.inMilliseconds,
      speed: speed,
      artPath: song.hasArt ? MusicMetaService.artPathFor(song.path) : null,
      hasNext: _hasNext,
    );
  }

  void _onMediaAction(String action, int positionMs) {
    if (current == null) return;
    switch (action) {
      case 'play':
        if (!_playing) togglePlay();
        break;
      case 'pause':
        if (_playing) pause();
        break;
      case 'playPause':
        togglePlay();
        break;
      case 'next':
        next();
        break;
      case 'previous':
        previous();
        break;
      case 'seek':
        if (positionMs >= 0) seek(Duration(milliseconds: positionMs));
        break;
      case 'stop':
        stopAll();
        break;
    }
  }

  // ───────────────────────── حفظ/استعادة الجلسة ─────────────────────────

  DateTime? _lastSessionSave;
  bool _restored = false;

  void _maybeSaveSession() {
    if (!_playing) return;
    final now = DateTime.now();
    final last = _lastSessionSave;
    if (last != null && now.difference(last) < const Duration(seconds: 10)) {
      return;
    }
    _lastSessionSave = now;
    unawaited(_saveSession());
  }

  Future<void> _saveSession() async {
    try {
      if (_queue.isEmpty || current == null) return;
      final f = await _file('music_session.json');
      await f.writeAsString(jsonEncode({
        'q': _queue.map((e) => e.path).toList(),
        'o': _originalQueue.map((e) => e.path).toList(),
        'i': _index,
        'p': position.value.inMilliseconds,
      }));
    } catch (e) {
      debugPrint('MusicProvider save session: $e');
    }
  }

  /// يستعيد آخر أغنية وموضعها وقائمتها مؤقَّفةً (دون إشعار أو صوت).
  Future<void> _restoreSession() async {
    if (_restored || _queue.isNotEmpty) return;
    _restored = true;
    try {
      final f = await _file('music_session.json');
      if (!await f.exists()) return;
      final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      final paths = ((j['q'] as List?) ?? const []).map((e) => '$e').toList();
      final idx = (j['i'] as int?) ?? 0;
      final posMs = (j['p'] as int?) ?? 0;
      if (paths.isEmpty || idx < 0 || idx >= paths.length) return;
      final curPath = paths[idx];

      final q = <AudioItem>[
        for (final p in paths)
          if (_byPath[p] != null) _byPath[p]!,
      ];
      if (q.isEmpty) return;
      final newIndex = q.indexWhere((e) => e.path == curPath);
      if (newIndex < 0) return; // الأغنية الحالية حُذفت: لا نستعيد
      final orig = <AudioItem>[
        for (final p in ((j['o'] as List?) ?? const []).map((e) => '$e'))
          if (_byPath[p] != null) _byPath[p]!,
      ];
      _queue = q;
      _originalQueue = orig.isEmpty ? List.of(q) : orig;
      _index = newIndex;
      notifyListeners();
      await _openCurrent(
          play: false, startAt: Duration(milliseconds: posMs));
    } catch (e) {
      debugPrint('MusicProvider restore: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_saveSession());
    }
  }

  // ───────────────────────── المعادل والسرعة ─────────────────────────

  static const List<int> eqFrequencies = [
    60, 170, 310, 600, 1000, 3000, 6000, 12000, 14000, 16000
  ];

  static const Map<String, List<double>> eqPresets = {
    'off': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    'bass': [6, 5, 4, 2, 0, 0, 0, 0, 0, 0],
    'rock': [5, 4, 2, 0, -1, 0, 2, 4, 5, 5],
    'pop': [-1, 2, 4, 3, 0, -1, -1, 2, 3, 3],
    'classical': [3, 2, 0, 0, -1, -1, 0, 2, 3, 4],
    'jazz': [2, 1, 0, 1, 2, 2, 1, 1, 2, 3],
    'vocal': [-3, -2, 0, 3, 5, 5, 4, 2, 0, -1],
  };

  String eqPreset = 'off';
  List<double> eqBands = List<double>.filled(10, 0.0);

  List<double> get eqGains =>
      eqPreset == 'custom' ? eqBands : (eqPresets[eqPreset] ?? eqPresets['off']!);

  Timer? _eqDebounce;

  void _scheduleEq() {
    _eqDebounce?.cancel();
    _eqDebounce = Timer(const Duration(milliseconds: 90), () {
      _applyEq();
    });
  }

  Future<void> _applyEq() async {
    final p = _player;
    if (p == null) return;
    try {
      final native = p.platform as NativePlayer;
      final g = eqGains;
      final parts = <String>[];
      var maxBoost = 0.0;
      for (var i = 0; i < g.length && i < eqFrequencies.length; i++) {
        if (g[i].abs() < 0.05) continue;
        if (g[i] > maxBoost) maxBoost = g[i];
        parts.add(
            'equalizer=f=${eqFrequencies[i]}:t=o:w=1:g=${g[i].toStringAsFixed(1)}');
      }
      if (parts.isEmpty) {
        await native.setProperty('af', '');
        return;
      }
      // خفض عام بمقدار أعلى تعزيز لتفادي التشويه (clipping).
      if (maxBoost > 0) parts.add('volume=-${maxBoost.toStringAsFixed(1)}dB');
      await native.setProperty('af', 'lavfi=[${parts.join(',')}]');
    } catch (e) {
      debugPrint('music EQ: $e');
    }
  }

  Future<void> setEqPreset(String key) async {
    eqPreset = key;
    notifyListeners();
    _scheduleEq();
    final p = await SharedPreferences.getInstance();
    await p.setString('music_eq_preset', key);
  }

  Future<void> setEqBand(int i, double v) async {
    if (i < 0 || i >= eqBands.length) return;
    if (eqPreset != 'custom') {
      // نبدأ التخصيص من قيم البريست الحالي.
      eqBands = List<double>.of(eqGains);
      eqPreset = 'custom';
    }
    eqBands[i] = v;
    notifyListeners();
    _scheduleEq();
    final p = await SharedPreferences.getInstance();
    await p.setString('music_eq_preset', 'custom');
    await p.setStringList(
        'music_eq_bands', eqBands.map((e) => e.toStringAsFixed(1)).toList());
  }

  Future<void> resetEq() => setEqPreset('off');

  Future<void> setSpeed(double v) async {
    speed = v;
    notifyListeners();
    try {
      await _player?.setRate(v);
    } catch (_) {}
    _pushSession();
    final p = await SharedPreferences.getInstance();
    await p.setDouble('music_speed', v);
  }

  // ───────────────────────── مؤقت النوم ─────────────────────────

  Timer? _sleepTimer;
  DateTime? _sleepEnd;
  bool _sleepAfterSong = false;

  bool get hasSleepTimer => _sleepEnd != null || _sleepAfterSong;

  /// مؤقت "حتى نهاية الأغنية" مفعّل.
  bool get sleepEndOfSong => _sleepAfterSong;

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
    if (_sleepAfterSong) {
      _sleepAfterSong = false;
      _applyPlaylistMode();
    }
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

  /// يوقف التشغيل عند نهاية الأغنية الحالية.
  void setSleepEndOfSong() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepEnd = null;
    _sleepAfterSong = true;
    _applyPlaylistMode(); // يلغي تكرار الأغنية الواحدة ليصل حدث الانتهاء
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (PipService.onMediaAction == _onMediaAction) {
      PipService.onMediaAction = null;
    }
    _sleepTimer?.cancel();
    _dismissTimer?.cancel();
    _sessionDebounce?.cancel();
    _eqDebounce?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    _player?.dispose();
    position.dispose();
    duration.dispose();
    progress.dispose();
    if (identical(instance, this)) instance = null;
    super.dispose();
  }
}
