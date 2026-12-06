import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/music_strings.dart';
import '../../models/audio_item.dart';
import '../../providers/music_provider.dart';
import 'music_mini_player.dart';
import 'music_widgets.dart';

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
      appBar: AppBar(
        backgroundColor: cs.surface,
        scrolledUnderElevation: 0,
        title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (pl != null)
            PopupMenuButton<String>(
              icon: const Icon(Symbols.more_vert_rounded),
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
