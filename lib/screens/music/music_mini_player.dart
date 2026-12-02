import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../providers/music_provider.dart';
import '../../widgets/wavy_progress.dart';
import 'music_player_screen.dart';

String _fmt(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// مشغّل مصغّر عائم فوق شريط التنقل: يظهر عند وجود أغنية قيد التشغيل،
/// وضغطه يفتح شاشة "قيد التشغيل".
class MusicMiniPlayer extends StatelessWidget {
  const MusicMiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final song = music.current;
    if (song == null) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Material(
        color: cs.secondaryContainer,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openMusicPlayer(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: cs.primary,
                        borderRadius:
                            BorderRadius.circular(music.isPlaying ? 21 : 15),
                      ),
                      child: Icon(Symbols.music_note_rounded,
                          size: 22, color: cs.onPrimary),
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
                            builder: (_, __) => Text(
                              '${_fmt(music.position.value)} / ${_fmt(music.duration.value)}',
                              style: TextStyle(
                                  color: cs.onSecondaryContainer
                                      .withValues(alpha: 0.7),
                                  fontSize: 11.5),
                            ),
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
                const SizedBox(height: 6),
                AnimatedBuilder(
                  animation:
                      Listenable.merge([music.position, music.duration]),
                  builder: (_, __) {
                    final total = music.duration.value.inMilliseconds;
                    final progress = total > 0
                        ? music.position.value.inMilliseconds / total
                        : 0.0;
                    return WavyProgress(
                      progress: progress,
                      color: cs.primary,
                      trackColor:
                          cs.onSecondaryContainer.withValues(alpha: 0.25),
                      height: 10,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
