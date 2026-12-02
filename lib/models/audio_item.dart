/// أغنية على الجهاز. (الفنان والألبوم والغلاف غير مدعومة في الإصدار الأول.)
class AudioItem {
  final String path;
  final String title;
  final String folder;
  final Duration duration;
  final DateTime modified;

  const AudioItem({
    required this.path,
    required this.title,
    required this.folder,
    required this.duration,
    required this.modified,
  });

  Map<String, dynamic> toJson() => {
        'p': path,
        't': title,
        'f': folder,
        'd': duration.inSeconds,
        'm': modified.millisecondsSinceEpoch,
      };

  factory AudioItem.fromJson(Map<String, dynamic> j) => AudioItem(
        path: j['p'] as String,
        title: (j['t'] as String?) ?? '',
        folder: (j['f'] as String?) ?? '',
        duration: Duration(seconds: (j['d'] as int?) ?? 0),
        modified: DateTime.fromMillisecondsSinceEpoch((j['m'] as int?) ?? 0),
      );

  @override
  bool operator ==(Object other) => other is AudioItem && other.path == path;

  @override
  int get hashCode => path.hashCode;
}
