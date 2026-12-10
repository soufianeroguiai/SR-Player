import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../l10n/app_localizations.dart';
import '../providers/library_provider.dart';
import '../providers/player_provider.dart';
import '../widgets/video_card.dart';
import '../widgets/clip_menu.dart';
import '../widgets/expressive_header.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final lib = context.watch<LibraryProvider>();
    final currentVideoPath = context.watch<PlayerProvider>().currentVideo?.path;
    final videos = lib.allVideos
        .where((v) => lib.favoritePaths.contains(v.path))
        .toList();

    return Scaffold(
      body: Column(
        children: [
          ExpressiveHeader(title: t.favoritesTitle),
          Expanded(
            child: videos.isEmpty
                ? ExpressiveEmpty(
                    icon: Symbols.favorite_rounded, message: t.noFavoriteVideos)
                : ListView.builder(
                    padding: const EdgeInsets.only(top: 4, bottom: 90),
                    itemCount: videos.length,
                    itemBuilder: (_, i) => VideoCard(
                      video: videos[i],
                      isPlaying: videos[i].path == currentVideoPath,
                      onTap: () {
                        context.read<PlayerProvider>().openVideo(videos[i]);
                        Navigator.pop(context);
                      },
                      onMoreTap: () => showClipOptionsSheet(context, videos[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
