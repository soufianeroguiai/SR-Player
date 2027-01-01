import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/music_strings.dart';
import '../../l10n/stream_strings.dart';
import '../../l10n/view_strings.dart';
import '../../providers/music_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/media_delete.dart';
import '../../widgets/alphabet_scroll_bar.dart';
import '../../widgets/expressive_header.dart';
import '../../widgets/expressive_progress.dart';
import '../../widgets/view_options_sheet.dart';
import '../clip_editor_screen.dart';
import '../player/player_controls.dart' show ExpressiveSeekBar;

// ───────── music tab ─────────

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

// ───────── music group screen ─────────

/// أغاني فنان / ألبوم / مجلد / قائمة تشغيل. تُعيد حساب القائمة من
/// [resolver] عند كل تغيير في المكتبة (مفضلة، وسوم، قوائم...).
class MusicGroupScreen extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<AudioItem> Function(MusicProvider) resolver;

  /// غير null = قائمة تشغيل: تظهر خيارات إعادة التسمية/الحذف والإزالة.
  final String? playlistId;

  const MusicGroupScreen({
    super.key,
    required this.title,
    required this.icon,
    required this.resolver,
    this.playlistId,
  });

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context)!;
    final s = MusicStrings.of(context);

    final pl = playlistId == null ? null : music.playlistById(playlistId!);
    // حُذفت القائمة (من هذه الشاشة): نغلقها.
    if (playlistId != null && pl == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.maybePop(context);
      });
      return Scaffold(backgroundColor: cs.surface);
    }

    final songs = resolver(music);
    final name = pl?.name ?? title;
    final withArt = songs.where((e) => e.hasArt).firstOrNull;

    return Scaffold(
      backgroundColor: cs.surface,
      appBar: ExpressiveAppBar(
        title: name,
        actions: [
          if (pl != null)
            PopupMenuButton<String>(
              child: const ExpressiveRoundIcon(Symbols.more_vert_rounded),
              onSelected: (v) async {
                if (v == 'rename') {
                  final n = await promptName(context,
                      title: s.rename, confirmLabel: s.save, initial: pl.name);
                  if (n != null) await music.renamePlaylist(pl.id, n);
                } else {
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
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'rename', child: Text(s.rename)),
                PopupMenuItem(value: 'delete', child: Text(s.delete)),
              ],
            ),
        ],
      ),
      body: songs.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 56, color: cs.onSurfaceVariant),
                  const SizedBox(height: 12),
                  Text(pl != null ? s.emptyPlaylist : '',
                      style:
                          TextStyle(color: cs.onSurfaceVariant, fontSize: 15)),
                ],
              ),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(
                    children: [
                      SongArt(
                        song: withArt,
                        size: 64,
                        radius: 20,
                        bg: cs.secondaryContainer,
                        fg: cs.onSecondaryContainer,
                        icon: icon,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.songsCount(songs.length),
                                style: TextStyle(
                                    color: cs.onSurfaceVariant, fontSize: 13)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () => music.playAll(songs),
                                    icon: const Icon(Symbols.play_arrow_rounded),
                                    label: Text(t.playAllSongs,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size.fromHeight(44),
                                      shape: const StadiumBorder(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton.filledTonal(
                                  onPressed: () =>
                                      music.playAll(songs, shuffled: true),
                                  icon: const Icon(Symbols.shuffle_rounded),
                                  tooltip: t.shuffleSongs,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: songs.length,
                    itemBuilder: (_, i) {
                      final song = songs[i];
                      final isCurrent = music.current == song;
                      return MusicSongTile(
                        song: song,
                        isCurrent: isCurrent,
                        isPlaying: isCurrent && music.isPlaying,
                        isFirst: i == 0,
                        isLast: i == songs.length - 1,
                        isFavorite: music.isFavorite(song.path),
                        onTap: () => music.playQueue(songs, i),
                        onPlayNext: () => music.playNextItem(song),
                        onEnqueue: () => music.enqueue(song),
                        onToggleFavorite: () => music.toggleFavorite(song.path),
                        onAddToPlaylist: () =>
                            showAddToPlaylistSheet(context, [song.path]),
                        onRemoveFromList: pl == null
                            ? null
                            : () => music.removeFromPlaylist(pl.id, song.path),
                        t: t,
                      );
                    },
                  ),
                ),
              ],
            ),
      bottomNavigationBar: const SafeArea(
        top: false,
        child: MusicMiniPlayer(),
      ),
    );
  }
}

// ───────── music player screen ─────────

/// يفتح شاشة "قيد التشغيل" بانتقال انزلاقي من الأسفل.
Future<void> openMusicPlayer(BuildContext context) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => const MusicPlayerScreen(),
      transitionsBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
            .animate(CurvedAnimation(
                parent: animation, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
  );
}

class MusicPlayerScreen extends StatelessWidget {
  const MusicPlayerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final song = music.current;
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context)!;
    final s = MusicStrings.of(context);

    // أُفرغت القائمة (إيقاف التشغيل): نغلق الشاشة.
    if (song == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.maybePop(context);
      });
      return Scaffold(backgroundColor: cs.surface);
    }

    final size = MediaQuery.of(context).size;
    final artSize =
        math.min(math.min(size.width * 0.72, size.height * 0.34), 320.0);
    final isFav = music.isFavorite(song.path);

    // السطر الثاني: الفنان · الألبوم، وإلا اسم المجلد.
    final subtitle = [song.artist, song.album]
        .where((e) => e.isNotEmpty)
        .join(' · ');
    final subLine = subtitle.isNotEmpty ? subtitle : song.folder;

    final sleepLabel = music.sleepEndOfSong
        ? s.sleepEndOfSong
        : (music.sleepRemaining != null
            ? '${(music.sleepRemaining!.inSeconds / 60).ceil()} ${t.minutesUnit}'
            : t.sleepTimerTitle);

    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            children: [
              // الرأس
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _RoundBtn(
                    icon: Symbols.keyboard_arrow_down_rounded,
                    onTap: () => Navigator.maybePop(context),
                  ),
                  Text(t.nowPlaying,
                      style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 13,
                          fontWeight: FontWeight.w500)),
                  PopupMenuButton<String>(
                    icon: Icon(Symbols.more_vert_rounded,
                        color: cs.onSecondaryContainer),
                    style: IconButton.styleFrom(
                      backgroundColor: cs.secondaryContainer,
                      minimumSize: const Size(48, 48),
                    ),
                    onSelected: (v) async {
                      if (v == 'stop') {
                        await music.stopAll();
                      } else if (v == 'playlist') {
                        await showAddToPlaylistSheet(context, [song.path]);
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                          value: 'playlist', child: Text(s.addToPlaylist)),
                      PopupMenuItem(value: 'stop', child: Text(t.stopMusicAction)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),
              // الغلاف (شكله يتحول عند التشغيل/الإيقاف)
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                    end: music.isPlaying ? artSize * 0.3 : artSize * 0.2),
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                builder: (_, radius, __) => SongArt(
                  song: song,
                  size: artSize,
                  radius: radius,
                  bg: cs.primaryContainer,
                  fg: cs.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 24),
              // العنوان والمفضلة
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: cs.onSurface,
                              fontSize: 22,
                              fontWeight: FontWeight.w500,
                              height: 1.2),
                        ),
                        if (subLine.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(subLine,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: cs.onSurfaceVariant, fontSize: 13)),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => music.toggleFavorite(song.path),
                    icon: Icon(Symbols.favorite_rounded,
                        fill: isFav ? 1 : 0,
                        color: isFav ? cs.tertiary : cs.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _NowPlayingSeek(music: music),
              const SizedBox(height: 12),
              // أزرار التحكم
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: music.toggleShuffle,
                    icon: Icon(Symbols.shuffle_rounded,
                        color: music.shuffle ? cs.primary : cs.onSurfaceVariant),
                  ),
                  IconButton(
                    iconSize: 32,
                    onPressed: music.previous,
                    icon: Icon(Symbols.skip_previous_rounded,
                        fill: 1, color: cs.onSurface),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius:
                          BorderRadius.circular(music.isPlaying ? 26 : 38),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius:
                          BorderRadius.circular(music.isPlaying ? 26 : 38),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: music.togglePlay,
                        child: Icon(
                          music.isPlaying
                              ? Symbols.pause_rounded
                              : Symbols.play_arrow_rounded,
                          fill: 1,
                          size: 38,
                          color: cs.onPrimary,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    iconSize: 32,
                    onPressed: music.next,
                    icon: Icon(Symbols.skip_next_rounded,
                        fill: 1, color: cs.onSurface),
                  ),
                  IconButton(
                    onPressed: music.cycleRepeat,
                    icon: Icon(
                      music.repeat == MusicRepeat.one
                          ? Symbols.repeat_one_rounded
                          : Symbols.repeat_rounded,
                      color: music.repeat == MusicRepeat.off
                          ? cs.onSurfaceVariant
                          : cs.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // قائمة الانتظار + مؤقت النوم
              Row(
                children: [
                  Expanded(
                    child: _PillButton(
                      icon: Symbols.queue_music_rounded,
                      label: t.queueTitle,
                      onTap: () => _showQueue(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _PillButton(
                      icon: Symbols.bedtime_rounded,
                      label: sleepLabel,
                      filledIcon: music.hasSleepTimer,
                      onTap: () => _showSleepTimer(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // الكلمات + الصوت والسرعة
              Row(
                children: [
                  Expanded(
                    child: _PillButton(
                      icon: Symbols.lyrics_rounded,
                      label: s.lyrics,
                      onTap: () => showMusicLyricsSheet(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _PillButton(
                      icon: Symbols.graphic_eq_rounded,
                      label: s.soundSettings,
                      filledIcon:
                          music.eqPreset != 'off' || (music.speed - 1).abs() > 0.01,
                      onTap: () => showMusicEqSheet(context),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showQueue(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _QueueSheet(),
    );
  }

  void _showSleepTimer(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => const _SleepSheet(),
    );
  }
}

/// زر كبسولة موحّد (أيقونة + نص مقصوص).
class _PillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filledIcon;
  const _PillButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filledIcon = false,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: onTap,
      icon: Icon(icon, fill: filledIcon ? 1 : 0),
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(46),
        shape: const StadiumBorder(),
      ),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _RoundBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.secondaryContainer,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, color: cs.onSecondaryContainer),
        ),
      ),
    );
  }
}

/// شريط التقدّم المتموّج + الأوقات (يعتمد على موضع ومدة المشغّل مباشرة).
class _NowPlayingSeek extends StatefulWidget {
  final MusicProvider music;
  const _NowPlayingSeek({required this.music});

  @override
  State<_NowPlayingSeek> createState() => _NowPlayingSeekState();
}

class _NowPlayingSeekState extends State<_NowPlayingSeek> {
  bool _dragging = false;
  double? _dragValue;
  int _token = 0;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final music = widget.music;
    return AnimatedBuilder(
      animation: Listenable.merge([music.position, music.duration]),
      builder: (context, _) {
        final total = music.duration.value;
        final pos = music.position.value;
        final progress = total.inMilliseconds > 0
            ? (pos.inMilliseconds / total.inMilliseconds)
                .clamp(0.0, 1.0)
                .toDouble()
            : 0.0;
        final shown = _dragValue ?? progress;
        final shownPos = _dragging
            ? Duration(milliseconds: (shown * total.inMilliseconds).round())
            : pos;
        return Column(
          children: [
            ExpressiveSeekBar(
              value: shown,
              dragging: _dragging,
              isPlaying: music.isPlaying,
              chapterRatios: const [],
              activeColor: cs.primary,
              inactiveColor: cs.onSurface.withValues(alpha: 0.24),
              markColor: cs.onPrimary,
              onSeekStart: (v) => setState(() {
                _token++;
                _dragging = true;
                _dragValue = v;
              }),
              onSeekUpdate: (v) => setState(() => _dragValue = v),
              onSeekEnd: (v) async {
                music.seek(
                    Duration(milliseconds: (v * total.inMilliseconds).round()));
                final tk = ++_token;
                setState(() => _dragValue = v);
                await Future.delayed(const Duration(milliseconds: 400));
                if (mounted && tk == _token) {
                  setState(() {
                    _dragging = false;
                    _dragValue = null;
                  });
                }
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(fmtDuration(shownPos),
                      style: TextStyle(
                          color: _dragging ? cs.primary : cs.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight:
                              _dragging ? FontWeight.w700 : FontWeight.w400)),
                  Text(fmtDuration(total),
                      style:
                          TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ═══════════════════════════ قائمة الانتظار (إعادة ترتيب بالسحب) ═══════════════════════════

class _QueueSheet extends StatelessWidget {
  const _QueueSheet();

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context)!;
    final queue = music.queue;
    final maxHeight = MediaQuery.of(context).size.height * 0.72;

    // مفاتيح فريدة ومستقرة حتى مع تكرار نفس الأغنية في القائمة.
    final seen = <String, int>{};
    final keys = <String>[
      for (final q in queue) '${q.path}#${seen.update(q.path, (v) => v + 1, ifAbsent: () => 1)}',
    ];

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(t.queueTitle,
                      style: TextStyle(
                          color: cs.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.w600)),
                ),
                Text('${queue.length}',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
              ],
            ),
          ),
          Flexible(
            child: ReorderableListView.builder(
              shrinkWrap: true,
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
              itemCount: queue.length,
              onReorder: music.moveInQueue,
              itemBuilder: (_, i) {
                final song = queue[i];
                final current = i == music.currentIndex;
                final sub = [
                  if (song.artist.isNotEmpty) song.artist,
                  fmtDuration(song.duration),
                ].join(' · ');
                return ListTile(
                  key: ValueKey(keys[i]),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  tileColor: current ? cs.primaryContainer : null,
                  contentPadding: const EdgeInsetsDirectional.only(
                      start: 12, end: 4),
                  leading: SongArt(
                    song: song,
                    size: 42,
                    radius: 14,
                    bg: current ? cs.primary : cs.surfaceContainerHighest,
                    fg: current ? cs.onPrimary : cs.onSurfaceVariant,
                    icon: current
                        ? Symbols.equalizer_rounded
                        : Symbols.music_note_rounded,
                  ),
                  title: Text(song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color:
                              current ? cs.onPrimaryContainer : cs.onSurface)),
                  subtitle: Text(sub),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!current)
                        IconButton(
                          icon: const Icon(Symbols.close_rounded),
                          onPressed: () => music.removeFromQueue(i),
                        ),
                      ReorderableDragStartListener(
                        index: i,
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Icon(Symbols.drag_handle_rounded,
                              color: cs.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                  onTap: () => music.jumpTo(i),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════ مؤقت النوم ═══════════════════════════

class _SleepSheet extends StatelessWidget {
  const _SleepSheet();

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context)!;
    final s = MusicStrings.of(context);
    const options = [15, 30, 45, 60, 90];

    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(t.sleepTimerTitle,
                    style: TextStyle(
                        color: cs.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w600)),
              ),
            ),
            if (music.hasSleepTimer)
              ListTile(
                leading: const Icon(Symbols.timer_off_rounded),
                title: Text(t.sleepTimerOff),
                onTap: () {
                  music.setSleepTimer(null);
                  Navigator.pop(context);
                },
              ),
            ListTile(
              leading: const Icon(Symbols.music_note_rounded),
              title: Text(s.sleepEndOfSong),
              trailing: music.sleepEndOfSong
                  ? Icon(Symbols.check_rounded, color: cs.primary)
                  : null,
              onTap: () {
                music.setSleepEndOfSong();
                Navigator.pop(context);
              },
            ),
            for (final m in options)
              ListTile(
                leading: const Icon(Symbols.bedtime_rounded),
                title: Text('$m ${t.minutesUnit}'),
                onTap: () {
                  music.setSleepTimer(Duration(minutes: m));
                  Navigator.pop(context);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

// ───────── music sheets ─────────

// ═══════════════════════════ المعادل + السرعة ═══════════════════════════

Future<void> showMusicEqSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const _EqSheet(),
  );
}

String _freqLabel(int f) => f >= 1000 ? '${(f / 1000).toStringAsFixed(f % 1000 == 0 ? 0 : 1)}k' : '$f';

class _EqSheet extends StatelessWidget {
  const _EqSheet();

  static const _speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
  static const _presetKeys = [
    'off', 'bass', 'rock', 'pop', 'classical', 'jazz', 'vocal', 'custom'
  ];

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final cs = Theme.of(context).colorScheme;
    final s = MusicStrings.of(context);
    final gains = music.eqGains;

    TextStyle heading() => TextStyle(
        color: cs.onSurface, fontSize: 16, fontWeight: FontWeight.w600);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(s.playbackSpeed, style: heading()),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final v in _speeds)
                ChoiceChip(
                  label: Text('${v}x'),
                  selected: (music.speed - v).abs() < 0.01,
                  onSelected: (_) => music.setSpeed(v),
                ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(child: Text(s.equalizer, style: heading())),
              TextButton.icon(
                onPressed: music.resetEq,
                icon: const Icon(Symbols.restart_alt_rounded, size: 18),
                label: Text(s.reset),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in _presetKeys)
                ChoiceChip(
                  label: Text(s.presetName(k)),
                  selected: music.eqPreset == k,
                  onSelected: (_) => k == 'custom'
                      ? music.setEqBand(0, music.eqGains[0])
                      : music.setEqPreset(k),
                ),
            ],
          ),
          const SizedBox(height: 14),
          // النطاقات من اليسار لليمين (ترددات منخفضة → عالية) في كل اللغات.
          Directionality(
            textDirection: TextDirection.ltr,
            child: SizedBox(
              height: 210,
              child: Row(
                children: [
                  for (var i = 0; i < MusicProvider.eqFrequencies.length; i++)
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            gains[i] > 0
                                ? '+${gains[i].round()}'
                                : '${gains[i].round()}',
                            style: TextStyle(
                                color: cs.onSurfaceVariant, fontSize: 10.5),
                          ),
                          Expanded(
                            child: RotatedBox(
                              quarterTurns: 3,
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  trackHeight: 4,
                                  thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 8),
                                  overlayShape: const RoundSliderOverlayShape(
                                      overlayRadius: 14),
                                ),
                                child: Slider(
                                  min: -12,
                                  max: 12,
                                  value: gains[i].clamp(-12.0, 12.0).toDouble(),
                                  onChanged: (v) => music.setEqBand(i, v),
                                ),
                              ),
                            ),
                          ),
                          Text(_freqLabel(MusicProvider.eqFrequencies[i]),
                              style: TextStyle(
                                  color: cs.onSurfaceVariant, fontSize: 10.5)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════ الكلمات ═══════════════════════════

Future<void> showMusicLyricsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => const _LyricsSheet(),
  );
}

class _LyricsSheet extends StatefulWidget {
  const _LyricsSheet();

  @override
  State<_LyricsSheet> createState() => _LyricsSheetState();
}

class _LyricsSheetState extends State<_LyricsSheet> {
  String? _path;
  Future<Lyrics?>? _future;

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final song = music.current;
    final cs = Theme.of(context).colorScheme;
    final s = MusicStrings.of(context);

    // تغيّرت الأغنية والورقة مفتوحة: نعيد تحميل كلماتها.
    if (song?.path != _path) {
      _path = song?.path;
      _future = song == null ? Future.value(null) : LrcParser.loadFor(song.path);
    }

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.78,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Row(
              children: [
                Icon(Symbols.lyrics_rounded, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    song?.title ?? s.lyrics,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: cs.onSurface,
                        fontSize: 17,
                        fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<Lyrics?>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                final lyrics = snap.data;
                if (lyrics == null) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Symbols.lyrics_rounded,
                              size: 52, color: cs.onSurfaceVariant),
                          const SizedBox(height: 12),
                          Text(s.noLyrics,
                              textAlign: TextAlign.center,
                              style:
                                  TextStyle(color: cs.onSurface, fontSize: 15)),
                          const SizedBox(height: 6),
                          Text(s.noLyricsHint,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: cs.onSurfaceVariant, fontSize: 13)),
                        ],
                      ),
                    ),
                  );
                }
                return _LyricsBody(
                    key: ValueKey(song?.path), lyrics: lyrics, music: music);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LyricsBody extends StatefulWidget {
  final Lyrics lyrics;
  final MusicProvider music;
  const _LyricsBody({super.key, required this.lyrics, required this.music});

  @override
  State<_LyricsBody> createState() => _LyricsBodyState();
}

class _LyricsBodyState extends State<_LyricsBody> {
  late final List<GlobalKey> _keys;
  final ValueNotifier<int> _active = ValueNotifier(-1);

  @override
  void initState() {
    super.initState();
    _keys = List.generate(widget.lyrics.lines.length, (_) => GlobalKey());
    if (widget.lyrics.synced) {
      widget.music.position.addListener(_onPosition);
      _onPosition();
    }
  }

  void _onPosition() {
    final i = widget.lyrics.indexAt(widget.music.position.value);
    if (i == _active.value) return;
    _active.value = i;
    if (i < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _keys[i].currentContext;
      if (ctx == null) return;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.4,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    widget.music.position.removeListener(_onPosition);
    _active.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lines = widget.lyrics.lines;
    final synced = widget.lyrics.synced;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 60),
      child: ValueListenableBuilder<int>(
        valueListenable: _active,
        builder: (context, active, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < lines.length; i++)
              InkWell(
                key: _keys[i],
                borderRadius: BorderRadius.circular(12),
                onTap: synced ? () => widget.music.seek(lines[i].time) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 250),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: i == active ? 21 : 17,
                      fontWeight:
                          i == active ? FontWeight.w700 : FontWeight.w400,
                      height: 1.35,
                      color: !synced
                          ? cs.onSurface
                          : (i == active
                              ? cs.primary
                              : cs.onSurfaceVariant.withValues(alpha: 0.75)),
                    ),
                    child: Text(lines[i].text.isEmpty ? '♪' : lines[i].text),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ───────── music widgets ─────────

String fmtDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

class SongArt extends StatelessWidget {
  final AudioItem? song;
  final double size;
  final double radius;
  final Color? bg;
  final Color? fg;
  final IconData icon;
  final Widget? overlay;

  const SongArt({
    super.key,
    required this.song,
    required this.size,
    this.radius = 15,
    this.bg,
    this.fg,
    this.icon = Symbols.music_note_rounded,
    this.overlay,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = song;
    final artPath =
        (s != null && s.hasArt) ? MusicMetaService.artPathFor(s.path) : null;

    final placeholder = Container(
      width: size,
      height: size,
      color: bg ?? cs.primaryContainer,
      child: Icon(icon, size: size * 0.48, color: fg ?? cs.onPrimaryContainer),
    );

    Widget child = placeholder;
    if (artPath != null) {
      final dpr = MediaQuery.of(context).devicePixelRatio;
      child = Stack(
        fit: StackFit.expand,
        children: [
          Image.file(
            File(artPath),
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheWidth: (size * dpr).round(),
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => placeholder,
          ),
          if (overlay != null) overlay!,
        ],
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: child,
      ),
    );
  }
}

Future<String?> promptName(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String initial = '',
}) async {
  final s = MusicStrings.of(context);
  final ctrl = TextEditingController(text: initial);
  try {
    return await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(hintText: s.playlistNameHint),
          onSubmitted: (v) {
            final t = v.trim();
            if (t.isNotEmpty) Navigator.pop(ctx, t);
          },
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
          FilledButton(
            onPressed: () {
              final t = ctrl.text.trim();
              if (t.isNotEmpty) Navigator.pop(ctx, t);
            },
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  } finally {
    ctrl.dispose();
  }
}

Future<void> showAddToPlaylistSheet(
    BuildContext context, List<String> paths) async {
  final music = context.read<MusicProvider>();
  final s = MusicStrings.of(context);
  final messenger = ScaffoldMessenger.of(context);

  final choice = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      final lists = ctx.watch<MusicProvider>().playlists;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text(s.addToPlaylist,
                    style: TextStyle(
                        color: cs.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.w600)),
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
                leading: CircleAvatar(
                  backgroundColor: cs.primaryContainer,
                  child:
                      Icon(Symbols.add_rounded, color: cs.onPrimaryContainer),
                ),
                title: Text(s.newPlaylist),
                onTap: () => Navigator.pop(ctx, '__new__'),
              ),
              for (final pl in lists)
                ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18)),
                  leading: CircleAvatar(
                    backgroundColor: cs.secondaryContainer,
                    child: Icon(Symbols.queue_music_rounded,
                        color: cs.onSecondaryContainer),
                  ),
                  title: Text(pl.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(s.songsCount(pl.paths.length)),
                  onTap: () => Navigator.pop(ctx, pl.id),
                ),
            ],
          ),
        ),
      );
    },
  );

  if (choice == null || !context.mounted) return;
  if (choice == '__new__') {
    final name = await promptName(context,
        title: s.newPlaylist, confirmLabel: s.create);
    if (name == null) return;
    await music.createPlaylist(name, paths: paths);
    messenger.showSnackBar(SnackBar(content: Text(s.addedToPlaylist(name))));
    return;
  }
  await music.addToPlaylist(choice, paths);
  final pl = music.playlistById(choice);
  if (pl != null) {
    messenger.showSnackBar(SnackBar(content: Text(s.addedToPlaylist(pl.name))));
  }
}

enum SongAction {
  playNext,
  enqueue,
  favorite,
  addToPlaylist,
  trim,
  ringtone,
  removeFromList
}

class MusicSongTile extends StatelessWidget {
  final AudioItem song;
  final bool isCurrent;
  final bool isPlaying;
  final bool isFirst;
  final bool isLast;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onPlayNext;
  final VoidCallback onEnqueue;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAddToPlaylist;
  final VoidCallback? onRemoveFromList;
  final AppLocalizations t;
  final bool selected;
  final bool selectionMode;
  final VoidCallback? onLongPress;

  const MusicSongTile({
    super.key,
    required this.song,
    required this.isCurrent,
    required this.isPlaying,
    required this.isFirst,
    required this.isLast,
    required this.isFavorite,
    required this.onTap,
    required this.onPlayNext,
    required this.onEnqueue,
    required this.onToggleFavorite,
    required this.onAddToPlaylist,
    this.onRemoveFromList,
    required this.t,
    this.selected = false,
    this.selectionMode = false,
    this.onLongPress,
  });

  (Color, Color) _artColors(ColorScheme cs) {
    switch (song.title.hashCode.abs() % 4) {
      case 0:
        return (cs.primaryContainer, cs.onPrimaryContainer);
      case 1:
        return (cs.tertiaryContainer, cs.onTertiaryContainer);
      case 2:
        return (cs.secondaryContainer, cs.onSecondaryContainer);
      default:
        return (const Color(0xFF324F34), const Color(0xFFCEEBCB));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = MusicStrings.of(context);
    final (artBg, artFg) = _artColors(cs);
    final bg = selected
        ? cs.secondaryContainer
        : (isCurrent ? cs.primaryContainer : cs.surfaceContainerHigh);
    final fg = isCurrent ? cs.onPrimaryContainer : cs.onSurface;
    final sub = isCurrent ? cs.primary : cs.onSurfaceVariant;

    final subtitle = [
      if (song.subtitleOwner.isNotEmpty) song.subtitleOwner,
      fmtDuration(song.duration),
    ].join(' · ');

    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 2),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(isFirst ? 24 : 6),
          bottom: Radius.circular(isLast ? 24 : 6),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 62),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                children: [
                  SongArt(
                    song: song,
                    size: 46,
                    radius: isPlaying ? 23 : 15,
                    bg: isCurrent ? cs.primary : artBg,
                    fg: isCurrent ? cs.onPrimary : artFg,
                    icon: isCurrent
                        ? (isPlaying
                            ? Symbols.equalizer_rounded
                            : Symbols.pause_rounded)
                        : Symbols.music_note_rounded,
                    overlay: isCurrent
                        ? Container(
                            color: cs.primary.withValues(alpha: 0.72),
                            child: Icon(
                              isPlaying
                                  ? Symbols.equalizer_rounded
                                  : Symbols.pause_rounded,
                              size: 22,
                              color: cs.onPrimary,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: fg,
                              fontSize: 14,
                              fontWeight: FontWeight.w500),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: sub, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (isFavorite)
                    Icon(Symbols.favorite_rounded,
                        size: 18, fill: 1, color: cs.tertiary),
                  if (selectionMode)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Icon(
                        selected
                            ? Symbols.check_circle_rounded
                            : Symbols.radio_button_unchecked_rounded,
                        fill: selected ? 1 : 0,
                        color: selected ? cs.primary : sub,
                      ),
                    )
                  else
                  SongMenuButton(
                    song: song,
                    isFavorite: isFavorite,
                    t: t,
                    sub: sub,
                    onPlayNext: onPlayNext,
                    onEnqueue: onEnqueue,
                    onToggleFavorite: onToggleFavorite,
                    onAddToPlaylist: onAddToPlaylist,
                    onRemoveFromList: onRemoveFromList,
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

/// قائمة ⋮ للأغنية (مشتركة بين صف القائمة وبطاقة الشبكة).
class SongMenuButton extends StatelessWidget {
  final AudioItem song;
  final bool isFavorite;
  final AppLocalizations t;
  final Color sub;
  final VoidCallback onPlayNext;
  final VoidCallback onEnqueue;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAddToPlaylist;
  final VoidCallback? onRemoveFromList;
  final bool dense;

  const SongMenuButton({
    super.key,
    required this.song,
    required this.isFavorite,
    required this.t,
    required this.sub,
    required this.onPlayNext,
    required this.onEnqueue,
    required this.onToggleFavorite,
    required this.onAddToPlaylist,
    this.onRemoveFromList,
    this.dense = false,
  });

  @override
  Widget build(BuildContext context) {
    final s = MusicStrings.of(context);
    return PopupMenuButton<SongAction>(
      padding: dense ? EdgeInsets.zero : const EdgeInsets.all(8.0),
      constraints: dense ? const BoxConstraints(minWidth: 32, minHeight: 32) : null,
                    icon: Icon(Symbols.more_vert_rounded, color: sub),
                    onSelected: (a) {
                      switch (a) {
                        case SongAction.playNext:
                          onPlayNext();
                          break;
                        case SongAction.enqueue:
                          onEnqueue();
                          break;
                        case SongAction.favorite:
                          onToggleFavorite();
                          break;
                        case SongAction.addToPlaylist:
                          onAddToPlaylist();
                          break;
                        case SongAction.trim:
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => ClipEditorScreen(
                                      path: song.path,
                                      name: song.title,
                                      mode: ClipMode.audio,
                                      sourceIsAudio: true)));
                          break;
                        case SongAction.ringtone:
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => ClipEditorScreen(
                                      path: song.path,
                                      name: song.title,
                                      mode: ClipMode.ringtone,
                                      sourceIsAudio: true)));
                          break;
                        case SongAction.removeFromList:
                          onRemoveFromList?.call();
                          break;
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                          value: SongAction.playNext,
                          child: Text(t.playNextAction)),
                      PopupMenuItem(
                          value: SongAction.enqueue,
                          child: Text(t.addToQueueAction)),
                      PopupMenuItem(
                          value: SongAction.favorite,
                          child: Text(isFavorite
                              ? s.removeFromFavorites
                              : s.addToFavorites)),
                      PopupMenuItem(
                          value: SongAction.addToPlaylist,
                          child: Text(s.addToPlaylist)),
                      PopupMenuItem(
                          value: SongAction.trim,
                          child:
                              Text(StreamStrings.of(context).menuTrimAudio)),
                      PopupMenuItem(
                          value: SongAction.ringtone,
                          child:
                              Text(StreamStrings.of(context).menuRingtone)),
                      if (onRemoveFromList != null)
                        PopupMenuItem(
                            value: SongAction.removeFromList,
                            child: Text(s.removeFromPlaylist)),
                    ],
                  );
  }
}

/// بطاقة أغنية للشبكة: غلاف مربع + العنوان + الفنان.
/// النقر يشغّل، والضغط المطول يبدأ التحديد.
class MusicSongGridCard extends StatelessWidget {
  final AudioItem song;
  final bool isCurrent;
  final bool isPlaying;
  final bool isFavorite;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onPlayNext;
  final VoidCallback onEnqueue;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAddToPlaylist;
  final AppLocalizations t;

  const MusicSongGridCard({
    super.key,
    required this.song,
    required this.isCurrent,
    required this.isPlaying,
    required this.isFavorite,
    required this.selected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
    required this.onPlayNext,
    required this.onEnqueue,
    required this.onToggleFavorite,
    required this.onAddToPlaylist,
    required this.t,
  });

  (Color, Color) _artColors(ColorScheme cs) {
    switch (song.title.hashCode.abs() % 4) {
      case 0:
        return (cs.primaryContainer, cs.onPrimaryContainer);
      case 1:
        return (cs.tertiaryContainer, cs.onTertiaryContainer);
      case 2:
        return (cs.secondaryContainer, cs.onSecondaryContainer);
      default:
        return (const Color(0xFF324F34), const Color(0xFFCEEBCB));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (artBg, artFg) = _artColors(cs);
    final sub = isCurrent ? cs.primary : cs.onSurfaceVariant;
    final subtitle =
        song.subtitleOwner.isNotEmpty ? song.subtitleOwner : fmtDuration(song.duration);

    return Material(
      color: selected
          ? cs.secondaryContainer
          : (isCurrent ? cs.primaryContainer : cs.surfaceContainerHigh),
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, c) => Stack(
                  children: [
                    SongArt(
                      song: song,
                      size: c.maxWidth,
                      radius: isPlaying ? c.maxWidth / 2.6 : 18,
                      bg: isCurrent ? cs.primary : artBg,
                      fg: isCurrent ? cs.onPrimary : artFg,
                      icon: isCurrent
                          ? (isPlaying
                              ? Symbols.equalizer_rounded
                              : Symbols.pause_rounded)
                          : Symbols.music_note_rounded,
                      overlay: isCurrent
                          ? Container(
                              color: cs.primary.withValues(alpha: 0.72),
                              child: Icon(
                                isPlaying
                                    ? Symbols.equalizer_rounded
                                    : Symbols.pause_rounded,
                                size: 30,
                                color: cs.onPrimary,
                              ),
                            )
                          : null,
                    ),
                    if (selectionMode)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Icon(
                          selected
                              ? Symbols.check_circle_rounded
                              : Symbols.radio_button_unchecked_rounded,
                          fill: selected ? 1 : 0,
                          size: 24,
                          color: selected ? cs.primary : Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: isCurrent
                                    ? cs.onPrimaryContainer
                                    : cs.onSurface,
                                fontSize: 13,
                                fontWeight: FontWeight.w600),
                          ),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: sub, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    if (isFavorite && selectionMode)
                      Icon(Symbols.favorite_rounded,
                          size: 16, fill: 1, color: cs.tertiary),
                    if (!selectionMode)
                      SongMenuButton(
                        song: song,
                        isFavorite: isFavorite,
                        t: t,
                        sub: sub,
                        dense: true,
                        onPlayNext: onPlayNext,
                        onEnqueue: onEnqueue,
                        onToggleFavorite: onToggleFavorite,
                        onAddToPlaylist: onAddToPlaylist,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────── music mini player ─────────

/// مشغّل مصغّر عائم يظهر عند وجود أغنية (قيد التشغيل أو مستعادة من الجلسة
/// السابقة). التصميم كما هو، مع إيماءات:
///
/// • سحب جانبي: الأغنية التالية/السابقة (يراعي اتجاه اللغة).
/// • سحب للأعلى: فتح الشاشة الكاملة (واللمسة العادية كذلك).
/// • سحب للأسفل: إيقاف الموسيقى وإخفاء المشغّل مع مهلة "تراجع" 5 ثوانٍ.
/// • سحب الإصبع على الشريط المتموّج: تقديم/تأخير مع عرض الوقت المستهدف.
/// • اهتزاز خفيف عند نجاح الإيماءة، وتلميح لمرة واحدة فقط.
class MusicMiniPlayer extends StatefulWidget {
  const MusicMiniPlayer({super.key});

  @override
  State<MusicMiniPlayer> createState() => _MusicMiniPlayerState();
}

class _MusicMiniPlayerState extends State<MusicMiniPlayer>
    with SingleTickerProviderStateMixin {
  static const _hintPrefKey = 'music_mini_gesture_hint_seen';

  Offset _drag = Offset.zero;
  late final AnimationController _back;
  Animation<Offset>? _backAnim;

  bool _seeking = false;
  double _seekFrac = 0;

  bool _hintChecked = false;
  bool _showHint = false;
  Timer? _hintTimer;

  @override
  void initState() {
    super.initState();
    _back = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 240))
      ..addListener(() {
        final a = _backAnim;
        if (a != null && mounted) setState(() => _drag = a.value);
      });
  }

  @override
  void dispose() {
    _hintTimer?.cancel();
    _back.dispose();
    super.dispose();
  }

  // ───────────────────────── مساعدات ─────────────────────────

  void _snapBack() {
    _backAnim = Tween<Offset>(begin: _drag, end: Offset.zero).animate(
        CurvedAnimation(parent: _back, curve: Curves.easeOutBack));
    _back
      ..reset()
      ..forward();
  }

  Future<void> _maybeShowHint() async {
    if (_hintChecked) return;
    _hintChecked = true;
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool(_hintPrefKey) ?? false) return;
      await p.setBool(_hintPrefKey, true);
      if (!mounted) return;
      setState(() => _showHint = true);
      _hintTimer = Timer(const Duration(seconds: 5), () {
        if (mounted) setState(() => _showHint = false);
      });
    } catch (_) {}
  }

  double _fracFor(double dx, double width, bool rtl) {
    final x = rtl ? width - dx : dx;
    return (x / width).clamp(0.0, 1.0).toDouble();
  }

  // ───────────────────────── الإيماءات ─────────────────────────

  void _hUpdate(DragUpdateDetails d) {
    _back.stop();
    setState(
        () => _drag = Offset((_drag.dx + d.delta.dx).clamp(-140.0, 140.0), 0));
  }

  void _hEnd(DragEndDetails d, MusicProvider music, bool rtl) {
    final dx = _drag.dx;
    final v = d.velocity.pixelsPerSecond.dx;
    if (dx.abs() > 80 || v.abs() > 800) {
      final toRight = dx != 0 ? dx > 0 : v > 0;
      // في اتجاه LTR: السحب لليسار = التالي؛ في RTL: السحب لليمين = التالي.
      final forward = rtl ? toRight : !toRight;
      HapticFeedback.lightImpact();
      forward ? music.next() : music.previous();
    }
    _snapBack();
  }

  void _vUpdate(DragUpdateDetails d) {
    _back.stop();
    setState(
        () => _drag = Offset(0, (_drag.dy + d.delta.dy).clamp(-70.0, 110.0)));
  }

  void _vEnd(DragEndDetails d, MusicProvider music) {
    final dy = _drag.dy;
    final v = d.velocity.pixelsPerSecond.dy;
    if (dy < -45 || v < -800) {
      HapticFeedback.mediumImpact();
      openMusicPlayer(context);
      _snapBack();
    } else if (dy > 60 || v > 800) {
      HapticFeedback.mediumImpact();
      music.dismissPlayer();
      setState(() => _drag = Offset.zero);
    } else {
      _snapBack();
    }
  }

  // ───────────────────────── البناء ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final song = music.current;
    if (song == null) return const SizedBox.shrink();

    final cs = Theme.of(context).colorScheme;
    final s = MusicStrings.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    // شريط "تراجع" بعد الإخفاء بالسحب للأسفل.
    if (music.dismissed) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Material(
          color: cs.inverseSurface,
          borderRadius: BorderRadius.circular(28),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(18, 6, 8, 6),
            child: Row(
              children: [
                Icon(Symbols.music_off_rounded,
                    size: 20, color: cs.onInverseSurface),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s.musicStopped,
                    style:
                        TextStyle(color: cs.onInverseSurface, fontSize: 13.5),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    music.undoDismiss();
                  },
                  child: Text(
                    s.undo,
                    style: TextStyle(
                        color: cs.inversePrimary, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!_hintChecked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShowHint());
    }

    // أيقونة الكشف خلف البطاقة أثناء السحب.
    Widget? reveal;
    double revealOpacity = 0;
    Alignment revealAlign = Alignment.center;
    IconData revealIcon = Symbols.skip_next_rounded;
    if (_drag.dx.abs() > 6) {
      final toRight = _drag.dx > 0;
      final forward = rtl ? toRight : !toRight;
      revealIcon =
          forward ? Symbols.skip_next_rounded : Symbols.skip_previous_rounded;
      revealAlign = toRight ? Alignment.centerLeft : Alignment.centerRight;
      revealOpacity = (_drag.dx.abs() / 80).clamp(0.0, 1.0).toDouble();
    } else if (_drag.dy > 6) {
      revealIcon = Symbols.close_rounded;
      revealAlign = Alignment.center;
      revealOpacity = (_drag.dy / 60).clamp(0.0, 1.0).toDouble();
    } else if (_drag.dy < -6) {
      revealIcon = Symbols.open_in_full_rounded;
      revealAlign = Alignment.topCenter;
      revealOpacity = (-_drag.dy / 45).clamp(0.0, 1.0).toDouble();
    }
    if (revealOpacity > 0) {
      reveal = Positioned.fill(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Container(
            alignment: revealAlign,
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.7 * revealOpacity),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Opacity(
              opacity: revealOpacity,
              child: Icon(revealIcon, color: cs.onPrimaryContainer, size: 28),
            ),
          ),
        ),
      );
    }

    // تلاشي أثناء السحب للأسفل.
    final fade =
        _drag.dy > 0 ? (1 - _drag.dy / 170).clamp(0.3, 1.0).toDouble() : 1.0;

    final card = Transform.translate(
      offset: _drag,
      child: Opacity(
        opacity: fade,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Material(
            color: cs.secondaryContainer,
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openMusicPlayer(context),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        SongArt(
                          song: song,
                          size: 42,
                          radius: music.isPlaying ? 21 : 15,
                          bg: cs.primary,
                          fg: cs.onPrimary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: cs.onSecondaryContainer,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              AnimatedBuilder(
                                animation: Listenable.merge(
                                    [music.position, music.duration]),
                                builder: (_, __) {
                                  final total = music.duration.value;
                                  final shown = _seeking
                                      ? Duration(
                                          milliseconds:
                                              (_seekFrac * total.inMilliseconds)
                                                  .round())
                                      : music.position.value;
                                  final prefix = song.artist.isNotEmpty
                                      ? '${song.artist} · '
                                      : '';
                                  return Text(
                                    '$prefix${fmtDuration(shown)} / ${fmtDuration(total)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: _seeking
                                          ? cs.primary
                                          : cs.onSecondaryContainer
                                              .withValues(alpha: 0.7),
                                      fontSize: 11.5,
                                      fontWeight: _seeking
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: music.next,
                          icon: Icon(Symbols.skip_next_rounded,
                              color: cs.onSecondaryContainer),
                        ),
                        Material(
                          color: cs.primary,
                          borderRadius:
                              BorderRadius.circular(music.isPlaying ? 15 : 21),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: music.togglePlay,
                            child: SizedBox(
                              width: 42,
                              height: 42,
                              child: Icon(
                                music.isPlaying
                                    ? Symbols.pause_rounded
                                    : Symbols.play_arrow_rounded,
                                color: cs.onPrimary,
                                size: 24,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    // الشريط المتموّج القابل للسحب (منطقة لمس أعلى من الرسم).
                    LayoutBuilder(builder: (context, c) {
                      final w = c.maxWidth;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragStart: (d) {
                          HapticFeedback.selectionClick();
                          setState(() {
                            _seeking = true;
                            _seekFrac = _fracFor(d.localPosition.dx, w, rtl);
                          });
                        },
                        onHorizontalDragUpdate: (d) => setState(() =>
                            _seekFrac = _fracFor(d.localPosition.dx, w, rtl)),
                        onHorizontalDragEnd: (_) {
                          final total = music.duration.value;
                          if (total > Duration.zero) {
                            music.seek(Duration(
                                milliseconds:
                                    (_seekFrac * total.inMilliseconds).round()));
                          }
                          HapticFeedback.lightImpact();
                          setState(() => _seeking = false);
                        },
                        onHorizontalDragCancel: () =>
                            setState(() => _seeking = false),
                        child: SizedBox(
                          height: 26,
                          child: Center(
                            child: AnimatedBuilder(
                              animation: Listenable.merge(
                                  [music.position, music.duration]),
                              builder: (_, __) {
                                final total =
                                    music.duration.value.inMilliseconds;
                                final progress = _seeking
                                    ? _seekFrac
                                    : (total > 0
                                        ? (music.position.value.inMilliseconds /
                                                total)
                                            .clamp(0.0, 1.0)
                                            .toDouble()
                                        : 0.0);
                                return ExpressiveProgress(
                                  progress: progress,
                                  color: cs.primary,
                                  trackColor: cs.onSecondaryContainer
                                      .withValues(alpha: 0.25),
                                  height: 16,
                                );
                              },
                            ),
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // فقاعة الوقت أثناء السحب على الشريط، أو التلميح لمرة واحدة.
    Widget? bubble;
    if (_seeking) {
      final total = music.duration.value;
      final t =
          Duration(milliseconds: (_seekFrac * total.inMilliseconds).round());
      final x = rtl ? 1 - 2 * _seekFrac : 2 * _seekFrac - 1;
      bubble = Positioned(
        top: -40,
        left: 30,
        right: 30,
        child: Align(
          alignment: Alignment(x, 0),
          child: _pill(cs, fmtDuration(t), bold: true),
        ),
      );
    } else if (_showHint) {
      bubble = Positioned(
        top: -46,
        left: 16,
        right: 16,
        child: Center(child: _pill(cs, s.miniGestureHint, wide: true)),
      );
    }

    return GestureDetector(
      onHorizontalDragUpdate: _hUpdate,
      onHorizontalDragEnd: (d) => _hEnd(d, music, rtl),
      onHorizontalDragCancel: _snapBack,
      onVerticalDragUpdate: _vUpdate,
      onVerticalDragEnd: (d) => _vEnd(d, music),
      onVerticalDragCancel: _snapBack,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (reveal != null) reveal,
          card,
          if (bubble != null) bubble,
        ],
      ),
    );
  }

  Widget _pill(ColorScheme cs, String text,
      {bool bold = false, bool wide = false}) {
    return Material(
      color: cs.inverseSurface,
      elevation: 3,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: wide ? 14 : 12, vertical: 7),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: cs.onInverseSurface,
            fontSize: wide ? 12 : 13,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
