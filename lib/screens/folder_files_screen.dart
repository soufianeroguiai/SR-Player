import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../l10n/stream_strings.dart';
import '../models/folder_file.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../widgets/clip_menu.dart';
import '../widgets/video_card.dart';
import '../services/batch_rename_service.dart';
import '../services/folder_scan_service.dart';
import '../services/trash_service.dart';
import 'subtitle_batch_merge_screen.dart';

class FolderFilesScreen extends StatefulWidget {
  final String folderPath;
  final String folderName;

  const FolderFilesScreen({
    super.key,
    required this.folderPath,
    required this.folderName,
  });

  @override
  State<FolderFilesScreen> createState() => _FolderFilesScreenState();
}

class _FolderFilesScreenState extends State<FolderFilesScreen> {
  List<FolderFile> _files = [];
  final Set<String> _selectedPaths = {};
  bool _loading = true;
  String? _error;

  String _sortBy = 'name';
  bool _sortDesc = false;

  /// فيديوهات المكتبة حسب المسار (لها مدة وصورة مصغّرة جاهزة)، وباقي الملفات
  /// نبني لها VideoItem من المسار.
  Map<String, VideoItem> _libMap = {};
  final Map<String, VideoItem> _videoCache = {};
  String? _playingPath;

  VideoItem _videoFor(FolderFile f) => _videoCache.putIfAbsent(
        f.path,
        () =>
            _libMap[f.path] ??
            VideoItem.fromPath(
                path: f.path, size: f.size, modified: f.modified),
      );

  Future<void> _play(VideoItem v) async {
    await context.read<LibraryProvider>().addRecent(v.path);
    if (!mounted) return;
    final nav = Navigator.of(context);
    final provider = context.read<PlayerProvider>();
    provider.openVideo(v);
    // المشغّل الكامل يُعرض في RootScreen أسفل هذه الشاشة، فنغلقها وإلا يدور
    // الاتجاه لأفقي والمشغّل مخفي خلفها. ونعيد فتحها عند إغلاق المشغّل.
    _ReturnToFolder.arm(nav, provider, widget.folderPath, widget.folderName);
    Navigator.pop(context);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final files = await FolderScanService.scan(
        widget.folderPath,
        includeOtherFiles: false,
      );
      if (!mounted) return;
      _libMap = {
        for (final v in context.read<LibraryProvider>().allVideos) v.path: v
      };
      _videoCache.clear();
      setState(() {
        _files = _applySort(files);
        _loading = false;
        _selectedPaths.removeWhere(
            (p) => !_files.any((f) => f.path == p));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  List<FolderFile> _applySort(List<FolderFile> list) {
    final sorted = List<FolderFile>.from(list);
    switch (_sortBy) {
      case 'date':
        sorted.sort((a, b) => a.modified.compareTo(b.modified));
        break;
      case 'size':
        sorted.sort((a, b) => a.size.compareTo(b.size));
        break;
      case 'kind':
        sorted.sort((a, b) {
          final c = a.kind.index.compareTo(b.kind.index);
          if (c != 0) return c;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
        break;
      default:
        sorted.sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    return _sortDesc ? sorted.reversed.toList() : sorted;
  }

  void _toggleSort(String by) {
    setState(() {
      if (_sortBy == by) {
        _sortDesc = !_sortDesc;
      } else {
        _sortBy = by;
        _sortDesc = false;
      }
      _files = _applySort(_files);
    });
  }

  // ─────────────────────────── تحديد ───────────────────────────

  void _toggleSelect(FolderFile file) {
    setState(() {
      if (_selectedPaths.contains(file.path)) {
        _selectedPaths.remove(file.path);
      } else {
        _selectedPaths.add(file.path);
      }
    });
  }

  void _selectAll() {
    setState(() {
      _selectedPaths
        ..clear()
        ..addAll(_files.map((f) => f.path));
    });
  }

  void _deselectAll() {
    setState(() => _selectedPaths.clear());
  }

  List<FolderFile> get _selectedFiles =>
      _files.where((f) => _selectedPaths.contains(f.path)).toList();

  int get _selectedVideosCount =>
      _selectedFiles.where((f) => f.isVideo).length;

  // ─────────────────────── إعادة تسمية بنمط ───────────────────────

  Future<void> _openRenameDialog() async {
    final selected = _selectedFiles;
    if (selected.isEmpty) return;

    final s = StreamStrings.of(context);
    final result = await showDialog<RenameApplyResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RenamePatternDialog(
        files: selected,
        s: s,
      ),
    );
    if (result == null || !mounted) return;

    setState(() => _loading = true);
    final renameResult =
        await BatchRenameService.renameBatch(result.previews);
    if (!mounted) return;

    await _load();
    if (!mounted) return;

    final msg = renameResult.allOk
        ? s.renameBatchDone(renameResult.success)
        : s.renameBatchPartial(
            renameResult.success, renameResult.failed);

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
    if (renameResult.errors.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.renameBatchErrorsTitle),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final err in renameResult.errors)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(err,
                        style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(s.batchMergeOk)),
          ],
        ),
      );
    }
  }

  // ─────────────────────── ربط تلقائي ───────────────────────

  Future<void> _autoPair() async {
    final s = StreamStrings.of(context);

    final pairs = FolderScanService.pairVideosAndSubtitles(_files);
    if (pairs.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.autoPairNone)));
      return;
    }

    final previews = BatchRenameService.autoPairPreviews(
      pairs.map((p) => (video: p.video, subtitle: p.subtitle)).toList(),
    );

    if (previews.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.autoPairAllMatched)));
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.autoPairTitle),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.autoPairIntro(previews.length)),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final p in previews.take(20))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Icon(
                                p.conflict
                                    ? Icons.warning_rounded
                                    : Icons.arrow_forward_rounded,
                                size: 16,
                                color: p.conflict
                                    ? Theme.of(ctx).colorScheme.error
                                    : Theme.of(ctx)
                                        .colorScheme
                                        .primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${p.file.name} → ${p.newName}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: p.conflict
                                        ? Theme.of(ctx).colorScheme.error
                                        : null,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (previews.length > 20)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '... +${previews.length - 20}',
                            style: TextStyle(
                                fontSize: 11,
                                color: Theme.of(ctx)
                                    .colorScheme
                                    .onSurfaceVariant),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.autoPairApply)),
        ],
      ),
    );

    if (ok != true || !mounted) return;

    setState(() => _loading = true);
    final result = await BatchRenameService.renameBatch(previews);
    if (!mounted) return;

    await _load();
    if (!mounted) return;

    final msg = result.allOk
        ? s.autoPairDone(result.success)
        : s.renameBatchPartial(result.success, result.failed);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  // ─────────────────────── دمج ───────────────────────

  Future<void> _mergeSelected() async {
    final selected = _selectedFiles;
    final selectedVideos =
        selected.where((f) => f.isVideo).toList();

    if (selectedVideos.isEmpty) {
      final s = StreamStrings.of(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.mergeNoVideosSelected)));
      return;
    }

    final videos = <VideoItem>[];
    for (final f in selectedVideos) {
      try {
        final stat = File(f.path).statSync();
        videos.add(VideoItem.fromPath(
          path: f.path,
          size: stat.size,
          modified: stat.modified,
        ));
      } catch (_) {}
    }
    if (videos.isEmpty) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SubtitleBatchMergeScreen(videos: videos),
      ),
    );
    if (!mounted) return;
    await _load();
  }

  // ─────────────────────── حذف ───────────────────────

  Future<void> _deleteSelected() async {
    final selected = _selectedFiles;
    if (selected.isEmpty) return;
    final s = StreamStrings.of(context);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteSelectedTitle),
        content: Text(s.deleteSelectedBody(selected.length)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel)),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.delete,
                  style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error))),
        ],
      ),
    );
    if (ok != true) return;

    final toTrash = <VideoItem>[];
    for (final f in selected) {
      try {
        final stat = File(f.path).statSync();
        toTrash.add(VideoItem.fromPath(
            path: f.path, size: stat.size, modified: stat.modified));
      } catch (_) {}
    }
    final movedItems = await TrashService.instance.moveManyToTrash(toTrash);
    final movedCount = movedItems.length;

    if (!mounted) return;
    await context.read<LibraryProvider>().scan();
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.deleteSelectedDone(movedCount))),
    );
    await _load();
  }

  // ─────────────────────── الواجهة ───────────────────────

  @override
  Widget build(BuildContext context) {
    final s = StreamStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final selectionMode = _selectedPaths.isNotEmpty;
    _playingPath =
        context.select<PlayerProvider, String?>((p) => p.currentVideo?.path);

    return Scaffold(
      appBar:
          selectionMode ? _buildSelectionAppBar(s, cs) : _buildAppBar(s, cs),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildError(s, cs)
              : _files.isEmpty
                  ? _buildEmpty(s, cs)
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: Column(
                        children: [
                          _buildStatsRow(s, cs),
                          Expanded(
                            child: ListView.builder(
                              padding: const EdgeInsets.only(bottom: 24),
                              itemCount: _files.length,
                              itemBuilder: (_, i) =>
                                  _buildFileTile(_files[i], s, cs),
                            ),
                          ),
                        ],
                      ),
                    ),
      bottomNavigationBar:
          selectionMode ? _buildBottomActions(s, cs) : null,
    );
  }

  AppBar _buildAppBar(StreamStrings s, ColorScheme cs) {
    return AppBar(
      title: Text(widget.folderName),
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.sort_rounded),
          onSelected: (v) => _toggleSort(v),
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'name',
              child: Row(children: [
                Icon(
                    _sortBy == 'name'
                        ? (_sortDesc
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded)
                        : Icons.sort_by_alpha_rounded,
                    size: 20),
                const SizedBox(width: 12),
                Text(s.sortByName),
              ]),
            ),
            PopupMenuItem(
              value: 'date',
              child: Row(children: [
                Icon(
                    _sortBy == 'date'
                        ? (_sortDesc
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded)
                        : Icons.calendar_today_rounded,
                    size: 20),
                const SizedBox(width: 12),
                Text(s.sortByDate),
              ]),
            ),
            PopupMenuItem(
              value: 'size',
              child: Row(children: [
                Icon(
                    _sortBy == 'size'
                        ? (_sortDesc
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded)
                        : Icons.data_usage_rounded,
                    size: 20),
                const SizedBox(width: 12),
                Text(s.sortBySize),
              ]),
            ),
            PopupMenuItem(
              value: 'kind',
              child: Row(children: [
                Icon(
                    _sortBy == 'kind'
                        ? (_sortDesc
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded)
                        : Icons.category_rounded,
                    size: 20),
                const SizedBox(width: 12),
                Text(s.sortByKind),
              ]),
            ),
          ],
        ),
        IconButton(
          icon: const Icon(Icons.link_rounded),
          tooltip: s.autoPairTitle,
          onPressed: _autoPair,
        ),
        IconButton(
          icon: const Icon(Icons.refresh_rounded),
          tooltip: s.retryButton,
          onPressed: _load,
        ),
      ],
    );
  }

  AppBar _buildSelectionAppBar(StreamStrings s, ColorScheme cs) {
    return AppBar(
      backgroundColor: cs.primaryContainer,
      foregroundColor: cs.onPrimaryContainer,
      title: Text(
        s.batchSelectedCount(_selectedFiles.length, _files.length),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      leading: IconButton(
        icon: const Icon(Icons.close_rounded),
        onPressed: _deselectAll,
      ),
      actions: [
        IconButton(
          icon: Icon(_selectedPaths.length == _files.length
              ? Icons.deselect_rounded
              : Icons.select_all_rounded),
          tooltip: _selectedPaths.length == _files.length
              ? s.batchSelectNone
              : s.batchSelectAll,
          onPressed: _selectedPaths.length == _files.length
              ? _deselectAll
              : _selectAll,
        ),
      ],
    );
  }

  Widget _buildStatsRow(StreamStrings s, ColorScheme cs) {
    final videos = _files.where((f) => f.isVideo).length;
    final subs = _files.where((f) => f.isSubtitle).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(children: [
        Icon(Icons.video_library_rounded,
            size: 14, color: cs.onSurfaceVariant),
        const SizedBox(width: 4),
        Text('$videos',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
        const SizedBox(width: 12),
        Icon(Icons.subtitles_rounded,
            size: 14, color: cs.onSurfaceVariant),
        const SizedBox(width: 4),
        Text('$subs',
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
        const Spacer(),
        if (_files.isNotEmpty)
          TextButton.icon(
            onPressed: _autoPair,
            icon: const Icon(Icons.link_rounded, size: 16),
            label: Text(s.autoPairShort,
                style: const TextStyle(fontSize: 12)),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
          ),
      ]),
    );
  }

  Widget _buildFileTile(FolderFile file, StreamStrings s, ColorScheme cs) {
    final selected = _selectedPaths.contains(file.path);
    final selectionMode = _selectedPaths.isNotEmpty;

    // ── فيديو: بطاقة الفيديو نفسها (صورة مصغّرة + مدة + تقدّم المشاهدة) ──
    if (file.isVideo) {
      final v = _videoFor(file);
      return VideoCard(
        video: v,
        isSelected: selected,
        isPlaying: v.path == _playingPath,
        onTap: selectionMode ? () => _toggleSelect(file) : () => _play(v),
        onLongPress: () => _toggleSelect(file),
        onMoreTap: selectionMode ? null : () => showClipOptionsSheet(context, v),
      );
    }

    // ── ترجمة أو ملف آخر: بطاقة بنفس الشكل ──
    final isSub = file.isSubtitle;
    final icon =
        isSub ? Icons.subtitles_rounded : Icons.insert_drive_file_rounded;
    final iconBg = isSub ? cs.tertiaryContainer : cs.surfaceContainerHighest;
    final iconFg = isSub ? cs.onTertiaryContainer : cs.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: selected ? cs.primaryContainer : cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _toggleSelect(file),
          onLongPress: () => _toggleSelect(file),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
            child: Row(children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, color: iconFg, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(file.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 4),
                    Text('${file.ext.toUpperCase()} · ${file.formattedSize}',
                        style: TextStyle(
                            fontSize: 11, color: cs.onSurfaceVariant)),
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check_circle_rounded, color: cs.primary),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomActions(StreamStrings s, ColorScheme cs) {
    final videoCount = _selectedVideosCount;
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHigh,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            _actionButton(
              icon: Icons.drive_file_rename_outline_rounded,
              label: s.batchRenameAction,
              onTap: _openRenameDialog,
              cs: cs,
            ),
            const SizedBox(width: 8),
            _actionButton(
              icon: Icons.merge_type_rounded,
              label: s.batchMergeAction(videoCount),
              onTap: videoCount > 0 ? _mergeSelected : null,
              cs: cs,
              primary: true,
            ),
            const SizedBox(width: 8),
            _actionButton(
              icon: Icons.delete_rounded,
              label: s.delete,
              onTap: _deleteSelected,
              cs: cs,
              danger: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    required ColorScheme cs,
    bool primary = false,
    bool danger = false,
  }) {
    final bg = primary
        ? cs.primary
        : danger
            ? cs.errorContainer
            : cs.surfaceContainerHighest;
    final fg = primary
        ? cs.onPrimary
        : danger
            ? cs.onErrorContainer
            : cs.onSurfaceVariant;
    return Expanded(
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Opacity(
            opacity: onTap == null ? 0.4 : 1.0,
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.center,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, color: fg, size: 20),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: fg,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(StreamStrings s, ColorScheme cs) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: cs.secondaryContainer,
                borderRadius: BorderRadius.circular(32),
              ),
              child: Icon(Icons.folder_open_rounded,
                  size: 46, color: cs.onSecondaryContainer),
            ),
            const SizedBox(height: 20),
            Text(s.folderEmpty,
                style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(s.folderEmptyHint,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: cs.onSurfaceVariant, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildError(StreamStrings s, ColorScheme cs) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline_rounded, size: 56, color: cs.error),
            const SizedBox(height: 16),
            Text(_error ?? '',
                textAlign: TextAlign.center,
                style: TextStyle(color: cs.onSurfaceVariant)),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(s.retryButton),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════ حوار إعادة التسمية بنمط ═══════════════════════

/// يعيد فتح شاشة المجلد بعد إغلاق (أو تصغير) المشغّل الذي بدأ منها، ويزيلها
/// إن عاد المشغّل كاملاً (حتى لا تغطّيه).
class _ReturnToFolder {
  static _ReturnToFolder? _active;

  final NavigatorState nav;
  final PlayerProvider player;
  final String path;
  final String name;
  bool _sawFull = false;
  MaterialPageRoute<void>? _route;
  bool _scheduled = false;

  _ReturnToFolder._(this.nav, this.player, this.path, this.name) {
    player.addListener(_onChange);
  }

  static void arm(NavigatorState nav, PlayerProvider player, String path,
      String name) {
    _active?._dispose();
    _active = _ReturnToFolder._(nav, player, path, name);
  }

  bool get _full =>
      !player.isHidden && !player.isMini && player.currentVideo != null;
  bool get _closed => player.isHidden || player.currentVideo == null;

  void _onChange() {
    if (_scheduled) return;
    _scheduled = true;
    // ننفّذ بعد انتهاء الإطار الحالي لتفادي تعديل المسارات أثناء البناء.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      _evaluate();
    });
  }

  void _evaluate() {
    if (!nav.mounted) {
      _dispose();
      return;
    }
    if (_full) {
      _sawFull = true;
      final r = _route;
      if (r != null && r.isActive) nav.removeRoute(r);
      _route = null;
      return;
    }
    if (!_sawFull) return; // المشغّل لم يظهر بعد (أثناء التهيئة)
    if (_route == null) {
      _route = MaterialPageRoute<void>(
        builder: (_) => FolderFilesScreen(folderPath: path, folderName: name),
      );
      nav.push(_route!);
    }
    if (_closed) _dispose(); // أُغلق نهائياً: انتهت المهمة
  }

  void _dispose() {
    player.removeListener(_onChange);
    if (identical(_active, this)) _active = null;
  }
}

class RenameApplyResult {
  final List<RenamePreview> previews;
  const RenameApplyResult(this.previews);
}

class _RenamePatternDialog extends StatefulWidget {
  final List<FolderFile> files;
  final StreamStrings s;
  const _RenamePatternDialog({required this.files, required this.s});

  @override
  State<_RenamePatternDialog> createState() => _RenamePatternDialogState();
}

class _RenamePatternDialogState extends State<_RenamePatternDialog> {
  late final TextEditingController _ctrl;
  String _pattern = '{name}';
  List<RenamePreview> _previews = const [];

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: _pattern);
    _rebuild();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _rebuild() {
    final previews = BatchRenameService.preview(
      files: widget.files,
      nameBuilder: (file, index) => BatchRenameService.formatName(
        pattern: _ctrl.text,
        originalBase: file.baseName,
        index: index,
        ext: file.ext,
      ),
    );
    setState(() => _previews = previews);
  }

  void _applyPreset(String preset) {
    _ctrl.text = preset;
    _pattern = preset;
    _rebuild();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final cs = Theme.of(context).colorScheme;
    final conflicting = _previews.where((p) => p.conflict).length;
    final canApply = _previews.any((p) => p.canRename) && conflicting == 0;

    return AlertDialog(
      title: Text(s.renameBatchTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _presetChip('{name}', s.presetKeepName),
                _presetChip('{n:02d} - {name}', s.presetNumberedName),
                _presetChip('{season}{episode}', s.presetSeasonEpisode),
                _presetChip('{name} - {n:02d}', s.presetNameNumbered),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              onChanged: (_) => _rebuild(),
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              decoration: InputDecoration(
                labelText: s.renamePatternLabel,
                helperText: s.renamePatternHelp,
                helperMaxLines: 3,
                helperStyle:
                    TextStyle(color: cs.onSurfaceVariant, fontSize: 11),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              height: 220,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _previews.length,
                itemBuilder: (_, i) {
                  final p = _previews[i];
                  final willChange = p.canRename;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Icon(
                          p.conflict
                              ? Icons.warning_rounded
                              : willChange
                                  ? Icons.arrow_forward_rounded
                                  : Icons.check_rounded,
                          size: 16,
                          color: p.conflict
                              ? cs.error
                              : willChange
                                  ? cs.primary
                                  : cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            p.file.name,
                            style: TextStyle(
                                fontSize: 11,
                                color: cs.onSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (willChange || p.conflict) ...[
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_right_rounded,
                              size: 14, color: cs.onSurfaceVariant),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              p.newName,
                              style: TextStyle(
                                fontSize: 11,
                                color:
                                    p.conflict ? cs.error : cs.primary,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
            if (conflicting > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  s.renameBatchConflictWarning(conflicting),
                  style: TextStyle(color: cs.error, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.cancel)),
        FilledButton(
          onPressed: canApply
              ? () => Navigator.pop(
                  context, RenameApplyResult(_previews))
              : null,
          child: Text(s.renameBatchApply),
        ),
      ],
    );
  }

  Widget _presetChip(String pattern, String label) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _applyPreset(pattern),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: _pattern == pattern
              ? Theme.of(context).colorScheme.primaryContainer
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(label, style: const TextStyle(fontSize: 11)),
      ),
    );
  }
}