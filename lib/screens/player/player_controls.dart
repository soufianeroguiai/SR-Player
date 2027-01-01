import 'dart:async';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/stream_strings.dart';
import '../../models/models.dart';
import '../../providers/settings_provider.dart';
import '../../services/player_services.dart';
import '../../services/media_services.dart';
import 'player_panels.dart';

// ───────── player state ─────────

class PlayerUIState extends ChangeNotifier {
  bool initialized = false;
  bool showControls = true;
  bool isLocked = false;
  bool audioOnly = false;
  bool showQuickActions = false;
  ActiveMenu currentMenu = ActiveMenu.none;

  double volumeLevel = 1.0;
  double audioBoost = 1.0;
  double audioDelay = 0.0;
  double speed = 1.0;
  double subtitleSync = 0.0;

  final ValueNotifier<Duration> positionNotifier =
      ValueNotifier(Duration.zero);
  final ValueNotifier<Duration> durationNotifier =
      ValueNotifier(Duration.zero);

  Duration _position = Duration.zero;
  Duration get position => _position;
  set position(Duration v) {
    if (_position == v) return;
    _position = v;
    positionNotifier.value = v;
  }

  Duration _duration = Duration.zero;
  Duration get duration => _duration;
  set duration(Duration v) {
    if (_duration == v) return;
    _duration = v;
    durationNotifier.value = v;
  }

  bool isPlaying = false;

  bool showSubtitles = true;
  List<SubtitleTrack> subtitleTracks = [];
  List<AudioTrack> audioTracks = [];
  List<({String title, Duration start})> chapters = [];

  VideoFitMode fitMode = VideoFitMode.contain;
  String? fitOverlayText;

  bool showLockHint = false;
  double lockIconOffset = 0.0;

  bool showScreenshotFlash = false;
  bool isNightMode = false;
  PlaylistMode playlistMode = PlaylistMode.none;
  bool isShuffle = false;

  bool smartEnhance = false;
  bool hdrEnabled = false;
  bool hwEnabled = true;

  bool showResumeDialog = false;
  Duration? savedPosition;

  bool isSpeedBoosted = false;
  bool isLongPressRewinding = false;

  double brightness = 0;
  double contrast = 0;
  double saturation = 0;
  double hue = 0;
  double gamma = 0;

  bool autoSubtitleSelected = false;
  bool autoAudioSelected = false;
  List<dynamic>? lastSubtitleEntries;
  bool hasExternalSubtitle = false;

  double preNightBrightness = 0.7;
  double preMuteVolume = 1.0;

  List<VideoItem> playlistVideos = [];
  int currentPlaylistIndex = -1;

  final ValueNotifier<String?> currentSubtitleText =
      ValueNotifier<String?>(null);

  double zoomScale = 1.0;
  Offset panOffset = Offset.zero;

  Duration? repeatPointA;
  Duration? repeatPointB;

  bool showStatsOverlay = false;
  VideoInfo? videoInfo;
  VideoParams? videoParams;

  void resetZoomPan() {
    zoomScale = 1.0;
    panOffset = Offset.zero;
    notifyListeners();
  }

  void clearRepeatPoints() {
    repeatPointA = null;
    repeatPointB = null;
    notifyListeners();
  }

  void resetMenu() {
    currentMenu = ActiveMenu.none;
    showQuickActions = false;
    notifyListeners();
  }

  void updatePlaylistIndex(int index) {
    currentPlaylistIndex = index;
    notifyListeners();
  }

  void updateSubtitleText(String? text) {
    currentSubtitleText.value = text;
    notifyListeners();
  }

  @override
  void dispose() {
    currentSubtitleText.dispose();
    positionNotifier.dispose();
    durationNotifier.dispose();
    super.dispose();
  }
}

enum ActiveMenu { none, subtitles, audio, settings }

// ───────── player controls ─────────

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

class PlayerTopBar extends StatelessWidget {
  final String videoName;
  final VoidCallback onBack;
  final VoidCallback onQueue;
  final VoidCallback onQuickActions;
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
    required this.onQueue,
    required this.onQuickActions,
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
                        icon: Symbols.queue_music_rounded,
                        activeIcon: Symbols.playlist_play_rounded,
                        iconSize: 23,
                        onTap: onQueue,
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
                                constraints: BoxConstraints(
                                    maxWidth: screenWidth * 0.42),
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
                        icon: Symbols.audiotrack_rounded,
                        activeIcon: Symbols.audiotrack_rounded,
                        active: isAudioActive,
                        onTap: onAudio,
                      ),
                      _ExpressiveBtn(
                        icon: Symbols.subtitles_rounded,
                        activeIcon: Symbols.subtitles_rounded,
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
  late final AnimationController _controller;
  Animation<Offset>? _slide;
  bool _needsMarquee = false;
  double _textWidth = 0;
  double _containerWidth = 0;

  static const double _pixelsPerSecond = 38;
  static const double _gap = 36;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this);
    WidgetsBinding.instance.addPostFrameCallback(_measure);
  }

  void _measure(_) {
    final textPainter = TextPainter(
      text: TextSpan(text: widget.text, style: widget.style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: double.infinity);
    _textWidth = textPainter.width;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    _containerWidth = box.size.width;
    if (_textWidth > _containerWidth) {
      final totalDistance = _textWidth + _gap;
      final seconds = totalDistance / _pixelsPerSecond;
      _controller.duration = Duration(milliseconds: (seconds * 1000).round());
      _slide = Tween<Offset>(
        begin: Offset.zero,
        end: Offset(-totalDistance / _containerWidth, 0),
      ).animate(CurvedAnimation(parent: _controller, curve: Curves.linear));
      _controller.repeat();
      setState(() => _needsMarquee = true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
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
    final slide = _slide;
    if (slide == null) {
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
      child: ClipRect(
        child: AnimatedBuilder(
          animation: slide,
          builder: (context, _) => FractionalTranslation(
            translation: slide.value,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(widget.text,
                    style: widget.style, maxLines: 1, softWrap: false),
                const SizedBox(width: _gap),
                Text(widget.text,
                    style: widget.style, maxLines: 1, softWrap: false),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PlayerBottomBar extends StatefulWidget {
  final ValueListenable<Duration> positionListenable;
  final ValueListenable<Duration> durationListenable;
  final ValueChanged<double> onSeek;
  final bool isPlaying;
  final bool isLocked;
  final bool isMuted;
  final double speed;
  final VoidCallback onPlayPause;
  final VoidCallback onSkipBack;
  final VoidCallback onSkipForward;
  final VoidCallback onToggleLock;
  final VoidCallback onToggleMute;
  final VoidCallback onShowSpeed;
  final VoidCallback onRotate;
  final VoidCallback onPip;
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
    required this.positionListenable,
    required this.durationListenable,
    required this.onSeek,
    required this.isPlaying,
    this.isLocked = false,
    this.isMuted = false,
    this.speed = 1.0,
    required this.onPlayPause,
    required this.onSkipBack,
    required this.onSkipForward,
    required this.onToggleLock,
    required this.onToggleMute,
    required this.onShowSpeed,
    required this.onRotate,
    required this.onPip,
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
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 1. التوقيتات العائمة فوق شريط التقدم مباشرة
              ValueListenableBuilder<Duration>(
                valueListenable: widget.durationListenable,
                builder: (context, duration, _) {
                  return ValueListenableBuilder<Duration>(
                    valueListenable: widget.positionListenable,
                    builder: (context, position, _) {
                      final totalMs = duration.inMilliseconds;
                      final progress = totalMs > 0
                          ? (position.inMilliseconds / totalMs)
                              .clamp(0.0, 1.0)
                              .toDouble()
                          : 0.0;
                      final shown = _tempSliderValue ?? progress;
                      final dragPosition = Duration(
                          milliseconds: (shown * totalMs).round());

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 130.0),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            if (widget.showElapsedTime)
                              _TimeLabel(
                                text: _fmt(_isSliding ? dragPosition : position),
                                highlighted:
                                    _isSliding && widget.showSeekPreview,
                                cs: cs,
                              ),
                            if (widget.showRemainingTime)
                              Text(
                                _fmt(duration),
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w400,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                  shadows: const [
                                    Shadow(color: Colors.black87, blurRadius: 6)
                                  ],
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 2),
              // 2. السطر الموحد: 3 أيقونات يسار + شريط ممتد في الوسط + 3 أيقونات يمين
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ExpressiveBtn(
                        icon: Symbols.lock_rounded,
                        activeIcon: Symbols.lock_open_rounded,
                        active: widget.isLocked,
                        size: 38,
                        iconSize: 21,
                        onTap: widget.onToggleLock,
                      ),
                      const SizedBox(width: 4),
                      _ExpressiveBtn(
                        icon: Symbols.volume_off_rounded,
                        activeIcon: Symbols.volume_off_rounded,
                        active: widget.isMuted,
                        size: 38,
                        iconSize: 21,
                        onTap: widget.onToggleMute,
                      ),
                      const SizedBox(width: 4),
                      _ExpressiveBtn(
                        icon: Symbols.speed_rounded,
                        activeIcon: Symbols.speed_rounded,
                        active: (widget.speed - 1.0).abs() > 0.001,
                        size: 38,
                        iconSize: 21,
                        onTap: widget.onShowSpeed,
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ValueListenableBuilder<Duration>(
                      valueListenable: widget.durationListenable,
                      builder: (context, duration, _) {
                        return ValueListenableBuilder<Duration>(
                          valueListenable: widget.positionListenable,
                          builder: (context, position, _) {
                            final totalMs = duration.inMilliseconds;
                            final progress = totalMs > 0
                                ? (position.inMilliseconds / totalMs)
                                    .clamp(0.0, 1.0)
                                    .toDouble()
                                : 0.0;
                            final shown = _tempSliderValue ?? progress;
                            final chapterRatios = totalMs > 0
                                ? widget.chapters
                                    .map((c) =>
                                        c.start.inMilliseconds / totalMs)
                                    .where((r) => r > 0 && r < 1)
                                    .toList()
                                : <double>[];

                            return ExpressiveSeekBar(
                              value: shown,
                              dragging: _isSliding,
                              isPlaying: widget.isPlaying,
                              chapterRatios: chapterRatios,
                              activeColor: cs.primary,
                              inactiveColor:
                                  Colors.white.withValues(alpha: 0.30),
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
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ExpressiveBtn(
                        icon: Symbols.screen_rotation_rounded,
                        activeIcon: Symbols.screen_rotation_rounded,
                        size: 38,
                        iconSize: 21,
                        onTap: widget.onRotate,
                      ),
                      const SizedBox(width: 4),
                      _ExpressiveBtn(
                        icon: Symbols.picture_in_picture_alt_rounded,
                        activeIcon: Symbols.picture_in_picture_alt_rounded,
                        size: 38,
                        iconSize: 21,
                        onTap: widget.onPip,
                      ),
                      const SizedBox(width: 4),
                      _ExpressiveBtn(
                        icon: modeIcon(widget.fitMode),
                        alwaysFilled: widget.fitMode != VideoFitMode.contain,
                        active: widget.fitMode != VideoFitMode.contain,
                        size: 38,
                        iconSize: 22,
                        onTap: widget.onFit,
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
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: highlighted ? cs.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: TextStyle(
          color:
              highlighted ? cs.onPrimary : Colors.white.withValues(alpha: 0.85),
          fontSize: 11,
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
      width: 56,
      height: 56,
      child: Material(
        color: Colors.black.withValues(alpha: 0.45),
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

/// شريط وقت بنمط Material 3 Expressive: مسار سميك مدور + مقبض كبسولة عمودي،
/// مع فراغ صغير بين المقبض والمسار. يضيق المقبض ويطول عند السحب.
class ExpressiveSeekBar extends StatefulWidget {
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

  const ExpressiveSeekBar({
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
  State<ExpressiveSeekBar> createState() => _ExpressiveSeekBarState();
}

class _ExpressiveSeekBarState extends State<ExpressiveSeekBar> {
  double _dragValue = 0;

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
            height: 40,
            width: double.infinity,
            child: CustomPaint(
              painter: _SeekBarPainter(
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

class _SeekBarPainter extends CustomPainter {
  final double value;
  final bool dragging;
  final List<double> chapterRatios;
  final Color activeColor;
  final Color inactiveColor;
  final Color markColor;

  _SeekBarPainter({
    required this.value,
    required this.dragging,
    required this.chapterRatios,
    required this.activeColor,
    required this.inactiveColor,
    required this.markColor,
  });

  static const double _trackH = 16;
  static const double _gap = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final x = (value * size.width).clamp(0.0, size.width).toDouble();
    final thumbW = dragging ? 4.0 : 6.0;
    final thumbH = dragging ? 40.0 : 36.0;
    final half = thumbW / 2 + _gap;

    RRect pill(double l, double r) => RRect.fromLTRBR(
        l, cy - _trackH / 2, r, cy + _trackH / 2, const Radius.circular(_trackH / 2));

    final activeEnd = x - half;
    final inactiveStart = x + half;

    if (inactiveStart < size.width) {
      canvas.drawRRect(
          pill(inactiveStart, size.width), Paint()..color = inactiveColor);
    }
    if (activeEnd > 0) {
      canvas.drawRRect(pill(0, activeEnd), Paint()..color = activeColor);
    }

    final dot = Paint()..color = markColor;
    for (final r in chapterRatios) {
      final px = r * size.width;
      if ((px - x).abs() < half + 4) continue;
      canvas.drawCircle(Offset(px, cy), 2.2, dot);
    }

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, cy), width: thumbW, height: thumbH),
        Radius.circular(thumbW / 2),
      ),
      Paint()..color = activeColor,
    );
  }

  @override
  bool shouldRepaint(covariant _SeekBarPainter old) =>
      old.value != value ||
      old.dragging != dragging ||
      old.activeColor != activeColor ||
      old.inactiveColor != inactiveColor ||
      old.markColor != markColor ||
      old.chapterRatios != chapterRatios;
}

// ───────── player indicators ─────────

class PlayerIndicators {
  static Widget buildFloatingIndicator({
    required IconData icon,
    required double displayValue,
    required String labelText,
    required Color color,
  }) {
    return _VerticalPill(
      icon: icon,
      value: displayValue.clamp(0.0, 1.0),
      label: labelText,
      barColor: color,
    );
  }
}

class _VerticalPill extends StatelessWidget {
  final IconData icon;
  final double value;
  final String label;
  final Color barColor;

  const _VerticalPill({
    required this.icon,
    required this.value,
    required this.label,
    required this.barColor,
  });

  IconData _volumeIcon(double vol) {
    if (vol == 0) return Icons.volume_off_rounded;
    if (vol < 0.33) return Icons.volume_mute_rounded;
    if (vol < 0.66) return Icons.volume_down_rounded;
    return Icons.volume_up_rounded;
  }

  IconData _brightnessIcon(double bright) {
    if (bright < 0.25) return Icons.brightness_low_rounded;
    if (bright < 0.6) return Icons.brightness_medium_rounded;
    return Icons.brightness_high_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final bool isVolume = icon == Icons.volume_off_rounded ||
        icon == Icons.volume_up_rounded ||
        icon == Icons.volume_down_rounded ||
        icon == Icons.volume_mute_rounded;

    final bool isBrightness = icon == Icons.brightness_2_rounded ||
        icon == Icons.brightness_5_rounded ||
        icon == Icons.brightness_7_rounded;

    IconData currentIcon = icon;
    if (isVolume) {
      currentIcon = _volumeIcon(value);
    } else if (isBrightness) {
      currentIcon = _brightnessIcon(value);
    }

    return Container(
      width: 40,
      height: 160,
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            transitionBuilder: (Widget child, Animation<double> animation) {
              return ScaleTransition(scale: animation, child: child);
            },
            child: Icon(
              currentIcon,
              color: Colors.white70,
              size: 18,
              key: ValueKey(currentIcon),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LayoutBuilder(
                  builder: (ctx, constraints) {
                    final barHeight = constraints.maxHeight;
                    return Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        Container(
                          width: 4,
                          height: barHeight,
                          color: Colors.white24,
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 100),
                          width: 4,
                          height: barHeight * value,
                          decoration: BoxDecoration(
                            color: barColor.withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ───────── player fit mode ─────────

enum VideoFitMode { contain, cover, fill, stretch }

BoxFit getBoxFit(VideoFitMode mode) {
  switch (mode) {
    case VideoFitMode.contain:
      return BoxFit.contain;
    case VideoFitMode.cover:
      return BoxFit.cover;
    case VideoFitMode.fill:
      return BoxFit.fill;
    case VideoFitMode.stretch:
      return BoxFit.fill;
  }
}

String modeName(VideoFitMode mode, AppLocalizations t) {
  switch (mode) {
    case VideoFitMode.contain:
      return t.contain;
    case VideoFitMode.cover:
      return t.cover;
    case VideoFitMode.fill:
      return t.fill;
    case VideoFitMode.stretch:
      return t.stretch;
  }
}

IconData modeIcon(VideoFitMode mode) {
  switch (mode) {
    case VideoFitMode.contain:
      return Symbols.fit_screen_rounded;
    case VideoFitMode.cover:
      return Symbols.fullscreen_rounded;
    case VideoFitMode.fill:
      return Symbols.aspect_ratio_rounded;
    case VideoFitMode.stretch:
      return Symbols.zoom_out_map_rounded;
  }
}

class VideoFitSettings {
  static const _key = 'video_fit_mode';

  static Future<void> save(VideoFitMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, mode.index);
  }

  static Future<VideoFitMode> load() async {
    final prefs = await SharedPreferences.getInstance();
    final index = prefs.getInt(_key) ?? 0;
    if (index < 0 || index >= VideoFitMode.values.length) {
      return VideoFitMode.contain;
    }
    return VideoFitMode.values[index];
  }
}

// ───────── player audio only view ─────────

class PlayerAudioOnlyView extends StatelessWidget {
  final String title;
  const PlayerAudioOnlyView({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    final s = StreamStrings.of(context);
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Symbols.headphones_rounded, size: 88, color: Colors.white24),
          const SizedBox(height: 16),
          Text(title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 16)),
          const SizedBox(height: 8),
          Text(s.audioOnlyHint,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white38, fontSize: 13)),
        ],
      ),
    );
  }
}

// ───────── player gesture layer ─────────

enum GestureType { none, seek, volume, brightness, subtitle, zoomPan, subtitleStep }

class PlayerGestureLayer extends StatefulWidget {
  final Player player;
  final bool isLocked;
  final double volumeLevel;
  final ValueNotifier<double> brightnessNotifier;
  final ValueNotifier<double> seekMsNotifier;
  final ValueListenable<Duration> positionListenable;
  final ValueListenable<Duration> durationListenable;
  final bool isPlaying;
  final bool showCenterControls;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final List<double> chapterRatios;
  final bool isSpeedBoosted;
  final bool isLongPressRewinding;
  final VideoFitMode fitMode;
  final double zoomScale;
  final Offset panOffset;
  final VoidCallback onToggleControls;
  final void Function(double newVolume) onVolumeChanged;
  final VoidCallback onPlayPause;
  final VoidCallback? onLongPressSpeedStart;
  final VoidCallback? onLongPressSpeedEnd;
  final VoidCallback? onLongPressRewindStart;
  final VoidCallback? onLongPressRewindEnd;
  final void Function(double scale, Offset offset)? onZoomPanChanged;
  final Widget child;
  final GlobalKey subtitleBoundsKey;
  final ValueChanged<int> onSubtitleStep;
  final double Function(double delta) onSubtitleSync;

  const PlayerGestureLayer({
    super.key,
    required this.player,
    required this.isLocked,
    required this.volumeLevel,
    required this.brightnessNotifier,
    required this.seekMsNotifier,
    required this.positionListenable,
    required this.durationListenable,
    required this.isPlaying,
    this.showCenterControls = false,
    this.onPrevious,
    this.onNext,
    this.chapterRatios = const [],
    this.isSpeedBoosted = false,
    this.isLongPressRewinding = false,
    this.fitMode = VideoFitMode.contain,
    this.zoomScale = 1.0,
    this.panOffset = Offset.zero,
    required this.onToggleControls,
    required this.onVolumeChanged,
    required this.onPlayPause,
    this.onLongPressSpeedStart,
    this.onLongPressSpeedEnd,
    this.onLongPressRewindStart,
    this.onLongPressRewindEnd,
    this.onZoomPanChanged,
    required this.child,
    required this.subtitleBoundsKey,
    required this.onSubtitleStep,
    required this.onSubtitleSync,
  });

  @override
  State<PlayerGestureLayer> createState() => _PlayerGestureLayerState();
}

class _PlayerGestureLayerState extends State<PlayerGestureLayer> {
  double _startSubtitleSize = 24.0;
  double _startBottomPadding = 0.0;
  Offset _startFocalPoint = Offset.zero;

  final ValueNotifier<bool> _showVolNotifier = ValueNotifier(false);
  final ValueNotifier<bool> _showBrightNotifier = ValueNotifier(false);
  final ValueNotifier<bool> _showSeekNotifier = ValueNotifier(false);
  Timer? _indicatorTimer;

  bool? _doubleTapPlayHint;
  Timer? _doubleTapHintTimer;

  int? _hintSeconds;
  int _accumulatedSeekSeconds = 0;
  Timer? _seekHintTimer;

  GestureType _activeGesture = GestureType.none;
  Offset _startPanOffset = Offset.zero;
  bool _isPanLocked = false;

  double _startZoomScale = 1.0;
  Offset _startZoomPanOffset = Offset.zero;
  bool _longPressIsRewind = false;

  bool _onSubtitle = false;
  double _stepDx = 0;
  bool? _twoFingerSync;
  int _syncSteps = 0;
  String? _subHint;
  Timer? _subHintTimer;

  bool _hitsSubtitle(Offset point) {
    final box = widget.subtitleBoundsKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return false;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    return rect.inflate(24).contains(point);
  }

  void _showSubHint(String text) {
    setState(() => _subHint = text);
    _subHintTimer?.cancel();
    _subHintTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _subHint = null);
    });
  }

  Duration get _position => widget.positionListenable.value;
  Duration get _duration => widget.durationListenable.value;

  @override
  void dispose() {
    _showVolNotifier.dispose();
    _showBrightNotifier.dispose();
    _showSeekNotifier.dispose();
    _indicatorTimer?.cancel();
    _doubleTapHintTimer?.cancel();
    _seekHintTimer?.cancel();
    _subHintTimer?.cancel();
    super.dispose();
  }

  void _resetIndicatorTimer() {
    _indicatorTimer?.cancel();
    _indicatorTimer = Timer(const Duration(seconds: 1), () {
      _showVolNotifier.value = false;
      _showBrightNotifier.value = false;
    });
  }

  void _showSeekHint(int seconds) {
    if (!context.read<SettingsProvider>().showSeekTime) return;
    final sameDirection = _hintSeconds != null &&
        ((_hintSeconds! > 0 && seconds > 0) ||
            (_hintSeconds! < 0 && seconds < 0));
    _accumulatedSeekSeconds =
        sameDirection ? _accumulatedSeekSeconds + seconds : seconds;
    setState(() => _hintSeconds = _accumulatedSeekSeconds);
    _seekHintTimer?.cancel();
    _seekHintTimer = Timer(const Duration(milliseconds: 700), () {
      _accumulatedSeekSeconds = 0;
      if (mounted) setState(() => _hintSeconds = null);
    });
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    final s = context.watch<SettingsProvider>();
    final cs = Theme.of(context).colorScheme;

    return Stack(
      children: [
        GestureDetector(
          onTap: widget.onToggleControls,
          onDoubleTapDown: widget.isLocked ||
                  (!s.doubleTapSeek && !s.subGestureRepeat)
              ? null
              : (details) {
                  if (s.subGestureRepeat &&
                      _hitsSubtitle(details.globalPosition)) {
                    widget.onSubtitleStep(0);
                    return;
                  }
                  if (!s.doubleTapSeek) return;
                  final seekSeconds = s.doubleTapSeekSeconds;
                  final x = details.localPosition.dx;
                  final pos = _position;
                  final dur = _duration;
                  if (x < screenWidth / 3) {
                    final target = pos - Duration(seconds: seekSeconds);
                    widget.player
                        .seek(target.isNegative ? Duration.zero : target);
                    _showSeekHint(-seekSeconds);
                  } else if (x > screenWidth * 2 / 3) {
                    final target = pos + Duration(seconds: seekSeconds);
                    widget.player.seek(target > dur ? dur : target);
                    _showSeekHint(seekSeconds);
                  } else {
                    widget.onPlayPause();
                    setState(() => _doubleTapPlayHint = !widget.isPlaying);
                    _doubleTapHintTimer?.cancel();
                    _doubleTapHintTimer =
                        Timer(const Duration(milliseconds: 650), () {
                      if (mounted) setState(() => _doubleTapPlayHint = null);
                    });
                  }
                },
          onLongPressStart: widget.isLocked || !s.longPressSpeed
              ? null
              : (details) {
                  _longPressIsRewind =
                      details.localPosition.dx < screenWidth / 2;
                  if (_longPressIsRewind) {
                    widget.onLongPressRewindStart?.call();
                  } else {
                    widget.onLongPressSpeedStart?.call();
                  }
                },
          onLongPressEnd: widget.isLocked || !s.longPressSpeed
              ? null
              : (_) => _longPressIsRewind
                  ? widget.onLongPressRewindEnd?.call()
                  : widget.onLongPressSpeedEnd?.call(),
          onLongPressCancel: widget.isLocked || !s.longPressSpeed
              ? null
              : () => _longPressIsRewind
                  ? widget.onLongPressRewindEnd?.call()
                  : widget.onLongPressSpeedEnd?.call(),
          onScaleStart: (details) {
            if (widget.isLocked) return;
            final sub = s.subtitleSettings;

            _activeGesture = GestureType.none;
            _isPanLocked = false;
            _startPanOffset = details.focalPoint;

            _twoFingerSync = null;
            _syncSteps = 0;
            _stepDx = 0;
            _onSubtitle = details.pointerCount == 1 &&
                s.subGestureSwipe &&
                _hitsSubtitle(details.focalPoint);
            if (details.pointerCount == 2 && widget.isPlaying) {
              _startZoomScale = widget.zoomScale;
              _startZoomPanOffset = widget.panOffset;
              _activeGesture = GestureType.zoomPan;
              return;
            }
            if (details.pointerCount == 2 &&
                !widget.isPlaying &&
                s.subGestureResize) {
              _startSubtitleSize = sub.fontSize;
              _startBottomPadding = sub.bottomMargin;
              _startFocalPoint = details.focalPoint;
              _activeGesture = GestureType.subtitle;
            } else {
              widget.seekMsNotifier.value =
                  _position.inMilliseconds.toDouble();
            }
          },
          onScaleUpdate: (details) {
            if (widget.isLocked) return;
            final sub = s.subtitleSettings;

            if (details.pointerCount == 2 && s.subGestureSync) {
              final d = details.focalPoint - _startPanOffset;
              if (_twoFingerSync == null) {
                if ((details.scale - 1).abs() > 0.08 || d.dy.abs() > 30) {
                  _twoFingerSync = false;
                } else if (d.dx.abs() > 40) {
                  _twoFingerSync = true;
                } else {
                  return;
                }
              }
              if (_twoFingerSync!) {
                final steps = (d.dx / 60).truncate();
                if (steps != _syncSteps) {
                  final value =
                      widget.onSubtitleSync((steps - _syncSteps) * 0.1);
                  _syncSteps = steps;
                  _showSubHint(
                      '${value > 0 ? '+' : ''}${value.toStringAsFixed(1)} s');
                }
                return;
              }
            }

            if (details.pointerCount == 2 &&
                _activeGesture == GestureType.zoomPan) {
              final newScale =
                  (_startZoomScale * details.scale).clamp(1.0, 6.0);
              final panDelta = details.focalPoint - _startPanOffset;
              final newOffset = _startZoomPanOffset + panDelta;
              widget.onZoomPanChanged?.call(newScale, newOffset);
              return;
            }

            if (details.pointerCount == 2 &&
                _activeGesture == GestureType.subtitle &&
                !widget.isPlaying) {
              final newSize =
                  (_startSubtitleSize * details.scale).clamp(10.0, 150.0);
              final dy = details.focalPoint.dy - _startFocalPoint.dy;
              final newPadding =
                  (_startBottomPadding - dy).clamp(0.0, screenHeight * 0.85);
              s.updateSubtitleSettings(
                  sub.copyWith(fontSize: newSize, bottomMargin: newPadding));
              return;
            }

            if (details.pointerCount != 1 ||
                _activeGesture == GestureType.subtitle ||
                _activeGesture == GestureType.zoomPan) {
              return;
            }
            if (details.focalPointDelta.distance < 0.5) return;

            if (!_isPanLocked) {
              final totalDx =
                  (details.focalPoint.dx - _startPanOffset.dx).abs();
              final totalDy =
                  (details.focalPoint.dy - _startPanOffset.dy).abs();

              if (totalDx > 10 || totalDy > 10) {
                _isPanLocked = true;
                if (totalDx > totalDy && _onSubtitle) {
                  _activeGesture = GestureType.subtitleStep;
                } else if (totalDx > totalDy && s.gestureSeek) {
                  _activeGesture = GestureType.seek;
                } else if (totalDx <= totalDy) {
                  _activeGesture = details.focalPoint.dx > screenWidth / 2
                      ? (s.gestureVolume
                          ? GestureType.volume
                          : GestureType.none)
                      : (s.gestureBrightness
                          ? GestureType.brightness
                          : GestureType.none);
                }
              }
            }

            if (_isPanLocked) {
              if (_activeGesture == GestureType.subtitleStep) {
                _stepDx = details.focalPoint.dx - _startPanOffset.dx;
              } else if (_activeGesture == GestureType.seek) {
                final seekFactor = (_duration.inMilliseconds * 0.25)
                    .clamp(30000.0, 600000.0);
                final change =
                    (details.focalPointDelta.dx / screenWidth) * seekFactor;
                widget.seekMsNotifier.value =
                    (widget.seekMsNotifier.value + change)
                        .clamp(0.0, _duration.inMilliseconds.toDouble());
                _showSeekNotifier.value = true;
                _showVolNotifier.value = false;
                _showBrightNotifier.value = false;
              } else if (_activeGesture == GestureType.volume) {
                final delta = -details.focalPointDelta.dy /
                    180.0 *
                    s.gestureSensitivity;
                widget.onVolumeChanged(widget.volumeLevel + delta);
                _showVolNotifier.value = true;
                _showBrightNotifier.value = false;
                _showSeekNotifier.value = false;
                _resetIndicatorTimer();
              } else if (_activeGesture == GestureType.brightness) {
                final delta = -details.focalPointDelta.dy /
                    180.0 *
                    s.gestureSensitivity;
                final newBright =
                    (widget.brightnessNotifier.value + delta)
                        .clamp(0.05, 1.0);
                widget.brightnessNotifier.value = newBright;
                ScreenBrightness.instance
                    .setApplicationScreenBrightness(newBright);
                _showBrightNotifier.value = true;
                _showVolNotifier.value = false;
                _showSeekNotifier.value = false;
                _resetIndicatorTimer();
              }
            }
          },
          onScaleEnd: (details) {
            if (widget.isLocked) return;

            if (_showSeekNotifier.value) {
              widget.player.seek(
                  Duration(milliseconds: widget.seekMsNotifier.value.toInt()));
              _showSeekNotifier.value = false;
            }

            if (_activeGesture == GestureType.subtitleStep &&
                details.pointerCount == 0 &&
                _stepDx.abs() > 60) {
              widget.onSubtitleStep(_stepDx > 0 ? 1 : -1);
            }

            _activeGesture = GestureType.none;
            _isPanLocked = false;
          },
          child: widget.child,
        ),
        if (!widget.isLocked && widget.showCenterControls)
          Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.onPrevious != null)
                  _ExpressiveBtn(
                    icon: Symbols.skip_previous_rounded,
                    alwaysFilled: true,
                    size: 52,
                    iconSize: 32,
                    onTap: widget.onPrevious!,
                  ),
                const SizedBox(width: 24),
                _PlayButton(
                  isPlaying: widget.isPlaying,
                  onTap: widget.onPlayPause,
                ),
                const SizedBox(width: 24),
                if (widget.onNext != null)
                  _ExpressiveBtn(
                    icon: Symbols.skip_next_rounded,
                    alwaysFilled: true,
                    size: 52,
                    iconSize: 32,
                    onTap: widget.onNext!,
                  ),
              ],
            ),
          ),
        if (_doubleTapPlayHint != null)
          IgnorePointer(
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.72),
                  shape: BoxShape.circle,
                  border: Border.all(color: cs.primary.withValues(alpha: 0.45)),
                ),
                child: Icon(
                  _doubleTapPlayHint!
                      ? Symbols.play_arrow_rounded
                      : Symbols.pause_rounded,
                  color: cs.primary,
                  size: 40,
                ),
              ),
            ),
          ),
        if (_subHint != null)
          IgnorePointer(
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: ShapeDecoration(
                  color: Colors.black.withValues(alpha: 0.75),
                  shape: const StadiumBorder(),
                ),
                child: Text(_subHint!,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                        color: cs.primary,
                        fontSize: 24,
                        fontWeight: FontWeight.bold)),
              ),
            ),
          ),
        ValueListenableBuilder<bool>(
          valueListenable: _showSeekNotifier,
          builder: (context, show, _) {
            if (!show) return const SizedBox.shrink();
            return Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: IgnorePointer(
                child: ValueListenableBuilder<double>(
                  valueListenable: widget.seekMsNotifier,
                  builder: (context, seekMs, _) {
                    final totalMs = _duration.inMilliseconds;
                    final ratio = totalMs > 0
                        ? (seekMs / totalMs).clamp(0.0, 1.0).toDouble()
                        : 0.0;
                    final isForward = seekMs > _position.inMilliseconds;
                    return Container(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.82),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: cs.primary.withValues(alpha: 0.35)),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isForward
                                        ? Icons.fast_forward_rounded
                                        : Icons.fast_rewind_rounded,
                                    color: cs.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _fmt(Duration(milliseconds: seekMs.toInt())),
                                    style: TextStyle(
                                      color: cs.primary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                _fmt(_duration),
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                  fontFeatures: [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          ExpressiveSeekBar(
                            value: ratio,
                            dragging: true,
                            isPlaying: widget.isPlaying,
                            chapterRatios: widget.chapterRatios,
                            activeColor: cs.primary,
                            inactiveColor: Colors.white.withValues(alpha: 0.28),
                            markColor: Colors.white.withValues(alpha: 0.9),
                            onSeekStart: (_) {},
                            onSeekUpdate: (_) {},
                            onSeekEnd: (_) {},
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
        ValueListenableBuilder<bool>(
          valueListenable: _showVolNotifier,
          builder: (context, show, _) {
            if (!show) return const SizedBox.shrink();
            final isBoosted = widget.volumeLevel > 1.0;
            return Positioned(
              left: 20,
              top: screenHeight * 0.22,
              child: PlayerIndicators.buildFloatingIndicator(
                icon: widget.volumeLevel == 0
                    ? Icons.volume_off_rounded
                    : isBoosted
                        ? Icons.volume_up_rounded
                        : Icons.volume_down_rounded,
                displayValue: (widget.volumeLevel / 2.0).clamp(0.0, 1.0),
                labelText: '${(widget.volumeLevel * 100).round()}%',
                color:
                    isBoosted ? const Color(0xFFFF8A65) : const Color(0xFF64B5F6),
              ),
            );
          },
        ),
        ValueListenableBuilder<bool>(
          valueListenable: _showBrightNotifier,
          builder: (context, show, _) {
            if (!show) return const SizedBox.shrink();
            return ValueListenableBuilder<double>(
              valueListenable: widget.brightnessNotifier,
              builder: (context, brightness, _) {
                return Positioned(
                  right: 20,
                  top: screenHeight * 0.22,
                  child: PlayerIndicators.buildFloatingIndicator(
                    icon: brightness < 0.15
                        ? Icons.brightness_2_rounded
                        : brightness < 0.5
                            ? Icons.brightness_5_rounded
                            : Icons.brightness_7_rounded,
                    displayValue: brightness,
                    labelText: '${(brightness * 100).round()}%',
                    color: const Color(0xFFFFF176),
                  ),
                );
              },
            );
          },
        ),
        if (_hintSeconds != null)
          Center(
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _hintSeconds! > 0
                        ? Icons.fast_forward_rounded
                        : Icons.fast_rewind_rounded,
                    color: cs.primary,
                    size: 28,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${_hintSeconds! > 0 ? "+" : ""}${_hintSeconds}s',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
        if (widget.isLongPressRewinding)
          Positioned(
            top: 60,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Symbols.fast_rewind_rounded,
                        color: cs.primary, size: 18),
                  ],
                ),
              ),
            ),
          ),
        if (widget.isSpeedBoosted)
          Positioned(
            top: 60,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Symbols.fast_forward_rounded,
                        color: cs.primary, size: 18),
                    const SizedBox(width: 6),
                    Text(
                      '${s.longPressSpeedValue.toStringAsFixed(1)}x',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
