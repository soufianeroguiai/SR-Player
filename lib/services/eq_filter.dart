import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart' hide Playlist;
import 'package:media_kit/src/player/native/player/real.dart';
import '../main.dart' show logGlobalError;

/// بناء مرشح المعادل (مشترك بين الفيديو والموسيقى).
///
/// سبب فشل المعادل بصمت: مرشح `equalizer` في libavfilter يرفض أي تردد
/// ≥ نصف معدل العينة ("Invalid frequency and/or width")، وعند رفض مرشح
/// واحد تفشل السلسلة كلها فلا يتغيّر الصوت. لذلك نتجاوز النطاقات العالية
/// حسب معدل عينة الملف الفعلي.
class EqFilter {
  static const List<int> freqs = [
    60, 170, 310, 600, 1000, 3000, 6000, 12000, 14000, 16000
  ];

  /// يعيد أجزاء المرشح (equalizer لكل نطاق + خفض عام لتفادي التشويه).
  static List<String> build(List<double> gains, int sampleRate) {
    final nyquist = (sampleRate <= 0 ? 44100 : sampleRate) / 2.0;
    var maxBoost = 0.0;
    final parts = <String>[];
    for (var i = 0; i < gains.length && i < freqs.length; i++) {
      final g = gains[i];
      if (g.abs() < 0.05) continue;
      if (freqs[i] >= nyquist * 0.9) continue; // فوق نايكويست: تجاوز
      if (g > maxBoost) maxBoost = g;
      parts.add('equalizer=f=${freqs[i]}:t=o:w=1:g=${g.toStringAsFixed(1)}');
    }
    if (parts.isNotEmpty && maxBoost > 0) {
      parts.add('volume=-${maxBoost.toStringAsFixed(1)}dB');
    }
    return parts;
  }

  /// يقرأ قيمة `af` من mpv بعد ضبطها: إن كانت فارغة رغم أننا طلبنا مرشحًا
  /// فمعناه أن mpv رفض السلسلة (مرشح غير مدعوم في libmpv مثلاً).
  /// يظهر الخطأ في شاشة الأخطاء العامة حتى تعرف السبب على الهاتف.
  static Future<void> verify(NativePlayer native, String expected,
      {String tag = 'audio'}) async {
    if (expected.isEmpty) return;
    try {
      final got = (await native.getProperty('af')).trim();
      if (got.isEmpty) {
        debugPrint('[$tag] mpv رفض af: $expected');
        logGlobalError(
            'المعادل لم يُطبَّق: mpv رفض سلسلة المرشحات\n$expected', null);
      }
    } catch (e) {
      debugPrint('[$tag] تعذّر التحقق من af: $e');
    }
  }
}
