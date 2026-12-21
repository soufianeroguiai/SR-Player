import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart';

/// يسلّم سحب الإصبع من شريط التنقل في الإعدادات إلى شريط الرئيسية
/// بعد إغلاق الإعدادات، فيستمر التبديل الحي بين التبويبات دون رفع الإصبع.
///
/// الإعدادات تستدعي [begin] لحظة عبور الإصبع إلى تبويب آخر، ثم تُغلق نفسها.
/// الرئيسية تضبط [onMove] و[onEnd] في initState.
class NavDragRelay {
  NavDragRelay._();

  static void Function(Offset global)? onMove;
  static VoidCallback? onEnd;

  /// صحيح من لحظة التسليم حتى رفع الإصبع.
  static bool active = false;

  static void begin(int pointer, Offset globalPosition) {
    if (onMove == null) return; // لا أحد يستقبل: يعود السلوك العادي.
    final router = GestureBinding.instance.pointerRouter;
    active = true;
    late PointerRoute route;
    route = (PointerEvent e) {
      if (e is PointerMoveEvent) {
        onMove?.call(e.position);
      } else if (e is PointerUpEvent || e is PointerCancelEvent) {
        router.removeRoute(pointer, route);
        active = false;
        onEnd?.call();
      }
    };
    router.addRoute(pointer, route);
    onMove!(globalPosition);
  }
}
