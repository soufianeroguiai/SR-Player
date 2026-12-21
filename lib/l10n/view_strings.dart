import 'package:flutter/widgets.dart';

/// نصوص أوراق الترتيب والعرض (عربي / إنجليزي / فرنسي).
class ViewStrings {
  final String code;
  const ViewStrings._(this.code);

  static ViewStrings of(BuildContext context) =>
      ViewStrings._(Localizations.localeOf(context).languageCode);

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

  String get sortTitle => _t('الترتيب', 'Sort', 'Trier');
  String get viewTitle => _t('العرض', 'View', 'Affichage');
  String get ascending => _t('تصاعدي', 'Ascending', 'Croissant');
  String get descending => _t('تنازلي', 'Descending', 'Décroissant');
  String get list => _t('قائمة', 'List', 'Liste');
  String get grid => _t('شبكة', 'Grid', 'Grille');
  String get columns => _t('عدد الأعمدة', 'Columns', 'Colonnes');
  String get columns2 => _t('2', '2', '2');
  String get columns3 => _t('3 · مضغوط', '3 · Compact', '3 · Compact');
  String get fieldName => _t('الاسم', 'Name', 'Nom');
  String get fieldDate => _t('التاريخ', 'Date', 'Date');
  String get fieldDuration => _t('المدة', 'Duration', 'Durée');
  String get fieldSize => _t('الحجم', 'Size', 'Taille');
  String get fieldType => _t('النوع', 'Type', 'Type');
  String get fieldDefault => _t('الافتراضي', 'Default', 'Par défaut');
  String get fieldArtist => _t('الفنان', 'Artist', 'Artiste');
  String get fieldAlbum => _t('الألبوم', 'Album', 'Album');
  String get fieldFolder => _t('المجلد', 'Folder', 'Dossier');
  String get fieldCount => _t('عدد الفيديوهات', 'Video count', 'Nombre de vidéos');
}
