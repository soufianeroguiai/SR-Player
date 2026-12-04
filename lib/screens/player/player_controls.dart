import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../services/pip_service.dart';
import 'player_fit_mode.dart';
import 'player_panel_kit.dart';

/// أداة مساعدة لبناء أيقونة Material Symbols بأسلوب Material 3 Expressive.
Widget _expressiveIcon(
  IconData icon, {
  required Color color,
  required double size,
  bool filled = false,
  double weight = 550,
  double grade = 0,
  double opticalSize = 24,
  List<Shadow>? shadows,
}) {
  return Icon(
    icon,
    size: size,
    color: color,
    fill: filled ? 1.0 : 0.0,
    weight: filled ? (weight + 110).clamp(100, 900) : weight,
    grade: filled ? grade.clamp(-50, 200) : 0,
    opticalSize: opticalSize.clamp(20, 48),
    shadows: shadows,
  );
}

/// زر أيقونة تعبيري نظيف بدون كبسولة أو ضبابية (Material 3 Expressive).
class _ExpressiveBtn extends StatefulWidget {
  final IconData icon;
  final IconData? activeIcon;
  final VoidCallback onTap;
  final bool active;
  final bool alwaysFilled;
  final double size;
  final double iconSize;
  final double baseWeight;
  final String? tooltip;

  const _ExpressiveBtn({
    required this.icon,
    required this.onTap,
    this.activeIcon,
    this.active = false,
    this.alwaysFilled = false,
    this.size = 42,
    this.iconSize = 23,
    this.baseWeight = 550,
    this.tooltip,
  });

  @override
  State<_ExpressiveBtn> createState() => _ExpressiveBtnState();
}

class _ExpressiveBtnState extends State<_ExpressiveBtn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pressCtrl;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _pressCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 280),
    );
    _scaleAnim = Tween<double>(begin: 1.0, end: 0.85).animate(
      CurvedAnimation(
        parent: _pressCtrl,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeOutBack,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant _ExpressiveBtn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active && widget.active) {
      _pressCtrl.forward().then((_) {
        if (mounted) _pressCtrl.reverse();
      });
    }
  }

  @override
  void dispose() {
    _pressCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = PlayerPalette.of(context);
    final shownIcon =
        (widget.active && widget.activeIcon != null)
            ? widget.activeIcon!
            : widget.icon;
    final isFilled = widget.active || widget.alwaysFilled;
    final iconColor =
        widget.active ? cs.primary : Colors.white.withValues(alpha: 0.95);

    Widget btn = ScaleTransition(
      scale: _scaleAnim,
      child: Material(
        color: widget.active
            ? cs.primary.withValues(alpha: 0.22)
            : Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTapDown: (_) => _pressCtrl.forward(),
          onTapUp: (_) => _pressCtrl.reverse(),
          onTapCancel: () => _pressCtrl.reverse(),
          onTap: widget.onTap,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                switchInCurve: Curves.easeOutBack,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) => ScaleTransition(
                  scale: anim,
                  child: FadeTransition(opacity: anim, child: child),
                ),
                child: KeyedSubtree(
                  key: ValueKey<String>('${shownIcon.codePoint}_${widget.active}'),
                  child: _expressiveIcon(
                    shownIcon,
                    color: iconColor,
                    size: widget.iconSize,
                    filled: isFilled,
                    weight: isFilled ? 680 : widget.baseWeight,
                    grade: widget.active ? 180 : 40,
                    opticalSize: widget.iconSize,
                    shadows: [
                      Shadow(
                        color: widget.active
                            ? cs.primary.withValues(alpha: 0.45)
                            : Colors.black87,
                        blurRadius: widget.active ? 12 : 8,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      btn = Tooltip(message: widget.tooltip!, child: btn);
    }
    return btn;
  }
}

// ───────────────────────── الشريط العلوي ─────────────────────────

/// يعرض اسم الفيديو في الأعلى، وتحته صف أفقي:
/// - يسار: زر الرجوع + أيقونة PIP
/// - يمين: سهم استخراج الاختصارات + الصوت + الترجمة + المزيد
class PlayerTopBar extends StatelessWidget {
  final String videoName;
  final VoidCallback onBack;
  final VoidCallback onQuickActions;
  final VoidCallback onPip;
  final VoidCallback onAudio;
  final VoidCallback onSubtitle;
  final VoidCallback onSettings;
  final bool isAudioActive;
  final bool isSubtitleActive;
  final bool isSettingsActive;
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
    required this.onAudio,
    required this.onSubtitle,
    required this.onSettings,
    this.isAudioActive = false,
    this.isSubtitleActive = false,
    this.isSettingsActive = false,
    this.isQuickActionsActive = false,
    this.quickActionWidgets = const [],
    this.showClock = false,
    this.showBattery = false,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.72),
            Colors.black.withValues(alpha: 0.28),
            Colors.transparent,
          ],
          stops: const [0.0, 0.6, 1.0],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // سطر اسم الفيديو + ساعة/بطارية اختيارية
              Row(
                children: [
                  Expanded(
                    child: Center(
                      child: _CenteredVideoTitle(
                        videoName: videoName,
                        maxWidth: screenWidth * 0.72,
                      ),
                    ),
                  ),
                  if (showClock || showBattery)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: _StatusInfo(
                        showClock: showClock,
                        showBattery: showBattery,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              // صف أفقي تحت اسم الفيديو: (رجوع + PIP) يساراً، و(سهم الاختصارات + صوت + ترجمة + مزيد) يميناً
              Row(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ExpressiveBtn(
                        icon: Symbols.arrow_back_rounded,
                        baseWeight: 600,
                        onTap: onBack,
                      ),
                      const SizedBox(width: 2),
                      _ExpressiveBtn(
                        icon: Symbols.picture_in_picture_alt_rounded,
                        activeIcon: Symbols.picture_in_picture_alt_rounded,
                        iconSize: 22,
                        onTap: onPip,
                      ),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSize(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutBack,
                        alignment: Alignment.centerRight,
                        child: isQuickActionsActive
                            ? Container(
                                constraints:
                                    BoxConstraints(maxWidth: screenWidth * 0.42),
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
                      _ExpressiveBtn(
                        icon: Symbols.keyboard_arrow_left_rounded,
                        activeIcon: Symbols.keyboard_arrow_right_rounded,
                        active: isQuickActionsActive,
                        onTap: onQuickActions,
                      ),
                      _ExpressiveBtn(
                        icon: Symbols.graphic_eq_rounded,
                        activeIcon: Symbols.graphic_eq_rounded,
                        active: isAudioActive,
                        onTap: onAudio,
                      ),
                      _ExpressiveBtn(
                        icon: Symbols.closed_caption_rounded,
                        activeIcon: Symbols.closed_caption_rounded,
                        active: isSubtitleActive,
                        onTap: onSubtitle,
                      ),
                      _ExpressiveBtn(
                        icon: Symbols.more_vert_rounded,
                        activeIcon: Symbols.tune_rounded,
                        active: isSettingsActive,
                        onTap: onSettings,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── التحكم الجانبي الأيمن ─────────────────────────

/// شريط جانبي خفيف للسرعة بأسلوب Material 3 Expressive.
class PlayerSideRail extends StatelessWidget {
  final VoidCallback onAudio;
  final VoidCallback onSubtitle;
  final VoidCallback onSpeed;
  final VoidCallback onFit;
  final VoidCallback onSettings;
  final bool isAudioActive;
  final bool isSubtitleActive;
  final VideoFitMode fitMode;
  final double speed;

  const PlayerSideRail({
    super.key,
    required this.onAudio,
    required this.onSubtitle,
    required this.onSpeed,
    required this.onFit,
    required this.onSettings,
    required this.isAudioActive,
    required this.isSubtitleActive,
    required this.fitMode,
    required this.speed,
  });

  @override
  Widget build(BuildContext context) {
    final speedChanged = (speed - 1.0).abs() > 0.001;
    return _SpeedBtn(
      speed: speed,
      highlighted: speedChanged,
      onTap: onSpeed,
    );
  }
}

class _SpeedBtn extends StatelessWidget {
  final double speed;
  final bool highlighted;
  final VoidCallback onTap;
  const _SpeedBtn({
    required this.speed,
    required this.highlighted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = PlayerPalette.of(context);
    final label = speed == speed.roundToDouble()
        ? '${speed.toInt()}x'
        : '${speed.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '')}x';
    return Material(
      color: highlighted ? cs.primary.withValues(alpha: 0.22) : Colors.transparent,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _expressiveIcon(
                Symbols.speed_rounded,
                size: 19,
                filled: highlighted,
                weight: highlighted ? 680 : 560,
                grade: highlighted ? 150 : 0,
                color: highlighted
                    ? cs.primary
                    : Colors.white.withValues(alpha: 0.94),
                shadows: const [Shadow(color: Colors.black87, blurRadius: 8)],
              ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.05,
                  fontWeight: FontWeight.w700,
                  color: highlighted
                      ? cs.primary
                      : Colors.white.withValues(alpha: 0.88),
                  shadows: const [Shadow(color: Colors.black87, blurRadius: 6)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// الساعة ومستوى البطارية في الشريط العلوي.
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
    const style = TextStyle(
      color: Colors.white70,
      fontSize: 11,
      shadows: [Shadow(color: Colors.black87, blurRadius: 6)],
    );
    final time =
        '${_now.hour.toString().padLeft(2, '0')}:${_now.minute.toString().padLeft(2, '0')}';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showBattery && _battery >= 0) ...[
          _expressiveIcon(
            Symbols.battery_full_rounded,
            color: Colors.white70,
            size: 15,
            filled: true,
            weight: 600,
          ),
          const SizedBox(width: 2),
          Text('$_battery%', style: style),
        ],
        if (widget.showBattery && _battery >= 0 && widget.showClock)
          const SizedBox(width: 6),
        if (widget.showClock) Text(time, style: style),
      ],
    );
  }
}

/// عنوان الفيديو في أعلى الشاشة بخط صغير مع عرض النص الكامل عند الضغط.
class _CenteredVideoTitle extends StatefulWidget {
  final String videoName;
  final double maxWidth;

  const _CenteredVideoTitle({
    required this.videoName,
    required this.maxWidth,
  });

  @override
  State<_CenteredVideoTitle> createState() => _CenteredVideoTitleState();
}

class _CenteredVideoTitleState extends State<_CenteredVideoTitle> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    const titleStyle = TextStyle(
      color: Colors.white,
      fontSize: 12,
      fontWeight: FontWeight.w500,
      shadows: [Shadow(color: Colors.black87, blurRadius: 8)],
    );

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: _isPressed ? 0.0 : 1.0,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.maxWidth),
              child: _MarqueeText(
                text: widget.videoName,
                style: titleStyle,
              ),
            ),
          ),
          if (_isPressed)
            Positioned(
              top: 22,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white24, width: 0.8),
                ),
                constraints: BoxConstraints(maxWidth: widget.maxWidth * 1.15),
                child: Text(
                  widget.videoName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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

  static const double _pixelsPerSecond = 38;
  static const double _gap = 36;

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
      return Text(
        widget.text,
        style: widget.style,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }
    return SizedBox(
      height: 18,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        controller: _scrollController,
        physics: const NeverScrollableScrollPhysics(),
        child: Row(
          children: [
            Text(widget.text, style: widget.style, maxLines: 1, softWrap: false),
            const SizedBox(width: 36),
            Text(widget.text, style: widget.style, maxLines: 1, softWrap: false),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── الشريط السفلي ─────────────────────────

/// يعرض:
/// - وقت الفيديو على طرفي خط التقدم المتموّج (المنقضي يساراً والمدة الكلية يميناً)
/// - في الأسفل: القفل يساراً، (السابق - تشغيل/إيقاف - التالي) في المنتصف، وأيقونة التكبير/الملاءمة يميناً بأسلوب Material 3 Expressive.
class PlayerBottomBar extends StatefulWidget {
  final Duration position;
  final Duration duration;
  final ValueChanged<double> onSeek;
  final bool isPlaying;
  final bool isLocked;
  final VoidCallback onPlayPause;
  final VoidCallback onSkipBack;
  final VoidCallback onSkipForward;
  final VoidCallback onToggleLock;
  final VoidCallback onFit;
  final VideoFitMode fitMode;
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
    this.isLocked = false,
    required this.onPlayPause,
    required this.onSkipBack,
    required this.onSkipForward,
    required this.onToggleLock,
    required this.onFit,
    this.fitMode = VideoFitMode.contain,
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

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Colors.black.withValues(alpha: 0.75),
            Colors.black.withValues(alpha: 0.32),
            Colors.transparent,
          ],
          stops: const [0.0, 0.7, 1.0],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // وقت الفيديو على طرفي خط التقدم المتموّج
              Row(
                children: [
                  if (widget.showElapsedTime)
                    _TimeLabel(
                      text: _fmt(_isSliding ? dragPosition : widget.position),
                      highlighted: highlightTime,
                      cs: cs,
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: WavySeekBar(
                      value: shown,
                      dragging: _isSliding,
                      isPlaying: widget.isPlaying,
                      chapterRatios: chapterRatios,
                      activeColor: cs.primary,
                      inactiveColor: Colors.white.withValues(alpha: 0.30),
                      markColor: Colors.white.withValues(alpha: 0.9),
                      onSeekStart: (v) {
                        _seekToken++;
                        setState(() {
                          _isSliding = true;
                          _tempSliderValue = v;
                        });
                      },
                      onSeekUpdate: (v) => setState(() => _tempSliderValue = v),
                      onSeekEnd: _finishSeek,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (widget.showRemainingTime)
                    Text(
                      _fmt(widget.duration),
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        shadows: const [
                          Shadow(color: Colors.black87, blurRadius: 6)
                        ],
                      ),
                    ),
                ],
              ),
              if (chapterName != null)
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(
                    chapterName,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      shadows: const [
                        Shadow(color: Colors.black87, blurRadius: 6)
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              // الصف السفلي: القفل يساراً، (السابق - تشغيل/إيقاف - التالي) في المنتصف، وأيقونة التكبير/التصغير يميناً
              Row(
                children: [
                  _ExpressiveBtn(
                    icon: Symbols.lock_rounded,
                    activeIcon: Symbols.lock_open_rounded,
                    active: widget.isLocked,
                    iconSize: 22,
                    onTap: widget.onToggleLock,
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.onPrevious != null)
                          _ExpressiveBtn(
                            icon: Symbols.skip_previous_rounded,
                            alwaysFilled: true,
                            iconSize: 29,
                            onTap: widget.onPrevious!,
                          ),
                        const SizedBox(width: 16),
                        _PlayButton(
                          isPlaying: widget.isPlaying,
                          onTap: widget.onPlayPause,
                        ),
                        const SizedBox(width: 16),
                        if (widget.onNext != null)
                          _ExpressiveBtn(
                            icon: Symbols.skip_next_rounded,
                            alwaysFilled: true,
                            iconSize: 29,
                            onTap: widget.onNext!,
                          ),
                      ],
                    ),
                  ),
                  _ExpressiveBtn(
                    icon: modeIcon(widget.fitMode),
                    alwaysFilled: widget.fitMode != VideoFitMode.contain,
                    active: widget.fitMode != VideoFitMode.contain,
                    iconSize: 23,
                    onTap: widget.onFit,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimeLabel extends StatelessWidget {
  final String text;
  final bool highlighted;
  final ColorScheme cs;
  const _TimeLabel({
    required this.text,
    required this.highlighted,
    required this.cs,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutBack,
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: highlighted ? cs.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(
          color:
              highlighted ? cs.onPrimary : Colors.white.withValues(alpha: 0.85),
          fontSize: 12,
          fontWeight: highlighted ? FontWeight.w700 : FontWeight.w400,
          fontFeatures: const [FontFeature.tabularFigures()],
          shadows: highlighted
              ? null
              : const [Shadow(color: Colors.black87, blurRadius: 6)],
        ),
      ),
    );
  }
}

class _PlayButton extends StatelessWidget {
  final bool isPlaying;
  final VoidCallback onTap;
  const _PlayButton({required this.isPlaying, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = PlayerPalette.of(context);
    return SizedBox(
      width: 50,
      height: 50,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutBack,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => ScaleTransition(
                scale: animation,
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: KeyedSubtree(
                key: ValueKey<bool>(isPlaying),
                child: _expressiveIcon(
                  isPlaying ? Symbols.pause_rounded : Symbols.play_arrow_rounded,
                  color: cs.primary,
                  size: 38,
                  filled: true,
                  weight: 700,
                  grade: 200,
                  opticalSize: 40,
                  shadows: [
                    Shadow(
                      color: cs.primary.withValues(alpha: 0.4),
                      blurRadius: 12,
                    ),
                  ],
                ),
              ),
            ),
          ),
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
            _dragValue = _ratio(d.localPosition.dx, width);
            widget.onSeekStart(_dragValue);
          },
          onHorizontalDragUpdate: (d) {
            _dragValue = _ratio(d.localPosition.dx, width);
            widget.onSeekUpdate(_dragValue);
          },
          onHorizontalDragEnd: (_) => widget.onSeekEnd(_dragValue),
          child: SizedBox(
            height: 32,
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

  static const double _stroke = 3.5;
  static const double _wavelength = 24;
  static const double _gap = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final x = (value * size.width).clamp(0.0, size.width).toDouble();
    final amplitude = 3.0 * amp.value * (dragging ? 0.5 : 1.0);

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

    final dot = Paint()..color = markColor;
    for (final r in chapterRatios) {
      final px = r * size.width;
      if ((px - x).abs() < 9) continue;
      canvas.drawCircle(Offset(px, cy), 2.2, dot);
    }

    final w = dragging ? 6.0 : 4.0;
    final h = dragging ? 24.0 : 18.0;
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
