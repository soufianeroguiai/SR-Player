enum FolderFileKind { video, subtitle, other }

class FolderFile {
  final String path;
  final String name;
  final String baseName;
  final String ext;
  final FolderFileKind kind;
  final int size;
  final DateTime modified;

  const FolderFile({
    required this.path,
    required this.name,
    required this.baseName,
    required this.ext,
    required this.kind,
    required this.size,
    required this.modified,
  });

  String get parentDir {
    final i = path.lastIndexOf('/');
    return i > 0 ? path.substring(0, i) : path;
  }

  bool get isVideo => kind == FolderFileKind.video;
  bool get isSubtitle => kind == FolderFileKind.subtitle;

  /// يعيد نسخة بمسار/اسم جديدين (يُستخدم بعد إعادة التسمية).
  FolderFile copyWithRename({required String newBaseName}) {
    final newName = '$newBaseName.$ext';
    final newPath = '$parentDir/$newName';
    return FolderFile(
      path: newPath,
      name: newName,
      baseName: newBaseName,
      ext: ext,
      kind: kind,
      size: size,
      modified: modified,
    );
  }

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(0)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }
}