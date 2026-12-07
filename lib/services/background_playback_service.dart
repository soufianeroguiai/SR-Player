import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../main.dart' show logGlobalError;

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
