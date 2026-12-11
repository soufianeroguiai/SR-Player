class TrashItem {
  final String id;
  final String originalPath;
  final String trashPath;
  final String name;
  final int size;
  final DateTime deletedAt;
  final String folder;

  const TrashItem({
    required this.id,
    required this.originalPath,
    required this.trashPath,
    required this.name,
    required this.size,
    required this.deletedAt,
    required this.folder,
  });

  String get formattedSize {
    if (size < 1024 * 1024) {
      return '${(size / 1024).toStringAsFixed(0)} KB';
    }
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  String get formattedDate {
    return '${deletedAt.year}-${deletedAt.month.toString().padLeft(2, '0')}-${deletedAt.day.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'originalPath': originalPath,
        'trashPath': trashPath,
        'name': name,
        'size': size,
        'deletedAt': deletedAt.millisecondsSinceEpoch,
        'folder': folder,
      };

  factory TrashItem.fromJson(Map<String, dynamic> j) => TrashItem(
        id: j['id'] as String,
        originalPath: j['originalPath'] as String,
        trashPath: j['trashPath'] as String,
        name: (j['name'] as String?) ?? '',
        size: (j['size'] as int?) ?? 0,
        deletedAt: DateTime.fromMillisecondsSinceEpoch(
            (j['deletedAt'] as int?) ?? 0),
        folder: (j['folder'] as String?) ?? '',
      );
}