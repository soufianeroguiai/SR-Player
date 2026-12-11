import 'package:flutter/services.dart';

/// طلب حذف ملفات وسائط من النظام (أندرويد 11+): يُظهر نافذة تأكيد من النظام
/// ثم يحذف الملفات حتى لو كانت تعود لتطبيق آخر (مثل كاميرا أو تيك توك).
class MediaDelete {
  static const MethodChannel _ch = MethodChannel('com.splayer.app/pip');

  /// يعيد true إن وافق المستخدم (أو لم يلزم طلب). يُتحقق من وجود الملفات بعدها.
  static Future<bool> request(List<String> paths) async {
    if (paths.isEmpty) return true;
    try {
      return (await _ch.invokeMethod<bool>('requestDeleteFiles', {'paths': paths})) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
