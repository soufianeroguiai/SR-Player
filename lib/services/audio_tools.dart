import 'package:flutter/services.dart';

/// جسر Dart ↔ أندرويد لحفظ الصوتيات في مكتبة الجهاز وتعيين النغمات.
class AudioTools {
  static const MethodChannel _ch = MethodChannel('com.splayer.app/pip');

  static Future<bool> canWriteSettings() async {
    try {
      return (await _ch.invokeMethod<bool>('canWriteSettings')) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// يفتح شاشة منح إذن "تعديل إعدادات النظام" للتطبيق.
  static Future<void> requestWriteSettings() async {
    try {
      await _ch.invokeMethod('requestWriteSettings');
    } catch (_) {}
  }

  /// ينسخ [path] إلى مكتبة الجهاز. [kind]: music | ringtone | notification | alarm.
  /// [folder]: Music/SR Player أو Ringtones أو Notifications أو Alarms.
  /// يعيد content:// uri أو null عند الفشل.
  static Future<String?> saveToStore({
    required String path,
    required String displayName,
    required String mime,
    required String folder,
    required String kind,
  }) async {
    try {
      return await _ch.invokeMethod<String>('saveAudioToStore', {
        'path': path,
        'displayName': displayName,
        'mime': mime,
        'folder': folder,
        'kind': kind,
      });
    } catch (_) {
      return null;
    }
  }

  static Future<bool> setDefaultRingtone(String uri, String kind) async {
    try {
      return (await _ch.invokeMethod<bool>(
              'setDefaultRingtone', {'uri': uri, 'kind': kind})) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
