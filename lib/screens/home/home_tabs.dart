import 'dart:io';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/models.dart';
import '../../providers/library_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/common.dart';

// ───────── home tabs ─────────

class LibraryTab extends StatelessWidget {
  final List<VideoItem> videos;
  final bool gridView;
  final int gridColumns;
  final void Function(VideoItem) onOpen;
  final void Function(VideoItem) onMore;
  final void Function(VideoItem)? onDismiss;
  final void Function(VideoItem)? onFavoriteSwipe;
  final void Function(VideoItem)? onDismissContinueWatching;
  final bool loading;
  final Set<VideoItem> selectedVideos;
  final void Function(VideoItem) onSelectionToggle;
  final AppLocalizations t;
  final LibraryError errorType;
  final VoidCallback? onRetry;
  final bool seriesView;
  final ValueChanged<bool> onSeriesViewChanged;
  final bool alphabeticalSort;

  const LibraryTab({
    super.key,
    required this.videos,
    required this.gridView,
    this.gridColumns = 2,
    required this.onOpen,
    required this.onMore,
    this.onDismiss,
    this.onFavoriteSwipe,
    this.onDismissContinueWatching,
    this.loading = false,
    this.selectedVideos = const {},
    required this.onSelectionToggle,
    required this.t,
    this.errorType = LibraryError.none,
    this.onRetry,
    this.seriesView = false,
    required this.onSeriesViewChanged,
    this.alphabeticalSort = true,
  });

  Widget _deleteBackground(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      alignment: Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Symbols.delete_rounded, color: cs.onErrorContainer),
          const SizedBox(width: 6),
          Text(
            t.delete,
            style: TextStyle(
              color: cs.onErrorContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _favoriteBackground(BuildContext context, bool isFav) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: cs.tertiaryContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isFav ? Symbols.favorite_rounded : Symbols.favorite_border_rounded,
            color: cs.onTertiaryContainer,
          ),
          const SizedBox(width: 6),
          Text(
            t.favoritesLabel,
            style: TextStyle(
              color: cs.onTertiaryContainer,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading && videos.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (videos.isEmpty && errorType != LibraryError.none) {
      final isPermission = errorType == LibraryError.permissionDenied;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isPermission
                    ? Symbols.no_photography_rounded
                    : Symbols.error_outline_rounded,
                size: 56,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                isPermission
                    ? t.permissionsRequiredBody
                    : t.scanFailedMessage,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Symbols.refresh_rounded),
                label: Text(
                    isPermission ? t.grantPermissionsButton : t.retryButton),
              ),
            ],
          ),
        ),
      );
    }
    if (videos.isEmpty) {
      return EmptyState(t.noVideosFound, Symbols.video_library_rounded, t);
    }

    final bool selectionMode = selectedVideos.isNotEmpty;
    final currentVideoPath = context.watch<PlayerProvider>().currentVideo?.path;

    final lib = context.watch<LibraryProvider>();
    VideoItem? heroVideo;
    Duration? heroPosition;
    if (!selectionMode && !seriesView && lib.recentPaths.isNotEmpty) {
      final path = lib.recentPaths.first;
      final pos = lib.getCachedPosition(path);
      final idx = lib.videos.indexWhere((v) => v.path == path);
      if (pos != null && idx >= 0 && pos.inSeconds > 5) {
        final v = lib.videos[idx];
        if (v.duration.inSeconds == 0 ||
            pos.inSeconds < v.duration.inSeconds - 10) {
          heroVideo = v;
          heroPosition = pos;
        }
      }
    }

    if (seriesView) {
      return _buildSeriesList(context, selectionMode);
    }

    Widget heroWidget = const SliverToBoxAdapter(child: SizedBox(height: 8));
    if (heroVideo != null) {
      final targetHero = heroVideo;
      final card = Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: _ContinueWatchingCard(
          video: targetHero,
          position: heroPosition!,
          onOpen: onOpen,
          t: t,
        ),
      );

      heroWidget = SliverToBoxAdapter(
        child: (!selectionMode && onDismissContinueWatching != null)
            ? Dismissible(
                key: ValueKey('cw_${targetHero.path}_${heroPosition.inSeconds}'),
                direction: DismissDirection.horizontal,
                background: _deleteBackground(context),
                secondaryBackground: _deleteBackground(context),
                onDismissed: (_) => onDismissContinueWatching!(targetHero),
                child: card,
              )
            : card,
      );
    }

    return AlphabetIndexedScroll(
      titles: [for (final v in videos) v.name],
      enabled: alphabeticalSort,
      builder: (context, controller, keyFor) => CustomScrollView(
        controller: controller,
        slivers: [
          heroWidget,
          if (gridView)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 110),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: gridColumns,
                    childAspectRatio: gridAspect(gridColumns),
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10),
                delegate: SliverChildBuilderDelegate(
                  (_, i) {
                    final v = videos[i];
                    return KeyedSubtree(
                        key: keyFor(i),
                        child: VideoGridCard(
                    compact: gridColumns > 2,
                          video: v,
                          isSelected: selectedVideos.contains(v),
                          selectionMode: selectionMode,
                          isPlaying: v.path == currentVideoPath,
                          onTap: selectionMode
                              ? () => onSelectionToggle(v)
                              : () => onOpen(v),
                          onMoreTap: () => onMore(v),
                          onLongPress: () => onSelectionToggle(v),
                        ));
                  },
                  childCount: videos.length,
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.only(top: 4, bottom: 110),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, i) {
                    final v = videos[i];
                    final rowCard = VideoCard(
                      video: v,
                      isSelected: selectedVideos.contains(v),
                      selectionMode: selectionMode,
                      isPlaying: v.path == currentVideoPath,
                      onTap: selectionMode
                          ? () => onSelectionToggle(v)
                          : () => onOpen(v),
                      onMoreTap: () => onMore(v),
                      onLongPress: () => onSelectionToggle(v),
                    );
                    if (selectionMode ||
                        (onDismiss == null && onFavoriteSwipe == null)) {
                      return KeyedSubtree(key: keyFor(i), child: rowCard);
                    }
                    final isFav = lib.isFavorite(v.path);
                    return KeyedSubtree(
                      key: keyFor(i),
                      child: Dismissible(
                        key: ValueKey('vid_${v.path}_$isFav'),
                        direction: DismissDirection.horizontal,
                        background: _favoriteBackground(context, isFav),
                        secondaryBackground: _deleteBackground(context),
                        confirmDismiss: (direction) async {
                          if (direction == DismissDirection.startToEnd) {
                            onFavoriteSwipe?.call(v);
                            return false;
                          }
                          return onDismiss != null;
                        },
                        onDismissed: (direction) {
                          if (direction == DismissDirection.endToStart) {
                            onDismiss?.call(v);
                          }
                        },
                        child: rowCard,
                      ),
                    );
                  },
                  childCount: videos.length,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSeriesList(BuildContext context, bool selectionMode) {
    final grouped = <String, _SeriesGroup>{};
    for (final video in videos) {
      final episode = _parseEpisode(video);
      if (episode == null) continue;
      final key = episode.seriesTitle.toLowerCase();
      final group = grouped.putIfAbsent(
        key,
        () => _SeriesGroup(title: episode.seriesTitle),
      );
      group.seasons.putIfAbsent(episode.season, () => []).add(episode);
    }

    if (grouped.isEmpty) {
      return EmptyState(t.noSeriesFound, Symbols.live_tv_rounded, t);
    }

    final series = grouped.values.toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    for (final group in series) {
      for (final episodes in group.seasons.values) {
        episodes.sort((a, b) => a.episode.compareTo(b.episode));
      }
    }

    return AlphabetIndexedScroll(
      titles: [for (final g in series) g.title],
      builder: (context, controller, keyFor) => ListView.builder(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 110),
        itemCount: series.length,
        itemBuilder: (context, index) {
          final group = series[index];
          final episodeCount = group.seasons.values.fold<int>(
            0,
            (count, episodes) => count + episodes.length,
          );
          final seasons = group.seasons.keys.toList()..sort();

          return KeyedSubtree(
            key: keyFor(index),
            child: Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ExpansionTile(
                leading: const Icon(Symbols.live_tv_rounded),
                title: Text(group.title,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(
                    '${seasons.length}${t.seasonLabel} · $episodeCount${t.episodeLabel}'),
                children: [
                  for (final season in seasons)
                    ExpansionTile(
                      key: PageStorageKey('${group.title}_$season'),
                      tilePadding: const EdgeInsetsDirectional.only(
                          start: 56, end: 16),
                      title: Text('${t.seasonLabel}$season'),
                      children: [
                        for (final episode in group.seasons[season]!)
                          _buildEpisodeTile(
                              context, episode, selectionMode),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEpisodeTile(
    BuildContext context,
    _SeriesEpisode episode,
    bool selectionMode,
  ) {
    final library = context.watch<LibraryProvider>();
    final position = library.getCachedPosition(episode.video.path);
    final durationMs = episode.video.duration.inMilliseconds;
    final progress = durationMs > 0 && position != null
        ? (position.inMilliseconds / durationMs).clamp(0.0, 1.0)
        : 0.0;
    final watched = durationMs > 0 && progress >= 0.9;
    final subtitle = watched
        ? t.watchedStatus
        : position != null
            ? '${t.continueLabel} ·${(progress * 100).round()}%'
            : t.newEpisodeStatus;
    final colorScheme = Theme.of(context).colorScheme;

    return ListTile(
      contentPadding: const EdgeInsetsDirectional.only(start: 76, end: 12),
      leading: Icon(
        watched ? Symbols.check_circle_rounded : Symbols.play_circle_rounded,
        color: watched ? colorScheme.tertiary : colorScheme.primary,
      ),
      title: Text(episode.video.name,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle),
      trailing: selectionMode
          ? Icon(selectedVideos.contains(episode.video)
              ? Icons.check_circle
              : Icons.circle_outlined)
          : SizedBox(
              width: 52,
              child: position == null
                  ? null
                  : LinearProgressIndicator(value: watched ? 1 : progress),
            ),
      selected: selectedVideos.contains(episode.video),
      onTap: selectionMode
          ? () => onSelectionToggle(episode.video)
          : () => onOpen(episode.video),
      onLongPress: () => onSelectionToggle(episode.video),
    );
  }

  _SeriesEpisode? _parseEpisode(VideoItem video) {
    final name = video.name;
    final match = RegExp(
              r'^(.*?)[\s._\-\[]*[Ss](\d{1,2})[\s._\-]*[Ee](\d{1,3})(?:[\s._\-\]].*)?$',
            ).firstMatch(name) ??
        RegExp(
          r'^(.*?)[\s._\-\[]+(\d{1,2})[xX](\d{1,3})(?:[\s._\-\]].*)?$',
        ).firstMatch(name);
    if (match == null) return null;

    final rawTitle = match.group(1)!.replaceAll(RegExp(r'[._]+'), ' ').trim();
    final title = rawTitle.replaceAll(RegExp(r'\s+'), ' ');
    if (title.isEmpty) return null;

    return _SeriesEpisode(
      seriesTitle: title,
      season: int.parse(match.group(2)!),
      episode: int.parse(match.group(3)!),
      video: video,
    );
  }
}

class _SeriesGroup {
  final String title;
  final Map<int, List<_SeriesEpisode>> seasons = {};

  _SeriesGroup({required this.title});
}

class _SeriesEpisode {
  final String seriesTitle;
  final int season;
  final int episode;
  final VideoItem video;

  const _SeriesEpisode({
    required this.seriesTitle,
    required this.season,
    required this.episode,
    required this.video,
  });
}

class RecentTab extends StatelessWidget {
  final List<String> paths;
  final List<VideoItem> all;
  final bool gridView;
  final int gridColumns;
  final void Function(String) onOpen;
  final VoidCallback onClear;
  final Set<VideoItem> selectedVideos;
  final void Function(VideoItem) onSelectionToggle;
  final AppLocalizations t;

  const RecentTab({
    super.key,
    required this.paths,
    required this.all,
    required this.gridView,
    this.gridColumns = 2,
    required this.onOpen,
    required this.onClear,
    this.selectedVideos = const {},
    required this.onSelectionToggle,
    required this.t,
  });

  List<VideoItem> get list {
    final map = {for (final v in all) v.path: v};
    return paths
        .map((p) {
          if (map.containsKey(p)) return map[p]!;
          try {
            if (!File(p).existsSync()) return null;
            final stat = File(p).statSync();
            return VideoItem.fromPath(
                path: p, size: stat.size, modified: stat.modified);
          } catch (_) {
            return null;
          }
        })
        .whereType<VideoItem>()
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = list;
    if (items.isEmpty) {
      return EmptyState(t.noRecentVideos, Symbols.history_rounded, t);
    }

    final bool selectionMode = selectedVideos.isNotEmpty;
    final currentVideoPath = context.watch<PlayerProvider>().currentVideo?.path;

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
        child: Row(children: [
          Icon(Symbols.history_rounded, size: 16, color: cs.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(t.fileCount(items.length),
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          const Spacer(),
          TextButton.icon(
              onPressed: onClear,
              icon: Icon(Symbols.delete_sweep_rounded,
                  size: 16, color: cs.error),
              label: Text(t.clear,
                  style: const TextStyle(color: Colors.red, fontSize: 12)),
              style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10))),
        ]),
      ),
      Expanded(
        child: gridView
            ? GridView.builder(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 110),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: gridColumns,
                    childAspectRatio: gridAspect(gridColumns),
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final v = items[i];
                  return VideoGridCard(
                    compact: gridColumns > 2,
                    video: v,
                    isSelected: selectedVideos.contains(v),
                    selectionMode: selectionMode,
                    isPlaying: v.path == currentVideoPath,
                    onTap: selectionMode
                        ? () => onSelectionToggle(v)
                        : () => onOpen(v.path),
                    onLongPress: () => onSelectionToggle(v),
                  );
                })
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 110),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final v = items[i];
                  return VideoCard(
                    video: v,
                    isSelected: selectedVideos.contains(v),
                    selectionMode: selectionMode,
                    isPlaying: v.path == currentVideoPath,
                    onTap: selectionMode
                        ? () => onSelectionToggle(v)
                        : () => onOpen(v.path),
                    onLongPress: () => onSelectionToggle(v),
                  );
                }),
      ),
    ]);
  }
}

class FoldersTab extends StatelessWidget {
  final Map<String, List<VideoItem>> byFolder;
  final void Function(String) onTap;
  final void Function(String folderName, List<VideoItem> videos)? onMore;
  final bool gridView;
  final String sortBy; // name | count | size | date
  final bool sortDesc;
  final AppLocalizations t;

  const FoldersTab({
    super.key,
    required this.byFolder,
    required this.onTap,
    this.onMore,
    this.gridView = false,
    this.sortBy = 'name',
    this.sortDesc = false,
    required this.t,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final keys = byFolder.keys.toList();
    int sizeOf(List<VideoItem> l) => l.fold<int>(0, (a, v) => a + v.size);
    DateTime newest(List<VideoItem> l) =>
        l.map((v) => v.modified).reduce((x, y) => x.isAfter(y) ? x : y);
    keys.sort((a, b) {
      final va = byFolder[a]!, vb = byFolder[b]!;
      final r = switch (sortBy) {
        'count' => va.length.compareTo(vb.length),
        'size' => sizeOf(va).compareTo(sizeOf(vb)),
        'date' => newest(va).compareTo(newest(vb)),
        _ => a.toLowerCase().compareTo(b.toLowerCase()),
      };
      return sortDesc ? -r : r;
    });
    if (keys.isEmpty) {
      return EmptyState(t.noFoldersFound, Symbols.folder_off_rounded, t);
    }

    final children = keys.map((folder) {
      final videos = byFolder[folder]!;
      final total = videos.fold<int>(0, (s, v) => s + v.size);
      final size = total < 1024 * 1024 * 1024
          ? '${(total / (1024 * 1024)).toStringAsFixed(0)} MB'
          : '${(total / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';

      if (gridView) {
        return GestureDetector(
          onTap: () => onTap(folder),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (onMore != null)
                        GestureDetector(
                          onTap: () => onMore!(folder, videos),
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Symbols.more_vert_rounded,
                                color: cs.onSurfaceVariant, size: 18),
                          ),
                        ),
                    ],
                  ),
                  Icon(Symbols.folder_rounded,
                      color: cs.onSecondaryContainer, size: 48),
                  const SizedBox(height: 8),
                  Text(folder,
                      style: TextStyle(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w600,
                          fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(t.folderVideoCount(videos.length, size),
                      style: TextStyle(
                          color: cs.onSurfaceVariant, fontSize: 11)),
                ],
              ),
            ),
          ),
        );
      } else {
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Material(
                color: cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(24),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 6),
                  leading: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                          color: cs.secondaryContainer,
                          borderRadius: BorderRadius.circular(16)),
                      child: Icon(Symbols.folder_rounded,
                          color: cs.onSecondaryContainer, size: 28)),
                  title: Text(folder,
                      style: TextStyle(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w600,
                          fontSize: 15)),
                  subtitle: Text(t.folderVideoCount(videos.length, size),
                      style: TextStyle(
                          color: cs.onSurfaceVariant, fontSize: 12)),
                  trailing: onMore != null
                      ? IconButton(
                          icon: Icon(Symbols.more_vert_rounded,
                              color: cs.onSurfaceVariant, size: 20),
                          onPressed: () => onMore!(folder, videos),
                        )
                      : null,
                  onTap: () => onTap(folder),
                )));
      }
    }).toList();

    if (gridView) {
      return GridView.count(
        crossAxisCount: 2,
        padding: const EdgeInsets.all(12),
        childAspectRatio: 1.2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        children: children,
      );
    } else {
      return ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 90),
        children: children,
      );
    }
  }
}

class EmptyState extends StatelessWidget {
  final String msg;
  final IconData icon;
  final AppLocalizations t;
  const EmptyState(this.msg, this.icon, this.t, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
                color: cs.secondaryContainer,
                borderRadius: BorderRadius.circular(32)),
            child: Icon(icon, size: 46, color: cs.onSecondaryContainer)),
        const SizedBox(height: 20),
        Text(msg,
            style: TextStyle(
                color: cs.onSurfaceVariant,
                fontSize: 17,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text(t.openFileHint,
            style: TextStyle(
                color: cs.onSurfaceVariant.withOpacity(0.6), fontSize: 13)),
      ]),
    );
  }
}

class _ContinueWatchingCard extends StatelessWidget {
  final VideoItem video;
  final Duration position;
  final void Function(VideoItem) onOpen;
  final AppLocalizations t;

  const _ContinueWatchingCard({
    required this.video,
    required this.position,
    required this.onOpen,
    required this.t,
  });

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = video.duration;
    final progress = total.inMilliseconds > 0
        ? position.inMilliseconds / total.inMilliseconds
        : null;
    final subtitle = total.inMilliseconds > 0
        ? '${_fmt(position)} /${_fmt(total)}'
        : t.resumeFrom(_fmt(position));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(
            t.continueWatching,
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Material(
          color: cs.tertiaryContainer,
          borderRadius: BorderRadius.circular(28),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onOpen(video),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: SizedBox(
                          width: 92,
                          height: 80,
                          child: VideoThumbnailLoader(
                              video: video, width: 92, height: 80),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              video.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: cs.onTertiaryContainer,
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              subtitle,
                              style: TextStyle(
                                  color: cs.tertiary, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: cs.tertiary,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(Symbols.play_arrow_rounded,
                            color: cs.onTertiary, size: 26),
                      ),
                    ],
                  ),
                  if (progress != null) ...[
                    const SizedBox(height: 10),
                    ExpressiveProgress(
                      progress: progress,
                      color: cs.tertiary,
                      trackColor:
                          cs.onTertiaryContainer.withValues(alpha: 0.25),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

// ───────── home search delegate ─────────

class VideoSearchDelegate extends SearchDelegate<VideoItem?> {
  final List<VideoItem> videos;
  final Future<void> Function(VideoItem) onOpen;
  final AppLocalizations t;

  VideoSearchDelegate(this.videos, this.onOpen, this.t);

  @override
  String get searchFieldLabel => t.searchHint;

  // حقل البحث ككبسولة مملوءة (نفس شريط البحث في الرئيسية)
  @override
  ThemeData appBarTheme(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    OutlineInputBorder pill() => OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: BorderSide.none,
        );
    return theme.copyWith(
      appBarTheme: AppBarTheme(
        backgroundColor: cs.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 72,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cs.surfaceContainerHigh,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        hintStyle: TextStyle(color: cs.onSurfaceVariant),
        border: pill(),
        enabledBorder: pill(),
        focusedBorder: pill(),
      ),
    );
  }

  @override
  List<Widget> buildActions(BuildContext context) => [
        if (query.isNotEmpty)
          IconButton(icon: const Icon(Symbols.close_rounded), onPressed: () => query = ''),
      ];

  @override
  Widget buildLeading(BuildContext context) =>
      IconButton(icon: const Icon(Symbols.arrow_back_rounded), onPressed: () => close(context, null));

  @override
  Widget buildResults(BuildContext context) => _list(context);

  @override
  Widget buildSuggestions(BuildContext context) => _list(context);

  Widget _list(BuildContext context) {
    final results = query.isEmpty
        ? videos
        : videos.where((v) => v.name.toLowerCase().contains(query.toLowerCase())).toList();
    if (results.isEmpty) {
      return ExpressiveEmpty(icon: Symbols.search_off_rounded, message: t.noResults);
    }
    return ListView.builder(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      itemCount: results.length,
      itemBuilder: (_, i) => VideoCard(
        video: results[i],
        onTap: () {
          close(context, results[i]);
          onOpen(results[i]);
        },
        onMoreTap: () => showClipOptionsSheet(context, results[i]),
      ),
    );
  }
}
