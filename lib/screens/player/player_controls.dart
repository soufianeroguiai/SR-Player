import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../services/pip_service.dart';
import 'player_panel_kit.dart';

/// كبسولة زجاجية: خلفية داكنة شبه شفافة مع blur خفيف.
class GlassCapsule extends StatelessWidget {
  static const double blurSigma = 6;

  final Widget child;
  final double radius;
  final double? height;
  final EdgeInsetsGeometry padding;

  const GlassCapsule({
    super.key,
    required this.child,
    this.radius = 22,
    this.height,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final cs = PlayerPalette.of(context);
    final body = Container(
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
                cs.primary.withValues(alpha: 0.06), const Color(0xFF16161B))
            .withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
            color: Colors.white.withValues(alpha: 0.14), width: 0.8),
      ),
      child: child,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: blurSigma > 0
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
              child: body,
            )
          : body,
    );
  }
}

class _CapBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool active;
  final double size;
  final double iconSize;
  final String? tooltip;

  const _CapBtn({
    required this.icon,
    required this.onTap,
    this.active = false,
    this.size = 40,
    this.iconSize = 22,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final cs = PlayerPalette.of(context);
    Widget btn = Material(
      color: active ? cs.primaryContainer : Colors.transparent,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(
            icon,
            size: iconSize,
            color: active
                ? cs.onPrimaryContainer
                : Colors.white.withValues(alpha: 0.95),
          ),
        ),
      ),
    );
    if (tooltip != null) btn = Tooltip(message: tooltip!, child: btn);
    return btn;
  }
}

// ───────────────────────── الشريط العلوي ─────────────────────────

class PlayerTopBar extends StatelessWidget {
  final String videoName;
  final VoidCallback onBack;
  final VoidCallback onQuickActions;
  final VoidCallback onPip;
  final VoidCallback onToggleLock;
  final bool isQuickActionsActive;
  final List<Widget> quickActionWidgets;
  final bool showClock;
  final bool showBattery;

  const PlayerTopBar({
    super.key,
    required this.videoName,
    required this.onBack,
    required this.onQuickActions,
    required this.onPip,
    required this.onToggleLock,
    this.isQuickActionsActive = false,
    this.quickActionWidgets = const [],
    this.showClock = false,
    this.showBattery = false,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        child: Row(
          children: [
            GlassCapsule(
              radius: 24,
              height: 48,
              padding: const EdgeInsets.fromLTRB(4, 0, 16, 0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _CapBtn(
                    icon: Symbols.arrow_back_rounded,
                    onTap: onBack,
                    size: 40,
                  ),
                  const SizedBox(width: 6),
                  _VideoTitleWidget(
                      videoName: videoName, screenWidth: screenWidth),
                ],
              ),
            ),
            const Spacer(),
            GlassCapsule(
              radius: 24,
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showClock || showBattery)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: _StatusInfo(
                          showClock: showClock, showBattery: showBattery),
                    ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.centerRight,
                    child: isQuickActionsActive
                        ? Container(
                            constraints:
                                BoxConstraints(maxWidth: screenWidth * 0.4),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: quickActionWidgets,
                              ),
                            ),
                          )
                        : const SizedBox(width: 0, height: 40),
                  ),
                  _CapBtn(
                    icon: isQuickActionsActive
                        ? Symbols.keyboard_arrow_right_rounded
                        : Symbols.keyboard_arrow_left_rounded,
                    active: isQuickActionsActive,
                    onTap: onQuickActions,
                  ),
                  _CapBtn(
                    icon: Symbols.picture_in_picture_rounded,
                    iconSize: 21,
                    onTap: onPip,
                  ),
                  _CapBtn(
                    icon: Symbols.lock_rounded,
                    iconSize: 21,
                    onTap: onToggleLock,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── الشريط الجانبي ─────────────────────────

/// كبسولة عمودية مختصرة: الصوت، الترجمة، الإعدادات فقط.
class PlayerSideRail extends StatelessWidget {
  final VoidCallback onAudio;
  final VoidCallback onSubtitle;
  final VoidCallback onSettings;
  final bool isAudioActive;
  final bool isSubtitleActive;

  const PlayerSideRail({
    super.key,
    required this.onAudio,
    required this.onSubtitle,
    required this.onSettings,
    required this.isAudioActive,
    required this.isSubtitleActive,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCapsule(
      radius: 28,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _CapBtn(
            icon: Symbols.graphic_eq_rounded,
            active: isAudioActive,
            onTap: onAudio,
            size: 44,
          ),
          _CapBtn(
            icon: isSubtitleActive
                ? Symbols.closed_caption_rounded
                : Symbols.closed_caption_off_rounded,
            active: isSubtitleActive,
            onTap: onSubtitle,
            size: 44,
          ),
          _CapBtn(
            icon: Symbols.settings_rounded,
            onTap: onSettings,
            size: 44,
          ),
        ],
      ),
    );
  }
}

class _StatusInfo extends StatefulWidget {
  final bool showClock;
  final bool showBattery;
  const _StatusInfo({required this.showClock, required this.showBattery});

  @override
  State<_StatusInfo> createState() => _StatusInfoState();
}

class _StatusInfoState extends State<_StatusInfo> {
  Timer? _timer;
  DateTime _now = DateTime.now();
  int _battery = -1;

  @override
  void initState() {
    super.initState();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _tick());
  }

  Future<void> _tick() async {
    final level = widget.showBattery ? await PipService.getBatteryLevel() : -1;
    if (!mounted) return;
    setState(() {
      _now = DateTime.now();
      _battery = level;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(color: Colors.white70, fontSize: 12);
    final time =
        '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}';
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (widget.showBattery && _battery >= 0) ...[
        const Icon(Symbols.battery_full_rounded,
            color: Colors.white70, size: 16),
        const SizedBox(width: 2),
        Text('$_battery%', style: style),
      ],
      if (widget.showBattery && _battery >= 0 && widget.showClock)
        const SizedBox(width: 8),
      if (widget.showClock) Text(time, style: style),
    ]);
  }
}

class _VideoTitleWidget extends StatefulWidget {
  final String videoName;
  final double screenWidth;

  const _VideoTitleWidget({required this.videoName, required this.screenWidth});

  @override
  State<_VideoTitleWidget> createState() => _VideoTitleWidgetState();
}

class _VideoTitleWidgetState extends State<_VideoTitleWidget> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          Opacity(
            opacity: _isPressed ? 0.0 : 1.0,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.screenWidth * 0.25),
              child: _MarqueeText(
                text: widget.videoName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  shadows: [Shadow(color: Colors.black87, blurRadius: 6)],
                ),
              ),
            ),
          ),
          if (_isPressed)
            Positioned(
              left: -8,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.white24, width: 1),
                  boxShadow: const [
                    BoxShadow(
                        color: Colors.black54,
                        blurRadius: 8,
                        offset: Offset(0, 4))
                  ],
                ),
                constraints: BoxConstraints(maxWidth: widget.screenWidth * 0.75),
                child: Text(
                  widget.videoName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                  softWrap: true,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MarqueeText extends StatefulWidget {
  final String text;
  final TextStyle style;
  const _MarqueeText({required this.text, required this.style});

  @override
  State<_MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<_MarqueeText>
    with SingleTickerProviderStateMixin {
  late final ScrollController _scrollController;
  late final AnimationController _controller;
  double _textWidth = 0;
  bool _needsMarquee = false;

  static const double _pixelsPerSecond = 40;
  static const double _gap = 40;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _controller = AnimationController(vsync: this)
      ..addListener(() {
        if (!_scrollController.hasClients) return;
        _scrollController.jumpTo(_controller.value * (_textWidth + _gap));
      });
    WidgetsBinding.instance.addPostFrameCallback(_measure);
  }

  void _measure(_) {
    final textPainter = TextPainter(
      text: TextSpan(text: widget.text, style: widget.style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: double.infinity);
    _textWidth = textPainter.width;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox != null && _textWidth > renderBox.size.width) {
      setState(() => _needsMarquee = true);
      _startScroll();
    }
  }

  void _startScroll() {
    final totalDistance = _textWidth + _gap;
    final seconds = totalDistance / _pixelsPerSecond;
    _controller
      ..duration = Duration(milliseconds: (seconds * 1000).round())
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_needsMarquee) {
      return Text(widget.text,
          style: widget.style, maxLines: 1, overflow: TextOverflow.ellipsis);
    }
    return SizedBox(
      height: 20,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        controller: _scrollController,
        physics: const NeverScrollableScrollPhysics(),
        child: Row(
          children: [
            Text(widget.text,
                style: widget.style, maxLines: 1, softWrap: false),
            const SizedBox(width: 40),
            Text(widget.text,
                style: widget.style, maxLines: 1, softWrap: false),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── الدوك السفلي ─────────────────────────

class PlayerBottomBar extends StatefulWidget {
  final Duration position;
  final Duration duration;
  final ValueChanged<double> onSeek;
  final bool isPlaying;
  final bool isBuffering;
  final VoidCallback onPlayPause;
  final VoidCallback onSkipBack;
  final VoidCallback onSkipForward;
  final List<({String title, Duration start})> chapters;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final bool hasPrevious;
  final bool hasNext;
  final bool showRemainingTime;
  final bool showElapsedTime;
  final bool showVideoTitle;
  final bool showSeekPreview;

  const PlayerBottomBar({
    super.key,
    required this.position,
    required this.duration,
    required this.onSeek,
    required this.isPlaying,
    this.isBuffering = false,
    required this.onPlayPause,
    required this.onSkipBack,
    required this.onSkipForward,
    this.chapters = const [],
    this.onPrevious,
    this.onNext,
    this.hasPrevious = true,
    this.hasNext = true,
    this.showRemainingTime = true,
    this.showElapsedTime = true,
    this.showVideoTitle = true,
    this.showSeekPreview = true,
  });

  @override
  State<PlayerBottomBar> createState() => _PlayerBottomBarState();
}

class _PlayerBottomBarState extends State<PlayerBottomBar> {
  bool _isSliding = false;
  double? _tempSliderValue;
  int _seekToken = 0;

  String? get _currentChapter {
    if (widget.chapters.isEmpty || widget.duration.inMilliseconds == 0) {
      return null;
    }
    String? name;
    for (final ch in widget.chapters) {
      if (widget.position >= ch.start) {
        name = ch.title;
      } else {
        break;
      }
    }
    return name;
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  Future<void> _finishSeek(double v) async {
    widget.onSeek(v);
    final token = ++_seekToken;
    setState(() => _tempSliderValue = v);
    await Future.delayed(const Duration(milliseconds: 400));
    if (mounted && token == _seekToken) {
      setState(() {
        _isSliding = false;
        _tempSliderValue = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = PlayerPalette.of(context);
    final totalMs = widget.duration.inMilliseconds;
    final progress = totalMs > 0
        ? (widget.position.inMilliseconds / totalMs).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final shown = _tempSliderValue ?? progress;
    final dragPosition = Duration(milliseconds: (shown * totalMs).round());
    final chapterRatios = totalMs > 0
        ? widget.chapters
            .map((c) => c.start.inMilliseconds / totalMs)
            .where((r) => r > 0 && r < 1)
            .toList()
        : <double>[];
    final chapterName = widget.showVideoTitle ? _currentChapter : null;
    final highlightTime = _isSliding && widget.showSeekPreview;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 560;
            return GlassCapsule(
              radius: 34,
              padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
              child: Row(
                children: [
                  if (wide && widget.onPrevious != null)
                    _CapBtn(
                        icon: Symbols.skip_previous_rounded,
                        iconSize: 22,
                        size: 36,
                        onTap: widget.onPrevious!),
                  if (wide)
                    _CapBtn(
                        icon: Symbols.replay_10_rounded,
                        iconSize: 22,
                        size: 36,
                        onTap: widget.onSkipBack),
                  _PlayButton(
                    isPlaying: widget.isPlaying,
                    isBuffering: widget.isBuffering,
                    onTap: widget.onPlayPause,
                  ),
                  if (wide)
                    _CapBtn(
                        icon: Symbols.forward_10_rounded,
                        iconSize: 22,
                        size: 36,
                        onTap: widget.onSkipForward),
                  if (widget.onNext != null)
                    _CapBtn(
                        icon: Symbols.skip_next_rounded,
                        iconSize: 22,
                        size: 36,
                        onTap: widget.onNext!),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        WavySeekBar(
                          value: shown,
                          dragging: _isSliding,
                          isPlaying: widget.isPlaying,
                          chapterRatios: chapterRatios,
                          activeColor: cs.primary,
                          inactiveColor: Colors.white.withValues(alpha: 0.28),
                          markColor: Colors.white.withValues(alpha: 0.9),
                          onSeekStart: (v) {
                            _seekToken++;
                            setState(() {
                              _isSliding = true;
                              _tempSliderValue = v;
                            });
                          },
                          onSeekUpdate: (v) =>
                              setState(() => _tempSliderValue = v),
                          onSeekEnd: _finishSeek,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Row(
                            children: [
                              if (widget.showElapsedTime)
                                _TimeLabel(
                                  text: _fmt(_isSliding
                                      ? dragPosition
                                      : widget.position),
                                  highlighted: highlightTime,
                                  cs: cs,
                                ),
                              Expanded(
                                child: chapterName == null
                                    ? const SizedBox.shrink()
                                    : Text(
                                        chapterName,
                                        textAlign: TextAlign.center,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.white
                                              .withValues(alpha: 0.7),
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                              ),
                              if (widget.showRemainingTime)
                                Text(
                                  _fmt(widget.duration),
                                  style: TextStyle(
                                    color:
                                        Colors.white.withValues(alpha: 0.7),
                                    fontSize: 12,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures()
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// تسمية الوقت أسفل الشريط. عند السحب (highlighted=true) تتضخم وتُبرز
/// الوقت المستهدف — هذا بمثابة "seek preview" عملي بدون صور مصغّرة.
class _TimeLabel extends StatelessWidget {
  final String text;
  final bool highlighted;
  final ColorScheme cs;
  const _TimeLabel(
      {required this.text, required this.highlighted, required this.cs});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.symmetric(
        horizontal: highlighted ? 10 : 7,
        vertical: highlighted ? 3 : 1,
      ),
      decoration: BoxDecoration(
        color: highlighted ? cs.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(highlighted ? 12 : 9),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: highlighted
              ? cs.onPrimary
              : Colors.white.withValues(alpha: 0.7),
          fontSize: highlighted ? 13.5 : 12,
          fontWeight: highlighted ? FontWeight.w700 : FontWeight.w400,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// زر التشغيل في الشريط السفلي: 64×64 مع توهج. عندما يكون الفيديو في وضع
/// التحميل، تظهر حلقة تقدم بيضاء حول الزر.
class _PlayButton extends StatelessWidget {
  final bool isPlaying;
  final bool isBuffering;
  final VoidCallback onTap;
  const _PlayButton({
    required this.isPlaying,
    required this.isBuffering,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = PlayerPalette.of(context);
    const size = 64.0;
    final radius = isPlaying ? 20.0 : size / 2;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: cs.primary,
              borderRadius: BorderRadius.circular(radius),
              boxShadow: [
                BoxShadow(
                  color: cs.primary.withValues(alpha: 0.32),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(radius),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) =>
                      ScaleTransition(scale: animation, child: child),
                  child: Icon(
                    isPlaying
                        ? Symbols.pause_rounded
                        : Symbols.play_arrow_rounded,
                    key: ValueKey<bool>(isPlaying),
                    color: cs.onPrimary,
                    size: 36,
                  ),
                ),
              ),
            ),
          ),
          if (isBuffering)
            SizedBox(
              width: size + 10,
              height: size + 10,
              child: const CircularProgressIndicator(
                strokeWidth: 3,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                backgroundColor: Color(0x38FFFFFF),
              ),
            ),
        ],
      ),
    );
  }
}

/// زر تشغيل مركزي كبير (84×84) يظهر عند الإيقاف المؤقت فقط.
/// عند التحميل، تظهر حلقة تقدم حوله.
class CenterPlayButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool isBuffering;
  const CenterPlayButton({
    super.key,
    required this.onTap,
    this.isBuffering = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = PlayerPalette.of(context);
    const size = 84.0;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.85, end: 1.0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: SizedBox(
        width: size + 12,
        height: size + 12,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (isBuffering)
              SizedBox(
                width: size + 12,
                height: size + 12,
                child: const CircularProgressIndicator(
                  strokeWidth: 3.5,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  backgroundColor: Color(0x38FFFFFF),
                ),
              ),
            Semantics(
              button: true,
              label: 'Play',
              child: GestureDetector(
                onTap: onTap,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: cs.primary.withValues(alpha: 0.95),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: cs.primary.withValues(alpha: 0.45),
                        blurRadius: 28,
                        spreadRadius: 4,
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onTap,
                      child: Icon(
                        Symbols.play_arrow_rounded,
                        color: cs.onPrimary,
                        size: 48,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── شريط التقدّم المتموّج ─────────────────────────

class WavySeekBar extends StatefulWidget {
  final double value;
  final bool dragging;
  final bool isPlaying;
  final List<double> chapterRatios;
  final Color activeColor;
  final Color inactiveColor;
  final Color markColor;
  final ValueChanged<double> onSeekStart;
  final ValueChanged<double> onSeekUpdate;
  final ValueChanged<double> onSeekEnd;

  const WavySeekBar({
    super.key,
    required this.value,
    required this.dragging,
    required this.isPlaying,
    required this.chapterRatios,
    required this.activeColor,
    required this.inactiveColor,
    required this.markColor,
    required this.onSeekStart,
    required this.onSeekUpdate,
    required this.onSeekEnd,
  });

  @override
  State<WavySeekBar> createState() => _WavySeekBarState();
}

class _WavySeekBarState extends State<WavySeekBar>
    with TickerProviderStateMixin {
  late final AnimationController _phase;
  late final AnimationController _amp;
  double _dragValue = 0;

  @override
  void initState() {
    super.initState();
    _phase = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1600));
    _amp = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 300),
        value: widget.isPlaying ? 1 : 0);
    if (widget.isPlaying) _phase.repeat();
  }

  @override
  void didUpdateWidget(covariant WavySeekBar old) {
    super.didUpdateWidget(old);
    if (old.isPlaying != widget.isPlaying) {
      if (widget.isPlaying) {
        _amp.forward();
        _phase.repeat();
      } else {
        _amp.reverse();
        _phase.stop();
      }
    }
  }

  @override
  void dispose() {
    _phase.dispose();
    _amp.dispose();
    super.dispose();
  }

  double _ratio(double dx, double width) =>
      width <= 0 ? 0.0 : (dx / width).clamp(0.0, 1.0).toDouble();

  double _snap(double ratio, double width) {
    for (final r in widget.chapterRatios) {
      if ((r - ratio).abs() * width < 12) return r;
    }
    return ratio;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) =>
              widget.onSeekEnd(_snap(_ratio(d.localPosition.dx, width), width)),
          onHorizontalDragStart: (d) {
            HapticFeedback.selectionClick();
            _dragValue = _ratio(d.localPosition.dx, width);
            widget.onSeekStart(_dragValue);
          },
          onHorizontalDragUpdate: (d) {
            _dragValue = _ratio(d.localPosition.dx, width);
            widget.onSeekUpdate(_dragValue);
          },
          onHorizontalDragEnd: (_) {
            HapticFeedback.selectionClick();
            widget.onSeekEnd(_dragValue);
          },
          child: SizedBox(
            height: 36,
            width: double.infinity,
            child: CustomPaint(
              painter: _WavePainter(
                repaint: Listenable.merge([_phase, _amp]),
                phase: _phase,
                amp: _amp,
                value: widget.value,
                dragging: widget.dragging,
                chapterRatios: widget.chapterRatios,
                activeColor: widget.activeColor,
                inactiveColor: widget.inactiveColor,
                markColor: widget.markColor,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _WavePainter extends CustomPainter {
  final Animation<double> phase;
  final Animation<double> amp;
  final double value;
  final bool dragging;
  final List<double> chapterRatios;
  final Color activeColor;
  final Color inactiveColor;
  final Color markColor;

  _WavePainter({
    required Listenable repaint,
    required this.phase,
    required this.amp,
    required this.value,
    required this.dragging,
    required this.chapterRatios,
    required this.activeColor,
    required this.inactiveColor,
    required this.markColor,
  }) : super(repaint: repaint);

  static const double _stroke = 4;
  static const double _wavelength = 24;
  static const double _gap = 6;
  // سعة الموجة خُفّضت من 3.2 إلى 1.5 لتبدو أنعم وأقل إزعاجاً بصرياً.
  static const double _amplitude = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final x = (value * size.width).clamp(0.0, size.width).toDouble();
    final amplitude = _amplitude * amp.value * (dragging ? 0.5 : 1.0);

    final inactive = Paint()
      ..color = inactiveColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    final active = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;

    final restStart = x + _gap;
    final restEnd = size.width - _stroke / 2;
    if (restStart < restEnd) {
      canvas.drawLine(Offset(restStart, cy), Offset(restEnd, cy), inactive);
    }

    final waveEnd = x - _gap;
    if (waveEnd > _stroke / 2) {
      final path = Path()..moveTo(_stroke / 2, cy);
      final shift = phase.value * 2 * math.pi;
      for (double px = _stroke / 2; px <= waveEnd; px += 2) {
        final y =
            cy + amplitude * math.sin(2 * math.pi * px / _wavelength - shift);
        path.lineTo(px, y);
      }
      canvas.drawPath(path, active);
    }

    // علامات الفصول: كبّرناها من 2.4 إلى 4.0 لتكون أوضح.
    final dot = Paint()..color = markColor;
    for (final r in chapterRatios) {
      final px = r * size.width;
      if ((px - x).abs() < 9) continue;
      canvas.drawCircle(Offset(px, cy), 4.0, dot);
    }

    final w = dragging ? 6.0 : 4.0;
    final h = dragging ? 28.0 : 22.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, cy), width: w, height: h),
        const Radius.circular(3),
      ),
      Paint()..color = activeColor,
    );
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) =>
      old.value != value ||
      old.dragging != dragging ||
      old.activeColor != activeColor ||
      old.inactiveColor != inactiveColor ||
      old.chapterRatios != chapterRatios;
}