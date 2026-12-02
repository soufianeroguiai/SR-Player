import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/audio_item.dart';
import '../../providers/music_provider.dart';

enum _MusicFilter { all, favorites, folders }

String _fmtDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// تبويب الموسيقى: بحث، رقائق (الكل/المفضلة/المجلدات)، ترتيب، تشغيل الكل
/// والعشوائي، وقائمة أغاني بصفوف مقسّمة بنمط Material 3 Expressive.
class MusicTab extends StatefulWidget {
  const MusicTab({super.key});

  @override
  State<MusicTab> createState() => _MusicTabState();
}

class _MusicTabState extends State<MusicTab> {
  final TextEditingController _search = TextEditingController();
  String _query = '';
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
    super.dispose();
  }

  Widget _chip(ColorScheme cs, String label, bool selected, VoidCallback onTap) {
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context)!;
    final music = context.watch<MusicProvider>();

    var list = music.songs;
    if (_filter == _MusicFilter.favorites) {
      list = list.where((s) => music.isFavorite(s.path)).toList();
    }
    if (_query.trim().isNotEmpty) {
      final q = _query.trim().toLowerCase();
      list = list
          .where((s) =>
              s.title.toLowerCase().contains(q) ||
              s.folder.toLowerCase().contains(q))
          .toList();
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Column(
            children: [
              // شريط البحث
              Container(
                height: 52,
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v),
                  textInputAction: TextInputAction.search,
                  style: TextStyle(color: cs.onSurface, fontSize: 14),
                  decoration: InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: t.searchSongsHint,
                    hintStyle:
                        TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
                    prefixIcon:
                        Icon(Icons.search_rounded, color: cs.onSurfaceVariant),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => setState(() {
                              _search.clear();
                              _query = '';
                            }),
                          ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 15),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // الرقائق + الترتيب
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _chip(cs, t.allSongsChip,
                              _filter == _MusicFilter.all,
                              () => setState(() => _filter = _MusicFilter.all)),
                          const SizedBox(width: 8),
                          _chip(cs, t.favoritesLabel,
                              _filter == _MusicFilter.favorites,
                              () => setState(
                                  () => _filter = _MusicFilter.favorites)),
                          const SizedBox(width: 8),
                          _chip(cs, t.foldersChip,
                              _filter == _MusicFilter.folders,
                              () => setState(
                                  () => _filter = _MusicFilter.folders)),
                        ],
                      ),
                    ),
                  ),
                  PopupMenuButton<MusicSort>(
                    tooltip: t.sortByTitle,
                    icon: Icon(Symbols.sort_rounded, color: cs.onSecondaryContainer),
                    style: IconButton.styleFrom(
                      backgroundColor: cs.secondaryContainer,
                      minimumSize: const Size(44, 44),
                    ),
                    initialValue: music.sort,
                    onSelected: music.setSort,
                    itemBuilder: (_) => [
                      PopupMenuItem(
                          value: MusicSort.title, child: Text(t.sortByName)),
                      PopupMenuItem(
                          value: MusicSort.date, child: Text(t.sortByDate)),
                      PopupMenuItem(
                          value: MusicSort.duration,
                          child: Text(t.sortByDuration)),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // تشغيل الكل / عشوائي
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: list.isEmpty ? null : () => music.playAll(list),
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
          ),
        ),
        Expanded(child: _buildBody(context, cs, t, music, list)),
      ],
    );
  }

  Widget _buildBody(BuildContext context, ColorScheme cs, AppLocalizations t,
      MusicProvider music, List<AudioItem> list) {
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
              Icon(Symbols.music_off_rounded, size: 56, color: cs.onSurfaceVariant),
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
    if (list.isEmpty) {
      return RefreshIndicator(
        onRefresh: music.scan,
        child: ListView(
          children: [
            const SizedBox(height: 90),
            Icon(Symbols.music_note_rounded, size: 56, color: cs.onSurfaceVariant),
            const SizedBox(height: 12),
            Center(
              child: Text(t.noSongsFound,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 15)),
            ),
          ],
        ),
      );
    }

    // تجميع حسب المجلد عند اختيار "المجلدات"
    final groups = <String, List<AudioItem>>{};
    if (_filter == _MusicFilter.folders) {
      for (final s in list) {
        groups.putIfAbsent(s.folder.isEmpty ? '—' : s.folder, () => []).add(s);
      }
    } else {
      groups[''] = list;
    }
    final folderNames = groups.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    final flat = <AudioItem>[
      for (final f in folderNames) ...groups[f]!,
    ];

    final entries = <Widget>[];
    var flatIndex = 0;
    for (final folder in folderNames) {
      final songs = groups[folder]!;
      if (_filter == _MusicFilter.folders) {
        entries.add(Padding(
          padding: const EdgeInsets.fromLTRB(8, 14, 8, 6),
          child: Text(folder,
              style: TextStyle(
                  color: cs.primary, fontSize: 13, fontWeight: FontWeight.w600)),
        ));
      }
      for (var i = 0; i < songs.length; i++) {
        final song = songs[i];
        final startIndex = flatIndex++;
        final isCurrent = music.current == song;
        entries.add(_SongTile(
          song: song,
          isCurrent: isCurrent,
          isPlaying: isCurrent && music.isPlaying,
          isFirst: i == 0,
          isLast: i == songs.length - 1,
          isFavorite: music.isFavorite(song.path),
          onTap: () => music.playQueue(flat, startIndex),
          onPlayNext: () => music.playNextItem(song),
          onEnqueue: () => music.enqueue(song),
          onToggleFavorite: () => music.toggleFavorite(song.path),
          t: t,
        ));
      }
    }

    return RefreshIndicator(
      onRefresh: music.scan,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
        children: entries,
      ),
    );
  }
}

enum _SongAction { playNext, enqueue, favorite }

class _SongTile extends StatelessWidget {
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
  final AppLocalizations t;

  const _SongTile({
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
    final bg = isCurrent ? cs.primaryContainer : cs.surfaceContainerHigh;
    final fg = isCurrent ? cs.onPrimaryContainer : cs.onSurface;
    final sub = isCurrent ? cs.primary : cs.onSurfaceVariant;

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
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 62),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: isCurrent ? cs.primary : artBg,
                      borderRadius: BorderRadius.circular(isPlaying ? 23 : 15),
                    ),
                    child: Icon(
                      isCurrent
                          ? (isPlaying
                              ? Symbols.equalizer_rounded
                              : Symbols.pause_rounded)
                          : Symbols.music_note_rounded,
                      size: 22,
                      color: isCurrent ? cs.onPrimary : artFg,
                    ),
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
                          [
                            if (song.folder.isNotEmpty) song.folder,
                            _fmtDuration(song.duration),
                          ].join(' · '),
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
                  PopupMenuButton<_SongAction>(
                    icon: Icon(Symbols.more_vert_rounded, color: sub),
                    onSelected: (a) {
                      switch (a) {
                        case _SongAction.playNext:
                          onPlayNext();
                          break;
                        case _SongAction.enqueue:
                          onEnqueue();
                          break;
                        case _SongAction.favorite:
                          onToggleFavorite();
                          break;
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(
                          value: _SongAction.playNext,
                          child: Text(t.playNextAction)),
                      PopupMenuItem(
                          value: _SongAction.enqueue,
                          child: Text(t.addToQueueAction)),
                      PopupMenuItem(
                          value: _SongAction.favorite,
                          child: Text(t.favoritesLabel)),
                    ],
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
