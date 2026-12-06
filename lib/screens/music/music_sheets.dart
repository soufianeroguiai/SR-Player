import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../../l10n/music_strings.dart';
import '../../providers/music_provider.dart';
import '../../services/lrc_parser.dart';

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
