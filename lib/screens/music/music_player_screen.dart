import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/music_strings.dart';
import '../../providers/music_provider.dart';
import '../player/player_controls.dart' show ExpressiveSeekBar;
import 'music_sheets.dart';
import 'music_widgets.dart';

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
