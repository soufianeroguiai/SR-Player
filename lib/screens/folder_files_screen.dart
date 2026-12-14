import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/stream_strings.dart';
import '../models/folder_file.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../services/batch_rename_service.dart';
import '../services/folder_scan_service.dart';
import '../services/player_control_service.dart';
import '../services/trash_service.dart';
import '../services/smart_rename_service.dart';
import '../widgets/video_actions.dart';
import '../widgets/video_card.dart';
import 'batch_rename_screen.dart';
import 'info_screen.dart';
import 'subtitle_studio_screen.dart';
import 'subtitle_editor_screen.dart';

class FolderFilesScreen extends StatefulWidget {
  final String folderPath;
  final String folderName;

  final VoidCallback? onClose;
  final ValueNotifier<bool>? selectionNotifier;

  final void Function(VideoItem video)? onVideoMore;
  final FutureOr<void> Function(List<VideoItem> videos)? onAddToPlaylist;
  final FutureOr<void> Function(List<VideoItem> videos)? onRename;
  final FutureOr<void> Function(List<VideoItem> videos, {required bool move})?
      onTransfer;

  const FolderFilesScreen({
    super.key,
    required this.folderPath,
    required this.folderName,
    this.onClose,
    this.selectionNotifier,
    this.onVideoMore,
    this.onAddToPlaylist,
    this.onRename,
    this.onTransfer,
  });

  @override
  State<FolderFilesScreen> createState() => FolderFilesScreenState();
}

class FolderFilesScreenState extends State<FolderFilesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _query = '';
  bool _searching = false;
  bool _pairTried = false;

  bool get hasSelection => _selectedPaths.isNotEmpty;

  void clearSelection() {
    if (_selectedPaths.isNotEmpty) setState(() => _selectedPaths.clear());
  }

  List<FolderFile> get _visible => _query.isEmpty
      ? _files
      : _files
          .where((f) => f.name.toLowerCase().contains(_query.toLowerCase()))
          .toList();

  void _back() {
    if (_searching) {
      _closeSearch();
      return;
    }
    if (widget.onClose != null) {
      widget.onClose!();
    } else {
      Navigator.maybePop(context);
    }
  }

  void _openSearch() {
    setState(() => _searching = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _searchCtrl.clear();
    _searchFocus.unfocus();
    setState(() {
      _query = '';
      _searching = false;
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    final n = widget.selectionNotifier;
    WidgetsBinding.instance.addPostFrameCallback((_) => n?.value = false);
    super.dispose();
  }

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
    PlayerControlService.pendingQueue = queue;
    if (queue != null) {
      Future.delayed(const Duration(seconds: 6), () {
        PlayerControlService.pendingQueue = null;
      });
    }
    context.read<PlayerProvider>().openVideo(v);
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

  List<FolderFile> get _selectedSubtitleFiles =>
      _selectedFiles.where((f) => f.isSubtitle).toList();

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
        _selectedPaths.removeWhere((p) => !_files.any((f) => f.path == p));
      });
      if (!_pairTried) {
        _pairTried = true;
        unawaited(_autoPairSilently());
      }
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

  Future<void> _autoPairSilently() async {
    if (!context.read<SettingsProvider>().autoPairSubtitles) return;
    final pairs = FolderScanService.pairVideosAndSubtitles(_files);
    if (pairs.isEmpty) return;
    final previews = BatchRenameService.autoPairPreviews(
      pairs.map((p) => (video: p.video, subtitle: p.subtitle)).toList(),
    ).where((p) => !p.conflict).toList();
    if (previews.isEmpty) return;
    final result = await BatchRenameService.renameBatch(previews);
    if (!mounted || result.success == 0) return;
    final s = StreamStrings.of(context);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(s.autoPairDone(result.success))));
  }

  String? _extractEpisodeTag(String fileName) {
    final num = SmartRenameService.extractEpisodeNumber(fileName);
    return num != null ? 'EP$num' : null;
  }

  Map<String, String> _buildPrematchedSubs(
    List<VideoItem> videos,
    List<FolderFile> selectedSubs,
  ) {
    final map = <String, String>{};
    final folderSubs = _files.where((f) => f.isSubtitle).toList();
    final candidateSubs = selectedSubs.isNotEmpty ? selectedSubs : folderSubs;
    if (candidateSubs.isEmpty) return map;

    final videoFolderFiles = videos
        .map((v) => _files.firstWhere(
              (f) => f.path == v.path,
              orElse: () => FolderFile(
                path: v.path,
                name: v.name,
                baseName: v.name.replaceAll(RegExp(r'\.[^.]+$'), ''),
                ext: v.extension,
                kind: FolderFileKind.video,
                size: v.size,
                modified: v.modified,
              ),
            ))
        .toList();

    final pairs = FolderScanService.pairVideosAndSubtitles(
      [...videoFolderFiles, ...candidateSubs],
    );
    for (final p in pairs) {
      if (candidateSubs.any((s) => s.path == p.subtitle.path)) {
        map[p.video.path] = p.subtitle.path;
      }
    }

    final used = map.values.toSet();
    for (final v in videos) {
      if (map.containsKey(v.path)) continue;
      final vTag = _extractEpisodeTag(v.name);
      if (vTag == null) continue;
      for (final sub in candidateSubs) {
        if (used.contains(sub.path)) continue;
        if (_extractEpisodeTag(sub.name) == vTag) {
          map[v.path] = sub.path;
          used.add(sub.path);
          break;
        }
      }
    }

    if (selectedSubs.isNotEmpty && selectedSubs.length == videos.length) {
      for (var i = 0; i < videos.length; i++) {
        map.putIfAbsent(videos[i].path, () => selectedSubs[i].path);
      }
    }

    return map;
  }

  Future<void> _mergeSelected() async {
    final videos = _selectedVideoItems;
    if (videos.isEmpty) {
      final s = StreamStrings.of(context);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(s.mergeNoVideosSelected)));
      return;
    }

    final prematched = _buildPrematchedSubs(videos, _selectedSubtitleFiles);

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SubtitleStudioScreen(
          videos: videos,
          prematchedSubtitles: prematched,
        ),
      ),
    );
    if (!mounted) return;
    await _load();
  }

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
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error))),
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

  @override
  Widget build(BuildContext context) {
    final s = StreamStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final selectionMode = _selectedPaths.isNotEmpty;
    _playingPath =
        context.select<PlayerProvider, String?>((p) => p.currentVideo?.path);
    final notifier = widget.selectionNotifier;
    if (notifier != null && notifier.value != selectionMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) notifier.value = selectionMode;
      });
    }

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
                      onRefresh: () {
                        _pairTried = false;
                        return _load();
                      },
                      child: _buildContent(s, cs),
                    ),
      bottomNavigationBar: selectionMode ? _buildBottomActions(s, cs) : null,
    );
  }

  Widget _buildContent(StreamStrings s, ColorScheme cs) {
    final items = _visible;
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (items.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(40),
              child: Center(
                child: Text(s.actNoResults,
                    style: TextStyle(color: cs.onSurfaceVariant)),
              ),
            ),
          )
        else if (_grid)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 100),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.72,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
              ),
              delegate: SliverChildBuilderDelegate(
                (_, i) => _buildGridItem(items[i], s, cs),
                childCount: items.length,
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.only(top: 4, bottom: 100),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) => _buildFileTile(items[i], s, cs),
                childCount: items.length,
              ),
            ),
          ),
      ],
    );
  }

  Widget _topActionCapsule(StreamStrings s, ColorScheme cs) {
    Widget capsuleIcon({
      required IconData icon,
      required String tooltip,
      required VoidCallback onTap,
    }) {
      return Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Center(
              child: Icon(icon, size: 20, color: cs.onSurfaceVariant),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          capsuleIcon(
            icon: Icons.search_rounded,
            tooltip: s.actSearch,
            onTap: _openSearch,
          ),
          capsuleIcon(
            icon: Icons.sort_rounded,
            tooltip: s.actSort,
            onTap: () => _showSortSheet(s, cs),
          ),
          capsuleIcon(
            icon: _grid ? Icons.view_list_rounded : Icons.grid_view_rounded,
            tooltip: _grid ? s.actList : s.actGrid,
            onTap: _toggleGrid,
          ),
        ],
      ),
    );
  }

  AppBar _buildAppBar(StreamStrings s, ColorScheme cs) {
    return AppBar(
      leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded), onPressed: _back),
      title: _searching
          ? Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded,
                      size: 20, color: cs.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      focusNode: _searchFocus,
                      textInputAction: TextInputAction.search,
                      onChanged: (v) => setState(() => _query = v.trim()),
                      decoration: InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        hintText: s.actSearch,
                        hintStyle: TextStyle(color: cs.onSurfaceVariant),
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                      child: Icon(Icons.close_rounded,
                          size: 18, color: cs.onSurfaceVariant),
                    ),
                ],
              ),
            )
          : Text(widget.folderName,
              maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: _searching
          ? [
              IconButton(
                tooltip: s.cancel,
                icon: const Icon(Icons.close_rounded),
                onPressed: _closeSearch,
              ),
              const SizedBox(width: 4),
            ]
          : [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: _topActionCapsule(s, cs),
              ),
            ],
    );
  }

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
            : () => widget.onVideoMore != null
                ? widget.onVideoMore!(v)
                : VideoActions.showOptions(context, v,
                    onPlay: () => _play(v), onChanged: _afterChange),
      );
    }
    return _otherFileCard(file, selected, cs);
  }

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
            : () => widget.onVideoMore != null
                ? widget.onVideoMore!(v)
                : VideoActions.showOptions(context, v,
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
          onTap: () {
            if (isSub && !selected && _selectedPaths.isEmpty) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SubtitleEditorScreen(
                    filePath: file.path,
                    fileName: file.name,
                  ),
                ),
              ).then((_) => _load());
            } else {
              _toggleSelect(file);
            }
          },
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

  Widget _buildBottomActions(StreamStrings s, ColorScheme cs) {
    final lib = context.read<LibraryProvider>();
    final vids = _selectedVideoItems;
    final allFav = vids.isNotEmpty && vids.every((v) => lib.isFavorite(v.path));

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
        child: Material(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(28),
          elevation: 3,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _selectionActionItem(
                  cs: cs,
                  icon: Symbols.playlist_add_rounded,
                  label: 'Playlist',
                  onTap: () async {
                    if (vids.isEmpty) return;
                    setState(() => _selectedPaths.clear());
                    await widget.onAddToPlaylist?.call(vids);
                  },
                ),
                _selectionActionItem(
                  cs: cs,
                  icon: Symbols.subtitles_rounded,
                  label: 'Merge',
                  onTap: vids.isEmpty ? () {} : _mergeSelected,
                ),
                _selectionActionItem(
                  cs: cs,
                  icon: Symbols.drive_file_rename_outline_rounded,
                  label: 'Rename',
                  onTap: () async {
                    final allVideos = _selectedFiles.every((f) => f.isVideo);
                    if (allVideos && widget.onRename != null && vids.isNotEmpty) {
                      setState(() => _selectedPaths.clear());
                      await widget.onRename!(vids);
                      await _load();
                    } else {
                      await _openRenameDialog();
                    }
                  },
                ),
                _selectionActionItem(
                  cs: cs,
                  icon: Symbols.more_horiz_rounded,
                  label: 'More',
                  onTap: () => _showMoreSheet(s, cs, allFav: allFav, vids: vids),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMoreSheet(
    StreamStrings s,
    ColorScheme cs, {
    required bool allFav,
    required List<VideoItem> vids,
  }) {
    final lib = context.read<LibraryProvider>();
    final hasVideos = vids.isNotEmpty;
    final isSingleVideo = vids.length == 1 && _selectedFiles.length == 1;

    Widget tile(IconData icon, String label, VoidCallback? onTap,
        {Color? color}) {
      return ListTile(
        enabled: onTap != null,
        leading: Icon(icon, color: color),
        title: Text(label, style: TextStyle(color: color)),
        onTap: onTap == null
            ? null
            : () {
                Navigator.pop(context);
                onTap();
              },
      );
    }

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              tile(Symbols.play_arrow_rounded, 'Play',
                  hasVideos ? _playSelected : null),
              tile(
                allFav
                    ? Symbols.favorite_rounded
                    : Symbols.favorite_border_rounded,
                'Favorites',
                hasVideos
                    ? () async {
                        setState(() => _selectedPaths.clear());
                        final makeFav =
                            !vids.every((v) => lib.isFavorite(v.path));
                        for (final v in vids) {
                          if (makeFav != lib.isFavorite(v.path)) {
                            await lib.toggleFavorite(v.path);
                          }
                        }
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text(makeFav
                              ? 'Added ${vids.length} to favorites'
                              : 'Removed ${vids.length} from favorites'),
                        ));
                      }
                    : null,
              ),
              tile(Symbols.share_rounded, 'Share', () {
                final files = _selectedFiles.map(_videoFor).toList();
                setState(() => _selectedPaths.clear());
                VideoActions.shareVideos(files);
              }),
              if (widget.onTransfer != null) ...[
                tile(
                    Symbols.drive_file_move_rounded,
                    'Move',
                    hasVideos
                        ? () async {
                            setState(() => _selectedPaths.clear());
                            await widget.onTransfer!(vids, move: true);
                            await _load();
                          }
                        : null),
                tile(
                    Symbols.file_copy_rounded,
                    'Copy',
                    hasVideos
                        ? () async {
                            setState(() => _selectedPaths.clear());
                            await widget.onTransfer!(vids, move: false);
                            await _load();
                          }
                        : null),
              ],
              tile(
                  Symbols.visibility_off_rounded,
                  'Hide',
                  hasVideos
                      ? () async {
                          await VideoActions.hideMany(context, vids);
                          await _afterChange();
                        }
                      : null),
              tile(Symbols.subtitles_rounded, 'Merge subtitles',
                  hasVideos ? _mergeSelected : null),
              tile(Symbols.delete_rounded, 'Delete', _deleteSelected,
                  color: cs.error),
              if (isSingleVideo)
                tile(Symbols.info_rounded, 'File Information', () {
                  final v = vids.first;
                  setState(() => _selectedPaths.clear());
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => InfoScreen(video: v)));
                }),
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
    required VoidCallback onTap,
    bool active = false,
  }) {
    final fg = active ? cs.primary : cs.onSurface;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: fg, size: 22),
            const SizedBox(height: 3),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 11.5,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                )),
          ]),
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
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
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
