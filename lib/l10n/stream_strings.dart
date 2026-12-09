import 'package:flutter/widgets.dart';

/// نصوص ميزتَي "تشغيل رابط" و"وضع الصوت فقط" (عربي / إنجليزي / فرنسي).
/// مكتوبة هنا مباشرة حتى لا يلزم إعادة توليد ملفات l10n.
class StreamStrings {
  final String code;
  const StreamStrings._(this.code);

  static StreamStrings of(BuildContext context) =>
      StreamStrings._(Localizations.localeOf(context).languageCode);

  String _t(String ar, String en, String fr) {
    switch (code) {
      case 'ar':
        return ar;
      case 'fr':
        return fr;
      default:
        return en;
    }
  }

  // ── تشغيل رابط ──
  String get title => _t('تشغيل رابط', 'Play network stream', 'Lire un flux réseau');
  String get hint => _t('الصق رابط الفيديو', 'Paste video URL', "Collez l'URL de la vidéo");
  String get paste => _t('لصق', 'Paste', 'Coller');
  String get play => _t('تشغيل', 'Play', 'Lire');
  String get cancel => _t('إلغاء', 'Cancel', 'Annuler');
  String get recent => _t('روابط سابقة', 'Recent links', 'Liens récents');
  String get invalidUrl => _t(
      'رابط غير صالح (http / https / rtsp / rtmp)',
      'Invalid link (http / https / rtsp / rtmp)',
      'Lien invalide (http / https / rtsp / rtmp)');

  // ── قص مقطع / GIF ──
  String get clipSaveVideo => _t('حفظ المقطع (A→B)', 'Save clip (A→B)', "Enregistrer l'extrait (A→B)");
  String get clipSaveGif => _t('حفظ كـ GIF', 'Save as GIF', 'Enregistrer en GIF');
  String get clipExporting => _t('جارٍ التصدير…', 'Exporting…', 'Exportation…');
  String get clipSavedVideo => _t('تم حفظ المقطع في المعرض', 'Clip saved to gallery', 'Extrait enregistré dans la galerie');
  String get clipSavedGif => _t('تم حفظ الـ GIF في المعرض', 'GIF saved to gallery', 'GIF enregistré dans la galerie');
  String get clipFailed => _t('فشل تصدير المقطع', 'Clip export failed', "Échec de l'exportation");
  String get clipNeedPoints => _t('حدّد النقطتين A و B أولاً', 'Set points A and B first', "Définissez d'abord les points A et B");
  String get clipGifLimited => _t('الـ GIF محدود بـ 15 ثانية، قُصّ المقطع', 'GIF is limited to 15 s, clip was trimmed', 'GIF limité à 15 s, extrait raccourci');

  // ── وضع الصوت فقط ──
  String get audioOnlyTitle => _t('وضع الصوت فقط', 'Audio only', 'Audio uniquement');
  String get audioOnlyDesc => _t(
      'إيقاف عرض الفيديو وتوفير البطارية',
      'Stop video output and save battery',
      'Désactive la vidéo pour économiser la batterie');
  String get audioOnlyHint => _t(
      'وضع الصوت فقط — يمكنك قفل الشاشة',
      'Audio only — you can lock the screen',
      "Audio uniquement — vous pouvez verrouiller l'écran");
}
