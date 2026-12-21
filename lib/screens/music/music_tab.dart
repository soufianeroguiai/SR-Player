import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/music_strings.dart';
import '../../models/audio_item.dart';
import '../../l10n/stream_strings.dart';
import '../../providers/music_provider.dart';
import '../../providers/settings_provider.dart';
import '../../l10n/view_strings.dart';
import '../../widgets/view_options_sheet.dart';
import '../../services/media_delete.dart';
import '../../widgets/alphabet_scroll_bar.dart';
import 'music_group_screen.dart';
import 'music_widgets.dart';

enum _MusicFilter { all, favorites, playlists, artists, albums, folders }

enum _GroupKind { artists, albums, folders }

/// تبويب الموسيقى: بحث، رقائق (الأغاني / المفضلة / القوائم / الفنانون /
/// الألبومات / المجلدات)، ترتيب، تشغيل الكل والعشوائي، بنمط Material 3.
class MusicTab extends StatefulWidget {
  /// يُخبر الشاشة الرئيسية بوجود تحديد لإخفاء الشريط العائم.
  final ValueNotifier<bool>? selectionNotifier;

  /// عند التمرير للأسفل تُطوى صف العنوان والكبسولة كما في بقية التبويبات.
  final bool headerCollapsed;
  const MusicTab({
    super.key,
    this.selectionNotifier,
    this.headerCollapsed = false,
  });

  @override
  State<MusicTab> createState() => MusicTabState();
}

class MusicTabState extends State<MusicTab> {
  final Set<String> _selected = <String>{};

  bool get hasSelection => _selected.isNotEmpty;

  void clearSelection() {
    if (_selected.isNotEmpty) setState(() => _selected.clear());
  }

  void _toggle(String path) {
    setState(() {
      if (!_selected.add(path)) _selected.remove(path);
    });
  }

  List<AudioItem> _selectedSongs(MusicProvider music) =>
      music.songs.where((s) => _selected.contains(s.path)).toList();

  final TextEditingController _search = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _query = '';
  bool _searching = false;
  _MusicFilter _filter = _MusicFilter.all;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<MusicProvider>().init();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    final n = widget.selectionNotifier;
    WidgetsBinding.instance.addPostFrameCallback((_) => n?.value = false);
    super.dispose();
  }

  void _openSearch() {
    setState(() => _searching = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _search.clear();
    _searchFocus.unfocus();
    setState(() {
      _query = '';
      _searching = false;
    });
  }

  bool get _songView =>
      _filter == _MusicFilter.all || _filter == _MusicFilter.favorites;

  Widget _chip(
      ColorScheme cs, String label, bool selected, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? cs.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(selected ? 11 : 18),
          border: Border.all(
              color: selected ? Colors.transparent : cs.outlineVariant),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? cs.onPrimary : cs.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  List<AudioItem> _songsList(MusicProvider music) {
    var list = music.songs;
    if (_filter == _MusicFilter.favorites) {
      list = list.where((s) => music.isFavorite(s.path)).toList();
    }
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list
          .where((s) =>
              s.title.toLowerCase().contains(q) ||
              s.folder.toLowerCase().contains(q) ||
              s.artist.toLowerCase().contains(q) ||
              s.album.toLowerCase().contains(q))
          .toList();
    }
    return list;
  }

  void _showSortSheet(MusicProvider music) {
    final v = ViewStrings.of(context);
    showSortSheet(
      context,
      title: v.sortTitle,
      fields: [
        SortField('title', v.fieldName, Symbols.sort_by_alpha_rounded),
        SortField('artist', v.fieldArtist, Symbols.person_rounded),
        SortField('album', v.fieldAlbum, Symbols.album_rounded),
        SortField('date', v.fieldDate, Symbols.calendar_today_rounded),
        SortField('duration', v.fieldDuration, Symbols.timelapse_rounded),
        SortField('folder', v.fieldFolder, Symbols.folder_rounded),
      ],
      current: music.sort.name,
      desc: music.sortDesc,
      onChanged: (by, desc) =>
          music.setSortOrder(MusicSort.values.byName(by), desc),
    );
  }

  void _showViewSheet(SettingsProvider settings) {
    showViewSheet(
      context,
      title: ViewStrings.of(context).viewTitle,
      grid: settings.musicGridView,
      columns: settings.musicGridColumns,
      showColumns: true,
      onChanged: (grid, cols) {
        settings.setMusicGridView(grid);
        settings.setMusicGridColumns(cols);
      },
    );
  }

  Widget _topActionCapsule(ColorScheme cs, AppLocalizations t,
      MusicProvider music, SettingsProvider settings) {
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
          Tooltip(
            message: t.searchSongsHint,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _openSearch,
              child: SizedBox(
                width: 38,
                height: 38,
                child: Center(
                  child: Icon(Icons.search_rounded,
                      size: 20, color: cs.onSurfaceVariant),
                ),
              ),
            ),
          ),
          Tooltip(
            message: ViewStrings.of(context).viewTitle,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _showViewSheet(settings),
              child: SizedBox(
                width: 38,
                height: 38,
                child: Center(
                  child: Icon(
                      settings.musicGridView
                          ? Symbols.grid_view_rounded
                          : Symbols.view_list_rounded,
                      size: 20,
                      color: cs.onSurfaceVariant),
                ),
              ),
            ),
          ),
          Tooltip(
            message: ViewStrings.of(context).sortTitle,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => _showSortSheet(music),
              child: SizedBox(
                width: 38,
                height: 38,
                child: Center(
                  child: Icon(Symbols.sort_rounded,
                      size: 20, color: cs.onSurfaceVariant),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context)!;
    final s = MusicStrings.of(context);
    final music = context.watch<MusicProvider>();
    final settings = context.watch<SettingsProvider>();
    final list = _songView ? _songsList(music) : const <AudioItem>[];
    final selecting = _selected.isNotEmpty;
    final notifier = widget.selectionNotifier;
    if (notifier != null && notifier.value != selecting) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) notifier.value = selecting;
      });
    }

    final chips = <(_MusicFilter, String)>[
      (_MusicFilter.all, t.allSongsChip),
      (_MusicFilter.favorites, t.favoritesLabel),
      (_MusicFilter.playlists, s.playlists),
      (_MusicFilter.artists, s.artists),
      (_MusicFilter.albums, s.albums),
      (_MusicFilter.folders, t.foldersChip),
    ];

    return PopScope(
      canPop: !selecting && !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (selecting) {
          clearSelection();
        } else if (_searching) {
          _closeSearch();
        }
      },
      child: Column(
        children: [
          if (selecting) _buildSelectionHeader(cs, list, music),
          if (!selecting)
            Padding(
              padding: EdgeInsets.fromLTRB(
                  16,
                  MediaQuery.of(context).padding.top +
                      ((widget.headerCollapsed && !_searching) ? 4 : 8),
                  16,
                  0),
              child: Column(
                children: [
                  ClipRect(
                    child: AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: (widget.headerCollapsed && !_searching)
                          ? const SizedBox(width: double.infinity, height: 0)
                          : Row(
                    children: [
                      if (_searching) ...[
                        Expanded(
                          child: Container(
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
                                    controller: _search,
                                    focusNode: _searchFocus,
                                    onChanged: (v) =>
                                        setState(() => _query = v),
                                    textInputAction: TextInputAction.search,
                                    style: TextStyle(
                                        color: cs.onSurface, fontSize: 14),
                                    decoration: InputDecoration(
                                      isCollapsed: true,
                                      filled: false,
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      hintText: t.searchSongsHint,
                                      hintStyle: TextStyle(
                                          color: cs.onSurfaceVariant,
                                          fontSize: 13.5),
                                    ),
                                  ),
                                ),
                                if (_query.isNotEmpty)
                                  GestureDetector(
                                    onTap: () => setState(() {
                                      _search.clear();
                                      _query = '';
                                    }),
                                    child: Icon(Icons.close_rounded,
                                        size: 18, color: cs.onSurfaceVariant),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: s.cancel,
                          icon: const Icon(Icons.close_rounded),
                          onPressed: _closeSearch,
                        ),
                      ] else ...[
                        Expanded(
                          child: Text(
                            t.musicTab,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: cs.onSurface,
                              fontSize: 30,
                              fontWeight: FontWeight.w500,
                              height: 1.1,
                            ),
                          ),
                        ),
                        _topActionCapsule(cs, t, music, settings),
                      ],
                    ],
                  ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // الرقائق
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final c in chips) ...[
                          _chip(cs, c.$2, _filter == c.$1,
                              () => setState(() => _filter = c.$1)),
                          const SizedBox(width: 8),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // تقدّم المسح / قراءة الوسوم
                  ValueListenableBuilder<MusicProgress?>(
                    valueListenable: music.progress,
                    builder: (_, p, __) {
                      if (p == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                minHeight: 4,
                                value: p.total > 0 ? p.done / p.total : null,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${p.meta ? s.readingTags : s.scanning}'
                              '${p.total > 0 ? '  ${p.done}/${p.total}' : ''}',
                              style: TextStyle(
                                  color: cs.onSurfaceVariant, fontSize: 11.5),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  // تشغيل الكل / عشوائي (لقوائم الأغاني فقط)
                  if (_songView) ...[
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: list.isEmpty
                                ? null
                                : () => music.playAll(list),
                            icon: const Icon(Symbols.play_arrow_rounded),
                            label: Text(t.playAllSongs),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(46),
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: list.isEmpty
                                ? null
                                : () => music.playAll(list, shuffled: true),
                            icon: const Icon(Symbols.shuffle_rounded),
                            label: Text(t.shuffleSongs),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(46),
                              shape: const StadiumBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          Expanded(child: _buildBody(context, cs, t, s, music, list)),
          if (selecting) _buildSelectionBar(cs, music),
        ],
      ),
    );
  }

  Widget _emptyState(ColorScheme cs, IconData icon, String text,
      Future<void> Function() onRefresh) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const SizedBox(height: 90),
          Icon(icon, size: 56, color: cs.onSurfaceVariant),
          const SizedBox(height: 12),
          Center(
            child: Text(text,
                style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15)),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, ColorScheme cs, AppLocalizations t,
      MusicStrings s, MusicProvider music, List<AudioItem> list) {
    if (music.loading && music.songs.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (music.permissionDenied) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Symbols.music_off_rounded,
                  size: 56, color: cs.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(t.musicPermissionNeeded,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurface, fontSize: 15)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: PhotoManager.openSetting,
                child: Text(t.musicOpenSettings),
              ),
            ],
          ),
        ),
      );
    }

    switch (_filter) {
      case _MusicFilter.all:
      case _MusicFilter.favorites:
        return _songsBody(context, cs, t, music, list);
      case _MusicFilter.playlists:
        return _playlistsBody(context, cs, s, music);
      case _MusicFilter.artists:
        return _groupsBody(context, cs, s, music, _GroupKind.artists,
            music.artistGroups, Symbols.person_rounded, s.unknownArtist);
      case _MusicFilter.albums:
        return _groupsBody(context, cs, s, music, _GroupKind.albums,
            music.albumGroups, Symbols.album_rounded, s.unknownAlbum);
      case _MusicFilter.folders:
        return _groupsBody(context, cs, s, music, _GroupKind.folders,
            music.folderGroups, Symbols.folder_rounded, '—');
    }
  }

  // ───────────── الأغاني / المفضلة ─────────────

  Widget _songsBody(BuildContext context, ColorScheme cs, AppLocalizations t,
      MusicProvider music, List<AudioItem> list) {
    if (list.isEmpty) {
      return _emptyState(
          cs, Symbols.music_note_rounded, t.noSongsFound, music.scan);
    }
    final settings = context.watch<SettingsProvider>();
    if (settings.musicGridView) {
      final cols = settings.musicGridColumns;
      return RefreshIndicator(
        onRefresh: music.scan,
        child: GridView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 90),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            childAspectRatio: cols >= 3 ? 0.68 : 0.8,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final song = list[i];
            final isCurrent = music.current == song;
            return MusicSongGridCard(
              song: song,
              isCurrent: isCurrent,
              isPlaying: isCurrent && music.isPlaying,
              isFavorite: music.isFavorite(song.path),
              selected: _selected.contains(song.path),
              selectionMode: _selected.isNotEmpty,
              onLongPress: () => _toggle(song.path),
              onTap: _selected.isNotEmpty
                  ? () => _toggle(song.path)
                  : () => music.playQueue(list, i),
              onPlayNext: () => music.playNextItem(song),
              onEnqueue: () => music.enqueue(song),
              onToggleFavorite: () => music.toggleFavorite(song.path),
              onAddToPlaylist: () =>
                  showAddToPlaylistSheet(context, [song.path]),
              t: t,
            );
          },
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: music.scan,
      child: AlphabetIndexedScroll(
        titles: [for (final a in list) a.title],
        builder: (context, controller, keyFor) => ListView.builder(
          controller: controller,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
          itemCount: list.length,
          itemBuilder: (_, i) {
            final song = list[i];
            final isCurrent = music.current == song;
            return KeyedSubtree(
              key: keyFor(i),
              child: MusicSongTile(
                song: song,
                isCurrent: isCurrent,
                isPlaying: isCurrent && music.isPlaying,
                isFirst: i == 0,
                isLast: i == list.length - 1,
                isFavorite: music.isFavorite(song.path),
                selected: _selected.contains(song.path),
                selectionMode: _selected.isNotEmpty,
                onLongPress: () => _toggle(song.path),
                onTap: _selected.isNotEmpty
                    ? () => _toggle(song.path)
                    : () => music.playQueue(list, i),
                onPlayNext: () => music.playNextItem(song),
                onEnqueue: () => music.enqueue(song),
                onToggleFavorite: () => music.toggleFavorite(song.path),
                onAddToPlaylist: () =>
                    showAddToPlaylistSheet(context, [song.path]),
                t: t,
              ),
            );
          },
        ),
      ),
    );
  }

  // ───────────── التحديد ─────────────

  Widget _buildSelectionHeader(
      ColorScheme cs, List<AudioItem> list, MusicProvider music) {
    final st = StreamStrings.of(context);
    final all =
        list.isNotEmpty && list.every((e) => _selected.contains(e.path));
    return Material(
      color: cs.primaryContainer,
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 60,
          child: Row(children: [
            IconButton(
              icon: Icon(Icons.close_rounded, color: cs.onPrimaryContainer),
              onPressed: clearSelection,
            ),
            Expanded(
              child: Text(
                st.batchSelectedCount(_selected.length, music.songs.length),
                style: TextStyle(
                    color: cs.onPrimaryContainer,
                    fontSize: 17,
                    fontWeight: FontWeight.w600),
              ),
            ),
            IconButton(
              icon: Icon(
                  all ? Icons.deselect_rounded : Icons.select_all_rounded,
                  color: cs.onPrimaryContainer),
              onPressed: () => setState(() {
                if (all) {
                  _selected.clear();
                } else {
                  _selected.addAll(list.map((e) => e.path));
                }
              }),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _buildSelectionBar(ColorScheme cs, MusicProvider music) {
    Widget item(IconData icon, String label, VoidCallback onTap,
        {bool active = false}) {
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
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500)),
            ]),
          ),
        ),
      );
    }

    final songs = _selectedSongs(music);
    final allFav =
        songs.isNotEmpty && songs.every((e) => music.isFavorite(e.path));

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
            child:
                Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
              item(Symbols.play_arrow_rounded, 'Play', () {
                if (songs.isEmpty) return;
                clearSelection();
                music.playQueue(songs, 0);
              }),
              item(Symbols.playlist_add_rounded, 'Playlist', () {
                final paths = songs.map((e) => e.path).toList();
                clearSelection();
                showAddToPlaylistSheet(context, paths);
              }),
              item(
                  allFav
                      ? Symbols.favorite_rounded
                      : Symbols.favorite_border_rounded,
                  'Favorites', () async {
                final makeFav = !allFav;
                clearSelection();
                for (final e in songs) {
                  if (makeFav != music.isFavorite(e.path)) {
                    await music.toggleFavorite(e.path);
                  }
                }
              }, active: allFav),
              item(Symbols.share_rounded, 'Share', () {
                final files = songs.map((e) => XFile(e.path)).toList();
                clearSelection();
                Share.shareXFiles(files);
              }),
              item(Symbols.more_horiz_rounded, 'More',
                  () => _showSelectionMore(cs, music, songs)),
            ]),
          ),
        ),
      ),
    );
  }

  void _showSelectionMore(
      ColorScheme cs, MusicProvider music, List<AudioItem> songs) {
    Widget tile(IconData icon, String label, VoidCallback onTap,
        {Color? color}) {
      return ListTile(
        leading: Icon(icon, color: color),
        title: Text(label, style: TextStyle(color: color)),
        onTap: () {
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
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            tile(Symbols.queue_play_next_rounded, 'Play next', () async {
              clearSelection();
              for (final e in songs.reversed) {
                await music.playNextItem(e);
              }
            }),
            tile(Symbols.playlist_play_rounded, 'Add to queue', () async {
              clearSelection();
              for (final e in songs) {
                await music.enqueue(e);
              }
            }),
            tile(Symbols.delete_rounded, 'Delete', () => _deleteSongs(music, songs),
                color: cs.error),
          ]),
        ),
      ),
    );
  }

  Future<void> _deleteSongs(MusicProvider music, List<AudioItem> songs) async {
    final st = StreamStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.delete_outline_rounded, color: cs.error),
        title: Text(st.actDeleteConfirmTitle),
        content: Text(songs.length == 1
            ? songs.first.title
            : st.actDeleteConfirmBody(songs.length)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: Text(st.cancel)),
          FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: cs.error, foregroundColor: cs.onError),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(st.actDelete)),
        ],
      ),
    );
    if (ok != true) return;
    clearSelection();

    for (final e in songs) {
      try {
        await File(e.path).delete();
      } on FileSystemException {}
    }
    final left = songs.where((e) => File(e.path).existsSync()).toList();
    if (left.isNotEmpty) {
      await MediaDelete.request(left.map((e) => e.path).toList());
    }
    final removed = songs.where((e) => !File(e.path).existsSync()).length;
    unawaited(music.scan());
    messenger.showSnackBar(SnackBar(content: Text(st.actDeletedCount(removed))));
  }

  // ───────────── الفنانون / الألبومات / المجلدات ─────────────

  Widget _groupsBody(
    BuildContext context,
    ColorScheme cs,
    MusicStrings s,
    MusicProvider music,
    _GroupKind kind,
    Map<String, List<AudioItem>> groups,
    IconData icon,
    String unknownLabel,
  ) {
    String nameOf(String k) => k.isEmpty ? unknownLabel : k;

    final keys = groups.keys.toList()
      ..sort((a, b) {
        if (a.isEmpty && b.isNotEmpty) return 1;
        if (b.isEmpty && a.isNotEmpty) return -1;
        return a.toLowerCase().compareTo(b.toLowerCase());
      });
    final q = _query.trim().toLowerCase();
    final shown = q.isEmpty
        ? keys
        : keys.where((k) => nameOf(k).toLowerCase().contains(q)).toList();

    if (shown.isEmpty) {
      return _emptyState(cs, icon, '', music.scan);
    }

    return RefreshIndicator(
      onRefresh: music.scan,
      child: AlphabetIndexedScroll(
        titles: [for (final k in shown) k.isEmpty ? '#' : k],
        builder: (context, controller, keyFor) => ListView.builder(
          controller: controller,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
          itemCount: shown.length,
          itemBuilder: (_, i) {
            final key = shown[i];
            final songs = groups[key]!;
            final withArt = songs.where((e) => e.hasArt).firstOrNull;
            return KeyedSubtree(
              key: keyFor(i),
              child: _GroupTile(
                title: nameOf(key),
                subtitle: s.songsCount(songs.length),
                leadingSong: withArt,
                icon: icon,
                isFirst: i == 0,
                isLast: i == shown.length - 1,
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => MusicGroupScreen(
                      title: nameOf(key),
                      icon: icon,
                      resolver: (m) =>
                          (kind == _GroupKind.artists
                              ? m.artistGroups
                              : kind == _GroupKind.albums
                                  ? m.albumGroups
                                  : m.folderGroups)[key] ??
                          const [],
                    ),
                  ));
                },
              ),
            );
          },
        ),
      ),
    );
  }

  // ───────────── قوائم التشغيل ─────────────

  Future<void> _createPlaylist(
      BuildContext context, MusicStrings s, MusicProvider music) async {
    final name =
        await promptName(context, title: s.newPlaylist, confirmLabel: s.create);
    if (name != null) await music.createPlaylist(name);
  }

  Future<void> _renamePlaylist(BuildContext context, MusicStrings s,
      MusicProvider music, MusicPlaylist pl) async {
    final name = await promptName(context,
        title: s.rename, confirmLabel: s.save, initial: pl.name);
    if (name != null) await music.renamePlaylist(pl.id, name);
  }

  Future<void> _confirmDeletePlaylist(BuildContext context, MusicStrings s,
      MusicProvider music, MusicPlaylist pl) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deletePlaylistQ(pl.name)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.delete)),
        ],
      ),
    );
    if (ok == true) await music.deletePlaylist(pl.id);
  }

  Widget _playlistsBody(BuildContext context, ColorScheme cs, MusicStrings s,
      MusicProvider music) {
    final q = _query.trim().toLowerCase();
    final lists = music.playlists
        .where((p) => q.isEmpty || p.name.toLowerCase().contains(q))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
      children: [
        FilledButton.tonalIcon(
          onPressed: () => _createPlaylist(context, s, music),
          icon: const Icon(Symbols.add_rounded),
          label: Text(s.newPlaylist),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(50),
            shape: const StadiumBorder(),
          ),
        ),
        const SizedBox(height: 12),
        if (lists.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 60),
            child: Column(
              children: [
                Icon(Symbols.queue_music_rounded,
                    size: 56, color: cs.onSurfaceVariant),
                const SizedBox(height: 12),
                Text(s.noPlaylists,
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15)),
              ],
            ),
          ),
        for (var i = 0; i < lists.length; i++)
          _GroupTile(
            title: lists[i].name,
            subtitle: s.songsCount(music.songsOfPlaylist(lists[i].id).length),
            leadingSong: music
                .songsOfPlaylist(lists[i].id)
                .where((e) => e.hasArt)
                .firstOrNull,
            icon: Symbols.queue_music_rounded,
            isFirst: i == 0,
            isLast: i == lists.length - 1,
            onTap: () {
              final id = lists[i].id;
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => MusicGroupScreen(
                  title: lists[i].name,
                  icon: Symbols.queue_music_rounded,
                  playlistId: id,
                  resolver: (m) => m.songsOfPlaylist(id),
                ),
              ));
            },
            trailing: PopupMenuButton<String>(
              icon: Icon(Symbols.more_vert_rounded, color: cs.onSurfaceVariant),
              onSelected: (v) {
                if (v == 'rename') {
                  _renamePlaylist(context, s, music, lists[i]);
                } else {
                  _confirmDeletePlaylist(context, s, music, lists[i]);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'rename', child: Text(s.rename)),
                PopupMenuItem(value: 'delete', child: Text(s.delete)),
              ],
            ),
          ),
      ],
    );
  }
}

/// صف مجموعة (فنان / ألبوم / مجلد / قائمة تشغيل).
class _GroupTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final AudioItem? leadingSong;
  final IconData icon;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onTap;
  final Widget? trailing;

  const _GroupTile({
    required this.title,
    required this.subtitle,
    required this.leadingSong,
    required this.icon,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 2),
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(isFirst ? 24 : 6),
          bottom: Radius.circular(isLast ? 24 : 6),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 66),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(
                children: [
                  SongArt(
                    song: leadingSong,
                    size: 48,
                    radius: 16,
                    bg: cs.secondaryContainer,
                    fg: cs.onSecondaryContainer,
                    icon: icon,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: cs.onSurface,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w500)),
                        const SizedBox(height: 2),
                        Text(subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: cs.onSurfaceVariant, fontSize: 12)),
                      ],
                    ),
                  ),
                  trailing ??
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Icon(
                          rtl
                              ? Symbols.chevron_left_rounded
                              : Symbols.chevron_right_rounded,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
