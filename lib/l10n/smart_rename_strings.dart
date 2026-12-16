import 'package:flutter/widgets.dart';

/// نصوص ورقة Smart Rename (عربي / إنجليزي / فرنسي).
class SmartRenameStrings {
  final String code;
  const SmartRenameStrings._(this.code);

  static SmartRenameStrings of(BuildContext context) =>
      SmartRenameStrings._(Localizations.localeOf(context).languageCode);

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

  String get title => _t('إعادة تسمية الفيديو', 'Rename Video', 'Renommer la vidéo');
  String get subtitle => _t('إعادة تسمية ذكية', 'Smart Rename', 'Renommage intelligent');
  String get currentName => _t('الاسم الحالي', 'Current name', 'Nom actuel');
  String get newName => _t('الاسم الجديد', 'New name', 'Nouveau nom');
  String get suggestions => _t('اقتراحات ذكية', 'Smart suggestions', 'Suggestions intelligentes');
  String get preview => _t('المعاينة', 'Preview', 'Aperçu');
  String get advanced => _t('خيارات متقدمة', 'Advanced', 'Avancé');
  String extensionLabel(String ext) => _t(
      'الامتداد (الافتراضي: $ext)',
      'Extension (default: $ext)',
      'Extension (par défaut : $ext)');
  String get playingNotice => _t(
      'الملف قيد التشغيل حالياً؛ سيتم إيقاف جلسة المشغل بأمان قبل إعادة التسمية.',
      'This file is currently playing; the player session will be stopped safely before renaming.',
      'Ce fichier est en cours de lecture ; la session sera arrêtée en toute sécurité avant le renommage.');
  String get cancel => _t('إلغاء', 'Cancel', 'Annuler');
  String get rename => _t('إعادة تسمية', 'Rename', 'Renommer');
}
