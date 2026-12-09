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
