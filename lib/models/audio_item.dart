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
