import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart' hide Playlist;
import 'package:media_kit/src/player/native/player/real.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../l10n/app_localizations.dart';
import '../main.dart' show logGlobalError;
import '../models/models.dart';
import '../models/playlist.dart';
import '../providers/library_provider.dart';
import '../providers/settings_provider.dart';
import '../screens/player/player_controls.dart';
import 'media_services.dart';
import 'subtitles.dart';

// ───────── player services ─────────

// ───────── player control service ─────────

class PlayerControlService {
  final Player player;
  final PlayerUIState state;
  VideoItem video;
  final LibraryProvider libraryProvider;
  final SettingsProvider settingsProvider;
  final BuildContext context;
  SharedPreferences? _prefs;
  Timer? _saveTimer;
  int _afRate = 0;
  StreamSubscription? _audioParamsSub;
  DateTime? _lastPositionSave;
  Timer? _hideTimer;
  double? _preLongPressSpeed;
  Timer? _sleepTimer;
  Timer? _rewindTimer;
  List<VideoItem>? _preShuffleQueue;

  static List<VideoItem>? pendingQueue;
  List<VideoItem>? _customQueue;
  final List<StreamSubscription> _playerSubscriptions = [];

  void Function(VideoItem newVideo)? onVideoChanged;

  PlayerControlService({
    required this.player,
    required this.state,
    required this.video,
    required this.libraryProvider,
    required this.settingsProvider,
    required this.context,
    this.onVideoChanged,
  });

  /// hash ثابت (djb2) — نتجنب String.hashCode لأنه غير مضمون الاستقرار
  /// عبر إصدارات Dart؛ فقدان مفاتيح حجم الصوت لكل فيديو بعد التحديث.
  String _stableHash(String s) {
    var h = 5381;
    for (final c in s.codeUnits) {
      h = ((h << 5) + h + c) & 0x7FFFFFFF;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }

  String _volumeKeyFor(VideoItem v) =>
      'player_volume_${_stableHash(v.path)}';

  void disposeTimers() {
    _saveTimer?.cancel();
    _hideTimer?.cancel();
    _sleepTimer?.cancel();
    _rewindTimer?.cancel();
    _audioParamsSub?.cancel();
  }

  Future<void> applyPlayerSettings() async {
    final s = settingsProvider;
    final native = player.platform as NativePlayer;

    await applyAudioSettings();

    switch (s.loopMode) {
      case 'video':
        player.setPlaylistMode(PlaylistMode.single);
        break;
      case 'playlist':
        player.setPlaylistMode(PlaylistMode.none);
        break;
      default:
        player.setPlaylistMode(PlaylistMode.none);
    }

    if (s.pitchCorrection) {
      await native.setProperty('audio-pitch-correction', 'yes');
    } else {
      await native.setProperty('audio-pitch-correction', 'no');
    }

    if (s.preventScreenLock && s.keepScreenOn && !state.audioOnly) {
      WakelockPlus.enable();
    } else {
      WakelockPlus.disable();
    }

    if (s.lowLatencyPlayback) {
      await native.setProperty('video-latency-hacks', 'yes');
      await native.setProperty('cache-pause', 'no');
      await native.setProperty('audio-buffer', '0.1');
      await native.setProperty('demuxer-readahead-secs', '2');
    } else {
      await native.setProperty('video-latency-hacks', 'no');
      await native.setProperty('cache-pause', 'yes');
      await native.setProperty('audio-buffer', '0.2');
      await native.setProperty('demuxer-readahead-secs', '1');
    }

    if (s.frameDropping) {
      await native.setProperty('framedrop', 'yes');
    } else {
      await native.setProperty('framedrop', 'no');
    }

    if (s.vsync) {
      await native.setProperty('video-sync', 'audio');
    } else {
      await native.setProperty('video-sync', 'display-desync');
    }

    if (s.loggingEnabled) {
      await native.setProperty('msg-level', 'all=v');
    } else {
      await native.setProperty('msg-level', 'all=no');
    }

    _sleepTimer?.cancel();
    if (s.sleepTimerMinutes > 0) {
      _sleepTimer = Timer(Duration(minutes: s.sleepTimerMinutes), () {
        player.pause();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
                content: Text(
                    AppLocalizations.of(context)!.sleepTimerStoppedMessage)),
          );
        }
      });
    }
  }

  Future<void> _applyActualVolume() async {
    try {
      final native = player.platform as NativePlayer;
      double baseVolume = state.volumeLevel;
      if (baseVolume < 0.05) baseVolume = 0.5;
      final effective =
          (baseVolume * state.audioBoost * 100).clamp(0.0, 300.0);
      await native.setProperty('volume', effective.toStringAsFixed(1));
    } catch (e) {
      debugPrint('فشل تطبيق مستوى الصوت: $e');
    }
  }

  Future<void> _applyAudioDelay() async {
    try {
      final native = player.platform as NativePlayer;
      final delayMs = state.audioDelay;
      await native.setProperty(
          'audio-delay', (delayMs / 1000.0).toStringAsFixed(3));
    } catch (e) {
      debugPrint('فشل تطبيق تأخير الصوت: $e');
    }
  }

  Future<void> setAudioDelay(double delayMs) async {
    state.audioDelay = delayMs.clamp(-5000.0, 5000.0);
    state.notifyListeners();
    await _applyAudioDelay();
  }

  Future<void> applyAudioSettings() async {
    final s = settingsProvider;
    final native = player.platform as NativePlayer;

    await native.setProperty('volume-max', '300');
    await _applyActualVolume();
    await _applyAudioDelay();

    await native.setProperty('replaygain', s.replayGain ? 'track' : 'no');

    final List<String> filters = [];

    var surroundAdded = false;
    switch (s.audioOutputMode) {
      case 'mono':
        filters.add('pan=stereo|c0=0.5*c0+0.5*c1|c1=0.5*c0+0.5*c1');
        break;
      case 'left':
        filters.add('pan=stereo|c0=c0|c1=c0');
        break;
      case 'right':
        filters.add('pan=stereo|c0=c1|c1=c1');
        break;
      case 'downmix51':
        filters.add('aformat=channel_layouts=stereo');
        break;
      case 'stereo':
        break;
      case 'surround':
        filters.add('surround');
        surroundAdded = true;
        break;
      case 'passthrough':
      default:
        break;
    }

    if (s.audioBalance.abs() > 0.01) {
      final left = (1.0 - s.audioBalance).clamp(0.0, 1.0);
      final right = (1.0 + s.audioBalance).clamp(0.0, 1.0);
      final pan =
          'pan=stereo|c0=${left.toStringAsFixed(3)}*c0|c1=${right.toStringAsFixed(3)}*c1';
      // After the output mode, so mono/left/right cannot cancel the balance.
      // Surround keeps it first, otherwise pan would drop the extra channels.
      if (s.audioOutputMode == 'surround') {
        filters.insert(0, pan);
      } else {
        filters.add(pan);
      }
    }

    if (s.bassBoost) {
      filters.add('bass=g=6:f=100');
    }

    if (s.surroundSound && !surroundAdded) {
      filters.add('surround');
    }

    final eq = s.equalizerPreset == 'custom'
        ? s.equalizerBands
        : (EqualizerService.presets[s.equalizerPreset] ??
            EqualizerService.presets['off']!);
    final rate = player.state.audioParams.sampleRate ?? 44100;
    _afRate = rate;
    filters.addAll(EqualizerService.instance.buildChain(eq, rate));

    if (s.normalizeVolume) {
      filters.add('dynaudnorm');
    }

    if (s.skipSilence) {
      filters.add(
          'silenceremove=start_periods=1:start_duration=0.3:start_threshold=-40dB:detection=peak');
    }

    _audioParamsSub ??= player.stream.audioParams.listen((p) {
      final r = p.sampleRate ?? 0;
      if (r > 0 && r != _afRate) {
        _afRate = r;
        applyAudioSettings();
      }
    });

    final af = filters.isEmpty ? '' : 'lavfi=[${filters.join(',')}]';
    try {
      await native.setProperty('af', af);
    } catch (e) {
      debugPrint('فشل تطبيق مرشحات الصوت: $e');
    }
  }

  Future<void> _applyAudioWhenReady() async {
    for (int i = 0; i < 30; i++) {
      try {
        final r = player.state.audioParams.sampleRate ?? 0;
        if (r > 0) {
          await applyAudioSettings();
          return;
        }
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 100));
    }
    await applyAudioSettings();
  }

  void setRepeatPointA() {
    state.repeatPointA = state.position;
    if (state.repeatPointB != null &&
        state.repeatPointB! <= state.repeatPointA!) {
      state.repeatPointB = null;
    }
    state.notifyListeners();
  }

  void setRepeatPointB() {
    if (state.repeatPointA == null) return;
    if (state.position <= state.repeatPointA!) return;
    state.repeatPointB = state.position;
    state.notifyListeners();
  }

  void clearRepeatPoints() {
    state.clearRepeatPoints();
  }

  void updateZoomPan({double? scale, Offset? offset}) {
    if (scale != null) state.zoomScale = scale.clamp(1.0, 6.0);
    if (offset != null) state.panOffset = offset;
    state.notifyListeners();
  }

  void resetZoomPan() {
    state.resetZoomPan();
  }

  void toggleStatsOverlay() {
    state.showStatsOverlay = !state.showStatsOverlay;
    state.notifyListeners();
  }

  void startLongPressSpeedBoost() {
    if (!settingsProvider.longPressSpeedEnabled ||
        !settingsProvider.longPressSpeed) {
      return;
    }
    if (_preLongPressSpeed != null) return;
    _preLongPressSpeed = state.speed;
    player.setRate(
        settingsProvider.longPressSpeedValue.clamp(0.25, maxSpeed).toDouble());
    state.isSpeedBoosted = true;
    state.notifyListeners();
  }

  void endLongPressSpeedBoost() {
    if (_preLongPressSpeed == null) return;
    player.setRate(_preLongPressSpeed!);
    _preLongPressSpeed = null;
    state.isSpeedBoosted = false;
    state.notifyListeners();
  }

  void startLongPressRewind() {
    if (!settingsProvider.longPressSpeedEnabled ||
        !settingsProvider.longPressSpeed) {
      return;
    }
    if (_rewindTimer != null) return;
    state.isLongPressRewinding = true;
    state.notifyListeners();
    _rewindTimer = Timer.periodic(const Duration(milliseconds: 150), (_) {
      final target = state.position - const Duration(milliseconds: 600);
      player.seek(target.isNegative ? Duration.zero : target);
    });
  }

  void endLongPressRewind() {
    _rewindTimer?.cancel();
    _rewindTimer = null;
    state.isLongPressRewinding = false;
    state.notifyListeners();
  }

  void savePositionOnExit() {
    if (settingsProvider.rememberPosition &&
        state.position.inSeconds > 5 &&
        !state.showResumeDialog &&
        (state.duration.inSeconds - state.position.inSeconds) > 5) {
      libraryProvider.savePosition(video.path, state.position);
    }
  }

  Future<void> initSharedPrefs() async {
    _prefs = await SharedPreferences.getInstance();
    final saved = _prefs!.getDouble('player_volume_level');
    if (saved != null) {
      state.volumeLevel = saved.clamp(0.0, 2.0);
    }
    if (state.volumeLevel < 0.05) {
      state.volumeLevel = 0.5;
      await savePersistedVolume();
    }
    await _applyVolumeForVideo(video);
    state.speed =
        settingsProvider.defaultSpeed.clamp(0.25, maxSpeed).toDouble();
    state.audioBoost =
        (settingsProvider.defaultAudioBoost / 100.0).clamp(1.0, 3.0);
    state.notifyListeners();
  }

  double get maxSpeed => settingsProvider.allowSpeedUpTo4x ? 4.0 : 2.0;

  Future<void> _applyVolumeForVideo(VideoItem v) async {
    if (!settingsProvider.rememberVolumePerVideo) return;
    _prefs ??= await SharedPreferences.getInstance();
    final saved = _prefs!.getDouble(_volumeKeyFor(v));
    if (saved != null) {
      state.volumeLevel = saved.clamp(0.0, 1.0).toDouble();
    } else if (settingsProvider.resetVolumePerVideo) {
      state.volumeLevel = 1.0;
    }
  }

  Future<void> savePersistedVolume() async {
    _prefs ??= await SharedPreferences.getInstance();
    await _prefs!.setDouble('player_volume_level', state.volumeLevel);
    if (settingsProvider.rememberVolumePerVideo) {
      await _prefs!.setDouble(_volumeKeyFor(video), state.volumeLevel);
    }
  }

  Future<void> initPlayer() async {
    try {
      Duration? positionToResume;
      if (settingsProvider.rememberPosition) {
        final saved = await libraryProvider.getPosition(video.path);
        if (saved != null && saved.inSeconds > 5) {
          positionToResume = saved;
          state.savedPosition = saved;
        }
      }

      _afRate = 0;
      final native = player.platform as NativePlayer;
      try {
        await native.setProperty('vid', 'auto');
        await native.setProperty('volume-max', '300');
      } catch (_) {}
      await player.open(Media(video.path), play: false);
      player.setRate(state.speed);
      await _applyActualVolume();
      await _applyAudioDelay();

      final videoInfo = await VideoInfoService.read(player);
      final currentHw = await native.getProperty('hwdec-current') ?? 'no';
      state.hdrEnabled = videoInfo.isHDR;
      state.hwEnabled = currentHw != 'no' && currentHw.isNotEmpty;
      state.videoInfo = videoInfo;
      state.notifyListeners();

      bool colorApplied = false;
      _playerSubscriptions.add(player.stream.duration.listen((dur) async {
        state.duration = dur;
        state.notifyListeners();

        if (!colorApplied && dur.inMilliseconds > 0) {
          colorApplied = true;
          await applyInitialDecoderAndColor();
          unawaited(_applyAudioWhenReady());
        }

        if (dur.inMilliseconds > 0) {
          extractChapters();
        }

        if (positionToResume != null && dur.inMilliseconds > 0) {
          player.seek(positionToResume!);
          player.play();
          positionToResume = null;
          state.isPlaying = true;

          if (settingsProvider.silentResume) {
            state.showResumeDialog = false;
          } else {
            state.showResumeDialog = true;
            state.showControls = true;
            Future.delayed(const Duration(seconds: 4), () {
              state.showResumeDialog = false;
              state.notifyListeners();
            });
          }
          state.notifyListeners();
          scheduleHide();
        }
      }));

      if (positionToResume == null && settingsProvider.autoPlay) {
        player.play();
      }

      _playerSubscriptions.add(player.stream.position.listen((pos) {
        state.position = pos;

        final a = state.repeatPointA;
        final b = state.repeatPointB;
        if (a != null && b != null && pos >= b) {
          player.seek(a);
        }

        state.notifyListeners();

        if (settingsProvider.rememberPosition && !state.showResumeDialog) {
          final now = DateTime.now();
          final last = _lastPositionSave;
          if ((last == null ||
                  now.difference(last) >= const Duration(seconds: 5)) &&
              state.position.inSeconds > 5 &&
              (state.duration.inSeconds - state.position.inSeconds) > 5) {
            _lastPositionSave = now;
            libraryProvider.savePosition(video.path, state.position,
                notify: false);
          }
        }
      }));

      _playerSubscriptions.add(player.stream.playing.listen((p) {
        state.isPlaying = p;
        state.notifyListeners();
      }));

      _playerSubscriptions.add(player.stream.completed.listen((done) {
        if (done) _onPlaybackCompleted();
      }));

      _playerSubscriptions.add(player.stream.tracks.listen((tracks) {
        state.subtitleTracks = tracks.subtitle;
        state.audioTracks = _cleanAudioTracks(tracks.audio);
        state.notifyListeners();
        applyPreferredSubtitleLanguage();
        applyPreferredAudioLanguage();
      }));

      _playerSubscriptions.add(player.stream.track.listen((_) {
        state.notifyListeners();
      }));

      _playerSubscriptions.add(player.stream.videoParams.listen((params) {
        state.videoParams = params;
        state.notifyListeners();
      }));

      state.initialized = true;
      state.notifyListeners();
      if (!state.showResumeDialog) scheduleHide();
      await loadColorSettings();
      await applyPlayerSettings();
      buildPlaybackQueue();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppLocalizations.of(context)!.playerError('$e'))));
        Navigator.pop(context);
      }
    }
  }

  void buildPlaybackQueue() {
    _customQueue ??= PlayerControlService.pendingQueue;
    PlayerControlService.pendingQueue = null;
    final custom = _customQueue;
    final useCustom = custom != null && custom.any((v) => v.path == video.path);
    final candidates = useCustom
        ? const <Playlist>[]
        : libraryProvider.playlistsContaining(video.path);
    Playlist? containingPlaylist;
    if (candidates.isNotEmpty) {
      Playlist? remembered;
      if (settingsProvider.rememberLastPlaylist) {
        final lastId = _prefs?.getString('last_playlist_id');
        if (lastId != null) {
          remembered = candidates.where((p) => p.id == lastId).firstOrNull;
        }
      }
      containingPlaylist = remembered ?? candidates.first;
      if (settingsProvider.rememberLastPlaylist) {
        _prefs?.setString('last_playlist_id', containingPlaylist.id);
      }
    }

    List<VideoItem> queue;
    if (useCustom) {
      queue = List<VideoItem>.of(custom);
    } else if (containingPlaylist != null) {
      queue = containingPlaylist.videoPaths
          .map((path) =>
              libraryProvider.allVideos.where((v) => v.path == path).firstOrNull)
          .whereType<VideoItem>()
          .toList();
    } else {
      queue = libraryProvider.allVideos
          .where((v) => v.folder == video.folder)
          .toList()
        ..sort((a, b) => a.name.compareTo(b.name));
    }

    final naturalQueue = List<VideoItem>.of(queue);

    if (settingsProvider.shufflePlaylist && queue.length > 1) {
      final current = queue.firstWhere((v) => v.path == video.path,
          orElse: () => queue.first);
      final rest = queue.where((v) => v.path != current.path).toList()
        ..shuffle();
      queue = [current, ...rest];
      if (settingsProvider.savePlaylistOrder && containingPlaylist != null) {
        libraryProvider.setPlaylistOrder(
            containingPlaylist.id, queue.map((v) => v.path).toList());
      }
    }

    _preShuffleQueue = naturalQueue;
    state.playlistVideos = queue;
    state.currentPlaylistIndex =
        queue.indexWhere((v) => v.path == video.path);
    if (state.currentPlaylistIndex == -1) state.currentPlaylistIndex = 0;
    state.isShuffle = settingsProvider.shufflePlaylist && queue.length > 1;
    state.notifyListeners();
  }

  Future<void> playVideoInQueue(VideoItem target) async {
    final index =
        state.playlistVideos.indexWhere((v) => v.path == target.path);
    if (index == -1 || index == state.currentPlaylistIndex) return;
    await _playVideoAtIndex(index);
  }

  Future<void> playNext() async {
    if (state.playlistVideos.isEmpty) return;
    int nextIndex = state.currentPlaylistIndex + 1;
    if (nextIndex >= state.playlistVideos.length) nextIndex = 0;
    await _playVideoAtIndex(nextIndex);
  }

  Future<void> playPrevious() async {
    if (state.playlistVideos.isEmpty) return;
    int prevIndex = state.currentPlaylistIndex - 1;
    if (prevIndex < 0) prevIndex = state.playlistVideos.length - 1;
    await _playVideoAtIndex(prevIndex);
  }

  bool _handlingCompletion = false;

  Future<void> _onPlaybackCompleted() async {
    if (_handlingCompletion) return;
    _handlingCompletion = true;
    try {
      final s = settingsProvider;
      if (s.vibrateOnEnd) HapticFeedback.heavyImpact();

      libraryProvider.clearPosition(video.path);

      if (s.removeVideoAfterPlayback) {
        for (final pl in libraryProvider.playlistsContaining(video.path)) {
          await libraryProvider.removeFromPlaylist(pl.id, video.path);
        }
      }

      if (s.stopAfterVideo) {
        await player.pause();
        return;
      }

      final queue = state.playlistVideos;
      if (queue.isEmpty) return;
      final isLast = state.currentPlaylistIndex >= queue.length - 1;
      final loopQueue = s.loopMode == 'playlist';

      int? nextIndex;
      if (isLast) {
        if (loopQueue) nextIndex = 0;
      } else if (s.autoNextVideo || loopQueue) {
        nextIndex = state.currentPlaylistIndex + 1;
      }
      if (nextIndex == null) return;

      await _playVideoAtIndex(nextIndex,
          play: loopQueue || s.continuousPlayback,
          saveCurrentPosition: false);
    } finally {
      _handlingCompletion = false;
    }
  }

  Future<void> _playVideoAtIndex(int index,
      {bool play = true, bool saveCurrentPosition = true}) async {
    final nextVideo = state.playlistVideos[index];
    if (saveCurrentPosition &&
        settingsProvider.rememberPosition &&
        state.position.inSeconds > 5) {
      libraryProvider.savePosition(video.path, state.position);
    }
    _afRate = 0;
    final native = player.platform as NativePlayer;
    try {
      await native.setProperty('volume-max', '300');
    } catch (_) {}
    await player.open(Media(nextVideo.path), play: false);
    video = nextVideo;
    state.currentPlaylistIndex = index;
    state.savedPosition = null;
    state.showResumeDialog = false;
    state.duration = Duration.zero;
    state.position = Duration.zero;
    player.setRate(state.speed);
    await _applyVolumeForVideo(nextVideo);
    await _applyActualVolume();
    await _applyAudioDelay();
    applyInitialDecoderAndColor();
    await applyPlayerSettings();
    unawaited(_applyAudioWhenReady());
    if (play) await player.play();
    libraryProvider.addRecent(nextVideo.path);
    onVideoChanged?.call(nextVideo);
    state.notifyListeners();
  }

  List<AudioTrack> _cleanAudioTracks(List<AudioTrack> tracks) {
    final seenIds = <String>{};
    final cleaned = <AudioTrack>[];
    for (final track in tracks) {
      final id = (track.id).toString().toLowerCase();
      if (id == 'auto' || id == 'no') continue;
      if (seenIds.contains(id)) continue;
      seenIds.add(id);
      cleaned.add(track);
    }
    return cleaned;
  }

  Future<void> applyInitialDecoderAndColor() async {
    final native = player.platform as NativePlayer;
    for (int i = 0; i < 20; i++) {
      try {
        final vo = (await native.getProperty('current-vo')).trim();
        if (vo.isNotEmpty) break;
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 150));
    }

    switch (settingsProvider.hwDecoderMode) {
      case 'hw':
        await native.setProperty('hwdec', 'mediacodec-copy');
        break;
      case 'sw':
        await native.setProperty('hwdec', 'no');
        break;
      default:
        await native.setProperty('hwdec', 'auto-safe');
    }

    await native.setProperty(
        'vd-lavc-software-fallback',
        settingsProvider.fallbackToSoftware ? '3' : 'no');

    switch (settingsProvider.colorFormat) {
      case 'rgb_full':
        await native.setProperty('video-output-levels', 'full');
        await native.setProperty('target-prim', 'bt.709');
        await native.setProperty('target-trc', 'srgb');
        break;
      case 'rgb_limited':
        await native.setProperty('video-output-levels', 'limited');
        await native.setProperty('target-prim', 'bt.709');
        await native.setProperty('target-trc', 'srgb');
        break;
      default:
        await native.setProperty('video-output-levels', 'auto');
        await native.setProperty('target-prim', 'auto');
        await native.setProperty('target-trc', 'auto');
    }

    final hdr = settingsProvider.subtitleSettings.hdrSupport;
    await native.setProperty('hdr-compute-peak', hdr ? 'yes' : 'auto');
    await native.setProperty('tone-mapping', hdr ? 'bt.2390' : 'auto');
  }

  void scheduleHide() {
    _hideTimer?.cancel();
    if (!settingsProvider.autoHideControls) return;
    _hideTimer =
        Timer(Duration(seconds: settingsProvider.controlsHideSeconds), () {
      if (state.isPlaying &&
          !state.isLocked &&
          state.currentMenu == ActiveMenu.none &&
          !state.showQuickActions) {
        state.showControls = false;
        state.notifyListeners();
      }
    });
  }

  bool _langMatches(String? a, String? b) {
    if (a == null || b == null) return false;
    final x = a.toLowerCase();
    final y = b.toLowerCase();
    if (x.length < 2 || y.length < 2) return false;
    return x == y || x.startsWith(y) || y.startsWith(x);
  }

  void applyPreferredSubtitleLanguage() {
    if (state.autoSubtitleSelected || state.subtitleTracks.isEmpty) return;

    if (!settingsProvider.showSubtitlesByDefault) {
      player.setSubtitleTrack(SubtitleTrack.no());
      state.showSubtitles = false;
      state.autoSubtitleSelected = true;
      state.notifyListeners();
      return;
    }

    final wanted = <String>[
      settingsProvider.preferredSubtitleLanguage,
      settingsProvider.subtitleSettings.autoLanguage,
    ];
    for (final lang in wanted) {
      for (final track in state.subtitleTracks) {
        if (_langMatches(track.language, lang)) {
          player.setSubtitleTrack(track);
          state.showSubtitles = true;
          state.autoSubtitleSelected = true;
          state.notifyListeners();
          return;
        }
      }
    }
    state.autoSubtitleSelected = true;
  }

  void applyPreferredAudioLanguage() {
    if (state.autoAudioSelected || state.audioTracks.isEmpty) return;
    for (final track in state.audioTracks) {
      if (track.language == settingsProvider.preferredAudioLanguage) {
        player.setAudioTrack(track);
        state.autoAudioSelected = true;
        return;
      }
    }
    state.autoAudioSelected = true;
  }

  void onVolumeChanged(double newLevel) {
    state.volumeLevel = newLevel.clamp(0.0, 1.0);
    state.notifyListeners();
    unawaited(_applyActualVolume());
    savePersistedVolume();
  }

  void setAudioBoost(double factor) {
    state.audioBoost = factor.clamp(1.0, 3.0);
    state.notifyListeners();
    unawaited(_applyActualVolume());
  }

  void toggleMute() {
    if (state.volumeLevel > 0) {
      state.preMuteVolume = state.volumeLevel;
      onVolumeChanged(0.0);
    } else {
      onVolumeChanged(state.preMuteVolume > 0 ? state.preMuteVolume : 1.0);
    }
  }

  void toggleRepeat() {
    if (settingsProvider.loopMode == 'none') {
      settingsProvider.setLoopMode('playlist');
    } else if (settingsProvider.loopMode == 'playlist') {
      settingsProvider.setLoopMode('video');
    } else {
      settingsProvider.setLoopMode('none');
    }
    applyPlayerSettings();
  }

  void toggleShuffle() {
    if (state.playlistVideos.isEmpty) return;

    final current = state.currentPlaylistIndex >= 0 &&
            state.currentPlaylistIndex < state.playlistVideos.length
        ? state.playlistVideos[state.currentPlaylistIndex]
        : state.playlistVideos.first;

    if (!state.isShuffle) {
      _preShuffleQueue ??= List<VideoItem>.of(state.playlistVideos);
      final rest = state.playlistVideos
          .where((v) => v.path != current.path)
          .toList()
        ..shuffle();
      state.playlistVideos = [current, ...rest];
      state.currentPlaylistIndex = 0;
      state.isShuffle = true;
    } else {
      if (_preShuffleQueue != null && _preShuffleQueue!.isNotEmpty) {
        state.playlistVideos = List<VideoItem>.of(_preShuffleQueue!);
        final idx =
            state.playlistVideos.indexWhere((v) => v.path == current.path);
        state.currentPlaylistIndex = idx >= 0 ? idx : 0;
      }
      state.isShuffle = false;
    }
    state.notifyListeners();
  }

  Future<void> toggleSmartEnhance() async {
    if (state.smartEnhance) {
      await SmartEnhanceService.disable(
        player,
        userContrast: state.contrast,
        userSaturation: state.saturation,
        userBrightness: state.brightness,
        userGamma: state.gamma,
        userHue: state.hue,
      );
      state.smartEnhance = false;
      state.notifyListeners();
    } else {
      state.smartEnhance = true;
      state.notifyListeners();
      await SmartEnhanceService.enable(
        player,
        userContrast: state.contrast,
        userSaturation: state.saturation,
        userBrightness: state.brightness,
        userGamma: state.gamma,
      );
      if (!SmartEnhanceService.isEnabled) {
        state.smartEnhance = false;
        state.notifyListeners();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  AppLocalizations.of(context)!.smartEnhanceWaitMessage)));
        }
      }
    }
  }

  Future<void> toggleHardwareDecoding() async {
    final native = player.platform as NativePlayer;
    final currentHw = await native.getProperty('hwdec-current') ?? 'no';

    if (currentHw == 'no' || currentHw.isEmpty) {
      await native.setProperty('hwdec', 'mediacodec-copy');
    } else {
      await native.setProperty('hwdec', 'no');
    }

    final currentPos = state.position;
    await native.command(['video-reload']);
    await player.seek(currentPos);

    if (state.smartEnhance) {
      SmartEnhanceService.reset();
      await Future.delayed(const Duration(milliseconds: 600));
      await SmartEnhanceService.enable(
        player,
        userContrast: state.contrast,
        userSaturation: state.saturation,
        userBrightness: state.brightness,
        userGamma: state.gamma,
      );
    }

    Future.delayed(const Duration(milliseconds: 500), () async {
      final updatedHw = await native.getProperty('hwdec-current') ?? 'no';
      state.hwEnabled = updatedHw != 'no' && updatedHw.isNotEmpty;
      state.notifyListeners();
      if (context.mounted && currentHw == 'no' && updatedHw == 'no') {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                AppLocalizations.of(context)!.hwDecodeFallbackMessage)));
      }
    });
  }

  Future<void> toggleHDREnhancement() async {
    final native = player.platform as NativePlayer;
    if (state.hdrEnabled) {
      await native.setProperty('contrast', '0');
      await native.setProperty('brightness', '0');
      await native.setProperty('saturation', '0');
      await native.setProperty('gamma', '0');
      try {
        await native.command(['vf', 'del', '@hdr_vivid']);
      } catch (_) {}
      state.hdrEnabled = false;
    } else {
      final trc = await native.getProperty('video-params/gamma') ?? '';
      final isTrueHDR = trc.contains('pq') || trc.contains('hlg');
      if (isTrueHDR) {
        await native.setProperty('tone-mapping', 'bt.2446a');
        await native.setProperty('target-prim', 'bt.709');
      } else {
        await native.setProperty('contrast', '18');
        await native.setProperty('saturation', '25');
        await native.setProperty('gamma', '5');
        await native.command(
            ['vf', 'add', '@hdr_vivid:format=gamma=ext-srgb']);
      }
      state.hdrEnabled = true;
    }
    state.notifyListeners();
  }

  void extractChapters() {
    try {
      final native = player.platform as NativePlayer;
      native.getProperty('chapter-list/count').then((countStr) {
        final count = int.tryParse(countStr ?? '0') ?? 0;
        if (count == 0) return;
        final futures = List.generate(count, (i) async {
          final title =
              await native.getProperty('chapter-list/$i/title') ??
                  'Chapter ${i + 1}';
          final timeStr =
              await native.getProperty('chapter-list/$i/time') ?? '0';
          final seconds = double.tryParse(timeStr) ?? 0.0;
          return (
            title: title,
            start: Duration(milliseconds: (seconds * 1000).round()),
          );
        });
        Future.wait(futures).then((chapters) {
          chapters.sort((a, b) => a.start.compareTo(b.start));
          state.chapters = chapters;
          state.notifyListeners();
        });
      });
    } catch (_) {}
  }

  Future<void> loadColorSettings() async {
    final p = _prefs ?? await SharedPreferences.getInstance();
    state.brightness = p.getDouble('color_brightness') ?? 0;
    state.contrast = p.getDouble('color_contrast') ?? 0;
    state.saturation = p.getDouble('color_saturation') ?? 0;
    state.hue = p.getDouble('color_hue') ?? 0;
    state.gamma = p.getDouble('color_gamma') ?? 0;
    applyAllColorSettings();
    state.notifyListeners();
  }

  void applyAllColorSettings() {
    final native = player.platform as NativePlayer;
    native.setProperty('brightness', state.brightness.toString());
    native.setProperty('contrast', state.contrast.toString());
    native.setProperty('saturation', state.saturation.toString());
    native.setProperty('hue', state.hue.toString());
    native.setProperty('gamma', state.gamma.toString());
  }

  Future<void> saveColorSetting(String key, double value) async {
    final p = _prefs ?? await SharedPreferences.getInstance();
    await p.setDouble(key, value);
  }

  void applyColorSetting(String property, double value) {
    final native = player.platform as NativePlayer;
    native.setProperty(property, value.toString());
    saveColorSetting('color_$property', value);
  }

  Future<void> resetColorSettings() async {
    state.brightness = 0;
    state.contrast = 0;
    state.saturation = 0;
    state.hue = 0;
    state.gamma = 0;
    applyAllColorSettings();
    final p = _prefs ?? await SharedPreferences.getInstance();
    p.setDouble('color_brightness', 0);
    p.setDouble('color_contrast', 0);
    p.setDouble('color_saturation', 0);
    p.setDouble('color_hue', 0);
    p.setDouble('color_gamma', 0);
    state.notifyListeners();
  }

  Future<void> captureScreenshot() async {
    state.showScreenshotFlash = true;
    state.notifyListeners();
    Future.delayed(const Duration(milliseconds: 150), () {
      state.showScreenshotFlash = false;
      state.notifyListeners();
    });

    final Uint8List? bytes = await player.screenshot(format: 'image/jpeg');
    if (bytes == null) return;

    final dir = await getTemporaryDirectory();
    final tmpFile = File(
        '${dir.path}/sr_screenshot_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await tmpFile.writeAsBytes(bytes);

    final result = await PhotoManager.editor.saveImageWithPath(
      tmpFile.path,
      title: 'SR_${video.name}_${DateTime.now().millisecondsSinceEpoch}',
    );
    try {
      await tmpFile.delete();
    } catch (_) {}

    if (context.mounted) {
      final t = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result != null
            ? '✅ ${t.snapshotSavedMessage}'
            : t.snapshotSaveFailedMessage),
      ));
    }
  }

  void toggleFavorite() {
    libraryProvider.toggleFavorite(video.path);
    if (context.mounted) {
      final t = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(libraryProvider.isFavorite(video.path)
              ? t.addedToFavoritesMessage
              : t.removedFromFavoritesMessage)));
    }
  }

  Future<void> addToPlaylist() async {
    Playlist target;
    if (libraryProvider.playlists.isEmpty) {
      target = await libraryProvider.createPlaylist('قائمتي');
    } else {
      target = libraryProvider.playlists.first;
    }
    final added = await libraryProvider.addToPlaylist(target.id, video.path);
    if (context.mounted) {
      final t = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(added ? t.addedToPlaylist : t.alreadyInPlaylistToast)));
    }
  }

  void shareVideo() {
    if (RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').hasMatch(video.path)) {
      Share.share(video.path, subject: video.name);
    } else {
      Share.shareXFiles([XFile(video.path)], subject: video.name);
    }
  }

  Future<void> setAudioOnly(bool on) async {
    state.audioOnly = on;
    state.notifyListeners();
    try {
      final native = player.platform as NativePlayer;
      await native.setProperty('vid', on ? 'no' : 'auto');
    } catch (e) {
      debugPrint('فشل تبديل وضع الصوت فقط: $e');
    }
    if (on) {
      WakelockPlus.disable();
    } else if (settingsProvider.preventScreenLock &&
        settingsProvider.keepScreenOn) {
      WakelockPlus.enable();
    }
  }

  void setSpeed(double sp) {
    sp = sp.clamp(0.25, maxSpeed).toDouble();
    state.speed = sp;
    player.setRate(sp);
    if (settingsProvider.rememberSpeed ||
        settingsProvider.rememberPlaybackSpeed) {
      settingsProvider.setDefaultSpeed(sp);
    }
    state.notifyListeners();
  }

  void dispose() {
    savePersistedVolume();
    _audioParamsSub?.cancel();
    _saveTimer?.cancel();
    _hideTimer?.cancel();
    _sleepTimer?.cancel();
    _rewindTimer?.cancel();
    for (final sub in _playerSubscriptions) {
      sub.cancel();
    }
    _playerSubscriptions.clear();
  }
}

// ───────── pip service ─────────

/// يدير الدخول إلى وضع "صورة داخل صورة" (PiP) على أندرويد، ويعكس
/// الحالة الحقيقية القادمة من النظام (وليس قيمة محلية مفترَضة).
///
/// ملاحظة: هذه الفئة تملك المعالج الوحيد لقناة `com.splayer.app/pip`
/// (MethodChannel يقبل معالجاً واحداً فقط)، لذلك أُضيفت إليها أيضاً
/// أحداث أزرار الصوت، ومستوى البطارية، وفتح فيديو من تطبيق خارجي.
class PipService {
  static const _channel = MethodChannel('com.splayer.app/pip');
  static bool _listenerAttached = false;

  /// تعكس آخر حالة PiP أبلغ عنها أندرويد فعلياً عبر
  /// onPictureInPictureModeChanged. يجب الاستماع إليها بدل افتراض
  /// أن enter() نجحت دائماً، لأن أندرويد قد يرفض الطلب (مثلاً إذا
  /// كانت الميزة معطّلة في إعدادات النظام).
  static final ValueNotifier<bool> isInPipMode = ValueNotifier(false);

  /// أحداث أزرار الصوت (+1 رفع، -1 خفض) عندما يكون الاعتراض مفعّلاً.
  static final StreamController<int> volumeKeyEvents =
      StreamController<int>.broadcast();

  /// يُستدعى عندما يصل فيديو جديد من تطبيق خارجي (مدير الملفات مثلاً)
  /// والتطبيق مفتوح مسبقاً. المعامل: {path, name}.
  static void Function(Map<String, String> video)? onExternalVideo;

  /// أوامر الوسائط القادمة من إشعار الموسيقى وشاشة القفل وسماعات
  /// البلوتوث: play / pause / playPause / next / previous / stop / seek.
  /// المعامل الثاني: موضع seek بالميلي ثانية (أو -1).
  static void Function(String action, int positionMs)? onMediaAction;

  /// نفس الأوامر لكن لإشعار الفيديو (يملكها PlayerProvider). يُختار الوجهة
  /// حسب صاحب الإشعار الحالي: الفيديو أو الموسيقى.
  static void Function(String action, int positionMs)? onVideoMediaAction;

  static void _ensureListener() {
    if (_listenerAttached) return;
    _listenerAttached = true;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'onPipModeChanged':
          isInPipMode.value = call.arguments as bool? ?? false;
          break;
        case 'onVolumeKey':
          volumeKeyEvents.add(call.arguments as int? ?? 0);
          break;
        case 'onMediaAction':
          final m = call.arguments;
          if (m is Map) {
            final pos = m['position'];
            final action = m['action']?.toString() ?? '';
            final posMs = pos is num ? pos.toInt() : -1;
            if (BackgroundPlaybackService.mode == 'video') {
              onVideoMediaAction?.call(action, posMs);
            } else {
              onMediaAction?.call(action, posMs);
            }
          }
          break;
        case 'onOpenVideo':
          final args = call.arguments;
          if (args is Map) {
            onExternalVideo?.call(
                args.map((k, v) => MapEntry(k.toString(), v.toString())));
          }
          break;
      }
    });
  }

  /// يجب استدعاؤها مبكراً (عند بدء التطبيق) حتى لا تضيع أحداث PiP أو
  /// فتح الفيديوهات الخارجية قبل ربط المعالج.
  static void init() => _ensureListener();

  static Future<void> enter() async {
    _ensureListener();
    try {
      await _channel.invokeMethod('enterPip');
      // لا نُحدِّث isInPipMode هنا يدوياً؛ الحالة الموثوقة تصل عبر
      // onPipModeChanged من Android بعد لحظات قصيرة من نجاح الطلب.
    } catch (e) {
      debugPrint('فشل الدخول إلى وضع PiP: $e');
    }
  }

  /// نُبلِغ الجانب الأصلي (Kotlin) هل يوجد فيديو قيد التشغيل حالياً أم لا.
  /// أندرويد يستدعي onUserLeaveHint() فور خروج المستخدم من التطبيق مباشرة
  /// (بدون أي تأخير)، ولا يقدر ينتظر رد من Dart فتلك اللحظة بالذات - لذلك
  /// لازم نُحدِّث هاذ العلَم على الجانب الأصلي مسبقاً فـ كل مرة تتغيّر فيها
  /// حالة التشغيل، حتى يكون جاهزاً وقت الحاجة.
  static Future<void> setEligible(bool eligible) async {
    _ensureListener();
    try {
      await _channel.invokeMethod('setPipEligible', eligible);
    } catch (e) {
      debugPrint('فشل تحديث أهلية PiP: $e');
    }
  }

  /// يفعّل/يعطّل اعتراض أزرار الصوت على الجانب الأصلي (للتقديم/الترجيع).
  static Future<void> setInterceptVolumeKeys(bool intercept) async {
    _ensureListener();
    try {
      await _channel.invokeMethod('setInterceptVolumeKeys', intercept);
    } catch (e) {
      debugPrint('فشل تغيير اعتراض أزرار الصوت: $e');
    }
  }

  /// مستوى البطارية 0-100، أو -1 إن تعذّر القراءة.
  static Future<int> getBatteryLevel() async {
    try {
      return await _channel.invokeMethod<int>('getBatteryLevel') ?? -1;
    } catch (_) {
      return -1;
    }
  }

  /// الفيديو الذي فُتح به التطبيق من تطبيق خارجي (إن وُجد) - يُرجَع مرة واحدة.
  static Future<Map<String, String>?> getInitialVideo() async {
    _ensureListener();
    try {
      final r = await _channel.invokeMethod<Map>('getInitialVideo');
      if (r == null) return null;
      return r.map((k, v) => MapEntry(k.toString(), v.toString()));
    } catch (_) {
      return null;
    }
  }
}

// ───────── background playback service ─────────

/// يتحكم بخدمة أمامية (Foreground Service) على أندرويد، دورها إبقاء الصوت
/// شغّالاً بعد قفل الشاشة. بدون خدمة أمامية، أندرويد (خصوصاً فوضع Doze
/// الحديث) يوقف تنفيذ التطبيق فالخلفية بعد مدة قصيرة من قفل الشاشة.
///
/// للفيديو: إشعار بسيط ([start]). للموسيقى: MediaSession كاملة مع أزرار
/// وغلاف الأغنية ([updateMedia])، وتصل أوامرها عبر
/// `PipService.onMediaAction`.
class BackgroundPlaybackService {
  // نفس قناة PiP بالضبط (com.splayer.app/pip) - مُعرَّفة ومُتحكَّم بها من
  // نفس MainActivity.kt، فلا داعي لقناة منفصلة.
  static const _channel = MethodChannel('com.splayer.app/pip');

  static bool _isRunning = false;

  /// 'video' أو 'music' أو '' — لأن الخدمة مشتركة بين المشغّلين، ولازم
  /// يقدر الفيديو يأخذ الإشعار من الموسيقى (والعكس).
  static String _mode = '';

  /// 'video' أو 'music' أو '' (لا خدمة): يحدّد من يملك الإشعار الآن.
  static String get mode => _mode;

  /// يبدأ الخدمة الأمامية مع عنوان الفيديو الحالي (يظهر فالإشعار).
  /// إشعار الخدمة إلزامي من طرف أندرويد لأي خدمة أمامية من نوع
  /// mediaPlayback، ولا يمكن إخفاؤه بالكامل.
  static Future<void> start(String title) async {
    if (_isRunning && _mode == 'video') return;
    _isRunning = true;
    _mode = 'video';
    try {
      await _channel.invokeMethod('startPlaybackService', title);
    } catch (e, st) {
      debugPrint('فشل بدء خدمة التشغيل الأمامية: $e');
      logGlobalError(
          'فشل بدء خدمة التشغيل الأمامية (البقاء شغّالاً بعد قفل الشاشة): $e',
          st);
      _isRunning = false;
      _mode = '';
    }
  }

  /// يبدأ الخدمة أو يحدّث عنوان إشعارها إن كانت تعمل (وضع الفيديو).
  static Future<void> update(String title) async {
    _isRunning = true;
    _mode = 'video';
    try {
      await _channel.invokeMethod('startPlaybackService', title);
    } catch (e) {
      debugPrint('فشل تحديث خدمة التشغيل الأمامية: $e');
    }
  }

  /// يحدّث MediaSession وإشعار الموسيقى (عنوان، فنان، غلاف، حالة التشغيل،
  /// الموضع). يُبقي الخدمة تعمل حتى أثناء الإيقاف المؤقت ليبقى الإشعار
  /// وأزرار شاشة القفل متاحة.
  static Future<void> updateMedia({
    required String title,
    String artist = '',
    String album = '',
    required bool playing,
    required int positionMs,
    required int durationMs,
    double speed = 1.0,
    String? artPath,
    bool hasNext = true,
    bool hasPrev = true,
  }) async {
    _isRunning = true;
    _mode = 'music';
    try {
      await _channel.invokeMethod('updateMediaSession', {
        'title': title,
        'artist': artist,
        'album': album,
        'playing': playing,
        'position': positionMs,
        'duration': durationMs,
        'speed': speed,
        'art': artPath,
        'hasNext': hasNext,
        'hasPrev': hasPrev,
      });
    } catch (e, st) {
      debugPrint('فشل تحديث جلسة الوسائط: $e');
      logGlobalError('فشل تحديث إشعار الموسيقى: $e', st);
    }
  }

  static Future<void> stop() async {
    if (!_isRunning) return;
    _isRunning = false;
    _mode = '';
    try {
      await _channel.invokeMethod('stopPlaybackService');
    } catch (e) {
      debugPrint('فشل إيقاف خدمة التشغيل الأمامية: $e');
    }
  }
}

// ───────── smart enhance service ─────────

class SmartEnhanceService {
  SmartEnhanceService._();

  static bool _enabled = false;
  static bool get isEnabled => _enabled;

  // قيم Smart Enhance المُطبَّقة — نحتاجها لاستعادتها عند الإيقاف
  // بدون المساس بقيم color settings المستخدم
  static double _appliedContrast   = 0;
  static double _appliedSaturation = 0;

  static Future<bool> _waitForVO(NativePlayer native) async {
    for (int i = 0; i < 20; i++) {
      try {
        final vo = (await native.getProperty('current-vo')).trim();
        if (vo.isNotEmpty) return true;
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 150));
    }
    return false;
  }

  static Future<Map<String, String>> _readProps(NativePlayer native) async {
    final map = <String, String>{};
    await Future.wait([
      native.getProperty('video-codec').then((v) => map['codec'] = v.trim()).catchError((_) => map['codec'] = ''),
      native.getProperty('video-params/pixelformat').then((v) => map['pixel'] = v.trim()).catchError((_) => map['pixel'] = ''),
      native.getProperty('video-params/w').then((v) => map['w'] = v.trim()).catchError((_) => map['w'] = ''),
      native.getProperty('video-params/h').then((v) => map['h'] = v.trim()).catchError((_) => map['h'] = ''),
      native.getProperty('container-fps').then((v) => map['fps'] = v.trim()).catchError((_) => map['fps'] = ''),
      native.getProperty('video-params/gamma').then((v) => map['trc'] = v.trim()).catchError((_) => map['trc'] = ''),
      native.getProperty('video-params/primaries').then((v) => map['primaries'] = v.trim()).catchError((_) => map['primaries'] = ''),
    ]);
    return map;
  }

  static Future<void> enable(
    Player player, {
    // ✅ نستقبل قيم color settings الحالية لنضيف عليها بدل الكتابة فوقها
    double userContrast   = 0,
    double userSaturation = 0,
    double userBrightness = 0,
    double userGamma      = 0,
  }) async {
    if (_enabled) return;
    final native = player.platform as NativePlayer;

    final voReady = await _waitForVO(native);
    if (!voReady) return;

    final props = await _readProps(native);
    final codec     = props['codec'] ?? '';
    final pixel     = props['pixel'] ?? '';
    final w         = int.tryParse(props['w'] ?? '') ?? 0;
    final h         = int.tryParse(props['h'] ?? '') ?? 0;
    final fps       = double.tryParse(props['fps'] ?? '') ?? 0;
    final trc       = props['trc'] ?? '';
    final primaries = props['primaries'] ?? '';

    final maxSide = w > h ? w : h;
    final is10bit = pixel.contains('p10') || pixel.contains('10');
    final isHEVC  = codec.toLowerCase().contains('hevc');
    final isHDR   = (trc.contains('pq') || trc.contains('hlg')) &&
                    !primaries.contains('709');

    // ─── تكبير ذكي ───────────────────────────────────────────
    await ScalerService.applyBalanced(player);
    await native.setProperty('sigmoid-upscaling', 'yes');
    await native.setProperty('correct-downscaling', 'yes');
    await native.setProperty('linear-downscaling', 'yes');

    // ─── تحسينات بصرية ───────────────────────────────────────
    if (isHDR) {
      _appliedContrast   = 5;
      _appliedSaturation = 8;
      // ✅ نضيف على قيم المستخدم بدل الكتابة فوقها
      await native.setProperty('contrast',   (userContrast + _appliedContrast).toString());
      await native.setProperty('saturation', (userSaturation + _appliedSaturation).toString());
      await native.setProperty('brightness', userBrightness.toString());
      await native.setProperty('gamma',      userGamma.toString()); // ✅ بدون تعديل gamma
      await native.setProperty('deband', 'yes');
      await HDRService.enable(player);

    } else if (is10bit && isHEVC && maxSide >= 1080) {
      // ✅ أنمي HEVC 10-bit — القيم المختبرة من اختباراتك
      _appliedContrast   = 15;
      _appliedSaturation = 18;
      await native.setProperty('contrast',   (userContrast + _appliedContrast).toString());
      await native.setProperty('saturation', (userSaturation + _appliedSaturation).toString());
      await native.setProperty('brightness', userBrightness.toString()); // ✅ لا نغير brightness
      await native.setProperty('gamma',      userGamma.toString());       // ✅ لا نغير gamma

      // ✅ target-prim فقط بدون target-trc (سبب الباهتة)
      await native.setProperty('target-prim', 'bt.709');

      await native.setProperty('deband', 'yes');
      await native.setProperty('deband-iterations', '4');
      await native.setProperty('deband-threshold', '64');
      await native.setProperty('deband-range', '20');
      await native.setProperty('deband-grain', '8');

      await native.command([
        'vf', 'add',
        '@smart:unsharp=luma_msize_x=5:luma_msize_y=5:luma_amount=0.60'
      ]);

    } else if (maxSide <= 640) {
      _appliedContrast   = 20;
      _appliedSaturation = 22;
      await native.setProperty('contrast',   (userContrast + _appliedContrast).toString());
      await native.setProperty('saturation', (userSaturation + _appliedSaturation).toString());
      await native.setProperty('brightness', userBrightness.toString());
      await native.setProperty('gamma',      userGamma.toString());
      await native.command([
        'vf', 'add',
        '@smart:unsharp=luma_msize_x=5:luma_msize_y=5:luma_amount=1.0'
      ]);

    } else {
      _appliedContrast   = 12;
      _appliedSaturation = 15;
      await native.setProperty('contrast',   (userContrast + _appliedContrast).toString());
      await native.setProperty('saturation', (userSaturation + _appliedSaturation).toString());
      await native.setProperty('brightness', userBrightness.toString());
      await native.setProperty('gamma',      userGamma.toString());
      await native.setProperty('deband', 'yes');
      await native.command([
        'vf', 'add',
        '@smart:unsharp=luma_msize_x=3:luma_msize_y=3:luma_amount=0.45'
      ]);
    }

    await native.setProperty('temporal-dither', 'yes');
    await native.setProperty('dither', 'ordered');

    if (fps > 0 && fps < 25) {
      await native.setProperty('interpolation', 'yes');
      await native.setProperty('tscale', 'oversample');
    }

    _enabled = true;
  }

  static Future<void> disable(
    Player player, {
    // ✅ نستعيد قيم المستخدم بعد الإيقاف بدل الرجوع لـ 0
    double userContrast   = 0,
    double userSaturation = 0,
    double userBrightness = 0,
    double userGamma      = 0,
    double userHue        = 0,
  }) async {
    if (!_enabled) return;
    final native = player.platform as NativePlayer;

    await HDRService.disable(player);
    await ScalerService.reset(player);
    try { await native.command(['vf', 'del', '@smart']); } catch (_) {}

    // ✅ نستعيد قيم المستخدم بدل الإعادة لـ 0
    await Future.wait([
      native.setProperty('contrast',   userContrast.toString()),
      native.setProperty('brightness', userBrightness.toString()),
      native.setProperty('saturation', userSaturation.toString()),
      native.setProperty('gamma',      userGamma.toString()),
      native.setProperty('hue',        userHue.toString()),
      native.setProperty('deband', 'no'),
      native.setProperty('deband-iterations', '1'),
      native.setProperty('deband-threshold', '32'),
      native.setProperty('deband-range', '16'),
      native.setProperty('deband-grain', '0'),
      native.setProperty('temporal-dither', 'no'),
      native.setProperty('dither', 'fruit'),
      native.setProperty('sigmoid-upscaling', 'no'),
      native.setProperty('correct-downscaling', 'no'),
      native.setProperty('linear-downscaling', 'no'),
      native.setProperty('target-prim', 'auto'),
      native.setProperty('target-trc', 'auto'),
      native.setProperty('video-output-levels', 'auto'),
    ]);

    _appliedContrast   = 0;
    _appliedSaturation = 0;
    _enabled = false;
  }

  static Future<void> toggle(Player player,
      {double userContrast = 0, double userSaturation = 0,
       double userBrightness = 0, double userGamma = 0, double userHue = 0}) async {
    if (_enabled) {
      await disable(player,
          userContrast: userContrast, userSaturation: userSaturation,
          userBrightness: userBrightness, userGamma: userGamma, userHue: userHue);
    } else {
      await enable(player,
          userContrast: userContrast, userSaturation: userSaturation,
          userBrightness: userBrightness, userGamma: userGamma);
    }
  }

  static void reset() {
    _enabled = false;
    _appliedContrast   = 0;
    _appliedSaturation = 0;
  }
}

// ───────── equalizer service ─────────

class EqualizerService {
  EqualizerService._();
  static final EqualizerService instance = EqualizerService._();

  static const List<int> frequencies = [
    60, 170, 310, 600, 1000, 3000, 6000, 12000, 14000, 16000
  ];

  static const Map<String, List<double>> presets = {
    'off': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    'rock': [5, 4, 2, 0, -1, 0, 2, 4, 5, 5],
    'pop': [-1, 2, 4, 3, 0, -1, -1, 2, 3, 3],
    'movie': [4, 3, 2, 1, 0, 1, 2, 3, 3, 4],
    'classical': [3, 2, 0, 0, -1, -1, 0, 2, 3, 4],
    'jazz': [2, 1, 0, 1, 2, 2, 1, 1, 2, 3],
    'speech': [-3, -2, 0, 3, 5, 5, 4, 2, 0, -1],
    'bass': [6, 5, 4, 2, 0, 0, 0, 0, 0, 0],
    'vocal': [-3, -2, 0, 3, 5, 5, 4, 2, 0, -1],
  };

  List<String> buildChain(List<double> gains, int sampleRate) {
    final nyquist = (sampleRate <= 0 ? 44100 : sampleRate) / 2.0;
    final parts = <String>[];
    for (var i = 0; i < gains.length && i < frequencies.length; i++) {
      final g = gains[i].clamp(-15.0, 15.0);
      if (g.abs() < 0.1) continue;
      if (frequencies[i] >= nyquist * 0.95) continue;
      parts.add(
          'equalizer=f=${frequencies[i]}:t=o:w=1:g=${g.toStringAsFixed(1)}');
    }
    return parts;
  }

  Future<bool> apply(
    NativePlayer native, {
    required List<double> gains,
    required int sampleRate,
  }) async {
    try {
      final parts = buildChain(gains, sampleRate);
      final af = parts.isEmpty ? '' : 'lavfi=[${parts.join(',')}]';
      await native.setProperty('af', af);
      return true;
    } catch (e) {
      debugPrint('EqualizerService.apply: $e');
      return false;
    }
  }

  Future<bool> applyWithRetry(
    NativePlayer native, {
    required List<double> gains,
    required int sampleRate,
    Duration retryAfter = const Duration(milliseconds: 350),
  }) async {
    final ok = await apply(native, gains: gains, sampleRate: sampleRate);
    if (!ok) return false;
    try {
      final applied = (await native.getProperty('af')).trim();
      final parts = buildChain(gains, sampleRate);
      final expected = parts.isEmpty ? '' : 'lavfi=[${parts.join(',')}]';
      if (expected.isNotEmpty && applied.isEmpty) {
        await Future.delayed(retryAfter);
        return apply(native, gains: gains, sampleRate: sampleRate);
      }
    } catch (_) {}
    return true;
  }
}

// ───────── hdr service ─────────

class HDRService {
  HDRService._();

  static bool _enabled = false;
  static bool get isEnabled => _enabled;

  static Future<void> enable(Player player) async {
    final native = player.platform as NativePlayer;

    // 💡 تشغيل الحساب الديناميكي للإضاءة (ممتاز وفارق جداً في جودة الصورة)
    await native.setProperty('hdr-compute-peak', 'yes');
    
    // 💡 تحديث: خوارزمية 'spline' أو 'bt.2390' هما الأفضل
    // خوارزمية bt.2390 ممتازة، ولكن spline تعطي تدرجاً أنعم للألوان (Gradient) في شاشات الهاتف
    await native.setProperty('tone-mapping', 'bt.2390');
    await native.setProperty('tone-mapping-param', 'default');
    
    // تأكيد تمرير البيانات الناتيف للشاشة لتتولى العرض السينمائي
    await native.setProperty('target-peak', 'auto');
    await native.setProperty('target-prim', 'auto');
    await native.setProperty('target-trc', 'auto');
    
    // 💡 تحديث حرج لـ gamut-mapping: استخدام 'perceptual' بدلاً من 'clip'
    // خيار perceptual يحافظ على تشبع الألوان الحقيقي (Saturation) دون أن تظهر الصورة باهتة
    await native.setProperty('gamut-mapping', 'perceptual');

    _enabled = true;
  }

  static Future<void> disable(Player player) async {
    final native = player.platform as NativePlayer;

    await native.setProperty('hdr-compute-peak', 'no');
    await native.setProperty('tone-mapping', 'auto');
    await native.setProperty('tone-mapping-param', 'default');
    await native.setProperty('target-peak', 'auto');
    await native.setProperty('target-prim', 'auto');
    await native.setProperty('target-trc', 'auto');

    try {
      // 💡 تصحيح: العودة للقيمة الافتراضية 'auto' بدلاً من تمرير نص فارغ لتجنب الأخطاء
      await native.setProperty('gamut-mapping', 'auto');
    } catch (_) {}

    _enabled = false;
  }

  static Future<void> toggle(Player player) async {
    if (_enabled) {
      await disable(player);
    } else {
      await enable(player);
    }
  }

  static Future<void> reset(Player player) async {
    await disable(player);
  }
}

// ───────── hw decoder service ─────────

class HWDecoderService {
  HWDecoderService._();

  static bool _enabled = true;
  static bool get isEnabled => _enabled;

  static Future<void> enable(Player player) async {
    final native = player.platform as NativePlayer;
    // 💡 تعديل جوهري: 'mediacodec-copy' هو الخيار الأقوى في أندرويد لمحاكاة وضع +HW في MX Player
    // حيث يفتح فك التشفير عبر كرت الشاشة ويسمح بتطبيق فلاتر الـ Smart Enhance في نفس الوقت.
    await native.setProperty('hwdec', 'mediacodec-copy');
    _enabled = true;
  }

  static Future<void> disable(Player player) async {
    final native = player.platform as NativePlayer;
    await native.setProperty('hwdec', 'no');
    _enabled = false;
  }

  static Future<void> toggle(Player player) async {
    if (_enabled) {
      await disable(player);
    } else {
      await enable(player);
    }
  }

  static Future<String> currentDecoder(Player player) async {
    final native = player.platform as NativePlayer;
    try {
      final value = (await native.getProperty('hwdec-current')).trim().toLowerCase();
      // 💡 تصحيح: التحقق من كلمة 'no' لأن mpv يرجعها عند عمل الـ Software
      if (value.isEmpty || value == 'no') return 'Software';
      return value.toUpperCase(); // سيرجع لك اسم المود مثل MEDIACODEC
    } catch (_) {
      return 'Unknown';
    }
  }

  static Future<String> currentMode(Player player) async {
    final native = player.platform as NativePlayer;
    try {
      return await native.getProperty('hwdec');
    } catch (_) {
      return 'unknown';
    }
  }

  static Future<bool> isHardwareActive(Player player) async {
    final native = player.platform as NativePlayer;
    try {
      final value = (await native.getProperty('hwdec-current')).trim().toLowerCase();
      // 💡 تصحيح حرج: العتاد يكون نشطاً فقط إذا لم تكن القيمة فارغة ولم تكن 'no'
      return value.isNotEmpty && value != 'no';
    } catch (_) {
      return false;
    }
  }

  static Future<void> reset(Player player) async {
    await enable(player);
  }
}

// ───────── image enhancement service ─────────

class ImageEnhancementService {
  ImageEnhancementService._();

  static Future<void> enable(Player player) async {
    final native = player.platform as NativePlayer;

    // ─── 1. تعديل الألوان والتباين ───────────────────
    await native.setProperty('contrast', '12');
    await native.setProperty('brightness', '2');
    await native.setProperty('saturation', '10');
    await native.setProperty('gamma', '1');
    await native.setProperty('hue', '0');

    // ─── 2. فلتر تنعيم ومنع تكتل البيكسلات ─────────────
    await native.setProperty('deband', 'yes');
    await native.setProperty('deband-iterations', '4');
    await native.setProperty('deband-threshold', '64');
    await native.setProperty('deband-range', '20');
    await native.setProperty('deband-grain', '8'); // تشويش خفيف جداً يمنح الصورة مظهراً طبيعياً

    // ─── 3. تنعيم حركة تدرج الألوان (Dithering) ─────────
    await native.setProperty('temporal-dither', 'yes');
    await native.setProperty('dither', 'ordered');
  }

  static Future<void> disable(Player player) async {
    final native = player.platform as NativePlayer;

    // ─── العودة إلى القيم الافتراضية الحقيقية لـ mpv ───
    await native.setProperty('contrast', '0');
    await native.setProperty('brightness', '0');
    await native.setProperty('saturation', '0');
    await native.setProperty('gamma', '0');
    await native.setProperty('hue', '0');

    // إيقاف الـ Deband بالكامل وإعادة القيم الافتراضية الآمنة
    await native.setProperty('deband', 'no');
    await native.setProperty('deband-iterations', '1');
    await native.setProperty('deband-threshold', '32');
    await native.setProperty('deband-range', '16');
    await native.setProperty('deband-grain', '0'); // 💡 تصحيح: 0 لمنع ظهور تشويش ونقاط على الشاشة

    // 💡 تصحيح الـ Dither للعودة للوضع التلقائي الآمن بدلاً من تعطيله تماماً
    await native.setProperty('temporal-dither', 'no');
    await native.setProperty('dither', 'fruit'); 
  }

  // 💡 تم دمج وظائف الـ HDR في ملف HDRService المخصص لضمان نظافة الكود وعدم التعارض
}

// ───────── scaler service ─────────

class ScalerService {
  ScalerService._();

  /// إعداد الجودة القصوى (يعادل وضع المعالجة الفائقة في MX Player)
  /// مناسب للفيديوهات عند تشغيل تسريع العتاد أو الهواتف القوية
  static Future<void> applyBalanced(Player player) async {
    final native = player.platform as NativePlayer;

    await native.setProperty('scale', 'spline36');
    await native.setProperty('dscale', 'mitchell');
    await native.setProperty('cscale', 'spline36');

    await native.setProperty('scale-antiring', '0.7');
    await native.setProperty('cscale-antiring', '0.7');
  }

  /// إعداد الأداء السريع (هواتف ضعيفة أو عند غياب تسريع العتاد)
  static Future<void> applyPerformance(Player player) async {
    final native = player.platform as NativePlayer;

    await native.setProperty('scale', 'bilinear');
    await native.setProperty('dscale', 'bilinear');
    await native.setProperty('cscale', 'bilinear');

    await native.setProperty('scale-antiring', '0.0');
    await native.setProperty('cscale-antiring', '0.0');
  }

  /// إعادة الإعدادات الافتراضية للمشغل عند إغلاق وضع التحسين الذكي
  static Future<void> reset(Player player) async {
    final native = player.platform as NativePlayer;

    await native.setProperty('scale', 'lanczos');
    await native.setProperty('dscale', 'hermite');
    await native.setProperty('cscale', 'lanczos');
    await native.setProperty('scale-antiring', '0.0');
    await native.setProperty('cscale-antiring', '0.0');
  }
}
