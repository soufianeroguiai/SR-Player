import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:audio_session/audio_session.dart';
import 'package:ffmpeg_kit_extended_flutter/ffmpeg_kit_extended_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState, WidgetsBinding, WidgetsBindingObserver;
import 'package:media_kit/media_kit.dart';
import 'package:media_kit/src/player/native/player/real.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/equalizer_service.dart';
import '../services/natural_sort.dart';
import '../services/player_services.dart';

// ───────── audio item ─────────

/// أغنية على الجهاز. الفنان والألبوم والغلاف تُستخرج لاحقاً في الخلفية
/// (ffmpeg) وتُحفظ في كاش المكتبة؛ [metaDone] يعني أن المحاولة تمت.
class AudioItem {
  final String path;
  final String title;
  final String folder;
  final Duration duration;
  final DateTime modified;

  /// معرّف الأصل في photo_manager (يُستعمل لتخطي إعادة تحليل الملفات
  /// التي لم تتغيّر عند إعادة مسح المكتبة).
  final String? id;
  final String artist;
  final String album;
  final bool metaDone;
  final bool hasArt;

  const AudioItem({
    required this.path,
    required this.title,
    required this.folder,
    required this.duration,
    required this.modified,
    this.id,
    this.artist = '',
    this.album = '',
    this.metaDone = false,
    this.hasArt = false,
  });

  AudioItem copyWith({
    String? title,
    String? artist,
    String? album,
    bool? metaDone,
    bool? hasArt,
  }) =>
      AudioItem(
        path: path,
        title: title ?? this.title,
        folder: folder,
        duration: duration,
        modified: modified,
        id: id,
        artist: artist ?? this.artist,
        album: album ?? this.album,
        metaDone: metaDone ?? this.metaDone,
        hasArt: hasArt ?? this.hasArt,
      );

  /// الفنان إن وُجد وإلا اسم المجلد (للسطر الثاني في القوائم).
  String get subtitleOwner => artist.isNotEmpty ? artist : folder;

  Map<String, dynamic> toJson() => {
        'p': path,
        't': title,
        'f': folder,
        'd': duration.inSeconds,
        'm': modified.millisecondsSinceEpoch,
        if (id != null) 'i': id,
        if (artist.isNotEmpty) 'a': artist,
        if (album.isNotEmpty) 'al': album,
        if (metaDone) 'md': 1,
        if (hasArt) 'ha': 1,
      };

  factory AudioItem.fromJson(Map<String, dynamic> j) => AudioItem(
        path: j['p'] as String,
        title: (j['t'] as String?) ?? '',
        folder: (j['f'] as String?) ?? '',
        duration: Duration(seconds: (j['d'] as int?) ?? 0),
        modified: DateTime.fromMillisecondsSinceEpoch((j['m'] as int?) ?? 0),
        id: j['i'] as String?,
        artist: (j['a'] as String?) ?? '',
        album: (j['al'] as String?) ?? '',
        metaDone: j['md'] == 1,
        hasArt: j['ha'] == 1,
      );

  @override
  bool operator ==(Object other) => other is AudioItem && other.path == path;

  @override
  int get hashCode => path.hashCode;
}

/// قائمة تشغيل يُنشئها المستخدم (تخزّن مسارات الأغاني).
class MusicPlaylist {
  final String id;
  String name;
  final List<String> paths;

  MusicPlaylist({required this.id, required this.name, List<String>? paths})
      : paths = paths ?? [];

  Map<String, dynamic> toJson() => {'id': id, 'n': name, 'p': paths};

  factory MusicPlaylist.fromJson(Map<String, dynamic> j) => MusicPlaylist(
        id: j['id'] as String,
        name: (j['n'] as String?) ?? '',
        paths: ((j['p'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );
}

// ───────── lrc parser ─────────

class LrcLine {
  final Duration time;
  final String text;
  const LrcLine(this.time, this.text);
}

/// كلمات أغنية: [synced] = true إذا كانت الأسطر مؤرَّخة بالوقت (LRC).
class Lyrics {
  final List<LrcLine> lines;
  final bool synced;
  const Lyrics(this.lines, this.synced);

  /// فهرس السطر الحالي عند الموضع [pos] (-1 قبل أول سطر).
  int indexAt(Duration pos) {
    if (!synced || lines.isEmpty) return -1;
    var lo = 0;
    var hi = lines.length - 1;
    var ans = -1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (lines[mid].time <= pos) {
        ans = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return ans;
  }
}

/// يقرأ ملف `.lrc` الموضوع بجانب الأغنية (بنفس الاسم) ويحلّله.
class LrcParser {
  static final _stamp = RegExp(r'\[(\d{1,3}):(\d{1,2})(?:[.:](\d{1,3}))?\]');
  static final _offset =
      RegExp(r'^\[offset:\s*(-?\d+)\s*\]', caseSensitive: false);
  static final _metaTag = RegExp(r'^\[[A-Za-z#]+:.*\]$');

  static Future<Lyrics?> loadFor(String songPath) async {
    final dot = songPath.lastIndexOf('.');
    final slash = songPath.lastIndexOf('/');
    final base = dot > slash ? songPath.substring(0, dot) : songPath;
    for (final ext in const ['.lrc', '.LRC', '.Lrc']) {
      final f = File('$base$ext');
      try {
        if (await f.exists()) {
          var text = utf8.decode(await f.readAsBytes(), allowMalformed: true);
          if (text.startsWith('\uFEFF')) text = text.substring(1);
          final r = parse(text);
          if (r != null) return r;
        }
      } catch (_) {}
    }
    return null;
  }

  static Lyrics? parse(String content) {
    var offsetMs = 0;
    final timed = <({int ms, String text})>[];
    final plain = <String>[];

    for (final raw in content.split(RegExp(r'\r?\n'))) {
      final line = raw.trim();
      if (line.isEmpty) continue;

      final off = _offset.firstMatch(line);
      if (off != null) {
        offsetMs = int.tryParse(off.group(1)!) ?? 0;
        continue;
      }

      final stamps = _stamp.allMatches(line).toList();
      if (stamps.isEmpty) {
        if (_metaTag.hasMatch(line)) continue; // [ti:..] [ar:..] ...
        plain.add(line);
        continue;
      }

      final text = line.substring(stamps.last.end).trim();
      for (final m in stamps) {
        final mm = int.parse(m.group(1)!);
        final ss = int.parse(m.group(2)!);
        final frac = m.group(3);
        var ms = 0;
        if (frac != null) {
          final v = int.parse(frac);
          ms = frac.length == 1 ? v * 100 : (frac.length == 2 ? v * 10 : v);
        }
        timed.add((ms: (mm * 60 + ss) * 1000 + ms, text: text));
      }
    }

    if (timed.isNotEmpty) {
      timed.sort((a, b) => a.ms.compareTo(b.ms));
      return Lyrics([
        for (final t in timed)
          LrcLine(
            Duration(
                milliseconds: (t.ms - offsetMs).clamp(0, 1 << 31).toInt()),
            t.text,
          ),
      ], true);
    }
    if (plain.isNotEmpty) {
      return Lyrics([for (final p in plain) LrcLine(Duration.zero, p)], false);
    }
    return null;
  }
}

// ───────── music meta service ─────────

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

// ───────── music provider ─────────

enum MusicRepeat { off, all, one }

/// القيم الجديدة تُضاف في النهاية حتى لا تتغير الفهارس المحفوظة.
enum MusicSort { title, date, duration, artist, album, folder }

typedef MusicProgress = ({int done, int total, bool meta});

List<Map<String, dynamic>> _decodeSongs(String s) => (jsonDecode(s) as List)
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();
String _encodeSongs(List<Map<String, dynamic>> l) => jsonEncode(l);

class MusicProvider extends ChangeNotifier with WidgetsBindingObserver {
  static MusicProvider? instance;

  MusicProvider() {
    instance = this;
    PipService.onMediaAction = _onMediaAction;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_ensureLocalLoaded());
  }

  VoidCallback? pauseVideo;
  bool Function()? isVideoPlaying;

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
      _sortDesc = p.getBool('music_sort_desc') ?? (_sort != MusicSort.title);
      shuffle = p.getBool('music_shuffle') ?? false;
      repeat = MusicRepeat.values[(p.getInt('music_repeat') ?? 0)
          .clamp(0, MusicRepeat.values.length - 1)];
      speed = p.getDouble('music_speed') ?? 1.0;
      eqPreset = p.getString('music_eq_preset') ?? 'off';
      final bands = p.getStringList('music_eq_bands');
      if (bands != null &&
          bands.length == EqualizerService.frequencies.length) {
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

  Future<void>? _saveInFlight;
  bool _savePending = false;

  Future<void> _saveLibrary() {
    if (_saveInFlight != null) {
      _savePending = true;
      return _saveInFlight!;
    }
    _saveInFlight = _doSaveLibrary().whenComplete(() {
      _saveInFlight = null;
      if (_savePending) {
        _savePending = false;
        unawaited(_saveLibrary());
      }
    });
    return _saveInFlight!;
  }

  Future<void> _doSaveLibrary() async {
    try {
      final f = await _file('music_library.json');
      final s = await compute(
          _encodeSongs, _songs.map((e) => e.toJson()).toList());
      await f.writeAsString(s);
    } catch (e) {
      debugPrint('MusicProvider save cache: $e');
    }
  }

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
  bool _sortDesc = false;

  final ValueNotifier<MusicProgress?> progress = ValueNotifier(null);

  List<AudioItem> get songs => _view;
  bool get loading => _loading;
  bool get loaded => _loaded;
  bool get permissionDenied => _permissionDenied;
  String? get error => _error;
  MusicSort get sort => _sort;
  bool get sortDesc => _sortDesc;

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
    _enrichToken++;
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
      albums.sort((a, b) =>
          (a.name == 'Recent' ? 1 : 0) - (b.name == 'Recent' ? 1 : 0));

      final counts = <int>[];
      var total = 0;
      for (final a in albums) {
        final c = await a.assetCountAsync;
        counts.add(c);
        if (c > total) total = c;
      }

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

    await Future.wait([worker(), worker(), worker(), worker()]);
    if (token != _enrichToken) return;
    _libChanged();
    progress.value = null;
    notifyListeners();
    await _saveLibrary();
    _pushSession();
  }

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
    int cmp(AudioItem a, AudioItem b) {
      int r;
      if (_sort == MusicSort.title) {
        r = naturalCompare(a.title, b.title);
      } else if (_sort == MusicSort.date) {
        r = a.modified.compareTo(b.modified);
      } else if (_sort == MusicSort.duration) {
        r = a.duration.compareTo(b.duration);
      } else {
        final x = _sort == MusicSort.artist
            ? a.artist
            : _sort == MusicSort.album
                ? a.album
                : a.folder;
        final y = _sort == MusicSort.artist
            ? b.artist
            : _sort == MusicSort.album
                ? b.album
                : b.folder;
        // الفارغ (فنان/ألبوم غير معروف) يبقى في النهاية دائماً.
        if (x.isEmpty != y.isEmpty) return x.isEmpty ? 1 : -1;
        r = naturalCompare(x, y);
      }
      if (r == 0 && _sort != MusicSort.title) {
        r = naturalCompare(a.title, b.title);
      }
      return _sortDesc ? -r : r;
    }

    l.sort(cmp);
    _view = l;
  }

  Future<void> setSortOrder(MusicSort s, bool desc) async {
    _sort = s;
    _sortDesc = desc;
    _libChanged();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setInt('music_sort', s.index);
    await p.setBool('music_sort_desc', desc);
  }

  Future<void> setSort(MusicSort s) => setSortOrder(s, s != MusicSort.title);

  bool isFavorite(String path) => _favorites.contains(path);

  Future<void> toggleFavorite(String path) async {
    if (!_favorites.remove(path)) _favorites.add(path);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setStringList('music_favorites', _favorites.toList());
  }

  List<MusicPlaylist> _playlists = [];
  List<MusicPlaylist> get playlists => List.unmodifiable(_playlists);

  void _loadPlaylists(SharedPreferences p) {
    final raw = p.getString('music_playlists');
    if (raw == null) return;
    try {
      _playlists = (jsonDecode(raw) as List)
          .map((e) =>
              MusicPlaylist.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {}
  }

  Future<void> _savePlaylists() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('music_playlists',
        jsonEncode(_playlists.map((e) => e.toJson()).toList()));
  }

  MusicPlaylist? playlistById(String id) {
    for (final p in _playlists) {
      if (p.id == id) return p;
    }
    return null;
  }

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

  bool _sessionActive = false;

  bool shuffle = false;
  MusicRepeat repeat = MusicRepeat.off;
  double speed = 1.0;

  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> duration = ValueNotifier(Duration.zero);

  AudioItem? get current {
    if (_index < 0 || _index >= _queue.length) return null;
    final q = _queue[_index];
    return _byPath[q.path] ?? q;
  }

  bool get isPlaying => _playing;

  bool _dismissed = false;
  bool _wasPlayingBeforeDismiss = false;
  Timer? _dismissTimer;

  bool get dismissed => _dismissed;

  void dismissPlayer() {
    if (current == null || _dismissed) return;
    _wasPlayingBeforeDismiss = _playing;
    _dismissed = true;
    _dismissTimer?.cancel();
    _dismissTimer = Timer(const Duration(seconds: 5), () {
      _dismissTimer = null;
      stopAll();
    });
    notifyListeners();
  }

  void undoDismiss() {
    if (!_dismissed) return;
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _dismissed = false;
    notifyListeners();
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
      _index < _queue.length - 1 ||
      (repeat == MusicRepeat.all && _queue.isNotEmpty);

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
      p.stream.audioParams.listen((ap) {
        final r = ap.sampleRate ?? 0;
        if (r > 0 && r != _eqRate) {
          _eqRate = r;
          unawaited(_applyEq(force: true));
        }
      }),
    ]);
    unawaited(_configurePlayer(p));
    return p;
  }

  Future<void> _configurePlayer(Player p) async {
    try {
      final native = p.platform as NativePlayer;
      await native.setProperty('vid', 'no');
    } catch (_) {}
    try {
      if ((speed - 1.0).abs() > 0.01) await p.setRate(speed);
    } catch (_) {}
  }

  int _eqRate = 0;

  Future<void> _applyEq({bool force = false}) async {
    final p = _player;
    if (p == null) return;
    try {
      final native = p.platform as NativePlayer;
      final rate = p.state.audioParams.sampleRate ?? 44100;
      if (!force && rate == _eqRate) return;
      _eqRate = rate;
      final gains = eqGains;
      final parts = EqualizerService.instance.buildChain(gains, rate);
      final af = parts.isEmpty ? '' : 'lavfi=[${parts.join(',')}]';
      await native.setProperty('af', af);
    } catch (e) {
      debugPrint('music EQ: $e');
    }
  }

  Future<void> _applyEqWhenReady() async {
    final p = _player;
    if (p == null) return;
    for (int i = 0; i < 20; i++) {
      try {
        final rate = p.state.audioParams.sampleRate ?? 0;
        if (rate > 0) {
          _eqRate = rate;
          await _applyEq(force: true);
          return;
        }
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 100));
    }
    await _applyEq(force: true);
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
    _eqRate = 0;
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
      unawaited(_applyEqWhenReady());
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
    unawaited(_applyEqWhenReady());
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
    if (!_sessionActive) return;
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

  void moveInQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _queue.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    newIndex = newIndex.clamp(0, _queue.length - 1);
    if (newIndex == oldIndex) return;
    final cur = _index >= 0 && _index < _queue.length ? _queue[_index] : null;
    final item = _queue.removeAt(oldIndex);
    _queue.insert(newIndex, item);
    if (cur != null) {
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
          if (_playing) {
            _resumeAfterInterruption = true;
            p.pause();
          }
          break;
        case AudioInterruptionType.unknown:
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

  Timer? _sessionDebounce;

  void _pushSession() {
    if (!_sessionActive) return;
    _sessionDebounce?.cancel();
    _sessionDebounce =
        Timer(const Duration(milliseconds: 120), _pushSessionNow);
  }

  void _pushSessionNow() {
    final song = current;
    if (song == null || !_sessionActive) return;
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
      if (newIndex < 0) return;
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

  static const List<int> eqFrequencies = EqualizerService.frequencies;
  static const Map<String, List<double>> eqPresets = EqualizerService.presets;

  String eqPreset = 'off';
  List<double> eqBands =
      List<double>.filled(EqualizerService.frequencies.length, 0.0);

  List<double> get eqGains => eqPreset == 'custom'
      ? eqBands
      : (eqPresets[eqPreset] ?? eqPresets['off']!);

  Timer? _eqDebounce;

  void _scheduleEq() {
    _eqDebounce?.cancel();
    _eqDebounce = Timer(const Duration(milliseconds: 90), () {
      unawaited(_applyEq(force: true));
    });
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

  Timer? _sleepTimer;
  DateTime? _sleepEnd;
  bool _sleepAfterSong = false;

  bool get hasSleepTimer => _sleepEnd != null || _sleepAfterSong;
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

  void setSleepEndOfSong() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepEnd = null;
    _sleepAfterSong = true;
    _applyPlaylistMode();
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
