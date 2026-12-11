import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../l10n/stream_strings.dart';
import '../models/folder_file.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../widgets/clip_menu.dart';
import '../widgets/video_actions.dart';
import '../widgets/video_card.dart';
import '../services/player_control_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/batch_rename_service.dart';
import '../services/folder_scan_service.dart';
import '../services/trash_service.dart';
import 'batch_rename_screen.dart';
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

  Map<String, VideoItem> _libMap = {};
  final Map<String, VideoItem> _videoCache = {};
  String? _playingPath;
  bool _grid = false;

  VideoItem _videoFor(FolderFile f) => _videoCache.putIfAbsent(
        f.path,
        () =>
            _libMap[f.path] ??
            VideoItem.fromPath(
                path: f.path, size: f.size, modified: f.modified),
      );

  Future<void> _play(VideoItem v, {List<VideoItem>? queue}) async {
    await context.read<LibraryProvider>().addRecent(v.path);
    if (!mounted) return;
    final nav = Navigator.of(context);
    final provider = context.read<PlayerProvider>();
    // قائمة تشغيل مخصّصة (الفيديوهات المحددة فقط)؛ تُلتقط عند تهيئة المشغّل.
    PlayerControlService.pendingQueue = queue;
    if (queue != null) {
      Future.delayed(const Duration(seconds: 6), () {
        PlayerControlService.pendingQueue = null;
      });
    }
    provider.openVideo(v);
    _ReturnToFolder.arm(nav, provider, widget.folderPath, widget.folderName);
    Navigator.pop(context);
  }

  @override
  void initState() {
    super.initState();
    _load();
    SharedPreferences.getInstance().then((p) {
      final g = p.getBool('folder_files_grid') ?? false;
      if (mounted && g != _grid) setState(() => _grid = g);
    });
  }

  Future<void> _toggleGrid() async {
    setState(() => _grid = !_grid);
    final p = await SharedPreferences.getInstance();
    await p.setBool('folder_files_grid', _grid);
  }

  List<VideoItem> get _selectedVideoItems =>
      _selectedFiles.where((f) => f.isVideo).map(_videoFor).toList();

  Future<void> _playSelected() async {
    final vids = _selectedVideoItems;
    if (vids.isEmpty) return;
    setState(() => _selectedPaths.clear());
    await _play(vids.first, queue: vids.length > 1 ? vids : null);
  }

  Future<void> _afterChange() async {
    if (!mounted) return;
    setState(() => _selectedPaths.clear());
    await _load();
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
        _selectedPaths
            .removeWhere((p) => !_files.any((f) => f.path == p));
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

  // ═══════════════════ إعادة تسمية جماعية (تفتح الشاشة الجديدة) ═══════════════════

  Future<void> _openRenameDialog() async {
    final selected = _selectedFiles;
    if (selected.isEmpty) return;

    final s = StreamStrings.of(context);
    final videos = selected.map(_videoFor).toList();

    final result = await Navigator.push<List<VideoItem>>(
      context,
      MaterialPageRoute(
        builder: (_) => BatchRenameScreen(videos: videos),
      ),
    );

    if (!mounted) return;
    setState(() => _selectedPaths.clear());
    await _load();
    if (!mounted) return;
    if (result != null && result.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.renameBatchDone(result.length))),
      );
    }
  }

  // ═══════════════════ ربط تلقائي (لم يتغير) ═══════════════════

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
                                    : Theme.of(ctx).colorScheme.primary,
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ═══════════════════ دمج (لم يتغير) ═══════════════════

  Future<void> _mergeSelected() async {
    final selected = _selectedFiles;
    final selectedVideos = selected.where((f) => f.isVideo).toList();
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

  // ═══════════════════ حذف (لم يتغير) ═══════════════════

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
    final moved = await TrashService.instance.moveManyToTrash(toTrash);
    if (!mounted) return;
    await context.read<LibraryProvider>().scan();
    if (!mounted) return;
    setState(() => _selectedPaths.clear());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.deleteSelectedDone(moved.length))),
    );
    await _load();
  }

  // ═══════════════════ البناء ═══════════════════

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
                      child: _buildContent(s, cs),
                    ),
      bottomNavigationBar:
          selectionMode ? _buildBottomActions(s, cs) : null,
    );
  }

  Widget _buildContent(StreamStrings s, ColorScheme cs) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(child: _buildHeader(s, cs)),
        if (_grid)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 100),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.72,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              delegate: SliverChildBuilderDelegate(
                (_, i) => _buildGridItem(_files[i], s, cs),
                childCount: _files.length,
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 100),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) => _buildFileTile(_files[i], s, cs),
                childCount: _files.length,
              ),
            ),
          ),
      ],
    );
  }

  // ── شريط علوي عادي: اسم المجلد + قائمة ⋮ (الربط التلقائي وتحديد الكل) ──
  AppBar _buildAppBar(StreamStrings s, ColorScheme cs) {
    final hasVideos = _files.any((f) => f.isVideo);
    final hasSubs = _files.any((f) => f.isSubtitle);
    return AppBar(
      title: Text(widget.folderName, maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: (v) {
            if (v == 'pair') {
              _autoPair();
            } else if (v == 'all') {
              _selectAll();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'all',
              child: Row(children: [
                const Icon(Icons.select_all_rounded, size: 20),
                const SizedBox(width: 12),
                Text(s.actSelectAll),
              ]),
            ),
            PopupMenuItem(
              value: 'pair',
              enabled: hasVideos && hasSubs,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(children: [
                    const Icon(Icons.link_rounded, size: 20),
                    const SizedBox(width: 12),
                    Flexible(child: Text(s.actAutoPairTitle)),
                  ]),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 32, top: 2),
                    child: Text(s.actAutoPairHint,
                        maxLines: 4,
                        style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── شريط التحديد (أسلوب المكتبة: زوايا سفلية مستديرة) ──
  AppBar _buildSelectionAppBar(StreamStrings s, ColorScheme cs) {
    final all = _selectedPaths.length == _files.length;
    return AppBar(
      backgroundColor: cs.primaryContainer,
      foregroundColor: cs.onPrimaryContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      title: Text(
        s.batchSelectedCount(_selectedFiles.length, _files.length),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      leading: IconButton(
          icon: const Icon(Icons.close_rounded), onPressed: _deselectAll),
      actions: [
        IconButton(
          icon: Icon(all ? Icons.deselect_rounded : Icons.select_all_rounded),
          tooltip: all ? s.batchSelectNone : s.batchSelectAll,
          onPressed: all ? _deselectAll : _selectAll,
        ),
      ],
    );
  }

  // ── رأس القائمة: عدّادات + زرا العرض الشبكي والفرز (كالمكتبة) ──
  Widget _buildHeader(StreamStrings s, ColorScheme cs) {
    final videos = _files.where((f) => f.isVideo).length;
    final subs = _files.where((f) => f.isSubtitle).length;

    Widget count(IconData icon, int n) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: cs.onSurfaceVariant),
            const SizedBox(width: 6),
            Text('$n',
                style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
          ]),
        );

    Widget pill(IconData icon, String tip, VoidCallback onTap) => Tooltip(
          message: tip,
          child: Material(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: SizedBox(
                width: 44,
                height: 38,
                child: Icon(icon, size: 22, color: cs.onSurfaceVariant),
              ),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(children: [
        count(Icons.video_library_rounded, videos),
        if (subs > 0) ...[
          const SizedBox(width: 8),
          count(Icons.subtitles_rounded, subs),
        ],
        const Spacer(),
        pill(_grid ? Icons.view_list_rounded : Icons.grid_view_rounded,
            _grid ? s.actList : s.actGrid, _toggleGrid),
        const SizedBox(width: 8),
        pill(Icons.sort_rounded, s.actSort, () => _showSortSheet(s, cs)),
      ]),
    );
  }

  void _showSortSheet(StreamStrings s, ColorScheme cs) {
    Widget opt(String key, IconData icon, String label) {
      final active = _sortBy == key;
      return ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        leading: Icon(icon, color: active ? cs.primary : cs.onSurfaceVariant),
        title: Text(label,
            style: TextStyle(
                fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                color: active ? cs.primary : cs.onSurface)),
        trailing: active
            ? Icon(
                _sortDesc
                    ? Icons.arrow_downward_rounded
                    : Icons.arrow_upward_rounded,
                color: cs.primary)
            : null,
        onTap: () {
          Navigator.pop(context);
          _toggleSort(key);
        },
      );
    }

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            opt('name', Icons.sort_by_alpha_rounded, s.sortByName),
            opt('date', Icons.calendar_today_rounded, s.sortByDate),
            opt('size', Icons.data_usage_rounded, s.sortBySize),
            opt('kind', Icons.category_rounded, s.sortByKind),
          ]),
        ),
      ),
    );
  }

  // ── عنصر القائمة ──
  Widget _buildFileTile(FolderFile file, StreamStrings s, ColorScheme cs) {
    final selected = _selectedPaths.contains(file.path);
    final selectionMode = _selectedPaths.isNotEmpty;

    if (file.isVideo) {
      final v = _videoFor(file);
      return VideoCard(
        video: v,
        isSelected: selected,
        selectionMode: selectionMode,
        isPlaying: v.path == _playingPath,
        onTap: selectionMode ? () => _toggleSelect(file) : () => _play(v),
        onLongPress: () => _toggleSelect(file),
        onMoreTap: selectionMode
            ? null
            : () => VideoActions.showOptions(context, v,
                onPlay: () => _play(v), onChanged: _afterChange),
      );
    }
    return _otherFileCard(file, selected, cs);
  }

  // ── عنصر الشبكة ──
  Widget _buildGridItem(FolderFile file, StreamStrings s, ColorScheme cs) {
    final selected = _selectedPaths.contains(file.path);
    final selectionMode = _selectedPaths.isNotEmpty;
    if (file.isVideo) {
      final v = _videoFor(file);
      return VideoGridCard(
        video: v,
        isSelected: selected,
        selectionMode: selectionMode,
        isPlaying: v.path == _playingPath,
        onTap: selectionMode ? () => _toggleSelect(file) : () => _play(v),
        onLongPress: () => _toggleSelect(file),
        onMoreTap: selectionMode
            ? null
            : () => VideoActions.showOptions(context, v,
                onPlay: () => _play(v), onChanged: _afterChange),
      );
    }
    return _otherFileCard(file, selected, cs, grid: true);
  }

  Widget _otherFileCard(FolderFile file, bool selected, ColorScheme cs,
      {bool grid = false}) {
    final isSub = file.isSubtitle;
    final icon =
        isSub ? Icons.subtitles_rounded : Icons.insert_drive_file_rounded;
    final iconBg = isSub ? cs.tertiaryContainer : cs.surfaceContainerHighest;
    final iconFg = isSub ? cs.onTertiaryContainer : cs.onSurfaceVariant;
    final meta = '${file.ext.toUpperCase()} · ${file.formattedSize}';

    final body = grid
        ? Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                    color: iconBg, borderRadius: BorderRadius.circular(20)),
                child: Icon(icon, color: iconFg, size: 30),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(file.name,
                    maxLines: 3,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w500)),
              ),
              const SizedBox(height: 4),
              Text(meta,
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
            ],
          )
        : Row(children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                  color: iconBg, borderRadius: BorderRadius.circular(18)),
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
                  Text(meta,
                      style:
                          TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                ],
              ),
            ),
            if (selected) Icon(Icons.check_circle_rounded, color: cs.primary),
          ]);

    return Padding(
      padding: grid
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: selected ? cs.primaryContainer : cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _toggleSelect(file),
          onLongPress: () => _toggleSelect(file),
          child: Padding(
            padding: grid
                ? const EdgeInsets.all(8)
                : const EdgeInsets.fromLTRB(8, 8, 12, 8),
            child: body,
          ),
        ),
      ),
    );
  }

  // ── شريط الإجراءات السفلي عند التحديد ──
  Widget _buildBottomActions(StreamStrings s, ColorScheme cs) {
    final videoCount = _selectedVideosCount;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
        child: Material(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(28),
          elevation: 3,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            child: Row(children: [
              _selectionActionItem(
                cs: cs,
                icon: Icons.play_arrow_rounded,
                label: s.actPlaySelected,
                onTap: videoCount > 0 ? _playSelected : null,
              ),
              _selectionActionItem(
                cs: cs,
                icon: Icons.favorite_border_rounded,
                label: s.actFavorite.split(' ').last,
                onTap: videoCount > 0
                    ? () async {
                        await VideoActions.toggleFavorites(
                            context, _selectedVideoItems);
                        if (mounted) setState(() => _selectedPaths.clear());
                      }
                    : null,
              ),
              _selectionActionItem(
                cs: cs,
                icon: Icons.share_rounded,
                label: s.actShare,
                onTap: () => VideoActions.shareVideos(
                    _selectedFiles.map(_videoFor).toList()),
              ),
              _selectionActionItem(
                cs: cs,
                icon: Icons.delete_outline_rounded,
                label: s.actDelete,
                onTap: _deleteSelected,
                color: cs.error,
              ),
              _selectionActionItem(
                cs: cs,
                icon: Icons.more_horiz_rounded,
                label: s.actMore,
                onTap: () => _showMoreSheet(s, cs),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  void _showMoreSheet(StreamStrings s, ColorScheme cs) {
    final videoCount = _selectedVideosCount;
    Widget tile(IconData icon, String label, VoidCallback? onTap,
        {String? sub}) {
      return ListTile(
        enabled: onTap != null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
              color: cs.secondaryContainer,
              borderRadius: BorderRadius.circular(14)),
          child: Icon(icon, color: cs.onSecondaryContainer),
        ),
        title: Text(label),
        subtitle: sub == null ? null : Text(sub),
        onTap: onTap == null
            ? null
            : () {
                Navigator.pop(context);
                onTap();
              },
      );
    }

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              tile(Icons.playlist_add_rounded, s.actAddToPlaylist,
                  videoCount > 0
                      ? () => VideoActions.showAddToPlaylist(
                          context, _selectedVideoItems)
                      : null),
              tile(Icons.drive_file_rename_outline_rounded, s.batchRenameAction,
                  _openRenameDialog),
              tile(Icons.merge_type_rounded, s.batchMergeAction(videoCount),
                  videoCount > 0 ? _mergeSelected : null),
              tile(Icons.visibility_off_rounded, s.actHide, videoCount > 0
                  ? () async {
                      await VideoActions.hideMany(context, _selectedVideoItems);
                      await _afterChange();
                    }
                  : null),
              tile(Icons.select_all_rounded, s.actSelectAll, _selectAll),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _selectionActionItem({
    required ColorScheme cs,
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    Color? color,
  }) {
    final fg = color ?? cs.onSurface;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? 0.4 : 1.0,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: fg, size: 24),
              const SizedBox(height: 3),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: fg, fontSize: 11, fontWeight: FontWeight.w500)),
            ]),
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

// ═══════════════════ إعادة فتح الشاشة بعد إغلاق المشغّل (لم يتغير) ═══════════════════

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
    if (!_sawFull) return;
    if (_route == null) {
      _route = MaterialPageRoute<void>(
        builder: (_) => FolderFilesScreen(
            folderPath: path, folderName: name),
      );
      nav.push(_route!);
    }
    if (_closed) _dispose();
  }

  void _dispose() {
    player.removeListener(_onChange);
    if (identical(_active, this)) _active = null;
  }
}