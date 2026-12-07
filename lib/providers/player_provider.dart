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

  // ── إشعار الفيديو وشاشة القفل ──
  // أزرار التالي/السابق تحتاج طابور الفيديوهات الذي تملكه PlayerScreen، لذا
  // تسجّل الشاشة دوالها هنا وتُلغيها عند إغلاقها.
  Future<void> Function()? _onSkipNext;
  Future<void> Function()? _onSkipPrevious;
  bool Function()? _canSkip;
  Timer? _videoSessionDebounce;
  DateTime _syncAt = DateTime.now();
  int _syncPosMs = 0;
  bool _syncPlaying = false;
  double _syncRate = 1.0;

  // ── تركيز الصوت (مكالمات، فصل السماعة، تطبيقات أخرى) ──
  AudioSession? _audioSession;
  bool _audioSessionInit = false;
  bool _resumeAfterInterruption = false;
  double? _preDuckVolume;
  final List<StreamSubscription> _audioSubs = [];

  /// نص الترجمة الخام (غير منظَّف) القادم مباشرة من mpv. هذا هو **المصدر
  /// المشترك الوحيد** للترجمة بين الشاشة الكاملة والشاشة المصغّرة، لأنه
  /// يعيش داخل PlayerProvider الذي لا يُدمَّر أبداً عند التصغير (بعكس
  /// PlayerControlService الخاص بـ PlayerScreen الذي يُدمَّر مع الشاشة).
  /// كل عارض (شاشة كاملة أو مصغّرة) يُطبِّق SubtitleParser.clean() بنفس
  /// الإعدادات الحية من SettingsProvider، فتكون النتيجة مطابقة تماماً
  /// ومحدَّثة لحظياً فالحالتين.
  final ValueNotifier<String?> rawSubtitleText = ValueNotifier<String?>(null);

  /// true إذا كان يجب استخدام عارض mpv الأصلي للترجمة (ASS/SSA مع تأثيرات)
  /// بدل عارض فلاتر المخصَّص. تُحدَّثها PlayerScreen كل مرة تتغيّر فيها،
  /// وتقرؤها الشاشة المصغّرة أيضاً حتى يتطابق السلوك تماماً.
  final ValueNotifier<bool> useNativeSubtitleRendering = ValueNotifier<bool>(false);

  PlayerProvider() {
    // مهم: منذ ما صرنا نُفعّل PiP الحقيقي مباشرة من onUserLeaveHint() على
    // الجانب الأصلي (أندرويد)، صار بالإمكان دخول PiP وقت مشاهدة الفيديو
    // بملء الشاشة (isMini لازال false) بمجرد الضغط على زر الرئيسية، بدون
    // المرور أبداً بـ minimize()/minimizeAndStartPipIfNeeded(). لو بقينا
    // معتمدين فقط على isMini لتحديد ما يُعرض، فـ RootScreen غايبقى يعرض
    // PlayerScreen الكامل (بكل عناصر التحكم الكبيرة) مضغوطاً داخل نافذة
    // PiP الصغيرة، وهذا خطأ بصري. لهذا نستمع هنا لحالة PiP الحقيقية
    // القادمة من أندرويد ونُزامن isMini معها فوراً بمجرد دخول PiP فعلياً،
    // بغض النظر عن كيف تم تفعيله.
    PipService.isInPipMode.addListener(_onSystemPipModeChanged);
    PipService.onVideoMediaAction = _onVideoMediaAction;
  }

  void _onSystemPipModeChanged() {
    if (PipService.isInPipMode.value) {
      // دخول PiP فعلياً (بغض النظر عن السبب) - نُزامن isMini معه.
      if (!_isMini) {
        _isMini = true;
        notifyListeners();
      }
    } else {
      // المستخدم رجع للتطبيق من نافذة PiP الحقيقية (بالضغط على زر
      // التكبير مثلاً). كانت هذه الحالة ناقصة سابقاً: isMini كان يبقى
      // true للأبد، فيبان المشغّل المصغّر داخل التطبيق بدل الشاشة الكاملة
      // رغم أن نية المستخدم بالضغط على "تكبير" كانت الرجوع للشاشة الكاملة.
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

  // يُحدَّد من إعداد autoPipOnBackground (تضبطه PlayerScreen). بدونه كان
  // Kotlin يدخل PiP تلقائياً كلما كان الفيديو يعمل، حتى لو أوقف المستخدم
  // الإعداد.
  bool _autoPipEnabled = false;

  void setAutoPipEnabled(bool v) {
    if (_autoPipEnabled == v) return;
    _autoPipEnabled = v;
    _syncPipEligibility();
  }

  /// الدخول التلقائي إلى PiP عند مغادرة التطبيق مسموح فقط إذا كان الفيديو
  /// يعمل، وكان إعداد الدخول التلقائي مفعّلاً أو المشغّل مصغّراً (زر PiP).
  void _syncPipEligibility() {
    PipService.setEligible(_isPlaying && (_autoPipEnabled || _isMini));
  }

  void initPlayer() {
    if (_player == null) {
      _player = Player();
      _controller = VideoController(_player!);
      // نستمع لتيار حالة التشغيل الحقيقي من media_kit ونُبلِغ الجانب
      // الأصلي (Android) بأهلية PiP باستمرار، حتى يكون جاهزاً وقت
      // onUserLeaveHint() بدل انتظار رد من Dart فتلك اللحظة بالذات.
      _playingSubscription = _player!.stream.playing.listen((playing) {
        _isPlaying = playing;
        _syncPipEligibility();
        // عند بدء التشغيل: نطلب تركيز الصوت، ونبدأ الخدمة الأمامية/الإشعار
        // (تُبقي الصوت شغّالاً بعد قفل الشاشة وتعرض أزرار التحكم). عند
        // الإيقاف المؤقت يبقى الإشعار (بزر تشغيل) حتى إغلاق المشغّل.
        if (playing) _activateAudioFocus();
        _pushVideoSession();
        notifyListeners();
      });
      _positionSubscription = _player!.stream.position.listen(_onPositionTick);
      _durationSubscription = _player!.stream.duration.listen((d) {
        if (d > Duration.zero) _pushVideoSession();
      });
      // مصدر الترجمة الوحيد المشترك بين الشاشة الكاملة والمصغّرة - يبقى
      // حياً طالما الفيديو مفتوح، بغض النظر عن حالة isMini.
      _subtitleSubscription = _player!.stream.subtitle.listen((lines) {
        rawSubtitleText.value = lines.isNotEmpty ? lines.join('\n') : null;
      });
    }
    notifyListeners();
  }

  /// الخدمة الأمامية مشتركة مع الموسيقى: لا نوقفها إن كانت أغنية تعمل.
  void _stopServiceUnlessMusic() {
    if (MusicProvider.instance?.isPlaying ?? false) return;
    BackgroundPlaybackService.stop();
  }

  // ───────────────────── إشعار الفيديو (MediaSession) ─────────────────────

  /// تسجّلها PlayerScreen (التالي/السابق + هل يوجد أكثر من فيديو في الطابور).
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
    // فيديو متوقف لا يبدأ الخدمة ولا يأخذ الإشعار من الموسيقى.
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

  /// قفزة في الموضع (seek من المستخدم) تُحدّث شريط الإشعار؛ التقدّم العادي
  /// يستقرئه النظام وحده من آخر حالة أرسلناها.
  void _onPositionTick(Duration pos) {
    if (BackgroundPlaybackService.mode != 'video') return;
    final elapsed = DateTime.now().difference(_syncAt).inMilliseconds;
    final expected = _syncPosMs + (_syncPlaying ? (elapsed * _syncRate).round() : 0);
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

  // ───────────────────── تركيز الصوت (audio_session) ─────────────────────

  Future<void> _ensureAudioSession() async {
    if (_audioSessionInit) return;
    _audioSessionInit = true;
    try {
      final s = await AudioSession.instance;
      await s.configure(AudioSessionConfiguration.music());
      _audioSession = s;
      _audioSubs.add(s.interruptionEventStream.listen(_onInterruption));
      // سحب السماعة أو انقطاع البلوتوث: إيقاف مؤقت فوراً.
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
          // مكالمة أو تطبيق مؤقت: نوقف ونستأنف عند انتهاء المقاطعة.
          if (_isPlaying) {
            _resumeAfterInterruption = true;
            p.pause();
          }
          break;
        case AudioInterruptionType.unknown:
          // فقدان دائم للتركيز (تطبيق آخر بدأ تشغيلاً): نوقف بلا استئناف تلقائي.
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

  void openVideo(VideoItem video) {
    // الفيديو والموسيقى لا يعملان معاً
    MusicProvider.instance?.pause();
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

  /// تستدعيها PlayerScreen كل مرة تُعيد فيها حساب قرار "عارض فلاتر مقابل
  /// عارض mpv الأصلي" حتى تقرأ الشاشة المصغّرة نفس القرار بالضبط.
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
    // ✅ حماية من الإغلاق المزدوج: إذا أُغلق المشغّل مسبقاً لا نفعل شيئاً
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
      // dispose عملية async، لذا try/catch العادي لا يلتقط أخطاءها
      playerToDispose.stop().catchError((_) {}).whenComplete(() {
        playerToDispose.dispose().catchError((_) {});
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
