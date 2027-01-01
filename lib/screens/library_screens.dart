import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../l10n/view_strings.dart';
import '../models/models.dart';
import '../models/playlist.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/common.dart';

// ───────── favorites screen ─────────

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  String _sortBy = 'default';
  bool _desc = false;
  late bool _grid;
  late int _cols;

  @override
  void initState() {
    super.initState();
    final s = context.read<SettingsProvider>();
    _grid = s.libraryGridView;
    _cols = s.gridColumns;
  }

  void _showSort() {
    final v = ViewStrings.of(context);
    showSortSheet(
      context,
      title: v.sortTitle,
      fields: [
        SortField('default', v.fieldDefault, Symbols.restart_alt_rounded),
        SortField('name', v.fieldName, Symbols.sort_by_alpha_rounded),
        SortField('date', v.fieldDate, Symbols.calendar_today_rounded),
        SortField('duration', v.fieldDuration, Symbols.timelapse_rounded),
        SortField('size', v.fieldSize, Symbols.data_usage_rounded),
        SortField('type', v.fieldType, Symbols.category_rounded),
      ],
      current: _sortBy,
      desc: _desc,
      onChanged: (by, desc) => setState(() {
        _sortBy = by;
        _desc = desc;
      }),
    );
  }

  void _showView() {
    showViewSheet(
      context,
      title: ViewStrings.of(context).viewTitle,
      grid: _grid,
      columns: _cols,
      showColumns: true,
      onChanged: (g, c) => setState(() {
        _grid = g;
        _cols = c;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final v = ViewStrings.of(context);
    final lib = context.watch<LibraryProvider>();
    final currentVideoPath = context.watch<PlayerProvider>().currentVideo?.path;
    final videos = sortVideos(
      lib.allVideos.where((x) => lib.favoritePaths.contains(x.path)).toList(),
      _sortBy,
      _desc,
    );

    return Scaffold(
      body: Column(
        children: [
          ExpressiveHeader(
            title: t.favoritesTitle,
            actions: [
              if (videos.isNotEmpty)
                ActionCapsule(items: [
                  ActionCapsuleItem(
                    _grid ? Symbols.grid_view_rounded : Symbols.view_list_rounded,
                    v.viewTitle,
                    _showView,
                  ),
                  ActionCapsuleItem(
                      Symbols.sort_rounded, v.sortTitle, _showSort),
                ]),
            ],
          ),
          Expanded(
            child: videos.isEmpty
                ? ExpressiveEmpty(
                    icon: Symbols.favorite_rounded, message: t.noFavoriteVideos)
                : VideoCollectionView(
                    videos: videos,
                    currentPath: currentVideoPath,
                    grid: _grid,
                    columns: _cols,
                    onOpen: (video) {
                      context.read<PlayerProvider>().openVideo(video);
                      Navigator.pop(context);
                    },
                    onMore: (video) => showClipOptionsSheet(context, video),
                  ),
          ),
        ],
      ),
    );
  }
}

// ───────── recent screen ─────────

class RecentScreen extends StatefulWidget {
  const RecentScreen({super.key});

  @override
  State<RecentScreen> createState() => _RecentScreenState();
}

class _RecentScreenState extends State<RecentScreen> {
  String _sortBy = 'default';
  bool _desc = false;
  late bool _grid;
  late int _cols;

  @override
  void initState() {
    super.initState();
    final s = context.read<SettingsProvider>();
    _grid = s.libraryGridView;
    _cols = s.gridColumns;
  }

  void _showSort() {
    final v = ViewStrings.of(context);
    showSortSheet(
      context,
      title: v.sortTitle,
      fields: [
        SortField('default', v.fieldDefault, Symbols.restart_alt_rounded),
        SortField('name', v.fieldName, Symbols.sort_by_alpha_rounded),
        SortField('date', v.fieldDate, Symbols.calendar_today_rounded),
        SortField('duration', v.fieldDuration, Symbols.timelapse_rounded),
        SortField('size', v.fieldSize, Symbols.data_usage_rounded),
        SortField('type', v.fieldType, Symbols.category_rounded),
      ],
      current: _sortBy,
      desc: _desc,
      onChanged: (by, desc) => setState(() {
        _sortBy = by;
        _desc = desc;
      }),
    );
  }

  void _showView() {
    showViewSheet(
      context,
      title: ViewStrings.of(context).viewTitle,
      grid: _grid,
      columns: _cols,
      showColumns: true,
      onChanged: (g, c) => setState(() {
        _grid = g;
        _cols = c;
      }),
    );
  }

  List<VideoItem> _resolve(LibraryProvider lib) {
    final map = {for (final v in lib.allVideos) v.path: v};
    return lib.recentPaths
        .map((p) {
          if (map.containsKey(p)) return map[p]!;
          try {
            if (!File(p).existsSync()) return null;
            final stat = File(p).statSync();
            return VideoItem.fromPath(path: p, size: stat.size, modified: stat.modified);
          } catch (_) {
            return null;
          }
        })
        .whereType<VideoItem>()
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final lib = context.watch<LibraryProvider>();
    final currentVideoPath = context.watch<PlayerProvider>().currentVideo?.path;
    final v = ViewStrings.of(context);
    final videos = sortVideos(_resolve(lib), _sortBy, _desc);

    return Scaffold(
      body: Column(
        children: [
          ExpressiveHeader(
            title: t.queueLabel,
            actions: [
              if (videos.isNotEmpty)
                ActionCapsule(items: [
                  ActionCapsuleItem(
                    _grid ? Symbols.grid_view_rounded : Symbols.view_list_rounded,
                    v.viewTitle,
                    _showView,
                  ),
                  ActionCapsuleItem(Symbols.sort_rounded, v.sortTitle, _showSort),
                ]),
              if (videos.isNotEmpty)
                ExpressiveRoundButton(
                  icon: Symbols.delete_sweep_rounded,
                  tooltip: t.clear,
                  background: cs.errorContainer,
                  foreground: cs.onErrorContainer,
                  onTap: () => context.read<LibraryProvider>().clearRecent(),
                ),
            ],
          ),
          Expanded(
            child: videos.isEmpty
                ? ExpressiveEmpty(
                    icon: Symbols.history_rounded, message: t.noRecentVideos)
                : VideoCollectionView(
                    videos: videos,
                    currentPath: currentVideoPath,
                    grid: _grid,
                    columns: _cols,
                    onOpen: (video) {
                      context.read<PlayerProvider>().openVideo(video);
                      Navigator.pop(context);
                    },
                    onMore: (video) => showClipOptionsSheet(context, video),
                  ),
          ),
        ],
      ),
    );
  }
}

// ───────── playlists screen ─────────

class PlaylistsScreen extends StatelessWidget {
  const PlaylistsScreen({super.key});

  void _createPlaylistDialog(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.createPlaylistTitle),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: t.newPlaylistNameHint),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
          TextButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              await context.read<LibraryProvider>().createPlaylist(name);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(t.okButton),
          ),
        ],
      ),
    );
  }

  void _renamePlaylistDialog(BuildContext context, Playlist playlist) {
    final t = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: playlist.name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.renamePlaylistTitle),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: t.newPlaylistNameHint),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
          TextButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              await context.read<LibraryProvider>().renamePlaylist(playlist.id, name);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(t.okButton),
          ),
        ],
      ),
    );
  }

  void _confirmDeletePlaylist(BuildContext context, Playlist playlist) {
    final t = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.deletePlaylistTitle),
        content: Text(t.deletePlaylistConfirmMessage(playlist.name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
          TextButton(
            onPressed: () async {
              await context.read<LibraryProvider>().deletePlaylist(playlist.id);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(t.delete, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final playlists = context.watch<LibraryProvider>().playlists;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createPlaylistDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: Text(t.createNewPlaylistOption),
      ),
      body: Column(
        children: [
          ExpressiveHeader(title: t.playlistLabel),
          Expanded(
            child: playlists.isEmpty
                ? ExpressiveEmpty(
                    icon: Symbols.queue_music_rounded,
                    message: t.noPlaylistsYetMessage)
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 100),
                    itemCount: playlists.length,
                    itemBuilder: (_, i) {
                      final pl = playlists[i];
                      final first = i == 0;
                      final last = i == playlists.length - 1;
                      // نفس نمط القوائم المقسّمة: الأول والأخير بحواف كبيرة.
                      return Padding(
                        padding: EdgeInsets.only(bottom: last ? 0 : 2),
                        child: Material(
                          color: cs.surfaceContainerHigh,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(first ? 24 : 6),
                            bottom: Radius.circular(last ? 24 : 6),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                            leading: Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: cs.primaryContainer,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(Symbols.queue_music_rounded,
                                  color: cs.onPrimaryContainer),
                            ),
                            title: Text(pl.name),
                            subtitle: Text(t.fileCount(pl.videoPaths.length)),
                            trailing: PopupMenuButton<String>(
                              icon: Icon(Symbols.more_vert_rounded,
                                  color: cs.onSurfaceVariant),
                              onSelected: (value) {
                                if (value == 'rename') _renamePlaylistDialog(context, pl);
                                if (value == 'delete') _confirmDeletePlaylist(context, pl);
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                    value: 'rename',
                                    child: Text(t.renamePlaylistTitle)),
                                PopupMenuItem(value: 'delete', child: Text(t.delete)),
                              ],
                            ),
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => PlaylistScreen(playlistId: pl.id))),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ───────── playlist screen ─────────

class PlaylistScreen extends StatelessWidget {
  final String playlistId;
  const PlaylistScreen({super.key, required this.playlistId});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final lib = context.watch<LibraryProvider>();
    final currentVideoPath = context.watch<PlayerProvider>().currentVideo?.path;
    final playlist = lib.playlistById(playlistId);

    // القائمة قد تكون حُذفت (من شاشة أخرى مثلاً) بينما هاذي الشاشة مفتوحة.
    if (playlist == null) {
      return Scaffold(
        body: Column(
          children: [
            const ExpressiveHeader(title: ''),
            Expanded(
              child: ExpressiveEmpty(
                  icon: Symbols.queue_music_rounded, message: t.emptyPlaylist),
            ),
          ],
        ),
      );
    }

    final videos = playlist.videoPaths
        .map((path) => lib.allVideos.where((v) => v.path == path).firstOrNull)
        .whereType<VideoItem>()
        .toList();

    return Scaffold(
      body: Column(
        children: [
          ExpressiveHeader(title: playlist.name),
          Expanded(
            child: videos.isEmpty
                ? ExpressiveEmpty(
                    icon: Symbols.queue_music_rounded, message: t.emptyPlaylist)
                : ReorderableListView.builder(
                    padding: const EdgeInsets.only(top: 4, bottom: 90),
                    itemCount: videos.length,
                    onReorder: (oldIndex, newIndex) {
                      context
                          .read<LibraryProvider>()
                          .reorderPlaylistItems(playlistId, oldIndex, newIndex);
                    },
                    itemBuilder: (context, i) => VideoCard(
                      key: ValueKey(videos[i].path),
                      video: videos[i],
                      isPlaying: videos[i].path == currentVideoPath,
                      onTap: () {
                        context.read<PlayerProvider>().openVideo(videos[i]);
                        Navigator.pop(context);
                      },
                      onMoreTap: () => _showItemOptions(context, videos[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  void _showItemOptions(BuildContext context, VideoItem video) {
    final t = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ...clipSheetTiles(context, ctx, video),
            ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2),
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Symbols.playlist_remove_rounded,
                    color: Theme.of(ctx).colorScheme.onErrorContainer),
              ),
              title: Text(t.removeFromPlaylist),
              onTap: () {
                context.read<LibraryProvider>().removeFromPlaylist(playlistId, video.path);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ───────── info screen ─────────

class InfoScreen extends StatelessWidget {
  final VideoItem video;
  const InfoScreen({super.key, required this.video});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      body: Column(
        children: [
          ExpressiveHeader(title: t.videoInfo),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                _hero(cs),
                const SizedBox(height: 20),
                _label(cs, t.fileInfo),
                _group(cs, [
                  _row(cs, Symbols.storage_rounded, t.sizeLabel,
                      video.formattedSize, cs.primaryContainer, cs.onPrimaryContainer),
                  _row(cs, Symbols.folder_rounded, t.folderLabel, video.folder,
                      cs.secondaryContainer, cs.onSecondaryContainer),
                  _row(cs, Symbols.calendar_today_rounded, t.dateLabel,
                      video.formattedDate, cs.tertiaryContainer, cs.onTertiaryContainer),
                  _row(cs, Symbols.label_rounded, t.extensionLabel,
                      video.extension.toUpperCase(), cs.primaryContainer,
                      cs.onPrimaryContainer),
                ]),
                const SizedBox(height: 20),
                _label(cs, t.videoInfoLabel),
                _group(cs, [
                  _row(cs, Symbols.timer_rounded, t.durationLabel,
                      video.formattedDuration, cs.secondaryContainer,
                      cs.onSecondaryContainer),
                ]),
                const SizedBox(height: 20),
                _label(cs, t.pathLabel),
                _group(cs, [_pathRow(context, cs, t)]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// بطاقة علوية: صورة مصغّرة + اسم الملف + رقائق (الحجم، الامتداد، المدة).
  Widget _hero(ColorScheme cs) {
    Widget pill(String text) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: cs.tertiary.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(text,
              style: TextStyle(
                  color: cs.onTertiaryContainer,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.tertiaryContainer,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: SizedBox(
              width: 112,
              height: 92,
              child: VideoThumbnailLoader(video: video, width: 112, height: 92),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  video.name,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cs.onTertiaryContainer,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  pill(video.formattedSize),
                  pill(video.extension.toUpperCase()),
                  pill(video.formattedDuration),
                ]),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(ColorScheme cs, String title) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
        child: Text(title,
            style: TextStyle(
                color: cs.primary, fontWeight: FontWeight.w600, fontSize: 13.5)),
      );

  /// صفوف مقسّمة: كل صف حاوية مستقلة بفاصل 2px، الأول والأخير بحواف كبيرة.
  Widget _group(ColorScheme cs, List<Widget> rows) {
    return Column(
      children: [
        for (var i = 0; i < rows.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == rows.length - 1 ? 0 : 2),
            child: Material(
              color: cs.surfaceContainerHigh,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(i == 0 ? 24 : 6),
                bottom: Radius.circular(i == rows.length - 1 ? 24 : 6),
              ),
              clipBehavior: Clip.antiAlias,
              child: rows[i],
            ),
          ),
      ],
    );
  }

  Widget _icon(IconData icon, Color bg, Color fg) => Container(
        width: 40,
        height: 40,
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: fg, size: 21),
      );

  Widget _row(ColorScheme cs, IconData icon, String label, String value,
      Color bg, Color fg) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(children: [
        _icon(icon, bg, fg),
        const SizedBox(width: 12),
        Text(label, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: cs.onSurface, fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }

  Widget _pathRow(BuildContext context, ColorScheme cs, AppLocalizations t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _icon(Symbols.folder_open_rounded, cs.surfaceContainerHighest,
              cs.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: SelectableText(
                video.path,
                style: TextStyle(
                    color: cs.onSurfaceVariant, fontSize: 12.5, height: 1.5),
              ),
            ),
          ),
          IconButton(
            icon: Icon(Symbols.content_copy_rounded,
                color: cs.onSurfaceVariant, size: 20),
            tooltip: t.copyPath,
            onPressed: () {
              Clipboard.setData(ClipboardData(text: video.path));
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(t.pathCopiedToast)));
            },
          ),
        ],
      ),
    );
  }
}
