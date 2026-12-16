import 'package:flutter/widgets.dart';

/// نصوص شاشة إعادة التسمية الجماعية (ar / en / fr).
class BatchRenameStrings {
  final String code;
  const BatchRenameStrings._(this.code);

  static BatchRenameStrings of(BuildContext context) =>
      BatchRenameStrings._(Localizations.localeOf(context).languageCode);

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

  // ── الرأس ──
  String get screenTitle =>
      _t('إعادة تسمية جماعية', 'Batch Rename', 'Renommage par lot');
  String fileCount(int n) => _t('$n ملف', '$n files', '$n fichiers');

  // ── الأنماط ──
  String get patternTvSeries => _t('مسلسل', 'TV Series', 'Série TV');
  String get patternTvSeriesDesc => 'Show - S01E01';

  String get patternNumbered => _t('مرقّم', 'Numbered', 'Numéroté');
  String get patternNumberedDesc => '01 - Name';

  String get patternKeepName =>
      _t('تنظيف فقط', 'Clean only', 'Nettoyer');
  String get patternKeepNameDesc => _t('إزالة النقاط والرموز الزائدة',
      'Remove dots & extra spaces', 'Supprimer points et espaces');

  String get patternCustom => _t('مخصص', 'Custom', 'Personnalisé');
  String get patternCustomDesc =>
      _t('ابنِ نمطك الخاص', 'Build your pattern', 'Construire votre modèle');

  // ── خيارات المسلسل ──
  String get showNameLabel =>
      _t('اسم العمل', 'Show name', 'Nom de la série');
  String get showNameHint => 'Breaking Bad';
  String get showNameHelp => _t(
      'اتركه فارغاً لاستخدام أسماء الملفات الحالية كاسم للعمل.',
      'Leave empty to use current file names as the show title.',
      'Laissez vide pour utiliser les noms de fichiers comme titre.');

  String get seasonLabel => _t('الموسم', 'Season', 'Saison');
  String get startEpisodeLabel =>
      _t('أول حلقة', 'Start EP', 'Début EP');
  String get formatLabel => _t('الصيغة', 'Format', 'Format');
  String get extractEpisodeLabel => _t(
      'كشف رقم الحلقة تلقائياً من الاسم',
      'Detect episode number from file name',
      'Détecter le numéro d\'épisode depuis le nom');
  String get extractEpisodeHelp => _t(
      'يفهم E01 · EP01 · 01x01 · 第01 وغيرها.',
      'Understands E01 · EP01 · 01x01 · 第01 and more.',
      'Reconnaît E01 · EP01 · 01x01 · 第01 etc.');

  String missingEpisodesWarning(int n) => _t(
      '$n ملف بدون رقم حلقة — سيُرقّمون تلقائياً بالترتيب.',
      '$n file(s) without an episode number — they will be numbered in order.',
      '$n fichier(s) sans numéro — numérotés dans l\'ordre.');

  // ── صيغة الحلقة المخصصة ──
  String get formatPresetsLabel =>
      _t('صيغ جاهزة', 'Presets', 'Présélections');
  String get customFormatLabel => _t('صيغة مخصصة (اختياري)',
      'Custom format (optional)', 'Format personnalisé (optionnel)');
  String get customFormatHint => _t(
      'مثال: [S01E01] أو Episode E01 أو S01.E01',
      'e.g. [S01E01] · Episode E01 · S01.E01',
      'ex : [S01E01] · Episode E01 · S01.E01');
  String get customFormatHelp => _t(
      'S01 = موسم · E01 = حلقة · 01x01 · 01. أي نص آخر يبقى كما هو.',
      'S01 = season · E01 = episode · 01x01 · 01. Any other text stays as-is.',
      'S01 = saison · E01 = épisode · 01x01 · 01. Le reste reste identique.');
  String get formatPreviewLabel =>
      _t('سيبدو هكذا:', 'Will look like:', 'Aperçu :');

  // ── خيارات الترقيم ──
  String get startNumberLabel =>
      _t('بداية الترقيم', 'Start number', 'Numéro de départ');
  String get digitsLabel =>
      _t('عدد الأرقام', 'Digits', 'Chiffres');
  String get separatorLabel =>
      _t('الفاصل', 'Separator', 'Séparateur');

  // ── الترتيب ──
  String get sortLabel => _t('الترتيب', 'Sort', 'Trier');
  String get sortAuto => _t('تلقائي', 'Auto', 'Auto');
  String get sortName => _t('الاسم', 'Name', 'Nom');
  String get sortDate => _t('التاريخ', 'Date', 'Date');
  String get sortSize => _t('الحجم', 'Size', 'Taille');

  // ── المعاينة ──
  String get previewTitle => _t('المعاينة', 'Preview', 'Aperçu');
  String get previewEmpty =>
      _t('لا توجد ملفات للمعاينة', 'No files to preview', 'Aucun fichier');
  String get noChange => _t('بدون تغيير', 'No change', 'Aucun changement');
  String get conflictLabel => _t('تعارض', 'Conflict', 'Conflit');
  String get emptyNameLabel => _t('اسم فارغ', 'Empty name', 'Nom vide');
  String get fileExistsLabel =>
      _t('موجود على القرص', 'Already on disk', 'Existe déjà');
  String get duplicateLabel =>
      _t('مكرر في الدفعة', 'Duplicate in batch', 'Doublon');

  // ── محرر العمليات (Custom) ──
  String get addOperation =>
      _t('إضافة عملية', 'Add operation', 'Ajouter une opération');
  String get operationsTitle =>
      _t('العمليات', 'Operations', 'Opérations');
  String get operationsEmpty => _t(
      'لا توجد عمليات. اضغط "إضافة عملية" لبدء البناء.',
      'No operations yet. Tap "Add operation" to start.',
      'Aucune opération. Touchez « Ajouter » pour commencer.');

  // ── أسماء العمليات ──
  String get opPrefix => _t('بادئة', 'Prefix', 'Préfixe');
  String get opPrefixDesc =>
      _t('إضافة نص في البداية', 'Add text at start', 'Ajouter au début');

  String get opSuffix => _t('لاحقة', 'Suffix', 'Suffixe');
  String get opSuffixDesc =>
      _t('إضافة نص في النهاية', 'Add text at end', 'Ajouter à la fin');

  String get opReplace =>
      _t('بحث واستبدال', 'Find & Replace', 'Rechercher & remplacer');
  String get opReplaceDesc =>
      _t('استبدال نص بنص آخر', 'Replace text', 'Remplacer un texte');

  String get opRemove => _t('حذف نص', 'Remove text', 'Supprimer texte');
  String get opRemoveDesc => _t(
      'إزالة مقطع معيّن', 'Remove a specific part', 'Retirer un passage');

  String get opNumbering => _t('ترقيم', 'Numbering', 'Numérotation');
  String get opNumberingDesc => _t('ترقيم تلقائي متسلسل',
      'Sequential auto numbering', 'Numérotation automatique');

  String get opTvSeries =>
      _t('تنسيق حلقة', 'Episode format', 'Format épisode');
  String get opTvSeriesDesc => 'S01E01';

  String get opTrimSpaces =>
      _t('تنظيف المسافات', 'Clean spaces', 'Nettoyer espaces');
  String get opTrimSpacesDesc => _t(
      'إزالة النقاط والمسافات المكررة',
      'Remove dots & extra spaces',
      'Supprimer points et espaces doubles');

  // ── حقول العمليات ──
  String get textLabel => _t('النص', 'Text', 'Texte');
  String get searchLabel => _t('النص المبحوث', 'Find', 'Rechercher');
  String get replaceWithLabel =>
      _t('استبدال بـ', 'Replace with', 'Remplacer par');
  String get numberStartLabel =>
      _t('بداية الرقم', 'Start at', 'Commencer à');
  String get positionLabel => _t('الموضع', 'Position', 'Position');
  String get atStart => _t('في البداية', 'At start', 'Au début');
  String get atEnd => _t('في النهاية', 'At end', 'À la fin');
  String get deleteLabel => _t('حذف', 'Delete', 'Supprimer');

  // ── الأزرار ──
  String get cancel => _t('إلغاء', 'Cancel', 'Annuler');
  String renameAll(int n) =>
      _t('إعادة تسمية ($n)', 'Rename ($n)', 'Renommer ($n)');

  String get confirmTitle =>
      _t('تأكيد إعادة التسمية', 'Confirm rename', 'Confirmer le renommage');

  String confirmBody(int n, int skip) {
    if (skip > 0) {
      return _t(
          'ستُعاد تسمية $n ملف، وسيُتخطى $skip لوجود تعارض.',
          '$n file(s) will be renamed, $skip will be skipped due to conflicts.',
          '$n fichier(s) seront renommés, $skip seront ignorés (conflits).');
    }
    return _t(
        'ستُعاد تسمية $n ملف. لا يمكن التراجع بعد التأكيد.',
        '$n file(s) will be renamed. This cannot be undone.',
        '$n fichier(s) seront renommés. Action irréversible.');
  }

  String get confirm => _t('تأكيد', 'Confirm', 'Confirmer');

  // ── النتيجة ──
  String get errorsTitle =>
      _t('أخطاء إعادة التسمية', 'Rename errors', 'Erreurs de renommage');
  String get ok => _t('حسناً', 'OK', 'OK');
  String resultMessage(int ok, int fail) => _t(
      'نجح: $ok · فشل: $fail',
      'Succeeded: $ok · Failed: $fail',
      'Réussis : $ok · Échoués : $fail');

  // ── أوراق الاختيار والحوارات ──
  String get sheetPatternTitle =>
      _t('اختر نمط التسمية', 'Select Rename Pattern', 'Choisir le modèle');
  String get sheetSortTitle =>
      _t('ترتيب الملفات', 'Sort Files', 'Trier les fichiers');
  String get sheetFormatTitle =>
      _t('صيغة الاسم', 'Name Format', 'Format du nom');
  String get tagIncDesc => _t('رقم تسلسلي (01، 02، 03...)',
      'Sequential number (01, 02, 03...)', 'Numéro séquentiel (01, 02, 03...)');
  String get tagSeasonEpisodeDesc => _t('الموسم والحلقة (S01 - E01)',
      'Season and Episode (S01 - E01)', 'Saison et épisode (S01 - E01)');
  String get tagCustomTitle => _t('مخصص...', 'Custom...', 'Personnalisé...');
  String get tagCustomDesc => _t('اكتب صيغتك الخاصة', 'Write your own format',
      'Écrivez votre propre format');
  String get customFormatDialogTitle =>
      _t('صيغة مخصصة', 'Custom Format', 'Format personnalisé');
  String get customFormatDialogHint =>
      _t('مثال: S01E01', 'e.g., S01E01', 'ex : S01E01');
  String get customFormatDialogHelp => _t(
      'استخدم <Season> للموسم و<Episode> للحلقة و<Inc Nr> للتسلسل',
      'Use <Season> for season, <Episode> for episode, <Inc Nr> for sequence',
      'Utilisez <Season> pour la saison, <Episode> pour l\'épisode, <Inc Nr> pour la séquence');
  String get showNameEnterHint => _t('اكتب اسم المسلسل هنا...',
      'Enter show name here...', 'Saisissez le nom de la série...');
  String get patternTooltip =>
      _t('نمط التسمية', 'Rename Pattern', 'Modèle de nom');
  String get undo => _t('تراجع', 'Undo', 'Annuler');
  String get save => _t('حفظ', 'Save', 'Enregistrer');
}
