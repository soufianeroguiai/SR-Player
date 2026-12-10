import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import '../../models/video_item.dart';
import '../../services/video_info_service.dart';
import 'player_fit_mode.dart';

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