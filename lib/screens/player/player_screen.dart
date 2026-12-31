import 'dart:async';
import 'dart:io' show File;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../models/video_item.dart';
import '../../providers/library_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/player_provider.dart';
import '../../services/pip_service.dart';
import '../../services/subtitle_service.dart';
import '../../services/subtitle_parser.dart';
import '../../services/player_control_service.dart';
import '../../widgets/color_adjustment_panel.dart';
import '../../widgets/video_thumbnail_loader.dart';
import '../../widgets/subtitle_renderer.dart';
import '../../widgets/playing_indicator.dart';
import '../../services/smart_enhance_service.dart';
import '../../services/video_layout_calculator.dart';
import '../../l10n/app_localizations.dart';
import '../info_screen.dart';
import 'player_controls.dart';
import 'player_audio_only_view.dart';
import 'player_panel_kit.dart';
import 'player_audio_panel.dart';
import 'player_subtitle_panel.dart';
import 'player_settings_panel.dart';
import 'player_fit_mode.dart';
import 'player_gesture_layer.dart';
import 'subtitle_style_builder.dart';
import 'player_state.dart';
import 'package:media_kit/src/player/native/player/real.dart';
import '../smart_rename_sheet.dart';

class PlayerScreen extends StatefulWidget {
  final VideoItem video;
  const PlayerScreen({super.key, required this.video});
  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with WidgetsBindingObserver {
  late final Player _player;
  late final VideoController _controller;
  late final PlayerUIState _state;
  late final PlayerControlService _service;
  late final LibraryProvider _libraryProvider;
  late final SettingsProvider _settingsProvider;
  late final PlayerProvider _playerProvider;

  late VideoItem _currentVideo;

  Timer? _hideTimer;
  Timer? _saveTimer;
  Timer? _fitOverlayTimer;
  Timer? _sleepTimer;
  Timer? _syncDebounce;
  int? _sleepMinutes;
  bool _showPlaylistEditor = false;
  final Set<String> _hiddenFromSession = {};
  StreamSubscription<AccelerometerEvent>? _sensorSubscription;
  StreamSubscription<int>? _volumeKeySub;
  bool _hasPlayedOnce = false;
  ActiveMenu _lastMenu = ActiveMenu.settings;
  bool _lastPlaying = false;
  double? _brightnessBeforePause;
  Object _lastSnapshot = const Object();

  final ValueNotifier<double> _brightnessNotifier = ValueNotifier(0.7);
  final ValueNotifier<double> _seekMsNotifier = ValueNotifier(0.0);

  static const double _lockBtnSize = 44.0;
  static const double _lockTrackWidth = 220.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final initialSettings = context.read<SettingsProvider>();
    if (initialSettings.keepScreenOn && initialSettings.preventScreenLock) {
      WakelockPlus.enable();
    }
    PipService.isInPipMode.addListener(_onPipModeChanged);

    _state = PlayerUIState();

    final provider = context.read<PlayerProvider>();
    _playerProvider = provider;
    _currentVideo = widget.video;
    if (provider.currentVideo?.path == widget.video.path &&
        provider.player != null) {
      _player = provider.player!;
      _controller = provider.controller!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) provider.restore();
      });
    } else {
      provider.initPlayer();
      provider.setCurrentVideo(widget.video);
      _player = provider.player!;
      _controller = provider.controller!;
    }

    _libraryProvider = context.read<LibraryProvider>();
    _settingsProvider = context.read<SettingsProvider>();
    _playerProvider.setAutoPipEnabled(_settingsProvider.autoPipOnBackground);
    if (_settingsProvider.volumeKeysSeek) {
      PipService.setInterceptVolumeKeys(true);
      _volumeKeySub = PipService.volumeKeyEvents.stream.listen(_onVolumeKey);
    }
    _service = PlayerControlService(
      player: _player,
      state: _state,
      video: widget.video,
      libraryProvider: _libraryProvider,
      settingsProvider: _settingsProvider,
      context: context,
      onVideoChanged: _onServiceVideoChanged,
    );

    _playerProvider.setSkipHandlers(
      next: _service.playNext,
      previous: _service.playPrevious,
      canSkip: () => _state.playlistVideos.length > 1,
    );

    _enterFullscreen();
    _initAll();
  }

  Future<void> _initAll() async {
    await _service.initSharedPrefs();
    final bright = (await SharedPreferences.getInstance())
            .getDouble('player_brightness') ??
        0.7;
    _brightnessNotifier.value = bright.clamp(0.1, 1.0);
    final hasSavedFit =
        (await SharedPreferences.getInstance()).containsKey('video_fit_mode');
    _state.fitMode = (_settingsProvider.rememberVideoMode && hasSavedFit)
        ? await VideoFitSettings.load()
        : _fitModeFromName(_settingsProvider.defaultVideoMode);
    _state.subtitleSync = _settingsProvider.defaultSubtitleSync;
    _state.audioDelay = _settingsProvider.audioDelayMs.toDouble();
    _state.showStatsOverlay = _settingsProvider.showVideoInfo;
    try {
      final native = _player.platform as NativePlayer;
      await native.setProperty('sub-delay', '0');
    } catch (_) {}
    _enableSmartRotation();
    await _service.initPlayer();
    _state.addListener(_onStateChanged);
    _applyNativeAssSettings();
    await _loadSubtitleFromAdjacentFile();
  }

  void _onStateChanged() {
    if (!mounted) return;
    _handlePlayingChanged();
    final snap = Object.hashAll([
      _state.initialized,
      _state.showControls,
      _state.isLocked,
      _state.currentMenu,
      _state.showQuickActions,
      _state.isPlaying,
      _state.fitMode,
      _state.isShuffle,
      _state.audioOnly,
      _state.smartEnhance,
      _state.hdrEnabled,
      _state.hwEnabled,
      _state.isNightMode,
      _state.showResumeDialog,
      _state.showStatsOverlay,
      _state.fitOverlayText,
      _state.showLockHint,
      _state.showScreenshotFlash,
      _state.playlistMode,
      _state.speed,
      _state.volumeLevel,
      _state.audioBoost,
      _state.subtitleSync,
      _state.showSubtitles,
      _state.repeatPointA,
      _state.repeatPointB,
      _state.chapters.length,
      _state.subtitleTracks.length,
      _state.audioTracks.length,
      _state.playlistVideos.length,
      _state.currentPlaylistIndex,
      _hiddenFromSession.length,
      _showPlaylistEditor,
      _state.hasExternalSubtitle,
      _player.state.track.audio.id,
      _player.state.track.subtitle.id,
    ]);
    if (snap == _lastSnapshot) return;
    _lastSnapshot = snap;
    setState(() {});
  }

  VideoFitMode _fitModeFromName(String name) {
    switch (name) {
      case 'cover':
        return VideoFitMode.cover;
      case 'fill':
        return VideoFitMode.fill;
      case 'stretch':
        return VideoFitMode.stretch;
      default:
        return VideoFitMode.contain;
    }
  }

  void _handlePlayingChanged() {
    final playing = _state.isPlaying;
    if (playing == _lastPlaying) return;
    _lastPlaying = playing;
    if (playing) {
      _hasPlayedOnce = true;
      final saved = _brightnessBeforePause;
      if (saved != null) {
        _brightnessBeforePause = null;
        ScreenBrightness.instance
            .setApplicationScreenBrightness(saved)
            .catchError((_) {});
      }
    } else if (_hasPlayedOnce &&
        _settingsProvider.reduceBrightnessOnPause &&
        _brightnessBeforePause == null) {
      final current = _brightnessNotifier.value;
      _brightnessBeforePause = current;
      ScreenBrightness.instance
          .setApplicationScreenBrightness(
              (current * 0.35).clamp(0.05, 1.0).toDouble())
          .catchError((_) {});
    }
  }

  void _seekBy(Duration delta) {
    var target = _state.position + delta;
    if (target.isNegative) target = Duration.zero;
    if (_state.duration > Duration.zero && target > _state.duration) {
      target = _state.duration;
    }
    _player.seek(target);
  }

  void _onVolumeKey(int direction) {
    if (_state.isLocked || !_state.initialized) return;
    _seekBy(
        Duration(seconds: _settingsProvider.doubleTapSeekSeconds * direction));
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    final s = _settingsProvider;
    if (!s.keyboardSupport && !s.gamepadSupport) return KeyEventResult.ignored;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_state.isLocked || !_state.initialized) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final step = Duration(seconds: s.doubleTapSeekSeconds);

    void togglePlay() => _state.isPlaying ? _player.pause() : _player.play();

    if (key == LogicalKeyboardKey.arrowRight) {
      _seekBy(step);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _seekBy(-step);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _service.onVolumeChanged(_state.volumeLevel + 0.05);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _service.onVolumeChanged(_state.volumeLevel - 0.05);
      return KeyEventResult.handled;
    }

    if (s.keyboardSupport && event is KeyDownEvent) {
      if (key == LogicalKeyboardKey.space ||
          key == LogicalKeyboardKey.enter ||
          key == LogicalKeyboardKey.mediaPlayPause) {
        togglePlay();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyM) {
        _service.toggleMute();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.keyF) {
        _toggleFit();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.mediaTrackNext) {
        _service.playNext();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.mediaTrackPrevious) {
        _service.playPrevious();
        return KeyEventResult.handled;
      }
    }

    if (s.gamepadSupport && event is KeyDownEvent) {
      if (key == LogicalKeyboardKey.gameButtonA) {
        togglePlay();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.gameButtonRight1) {
        _service.playNext();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.gameButtonLeft1) {
        _service.playPrevious();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.gameButtonX) {
        _toggleFit();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  void _onPipModeChanged() => setState(() {});

  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    super.didChangeAppLifecycleState(appState);
    if (appState == AppLifecycleState.inactive &&
        _settingsProvider.autoPipOnBackground &&
        _state.isPlaying &&
        !_state.isLocked &&
        !PipService.isInPipMode.value) {
      PipService.enter();
    }
  }

  void _enableSmartRotation() {
    if (!_settingsProvider.smartRotationEnabled ||
        !_settingsProvider.autoRotate) {
      return;
    }
    _sensorSubscription = accelerometerEventStream().listen((event) {
      if (!mounted || _state.isLocked) return;
      if (event.x > 6.0) {
        SystemChrome.setPreferredOrientations(
            [DeviceOrientation.landscapeLeft]);
      } else if (event.x < -6.0) {
        SystemChrome.setPreferredOrientations(
            [DeviceOrientation.landscapeRight]);
      }
    });
  }

  void _toggleOrientation() {
    final orientation = MediaQuery.of(context).orientation;
    if (orientation == Orientation.landscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  void _enterFullscreen() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(
      _settingsProvider.autoFullscreen
          ? [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]
          : [
              DeviceOrientation.portraitUp,
              DeviceOrientation.landscapeLeft,
              DeviceOrientation.landscapeRight,
            ],
    );
  }

  void _showLockMessage() {
    final t = AppLocalizations.of(context)!;
    if (!mounted) return;
    OverlayEntry? overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: 80,
        left: 0,
        right: 0,
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(t.screenLocked,
                  style: const TextStyle(color: Colors.white, fontSize: 16)),
            ),
          ),
        ),
      ),
    );
    Overlay.of(context).insert(overlayEntry);
    Future.delayed(const Duration(seconds: 2), () {
      overlayEntry?.remove();
    });
  }

  void _toggleLock() {
    _state.isLocked = !_state.isLocked;
    if (_state.isLocked) {
      _showLockMessage();
      _state.showControls = false;
      _state.currentMenu = ActiveMenu.none;
      _state.showQuickActions = false;
      _state.showLockHint = false;
      _state.lockIconOffset = 0.0;
    }
    _state.notifyListeners();
  }

  void _toggleFit() {
    final t = AppLocalizations.of(context)!;
    _state.fitMode = VideoFitMode
        .values[(_state.fitMode.index + 1) % VideoFitMode.values.length];
    _state.fitOverlayText = modeName(_state.fitMode, t);
    _state.zoomScale = 1.0;
    _state.panOffset = Offset.zero;
    _fitOverlayTimer?.cancel();
    _fitOverlayTimer = Timer(const Duration(milliseconds: 1200), () {
      _state.fitOverlayText = null;
      _state.notifyListeners();
    });
    _state.notifyListeners();
    if (_settingsProvider.rememberVideoMode) {
      VideoFitSettings.save(_state.fitMode);
    }
  }

  void _setFitMode(VideoFitMode mode) {
    final t = AppLocalizations.of(context)!;
    _state.fitMode = mode;
    _state.fitOverlayText = modeName(mode, t);
    _state.zoomScale = 1.0;
    _state.panOffset = Offset.zero;
    _fitOverlayTimer?.cancel();
    _fitOverlayTimer = Timer(const Duration(milliseconds: 1200), () {
      _state.fitOverlayText = null;
      _state.notifyListeners();
    });
    _state.notifyListeners();
    if (_settingsProvider.rememberVideoMode) VideoFitSettings.save(mode);
  }

  void _toggleControls() {
    if (_state.isLocked) {
      _state.showLockHint = true;
      _state.lockIconOffset = 0.0;
      _state.notifyListeners();
      return;
    }
    if (_state.currentMenu != ActiveMenu.none || _state.showQuickActions) {
      _state.resetMenu();
      _service.scheduleHide();
      return;
    }
    _state.showControls = !_state.showControls;
    _state.notifyListeners();
    if (_state.showControls) _service.scheduleHide();
  }

  void openPlaylistEditor() {
    setState(() {
      _showPlaylistEditor = true;
    });
  }

  void _onServiceVideoChanged(VideoItem newVideo) {
    if (!mounted) return;
    setState(() {
      _currentVideo = newVideo;
      _state.hasExternalSubtitle = false;
      _state.autoSubtitleSelected = false;
      _state.lastSubtitleEntries = null;
    });
    _playerProvider.setCurrentVideo(newVideo);
    _loadSubtitleFromAdjacentFile();
  }

  void _applyNativeAssSettings() {
    final sub = _settingsProvider.subtitleSettings;
    final native = _player.platform as NativePlayer;
    native.setProperty('sub-ass', sub.improveSsaAss ? 'yes' : 'no');
    native.setProperty('sub-ass-override',
        (sub.ignoreAssEffects || sub.ignoreAssFonts) ? 'force' : 'scale');
    if (sub.hideWhenNoDialog) {
      native.setProperty('sub-clear-on-seek', 'yes');
    }
  }

  bool _shouldUseFlutterRenderer() {
    final sub = _settingsProvider.subtitleSettings;
    if (_state.hasExternalSubtitle && _state.lastSubtitleEntries != null) {
      final String ext = _currentVideo.path.split('.').last.toLowerCase();
      if (ext == 'ass' || ext == 'ssa') {
        if (!sub.ignoreAssEffects) return false;
      }
    }
    return true;
  }

  Future<void> _loadSubtitleFromAdjacentFile() async {
    if (!_settingsProvider.showSubtitlesByDefault) return;
    if (!_settingsProvider.externalSubtitlesEnabled) return;
    if (_state.autoSubtitleSelected && _state.showSubtitles) return;
    final srtPath = SubtitleService.findSrt(_currentVideo.path,
        extraFolder: _settingsProvider.subtitleFolder);
    if (srtPath != null) {
      await _loadSrtFile(srtPath, _settingsProvider.subtitleEncoding,
          silent: true);
      _state.hasExternalSubtitle = true;
      _state.notifyListeners();
      return;
    }
    if (_settingsProvider.subtitleSettings.loadLastUsed) {
      final prefs = await SharedPreferences.getInstance();
      final last = prefs.getString('last_sub_${_currentVideo.path}');
      if (last != null && File(last).existsSync()) {
        await _loadSrtFile(last, _settingsProvider.subtitleEncoding,
            silent: true);
      }
    }
  }

  Future<void> _loadSrtFile(String path, String encoding,
      {bool silent = false}) async {
    final t = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    if (!silent) {
      messenger.showSnackBar(SnackBar(
        content: Row(children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(t.subtitleLoaded)),
        ]),
        duration: const Duration(seconds: 30),
      ));
    }
    try {
      await _player.setSubtitleTrack(SubtitleTrack.no());
      final settings = _settingsProvider.subtitleSettings;
      final entries = await SubtitleService.load(path,
          settings: settings, encoding: encoding);
      if (entries.isEmpty) {
        if (!silent) messenger.hideCurrentSnackBar();
        return;
      }
      _state.lastSubtitleEntries = entries;
      await _applySubtitleSyncOffset();
      if (!mounted) return;
      _state.hasExternalSubtitle = true;
      _state.showSubtitles = true;
      _state.notifyListeners();
      if (settings.loadLastUsed) {
        SharedPreferences.getInstance().then(
            (p) => p.setString('last_sub_${_currentVideo.path}', path));
      }
      if (!silent) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(SnackBar(content: Text(t.subtitleLoaded)));
      }
    } catch (e) {
      if (!mounted) return;
      if (!silent) {
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(SnackBar(
            content: Text(t.subtitleLoadFailed(e.toString()))));
      }
    }
  }

  Future<void> _pickSubtitle() async {
    final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['srt', 'SRT', 'ssa', 'ass']);
    if (result.isEmpty) return;
    final path = result.first.path;
    if (path == null) return;
    await _loadSrtFile(path, _settingsProvider.subtitleEncoding);
  }

  void _removeExternalSubtitle() {
    final t = AppLocalizations.of(context)!;
    _state.hasExternalSubtitle = false;
    _state.lastSubtitleEntries = null;
    SharedPreferences.getInstance()
        .then((p) => p.remove('last_sub_${_currentVideo.path}'));
    _player.setSubtitleTrack(SubtitleTrack.no());
    if (_state.subtitleTracks.isNotEmpty) {
      _player.setSubtitleTrack(_state.subtitleTracks.first);
    }
    _state.notifyListeners();
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t.externalSubtitleRemoved)));
  }

  String _formatSrtTime(Duration d) {
    final h = d.inHours.toString().padLeft(2, '0');
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final ms = (d.inMilliseconds.remainder(1000)).toString().padLeft(3, '0');
    return '$h:$m:$s,$ms';
  }

  String _buildSrtDataWithOffset(
      List<SubtitleEntry> entries, double syncSeconds) {
    final offsetMs = (syncSeconds * 1000).round();
    final srt = StringBuffer();
    var idx = 0;
    for (final e in entries) {
      final startMs = e.start.inMilliseconds + offsetMs;
      final endMs = e.end.inMilliseconds + offsetMs;
      if (endMs <= 0) continue;
      idx++;
      final start = Duration(milliseconds: startMs < 0 ? 0 : startMs);
      final end = Duration(milliseconds: endMs < 0 ? 0 : endMs);
      srt.writeln('$idx');
      srt.writeln('${_formatSrtTime(start)} --> ${_formatSrtTime(end)}');
      srt.writeln(e.text);
      srt.writeln();
    }
    return srt.toString();
  }

  Future<void> _applySubtitleSyncOffset() async {
    final entries = _state.lastSubtitleEntries;
    if (entries == null || entries.isEmpty) return;
    try {
      final srtData = _buildSrtDataWithOffset(
          entries.cast<SubtitleEntry>(), _state.subtitleSync);
      if (srtData.isEmpty) return;
      await _player.setSubtitleTrack(SubtitleTrack.data(srtData,
          title: AppLocalizations.of(context)!.externalSubtitleLabel));
    } catch (_) {}
  }

  final GlobalKey _subtitleBoundsKey = GlobalKey();

  Future<void> _stepSubtitle(int direction) async {
    final native = _player.platform;
    if (native is! NativePlayer) return;
    try {
      await native.command(['sub-seek', '$direction']);
    } catch (_) {}
  }

  /// Gesture timing change for this session; the saved default is untouched.
  double _nudgeSubtitleSync(double delta) {
    final value = ((_state.subtitleSync + delta) * 10).round() / 10;
    _state.subtitleSync = value;
    _state.notifyListeners();
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 180), () {
      final native = _player.platform;
      // Embedded tracks have no parsed entries, so mpv delays them itself.
      final external = _state.lastSubtitleEntries?.isNotEmpty ?? false;
      if (native is NativePlayer) {
        native.setProperty('sub-delay', external ? '0' : '$value');
      }
      _applySubtitleSyncOffset();
    });
    return value;
  }

  void _onSubtitleSyncChanged(double v) {
    _state.subtitleSync = v;
    _state.notifyListeners();
    _settingsProvider.setDefaultSubtitleSync(v);
    _syncDebounce?.cancel();
    _syncDebounce = Timer(const Duration(milliseconds: 180), () {
      _applySubtitleSyncOffset();
    });
  }

  void _startFromBeginning() {
    _libraryProvider.clearPosition(_currentVideo.path);
    _player.seek(Duration.zero);
    _player.play();
    _state.showResumeDialog = false;
    _state.notifyListeners();
    _service.scheduleHide();
  }

  void _showColorAdjustment() {
    final t = AppLocalizations.of(context)!;
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: t.colorAdjustment,
      barrierColor: Colors.transparent,
      pageBuilder: (context, anim1, anim2) => Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 80, right: 20),
          child: SizedBox(
            width: 320,
            child: ColorAdjustmentPanel(
              brightness: _state.brightness,
              contrast: _state.contrast,
              saturation: _state.saturation,
              hue: _state.hue,
              gamma: _state.gamma,
              onChanged: (type, value) {
                switch (type) {
                  case 'brightness':
                    _state.brightness = value;
                    break;
                  case 'contrast':
                    _state.contrast = value;
                    break;
                  case 'saturation':
                    _state.saturation = value;
                    break;
                  case 'hue':
                    _state.hue = value;
                    break;
                  case 'gamma':
                    _state.gamma = value;
                    break;
                }
                _state.notifyListeners();
                _service.applyColorSetting(type, value);
              },
              onReset: () => _service.resetColorSettings(),
              onClose: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      ),
    );
  }

  void _showSpeedPicker() {
    final t = AppLocalizations.of(context)!;
    final controller =
        TextEditingController(text: _state.speed.toStringAsFixed(2));
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: t.playbackSpeed,
      barrierColor: Colors.transparent,
      pageBuilder: (context, anim1, anim2) => Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 80, right: 20),
          child: SizedBox(
            width: 320,
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.5)),
                ),
                child: StatefulBuilder(
                  builder: (context, setDialogState) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                                icon: const Icon(Icons.close,
                                    color: Colors.white70, size: 20),
                                onPressed: () => Navigator.pop(context)),
                            Text(t.playbackSpeed,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold)),
                            IconButton(
                              icon: const Icon(Icons.refresh,
                                  color: Colors.white70, size: 20),
                              onPressed: () {
                                _service.setSpeed(1.0);
                                controller.text = '1.00';
                                setDialogState(() {});
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Text(t.speed,
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SliderTheme(
                                data: SliderThemeData(
                                  trackHeight: 3,
                                  thumbShape: const RoundSliderThumbShape(
                                      enabledThumbRadius: 6),
                                  activeTrackColor:
                                      Theme.of(context).colorScheme.primary,
                                  inactiveTrackColor: Colors.white24,
                                  thumbColor:
                                      Theme.of(context).colorScheme.primary,
                                ),
                                child: Slider(
                                  value: _state.speed
                                      .clamp(0.25, _service.maxSpeed)
                                      .toDouble(),
                                  min: 0.25,
                                  max: _service.maxSpeed,
                                  divisions:
                                      ((_service.maxSpeed - 0.25) / 0.25)
                                          .round(),
                                  onChanged: (v) {
                                    _service.setSpeed(v);
                                    controller.text = v.toStringAsFixed(2);
                                    setDialogState(() {});
                                  },
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 50,
                              child: Text('${_state.speed}x',
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Text(t.custom,
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 80,
                              child: TextField(
                                controller: controller,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 13),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 8),
                                  enabledBorder: OutlineInputBorder(
                                      borderSide:
                                          BorderSide(color: Colors.white24)),
                                  focusedBorder: OutlineInputBorder(
                                      borderSide:
                                          BorderSide(color: Colors.white70)),
                                ),
                                onSubmitted: (val) {
                                  final sp = double.tryParse(val);
                                  if (sp != null && sp >= 0.25 && sp <= 4.0) {
                                    _service.setSpeed(sp);
                                    setDialogState(() {});
                                  }
                                },
                              ),
                            ),
                            const Spacer(),
                            ElevatedButton(
                              onPressed: () {
                                final sp = double.tryParse(controller.text);
                                if (sp != null && sp >= 0.25 && sp <= 4.0) {
                                  _service.setSpeed(sp);
                                  setDialogState(() {});
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                  backgroundColor:
                                      Theme.of(context).colorScheme.primary),
                              child: Text(t.apply),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ).whenComplete(() => controller.dispose());
  }

  void _showTimerPicker() {
    final t = AppLocalizations.of(context)!;
    final controller = TextEditingController(
        text: _sleepMinutes != null ? '$_sleepMinutes' : '');
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: t.sleepTimer,
      barrierColor: Colors.transparent,
      pageBuilder: (context, anim1, anim2) => Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 80, right: 20),
          child: SizedBox(
            width: 320,
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.5)),
                ),
                child: StatefulBuilder(
                  builder: (context, setDialogState) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                                icon: const Icon(Icons.close,
                                    color: Colors.white70, size: 20),
                                onPressed: () => Navigator.pop(context)),
                            Text(t.sleepTimer,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold)),
                            IconButton(
                              icon: const Icon(Icons.refresh,
                                  color: Colors.white70, size: 20),
                              onPressed: () {
                                _sleepTimer?.cancel();
                                _sleepTimer = null;
                                _sleepMinutes = null;
                                controller.text = '';
                                setDialogState(() {});
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(t.selectTimeMinutes,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12)),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [15, 30, 45, 60, 90, 120]
                              .map((mins) => ChoiceChip(
                                    label: Text('$mins'),
                                    selected: _sleepMinutes == mins,
                                    onSelected: (_) {
                                      _sleepTimer?.cancel();
                                      _sleepMinutes = mins;
                                      _sleepTimer = Timer(
                                          Duration(minutes: mins), () {
                                        _player.pause();
                                        if (mounted) {
                                          ScaffoldMessenger.of(context)
                                              .showSnackBar(SnackBar(
                                                  content: Text(t
                                                      .sleepTimerStopped)));
                                        }
                                      });
                                      Navigator.pop(context);
                                    },
                                    selectedColor: Theme.of(context)
                                        .colorScheme
                                        .primary
                                        .withValues(alpha: 0.3),
                                    backgroundColor:
                                        Colors.white.withValues(alpha: 0.1),
                                    labelStyle: const TextStyle(
                                        color: Colors.white),
                                  ))
                              .toList(),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Text(t.customMinute,
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12)),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 60,
                              child: TextField(
                                controller: controller,
                                keyboardType: TextInputType.number,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 13),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 8),
                                  enabledBorder: OutlineInputBorder(
                                      borderSide:
                                          BorderSide(color: Colors.white24)),
                                  focusedBorder: OutlineInputBorder(
                                      borderSide:
                                          BorderSide(color: Colors.white70)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: () {
                                final mins = int.tryParse(controller.text);
                                if (mins != null && mins > 0) {
                                  _sleepTimer?.cancel();
                                  _sleepMinutes = mins;
                                  _sleepTimer =
                                      Timer(Duration(minutes: mins), () {
                                    _player.pause();
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(SnackBar(
                                              content: Text(
                                                  t.sleepTimerStopped)));
                                    }
                                  });
                                  Navigator.pop(context);
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                  backgroundColor:
                                      Theme.of(context).colorScheme.primary),
                              child: Text(t.start),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    ).whenComplete(() => controller.dispose());
  }

  Widget _qaBtn(
    IconData icon,
    Color color,
    VoidCallback onTap, {
    bool active = false,
    IconData? activeIcon,
  }) {
    return _ExpressiveQuickActionBtn(
      icon: icon,
      activeIcon: activeIcon,
      color: color,
      active: active,
      onTap: onTap,
    );
  }

  Widget _buildResumeDialog() {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final pos = _state.savedPosition;
    if (pos == null || !_state.showResumeDialog) return const SizedBox.shrink();

    return Positioned(
      bottom: 16,
      left: 16,
      child: GestureDetector(
        onTap: _startFromBeginning,
        child: AnimatedOpacity(
          opacity: _state.showResumeDialog ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 250),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Symbols.history_rounded,
                    color: cs.primary, size: 18, fill: 1.0, weight: 650),
                const SizedBox(width: 6),
                Text(
                  t.resumeFrom(_fmt(pos)),
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 12,
                      fontWeight: FontWeight.w500),
                ),
                const SizedBox(width: 4),
                Text(
                  t.tapToStartFromBeginning,
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 10),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  Widget _panelContentFor(ActiveMenu menu, AppLocalizations t) {
    switch (menu) {
      case ActiveMenu.subtitles:
        return SubtitleAppearancePanel(
          subtitleTracks: _state.subtitleTracks,
          currentSubtitleTrack: _player.state.track.subtitle,
          onTrackSelected: (track) {
            if (track is SubtitleTrack) {
              _player.setSubtitleTrack(track);
            }
            _state.showSubtitles = true;
            _state.notifyListeners();
          },
          onPickSubtitle: _pickSubtitle,
          onRemoveExternal: _removeExternalSubtitle,
          hasExternalSubtitle: _state.hasExternalSubtitle,
          showSubtitles: _state.showSubtitles,
          onToggleSubtitles: (v) {
            _state.showSubtitles = v;
            _state.notifyListeners();
            if (!v) {
              _player.setSubtitleTrack(SubtitleTrack.no());
            }
          },
          subtitleSync: _state.subtitleSync,
          onSyncChanged: _onSubtitleSyncChanged,
          videoName: _currentVideo.name,
          onLoadSrt: _loadSrtFile,
        );
      case ActiveMenu.audio:
        return AudioSettingsPanel(
          player: _player,
          service: _service,
          volumeLevel: _state.volumeLevel,
          audioBoost: _state.audioBoost,
          onVolumeChanged: _service.onVolumeChanged,
          onAudioBoostChanged: _service.setAudioBoost,
          audioTracks: _state.audioTracks,
          currentAudioTrack: _player.state.track.audio,
          onTrackSelected: (track) => _player.setAudioTrack(track),
          audioDelay: _state.audioDelay,
          onAudioDelayChanged: (v) => _service.setAudioDelay(v),
          onAudioFilterSettingsChanged: _service.applyPlayerSettings,
          audioOnly: _state.audioOnly,
          onAudioOnlyChanged: _service.setAudioOnly,
          onClose: () {
            _state.currentMenu = ActiveMenu.none;
            _state.notifyListeners();
          },
        );
      case ActiveMenu.settings:
        return PlayerSettingsPanel(
          isFavorite: _libraryProvider.isFavorite(_currentVideo.path),
          onToggleFavorite: _service.toggleFavorite,
          onAddToPlaylist: _service.addToPlaylist,
          onCaptureScreenshot: _service.captureScreenshot,
          onToggleFit: _toggleFit,
          onSetFitMode: _setFitMode,
          onEnterPip: () async => PipService.enter(),
          onShowInfo: () {
            _state.currentMenu = ActiveMenu.none;
            _state.notifyListeners();

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => InfoScreen(video: _currentVideo),
              ),
            );
          },
          onRenameVideo: () async {
            _state.currentMenu = ActiveMenu.none;
            _state.notifyListeners();

            final updated = await showSmartRenameSheet(
              context,
              video: _currentVideo,
            );

            if (!mounted || updated == null) return;

            setState(() {
              _currentVideo = updated;
            });

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('تمت إعادة التسمية إلى: ${updated.name}'),
              ),
            );
          },
          onSleepTimer: _showTimerPicker,
          onShowSpeedPicker: () {
            _state.currentMenu = ActiveMenu.none;
            _state.notifyListeners();
            _showSpeedPicker();
          },
          onToggleRememberPosition: () {
            _settingsProvider.setRememberPosition(
                !_settingsProvider.rememberPosition);
          },
          rememberPosition: _settingsProvider.rememberPosition,
          currentSpeed: _state.speed,
          currentFitMode: modeName(_state.fitMode, t),
          fitMode: _state.fitMode,
          onClose: () {
            _state.currentMenu = ActiveMenu.none;
            _state.notifyListeners();
          },
          onOpenPlaylistEditor: openPlaylistEditor,
          repeatPointA: _state.repeatPointA,
          repeatPointB: _state.repeatPointB,
          onSetRepeatA: _service.setRepeatPointA,
          onSetRepeatB: _service.setRepeatPointB,
          onClearRepeat: _service.clearRepeatPoints,
          showStats: _state.showStatsOverlay,
          onToggleStats: _service.toggleStatsOverlay,
          bookmarks: _libraryProvider.getBookmarks(_currentVideo.path),
          onAddBookmark: () => _libraryProvider.addBookmark(
              _currentVideo.path, _state.position),
          onJumpToBookmark: (d) {
            _player.seek(d);
            _state.currentMenu = ActiveMenu.none;
            _state.notifyListeners();
          },
          onRemoveBookmark: (d) =>
              _libraryProvider.removeBookmark(_currentVideo.path, d),
        );
      case ActiveMenu.none:
        return const SizedBox.shrink();
    }
  }

  Widget _buildSidePanel() {
    final t = AppLocalizations.of(context)!;
    const double panelWidth = 356.0;
    if (_state.currentMenu != ActiveMenu.none) _lastMenu = _state.currentMenu;
    final frameMenu = _lastMenu;
    final openMenu = _state.currentMenu;
    final contentMenu =
        openMenu == ActiveMenu.none ? frameMenu : openMenu;

    return AnimatedPositioned(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      top: 0,
      bottom: 0,
      right: openMenu != ActiveMenu.none ? 0 : -panelWidth,
      width: panelWidth,
      child: RepaintBoundary(
        child: SafeArea(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: PanelFrame(
              open: openMenu != ActiveMenu.none,
              icon: frameMenu == ActiveMenu.subtitles
                  ? Symbols.subtitles_rounded
                  : frameMenu == ActiveMenu.audio
                      ? Symbols.audiotrack_rounded
                      : Symbols.tune_rounded,
              title: frameMenu == ActiveMenu.subtitles
                  ? t.subtitleSettings
                  : frameMenu == ActiveMenu.audio
                      ? t.audioSettings
                      : t.more,
              onClose: () {
                _state.currentMenu = ActiveMenu.none;
                _state.notifyListeners();
                _service.scheduleHide();
              },
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: child,
                ),
                child: KeyedSubtree(
                  key: ValueKey(contentMenu),
                  child: _panelContentFor(contentMenu, t),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlaylistEditor() {
    final t = AppLocalizations.of(context)!;
    context.watch<LibraryProvider>();
    final containingPlaylist = _libraryProvider
        .playlistsContaining(_currentVideo.path)
        .firstOrNull;

    final videos = _state.playlistVideos
        .where((v) => !_hiddenFromSession.contains(v.path))
        .toList();

    void remove(String path) {
      if (containingPlaylist != null) {
        _libraryProvider.removeFromPlaylist(containingPlaylist.id, path);
      }
      _hiddenFromSession.add(path);
      setState(() {});
    }

    return Container(
      color: Colors.black.withValues(alpha: 0.65),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              title: Text(t.playingQueue, style: const TextStyle(fontSize: 16)),
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _showPlaylistEditor = false),
              ),
            ),
            Expanded(
              child: ReorderableListView.builder(
                itemCount: videos.length,
                onReorder: (oldIndex, newIndex) {
                  var target = newIndex;
                  if (target > oldIndex) target -= 1;
                  final item =
                      _state.playlistVideos.removeAt(oldIndex);
                  _state.playlistVideos.insert(target, item);
                  if (containingPlaylist != null) {
                    _libraryProvider.setPlaylistOrder(
                        containingPlaylist.id,
                        _state.playlistVideos.map((v) => v.path).toList());
                  }
                  final curIdx = _state.playlistVideos
                      .indexWhere((v) => v.path == _currentVideo.path);
                  if (curIdx >= 0) _state.currentPlaylistIndex = curIdx;
                  _state.notifyListeners();
                  setState(() {});
                },
                itemBuilder: (context, index) {
                  final video = videos[index];
                  final isPlaying = video.path == _currentVideo.path;

                  return ListTile(
                    key: Key(video.path),
                    onTap: isPlaying
                        ? null
                        : () {
                            _service.playVideoInQueue(video);
                            setState(() => _showPlaylistEditor = false);
                          },
                    leading: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.drag_handle, color: Colors.white54),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 80,
                          height: 50,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                VideoThumbnailLoader(
                                    video: video, width: 80, height: 50),
                                if (isPlaying)
                                  Container(
                                    color:
                                        Colors.black.withValues(alpha: 0.55),
                                    width: double.infinity,
                                    height: double.infinity,
                                    child: const Center(
                                      child: PlayingIndicator(),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    title: Text(
                      video.name,
                      style: TextStyle(
                        color: isPlaying
                            ? Theme.of(context).colorScheme.primary
                            : Colors.white,
                        fontSize: 13,
                        fontWeight: isPlaying
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(video.formattedDuration,
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 11)),
                    trailing: IconButton(
                      icon: const Icon(Icons.close,
                          color: Colors.white54, size: 20),
                      onPressed: () => remove(video.path),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      splashRadius: 20,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final s = context.watch<SettingsProvider>();
    final subtitleSettings = s.subtitleSettings;
    final lib = context.watch<LibraryProvider>();
    final useFlutterRenderer = _shouldUseFlutterRenderer();
    _playerProvider.setAutoPipEnabled(s.autoPipOnBackground);
    _playerProvider.updateUseNativeSubtitleRendering(!useFlutterRenderer);

    if (PipService.isInPipMode.value) {
      return Scaffold(
          backgroundColor: Colors.black,
          body: Video(controller: _controller));
    }

    final controlsVisible = _state.showControls &&
        !_state.isLocked &&
        _state.currentMenu == ActiveMenu.none;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          final provider = context.read<PlayerProvider>();

          if (_state.currentMenu != ActiveMenu.none ||
              _state.showQuickActions) {
            _state.resetMenu();
            return;
          }

          if (_state.isLocked) {
            _state.isLocked = false;
            _state.notifyListeners();
            return;
          }

          provider.closePlayer();
        }
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _onKeyEvent,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Directionality(
            textDirection: TextDirection.ltr,
            child: !_state.initialized
                ? Center(child: CircularProgressIndicator(color: cs.primary))
                : Stack(children: [
                    PlayerGestureLayer(
                      player: _player,
                      isLocked: _state.isLocked,
                      volumeLevel: _state.volumeLevel,
                      brightnessNotifier: _brightnessNotifier,
                      seekMsNotifier: _seekMsNotifier,
                      positionListenable: _state.positionNotifier,
                      durationListenable: _state.durationNotifier,
                      isPlaying: _state.isPlaying,
                      isSpeedBoosted: _state.isSpeedBoosted,
                      isLongPressRewinding: _state.isLongPressRewinding,
                      fitMode: _state.fitMode,
                      zoomScale: _state.zoomScale,
                      panOffset: _state.panOffset,
                      onToggleControls: _toggleControls,
                      subtitleBoundsKey: _subtitleBoundsKey,
                      onSubtitleStep: _stepSubtitle,
                      onSubtitleSync: _nudgeSubtitleSync,
                      onVolumeChanged: _service.onVolumeChanged,
                      onPlayPause: () =>
                          _state.isPlaying ? _player.pause() : _player.play(),
                      onLongPressSpeedStart:
                          _service.startLongPressSpeedBoost,
                      onLongPressSpeedEnd: _service.endLongPressSpeedBoost,
                      onLongPressRewindStart: _service.startLongPressRewind,
                      onLongPressRewindEnd: _service.endLongPressRewind,
                      onZoomPanChanged: (scale, offset) =>
                          _service.updateZoomPan(
                              scale: scale, offset: offset),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Transform(
                            alignment: Alignment.center,
                            transform: Matrix4.identity()
                              ..translate(
                                  _state.panOffset.dx, _state.panOffset.dy)
                              ..scale(_state.zoomScale),
                            child: Video(
                              key: ValueKey(
                                  'video_${subtitleSettings.bottomMargin}_${subtitleSettings.horizontalMargin}'),
                              controller: _controller,
                              fit: getBoxFit(_state.fitMode),
                              controls: NoVideoControls,
                              subtitleViewConfiguration:
                                  SubtitleViewConfiguration(
                                visible: !useFlutterRenderer,
                              ),
                            ),
                          ),
                          if (_state.audioOnly)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: PlayerAudioOnlyView(
                                    title: _currentVideo.name),
                              ),
                            ),
                        ],
                      ),
                    ),
                    ValueListenableBuilder<String?>(
                      valueListenable: _playerProvider.rawSubtitleText,
                      builder: (context, rawText, _) {
                        final text = SubtitleParser.clean(
                          rawText,
                          ignoreAssEffects:
                              subtitleSettings.ignoreAssEffects,
                        );
                        if (!useFlutterRenderer || text.trim().isEmpty) {
                          return const SizedBox.shrink();
                        }
                        final videoSize = (_player.state.width != null &&
                                _player.state.height != null &&
                                _player.state.width! > 0 &&
                                _player.state.height! > 0)
                            ? Size(_player.state.width!.toDouble(),
                                _player.state.height!.toDouble())
                            : MediaQuery.of(context).size;
                        final videoRect = VideoLayoutCalculator.calculate(
                          videoSize: videoSize,
                          screenSize: MediaQuery.of(context).size,
                          fitMode: _state.fitMode,
                        );
                        return SubtitleRenderer(
                          boundsKey: _subtitleBoundsKey,
                          currentEntry: SubtitleEntry(
                            start: Duration.zero,
                            end: const Duration(hours: 1),
                            text: text,
                          ),
                          settings: subtitleSettings,
                          videoRect: videoRect,
                          videoSize: videoSize,
                          screenSize: MediaQuery.of(context).size,
                          safeArea: MediaQuery.of(context).padding,
                        );
                      },
                    ),
                    IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _state.showScreenshotFlash ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 150),
                        child: Container(color: Colors.white),
                      ),
                    ),
                    if (_state.showStatsOverlay)
                      Positioned(
                        top: MediaQuery.of(context).padding.top + 60,
                        left: 12,
                        child: IgnorePointer(
                          child: _StatsForNerdsPanel(
                              state: _state, player: _player),
                        ),
                      ),
                    if (_state.isLocked)
                      Positioned(
                        bottom: 40,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                _state.showLockHint = true;
                              });
                              Future.delayed(const Duration(seconds: 2), () {
                                if (mounted) {
                                  setState(() {
                                    _state.showLockHint = false;
                                  });
                                }
                              });
                            },
                            onHorizontalDragUpdate: (details) {
                              _state.lockIconOffset =
                                  (_state.lockIconOffset + details.delta.dx)
                                      .clamp(
                                          0.0, _lockTrackWidth - _lockBtnSize);
                              _state.notifyListeners();
                            },
                            onHorizontalDragEnd: (_) {
                              if (_state.lockIconOffset >=
                                  _lockTrackWidth - _lockBtnSize - 8) {
                                _toggleLock();
                              }
                              _state.lockIconOffset = 0.0;
                              _state.showLockHint = false;
                              _state.notifyListeners();
                            },
                            child: AnimatedOpacity(
                              opacity: _state.showLockHint ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 300),
                              child: Builder(builder: (context) {
                                final cs = Theme.of(context).colorScheme;
                                final progress = (_state.lockIconOffset /
                                        (_lockTrackWidth - _lockBtnSize))
                                    .clamp(0.0, 1.0);
                                return Container(
                                  width: _lockTrackWidth,
                                  height: _lockBtnSize + 8,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(
                                        (_lockBtnSize + 8) / 2),
                                    border: Border.all(
                                        color: cs.primary
                                            .withValues(alpha: 0.4),
                                        width: 1.5),
                                  ),
                                  child: Stack(
                                    alignment: Alignment.centerLeft,
                                    children: [
                                      if (progress > 0)
                                        Positioned(
                                          left: 0,
                                          top: 0,
                                          bottom: 0,
                                          width: _state.lockIconOffset +
                                              _lockBtnSize,
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: cs.primary
                                                  .withValues(alpha: 0.15),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                      _lockBtnSize / 2),
                                            ),
                                          ),
                                        ),
                                      Center(
                                        child: Text(
                                          progress > 0.6
                                              ? t.releaseToOpen
                                              : t.slideToUnlock,
                                          style: TextStyle(
                                              color: Colors.white
                                                  .withValues(alpha: 0.8),
                                              fontSize: 13),
                                        ),
                                      ),
                                      AnimatedPositioned(
                                        duration: Duration.zero,
                                        left: _state.lockIconOffset,
                                        top: 0,
                                        bottom: 0,
                                        child: Container(
                                          width: _lockBtnSize,
                                          decoration: BoxDecoration(
                                            color: cs.primary,
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: cs.primary
                                                    .withValues(alpha: 0.5),
                                                blurRadius: 8,
                                              ),
                                            ],
                                          ),
                                          child: Icon(
                                            _state.lockIconOffset >=
                                                    _lockTrackWidth -
                                                        _lockBtnSize -
                                                        8
                                                ? Symbols.lock_open_rounded
                                                : Symbols.lock_rounded,
                                            color: cs.onPrimary,
                                            size: 20,
                                            fill: 1.0,
                                            weight: 680,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
                      ),
                    if (_state.fitOverlayText != null)
                      Positioned(
                        top: 100,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _state.fitOverlayText!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (controlsVisible) ...[
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: RepaintBoundary(
                          child: PlayerTopBar(
                            showClock: s.showClock,
                            showBattery: s.showBattery,
                            videoName: _currentVideo.name,
                            onBack: () {
                              final provider = context.read<PlayerProvider>();
                              provider.closePlayer();
                            },
                            onQueue: openPlaylistEditor,
                            isAudioActive:
                                _state.currentMenu == ActiveMenu.audio,
                            isSubtitleActive:
                                _state.currentMenu == ActiveMenu.subtitles,
                            isSettingsActive:
                                _state.currentMenu == ActiveMenu.settings,
                            onAudio: () {
                              _state.currentMenu =
                                  _state.currentMenu == ActiveMenu.audio
                                      ? ActiveMenu.none
                                      : ActiveMenu.audio;
                              _state.showQuickActions = false;
                              _state.notifyListeners();
                            },
                            onSubtitle: () {
                              _state.currentMenu =
                                  _state.currentMenu == ActiveMenu.subtitles
                                      ? ActiveMenu.none
                                      : ActiveMenu.subtitles;
                              _state.showQuickActions = false;
                              _state.notifyListeners();
                            },
                            onSettings: () {
                              _state.currentMenu =
                                  _state.currentMenu == ActiveMenu.settings
                                      ? ActiveMenu.none
                                      : ActiveMenu.settings;
                              _state.showQuickActions = false;
                              _state.notifyListeners();
                            },
                            onQuickActions: () {
                              _state.showQuickActions =
                                  !_state.showQuickActions;
                              _state.notifyListeners();
                            },
                            isQuickActionsActive: _state.showQuickActions,
                            quickActionWidgets: _state.showQuickActions
                                ? [
                                    _qaBtn(
                                      Symbols.camera_rounded,
                                      Colors.white70,
                                      _service.captureScreenshot,
                                    ),
                                    _qaBtn(
                                      Symbols.auto_awesome_rounded,
                                      _state.smartEnhance
                                          ? Colors.amber
                                          : Colors.white70,
                                      _service.toggleSmartEnhance,
                                      active: _state.smartEnhance,
                                    ),
                                    _qaBtn(
                                      _state.hdrEnabled
                                          ? Symbols.hdr_on_rounded
                                          : Symbols.hdr_off_rounded,
                                      _state.hdrEnabled
                                          ? Colors.amber
                                          : Colors.white70,
                                      _service.toggleHDREnhancement,
                                      active: _state.hdrEnabled,
                                    ),
                                    _qaBtn(
                                      _state.hwEnabled
                                          ? Symbols.memory_rounded
                                          : Symbols.sd_card_rounded,
                                      _state.hwEnabled
                                          ? Colors.amber
                                          : Colors.white70,
                                      _service.toggleHardwareDecoding,
                                      active: _state.hwEnabled,
                                    ),
                                    _qaBtn(
                                      lib.isFavorite(_currentVideo.path)
                                          ? Symbols.favorite_rounded
                                          : Symbols.favorite_border,
                                      lib.isFavorite(_currentVideo.path)
                                          ? Colors.amber
                                          : Colors.white70,
                                      _service.toggleFavorite,
                                      active:
                                          lib.isFavorite(_currentVideo.path),
                                    ),
                                    _qaBtn(
                                      Symbols.playlist_add_rounded,
                                      Colors.white70,
                                      _service.addToPlaylist,
                                    ),
                                    _qaBtn(
                                      Symbols.share_rounded,
                                      Colors.white70,
                                      _service.shareVideo,
                                    ),
                                    _qaBtn(
                                      Symbols.speed_rounded,
                                      (_state.speed - 1.0).abs() > 0.001
                                          ? Colors.amber
                                          : Colors.white70,
                                      () {
                                        _showSpeedPicker();
                                        _state.showQuickActions = false;
                                        _state.notifyListeners();
                                      },
                                      active:
                                          (_state.speed - 1.0).abs() > 0.001,
                                    ),
                                    _qaBtn(
                                      Symbols.timer_rounded,
                                      _sleepMinutes != null
                                          ? Colors.amber
                                          : Colors.white70,
                                      _showTimerPicker,
                                      active: _sleepMinutes != null,
                                    ),
                                    _qaBtn(
                                      Symbols.dark_mode_rounded,
                                      _state.isNightMode
                                          ? Colors.amber
                                          : Colors.white70,
                                      () {
                                        setState(() {
                                          _state.isNightMode =
                                              !_state.isNightMode;
                                          if (_state.isNightMode) {
                                            _state.preNightBrightness =
                                                _brightnessNotifier.value;
                                            _brightnessNotifier.value = 0.05;
                                          } else {
                                            _brightnessNotifier.value =
                                                _state.preNightBrightness;
                                          }
                                        });
                                        ScreenBrightness.instance
                                            .setApplicationScreenBrightness(
                                                _brightnessNotifier.value);
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(SnackBar(
                                          content: Text(_state.isNightMode
                                              ? t.nightModeOn
                                              : t.nightModeOff),
                                        ));
                                      },
                                      active: _state.isNightMode,
                                    ),
                                    _qaBtn(
                                      _state.volumeLevel == 0
                                          ? Symbols.volume_off_rounded
                                          : Symbols.volume_up_rounded,
                                      _state.volumeLevel == 0
                                          ? Colors.amber
                                          : Colors.white70,
                                      _service.toggleMute,
                                      active: _state.volumeLevel == 0,
                                    ),
                                    _qaBtn(
                                      _state.playlistMode ==
                                              PlaylistMode.single
                                          ? Symbols.repeat_one_rounded
                                          : Symbols.repeat_rounded,
                                      _state.playlistMode !=
                                              PlaylistMode.none
                                          ? Colors.amber
                                          : Colors.white70,
                                      _service.toggleRepeat,
                                      active: _state.playlistMode !=
                                          PlaylistMode.none,
                                    ),
                                    _qaBtn(
                                      Symbols.shuffle_rounded,
                                      _state.isShuffle
                                          ? Colors.amber
                                          : Colors.white70,
                                      _service.toggleShuffle,
                                      active: _state.isShuffle,
                                    ),
                                    _qaBtn(
                                      Symbols.palette_rounded,
                                      Colors.white70,
                                      _showColorAdjustment,
                                    ),
                                  ]
                                : [],
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: RepaintBoundary(
                          child: PlayerBottomBar(
                            positionListenable: _state.positionNotifier,
                            durationListenable: _state.durationNotifier,
                            onSeek: (v) => _player.seek(Duration(
                                milliseconds: (v *
                                        _state.duration.inMilliseconds)
                                    .toInt())),
                            isPlaying: _state.isPlaying,
                            isLocked: _state.isLocked,
                            isMuted: _state.volumeLevel == 0,
                            speed: _state.speed,
                            onPlayPause: () => _state.isPlaying
                                ? _player.pause()
                                : _player.play(),
                            onSkipBack: () {
                              final t = _state.position -
                                  Duration(seconds: s.doubleTapSeekSeconds);
                              _player.seek(t.isNegative ? Duration.zero : t);
                            },
                            onSkipForward: () {
                              final t = _state.position +
                                  Duration(seconds: s.doubleTapSeekSeconds);
                              _player.seek(
                                  t > _state.duration ? _state.duration : t);
                            },
                            onToggleLock: _toggleLock,
                            onToggleMute: _service.toggleMute,
                            onShowSpeed: _showSpeedPicker,
                            onRotate: _toggleOrientation,
                            onPip: () {
                              final provider = context.read<PlayerProvider>();
                              provider.minimizeAndStartPipIfNeeded();
                            },
                            onFit: _toggleFit,
                            fitMode: _state.fitMode,
                            chapters: _state.chapters,
                            onPrevious: _service.playPrevious,
                            onNext: _service.playNext,
                            showRemainingTime: s.showRemainingTime,
                            showElapsedTime: s.showElapsedTime,
                            showVideoTitle: s.showVideoTitle,
                            showSeekPreview: s.showSeekPreview,
                          ),
                        ),
                      ),
                    ],
                    if (_state.showResumeDialog) _buildResumeDialog(),
                    _buildSidePanel(),
                    if (_showPlaylistEditor)
                      Positioned(
                        top: 0,
                        bottom: 0,
                        right: 0,
                        width: MediaQuery.of(context).size.width * 0.5,
                        child: _buildPlaylistEditor(),
                      ),
                  ]),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _service.savePositionOnExit();
    if (_state.smartEnhance && _playerProvider.player != null) {
      SmartEnhanceService.disable(
        _player,
        userContrast: _state.contrast,
        userSaturation: _state.saturation,
        userBrightness: _state.brightness,
        userGamma: _state.gamma,
        userHue: _state.hue,
      );
    }
    _syncDebounce?.cancel();
    _state.removeListener(_onStateChanged);
    _sensorSubscription?.cancel();
    _volumeKeySub?.cancel();
    PipService.setInterceptVolumeKeys(false);
    final dimmedFrom = _brightnessBeforePause;
    if (dimmedFrom != null) {
      ScreenBrightness.instance
          .setApplicationScreenBrightness(dimmedFrom)
          .catchError((_) {});
    }
    WidgetsBinding.instance.removeObserver(this);
    PipService.isInPipMode.removeListener(_onPipModeChanged);
    _brightnessNotifier.dispose();
    _seekMsNotifier.dispose();
    _hideTimer?.cancel();
    _saveTimer?.cancel();
    _fitOverlayTimer?.cancel();
    _sleepTimer?.cancel();
    _playerProvider.setSkipHandlers();
    _service.dispose();
    WakelockPlus.disable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

    final provider = _playerProvider;
    if (!provider.isMini && provider.player != null) {
      provider.closeMiniPlayer();
    }
    super.dispose();
  }
}

class _ExpressiveQuickActionBtn extends StatefulWidget {
  final IconData icon;
  final IconData? activeIcon;
  final Color color;
  final bool active;
  final VoidCallback onTap;

  const _ExpressiveQuickActionBtn({
    required this.icon,
    this.activeIcon,
    required this.color,
    required this.active,
    required this.onTap,
  });

  @override
  State<_ExpressiveQuickActionBtn> createState() =>
      _ExpressiveQuickActionBtnState();
}

class _ExpressiveQuickActionBtnState extends State<_ExpressiveQuickActionBtn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      reverseDuration: const Duration(milliseconds: 260),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.85).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeOutBack,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant _ExpressiveQuickActionBtn oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active && widget.active) {
      _ctrl.forward().then((_) {
        if (mounted) _ctrl.reverse();
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = (widget.active && widget.activeIcon != null)
        ? widget.activeIcon!
        : widget.icon;
    return ScaleTransition(
      scale: _scale,
      child: GestureDetector(
        onTapDown: (_) => _ctrl.forward(),
        onTapUp: (_) => _ctrl.reverse(),
        onTapCancel: () => _ctrl.reverse(),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6.0),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            switchInCurve: Curves.easeOutBack,
            transitionBuilder: (child, anim) =>
                ScaleTransition(scale: anim, child: child),
            child: Icon(
              shown,
              key: ValueKey<String>('${shown.codePoint}_${widget.active}'),
              size: 22,
              color: widget.color,
              fill: widget.active ? 1.0 : 0.4,
              weight: widget.active ? 680 : 550,
              grade: widget.active ? 150 : 0,
              opticalSize: 22,
              shadows: const [Shadow(color: Colors.black87, blurRadius: 6)],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatsForNerdsPanel extends StatelessWidget {
  final PlayerUIState state;
  final Player player;
  const _StatsForNerdsPanel({required this.state, required this.player});

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  String _resolutionText(int? width, int? height) {
    if (width == null || height == null) return '---';
    if (height >= 2160) return '4K UHD';
    if (height >= 1080) return 'Full HD';
    if (height >= 720) return 'HD';
    return 'SD';
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final pState = player.state;
    final width = pState.width;
    final height = pState.height;
    final videoInfo = state.videoInfo;
    final codec = videoInfo?.codec ?? '---';
    final fps = videoInfo?.fps ?? 0.0;
    final isHDR = state.hdrEnabled;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        padding: const EdgeInsets.all(10),
        constraints: const BoxConstraints(maxWidth: 260),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
        ),
        child: ValueListenableBuilder<Duration>(
          valueListenable: state.positionNotifier,
          builder: (context, position, _) {
            final rows = <String>[
              t.statsResolution('${width ?? "---"}', '${height ?? "---"}',
                  _resolutionText(width, height)),
              t.statsCodec(codec.toUpperCase()),
              if (fps > 0) t.statsFps(fps.toStringAsFixed(2)),
              t.statsHdr(isHDR ? t.yes : t.no),
              t.statsHw(state.hwEnabled ? t.enabled : t.disabled),
              t.statsPosition(_fmt(position), _fmt(state.duration)),
              t.statsSpeed(state.speed.toStringAsFixed(2)),
              if (state.audioDelay != 0)
                t.statsAudioDelay(state.audioDelay.toStringAsFixed(2)),
              if (state.subtitleSync != 0)
                t.statsSubSync(state.subtitleSync.toStringAsFixed(2)),
            ];

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: rows
                  .map((r) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 1.5),
                        child: Text(
                          r,
                          style: const TextStyle(
                              color: Colors.greenAccent,
                              fontSize: 11.5,
                              fontFamily: 'monospace'),
                        ),
                      ))
                  .toList(),
            );
          },
        ),
      ),
    );
  }
}