import 'dart:async';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import '../models/video_item.dart';
import '../services/pip_service.dart';
import '../services/background_playback_service.dart';
import 'music_provider.dart';

class PlayerProvider extends ChangeNotifier {
  Player? _player;
  VideoController? _controller;
  bool _isMini = false;
  bool _isHidden = true;
  VideoItem? _currentVideo;
  bool _isPlaying = false;
  _AppLifecycleListener? _lifecycleListener;
  StreamSubscription<bool>? _playingSubscription;
  StreamSubscription<List<String>>? _subtitleSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration>? _durationSubscription;

  Future<void>? _closingFuture;

  Future<void> Function()? _onSkipNext;
  Future<void> Function()? _onSkipPrevious;
  bool Function()? _canSkip;
  Timer? _videoSessionDebounce;
  DateTime _syncAt = DateTime.now();
  int _syncPosMs = 0;
  bool _syncPlaying = false;
  double _syncRate = 1.0;

  AudioSession? _audioSession;
  bool _audioSessionInit = false;
  bool _resumeAfterInterruption = false;
  double? _preDuckVolume;
  final List<StreamSubscription> _audioSubs = [];

  final ValueNotifier<String?> rawSubtitleText = ValueNotifier<String?>(null);
  final ValueNotifier<bool> useNativeSubtitleRendering =
      ValueNotifier<bool>(false);

  PlayerProvider() {
    PipService.isInPipMode.addListener(_onSystemPipModeChanged);
    PipService.onVideoMediaAction = _onVideoMediaAction;
  }

  void _onSystemPipModeChanged() {
    if (PipService.isInPipMode.value) {
      if (!_isMini) {
        _isMini = true;
        notifyListeners();
      }
    } else {
      if (_isMini) {
        _isMini = false;
        notifyListeners();
      }
    }
  }

  Player? get player => _player;
  VideoController? get controller => _controller;
  bool get isMini => _isMini;
  bool get isHidden => _isHidden;
  VideoItem? get currentVideo => _currentVideo;
  bool get isPlaying => _isPlaying;

  bool _autoPipEnabled = false;

  void setAutoPipEnabled(bool v) {
    if (_autoPipEnabled == v) return;
    _autoPipEnabled = v;
    _syncPipEligibility();
  }

  void _syncPipEligibility() {
    PipService.setEligible(_isPlaying && (_autoPipEnabled || _isMini));
  }

  Future<void> _waitForClose() async {
    final f = _closingFuture;
    if (f == null) return;
    try {
      await f;
    } catch (_) {}
    if (identical(_closingFuture, f)) _closingFuture = null;
  }

  void initPlayer() {
    if (_player == null) {
      _player = Player();
      _controller = VideoController(_player!);
      _playingSubscription = _player!.stream.playing.listen((playing) {
        _isPlaying = playing;
        _syncPipEligibility();
        if (playing) _activateAudioFocus();
        _pushVideoSession();
        notifyListeners();
      });
      _positionSubscription = _player!.stream.position.listen(_onPositionTick);
      _durationSubscription = _player!.stream.duration.listen((d) {
        if (d > Duration.zero) _pushVideoSession();
      });
      _subtitleSubscription = _player!.stream.subtitle.listen((lines) {
        rawSubtitleText.value = lines.isNotEmpty ? lines.join('\n') : null;
      });
    }
    notifyListeners();
  }

  void _stopServiceUnlessMusic() {
    if (MusicProvider.instance?.isPlaying ?? false) return;
    BackgroundPlaybackService.stop();
  }

  void setSkipHandlers({
    Future<void> Function()? next,
    Future<void> Function()? previous,
    bool Function()? canSkip,
  }) {
    _onSkipNext = next;
    _onSkipPrevious = previous;
    _canSkip = canSkip;
    _pushVideoSession();
  }

  void _pushVideoSession() {
    _videoSessionDebounce?.cancel();
    _videoSessionDebounce =
        Timer(const Duration(milliseconds: 150), _pushVideoSessionNow);
  }

  void _pushVideoSessionNow() {
    final video = _currentVideo;
    final p = _player;
    if (video == null || p == null) return;
    if (!_isPlaying && BackgroundPlaybackService.mode != 'video') return;
    final pos = p.state.position.inMilliseconds;
    final rate = p.state.rate;
    _syncAt = DateTime.now();
    _syncPosMs = pos;
    _syncPlaying = _isPlaying;
    _syncRate = rate;
    final canSkip = _canSkip?.call() ?? false;
    BackgroundPlaybackService.updateMedia(
      title: video.name,
      playing: _isPlaying,
      positionMs: pos,
      durationMs: p.state.duration.inMilliseconds,
      speed: rate,
      hasNext: canSkip && _onSkipNext != null,
      hasPrev: canSkip && _onSkipPrevious != null,
    );
  }

  void _onPositionTick(Duration pos) {
    if (BackgroundPlaybackService.mode != 'video') return;
    final elapsed = DateTime.now().difference(_syncAt).inMilliseconds;
    final expected =
        _syncPosMs + (_syncPlaying ? (elapsed * _syncRate).round() : 0);
    if ((pos.inMilliseconds - expected).abs() > 1500) _pushVideoSession();
  }

  void _onVideoMediaAction(String action, int positionMs) {
    final p = _player;
    if (p == null) return;
    switch (action) {
      case 'play':
        p.play();
        break;
      case 'pause':
        p.pause();
        break;
      case 'playPause':
        p.playOrPause();
        break;
      case 'next':
        _onSkipNext?.call();
        break;
      case 'previous':
        _onSkipPrevious?.call();
        break;
      case 'seek':
        if (positionMs >= 0) p.seek(Duration(milliseconds: positionMs));
        break;
      case 'stop':
        closePlayer();
        break;
    }
  }

  Future<void> _ensureAudioSession() async {
    if (_audioSessionInit) return;
    _audioSessionInit = true;
    try {
      final s = await AudioSession.instance;
      await s.configure(AudioSessionConfiguration.music());
      _audioSession = s;
      _audioSubs.add(s.interruptionEventStream.listen(_onInterruption));
      _audioSubs.add(s.becomingNoisyEventStream.listen((_) {
        if (_isPlaying) _player?.pause();
      }));
    } catch (e) {
      debugPrint('audio_session (video): $e');
    }
  }

  Future<void> _activateAudioFocus() async {
    await _ensureAudioSession();
    try {
      await _audioSession?.setActive(true);
    } catch (_) {}
  }

  void _onInterruption(AudioInterruptionEvent e) {
    final p = _player;
    if (p == null) return;
    if (e.begin) {
      switch (e.type) {
        case AudioInterruptionType.duck:
          _preDuckVolume ??= p.state.volume;
          p.setVolume(30);
          break;
        case AudioInterruptionType.pause:
          if (_isPlaying) {
            _resumeAfterInterruption = true;
            p.pause();
          }
          break;
        case AudioInterruptionType.unknown:
          _resumeAfterInterruption = false;
          if (_isPlaying) p.pause();
          break;
      }
    } else {
      switch (e.type) {
        case AudioInterruptionType.duck:
          final v = _preDuckVolume;
          if (v != null) {
            _preDuckVolume = null;
            p.setVolume(v);
          }
          break;
        case AudioInterruptionType.pause:
          if (_resumeAfterInterruption) {
            _resumeAfterInterruption = false;
            p.play();
          }
          break;
        case AudioInterruptionType.unknown:
          _resumeAfterInterruption = false;
          break;
      }
    }
  }

  void _releaseAudioFocus() {
    if (MusicProvider.instance?.isPlaying ?? false) return;
    try {
      _audioSession?.setActive(false);
    } catch (_) {}
  }

  Future<void> openVideo(VideoItem video) async {
    MusicProvider.instance?.pause();
    await _waitForClose();
    _currentVideo = video;
    _isMini = false;
    _isHidden = false;
    initPlayer();
    _pushVideoSession();
    notifyListeners();
  }

  void setCurrentVideo(VideoItem video) {
    _currentVideo = video;
    _pushVideoSession();
    notifyListeners();
  }

  void updatePlayingState(bool playing) {
    _isPlaying = playing;
    notifyListeners();
  }

  void updateUseNativeSubtitleRendering(bool value) {
    if (useNativeSubtitleRendering.value != value) {
      useNativeSubtitleRendering.value = value;
    }
  }

  void minimize() {
    _isMini = true;
    _syncPipEligibility();
    notifyListeners();
  }

  void maximize() {
    _isMini = false;
    _syncPipEligibility();
    notifyListeners();
  }

  void restore() {
    _isMini = false;
    _syncPipEligibility();
    notifyListeners();
  }

  void minimizeAndStartPipIfNeeded() {
    minimize();

    _lifecycleListener?.dispose();
    _lifecycleListener = _AppLifecycleListener(
      onPause: () {
        if (!PipService.isInPipMode.value && _player?.state.playing == true) {
          PipService.enter();
        }
      },
      onDetach: () {
        if (!PipService.isInPipMode.value && _player?.state.playing == true) {
          PipService.enter();
        }
      },
    );
  }

  void closePlayer() {
    final playerToDispose = _player;
    _player = null;
    _controller = null;

    _isHidden = true;
    _isMini = false;
    _isPlaying = false;

    _playingSubscription?.cancel();
    _playingSubscription = null;
    _subtitleSubscription?.cancel();
    _subtitleSubscription = null;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _durationSubscription?.cancel();
    _durationSubscription = null;
    _videoSessionDebounce?.cancel();
    rawSubtitleText.value = null;
    PipService.setEligible(false);
    _stopServiceUnlessMusic();
    _releaseAudioFocus();

    if (playerToDispose != null) {
      _closingFuture = playerToDispose
          .stop()
          .catchError((_) {})
          .whenComplete(() async {
        try {
          await playerToDispose.dispose();
        } catch (_) {}
      });
    }

    _lifecycleListener?.dispose();
    _lifecycleListener = null;

    _currentVideo = null;
    notifyListeners();
  }

  void closeMiniPlayer() {
    closePlayer();
  }

  @override
  void dispose() {
    final playerToDispose = _player;
    _player = null;
    _controller = null;
    _playingSubscription?.cancel();
    _subtitleSubscription?.cancel();
    _positionSubscription?.cancel();
    _durationSubscription?.cancel();
    _videoSessionDebounce?.cancel();
    for (final s in _audioSubs) {
      s.cancel();
    }
    if (PipService.onVideoMediaAction == _onVideoMediaAction) {
      PipService.onVideoMediaAction = null;
    }
    _stopServiceUnlessMusic();
    rawSubtitleText.dispose();
    useNativeSubtitleRendering.dispose();
    PipService.isInPipMode.removeListener(_onSystemPipModeChanged);
    playerToDispose?.dispose().catchError((_) {});
    _lifecycleListener?.dispose();
    super.dispose();
  }
}

class _AppLifecycleListener with WidgetsBindingObserver {
  final VoidCallback onPause;
  final VoidCallback onDetach;

  _AppLifecycleListener({required this.onPause, required this.onDetach}) {
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) onPause();
    if (state == AppLifecycleState.detached) onDetach();
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
  }
}