import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../models/video_item.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../widgets/video_card.dart';
import '../widgets/clip_menu.dart';
import '../widgets/expressive_header.dart';
import '../l10n/app_localizations.dart';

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
