import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../l10n/music_strings.dart';
import '../../providers/music_provider.dart';
import '../../widgets/expressive_progress.dart';
import 'music_player_screen.dart';
import 'music_widgets.dart';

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
