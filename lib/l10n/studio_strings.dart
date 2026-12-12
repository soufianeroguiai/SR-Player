import 'package:flutter/widgets.dart';

/// نصوص شاشة "دمج الترجمة" (عربي / إنجليزي / فرنسي).
class StudioStrings {
  final String code;
  const StudioStrings._(this.code);
  static StudioStrings of(BuildContext c) =>
      StudioStrings._(Localizations.localeOf(c).languageCode);

  String _t(String ar, String en, String fr) =>
      code == 'ar' ? ar : (code == 'fr' ? fr : en);

  static const languages = <String, String>{
    'ara': 'العربية',
    'eng': 'English',
    'fra': 'Français',
    'spa': 'Español',
    'deu': 'Deutsch',
    'ita': 'Italiano',
    'tur': 'Türkçe',
    'por': 'Português',
    'rus': 'Русский',
    'jpn': '日本語',
    'kor': '한국어',
    'zho': '中文',
    'und': 'Undetermined',
  };

  // ── أقسام ──
  String get title => _t('دمج الترجمة', 'Merge subtitles', 'Fusionner les sous-titres');
  String get secVideos => _t('الفيديو والترجمات', 'Video & subtitles', 'Vidéo et sous-titres');
  String get secType => _t('نوع الدمج', 'Merge type', 'Type de fusion');
  String get secSettings => _t('الإعدادات', 'Settings', 'Réglages');
  String get secOutput => _t('الإخراج', 'Output', 'Sortie');
  String get secSummary => _t('الملخص', 'Summary', 'Résumé');

  // ── الفيديو والمسارات ──
  String get addSubtitle => _t('إضافة ترجمة', 'Add subtitle', 'Ajouter un sous-titre');
  String get noTracks => _t('لم تُضف ترجمة بعد', 'No subtitle added yet', 'Aucun sous-titre ajouté');
  String get trackLang => _t('اللغة', 'Language', 'Langue');
  String get trackTitle => _t('اسم المسار', 'Track name', 'Nom de la piste');
  String get trackDefault => _t('مسار افتراضي', 'Default track', 'Piste par défaut');
  String get trackForced => _t('إجباري (Forced)', 'Forced', 'Forcé');
  String get encoding => _t('الترميز', 'Encoding', 'Encodage');
  String get cantRead => _t('تعذّر قراءة الملف', 'Could not read the file', 'Lecture impossible');
  String get alreadyAdded => _t('هذا الملف مضاف مسبقاً', 'Already added', 'Déjà ajouté');
  String get warnAssMp4 => _t('ASS داخل MP4 يتحوّل لنص بسيط وتضيع تنسيقاته', 'ASS inside MP4 becomes plain text (styling is lost)', 'ASS dans MP4 devient du texte simple');
  String get dragHint => _t('اسحب المقبض لإعادة الترتيب', 'Drag the handle to reorder', 'Faites glisser pour réordonner');
  String lines(int n) => _t('$n سطر', '$n lines', '$n lignes');
  String get done => _t('تم', 'Done', 'OK');

  // ── نوع الدمج ──
  String get softTitle => _t('ترجمة قابلة للإيقاف (Soft)', 'Switchable subtitles (Soft)', 'Sous-titres désactivables (Soft)');
  String get softB1 => _t('تُضاف كمسار داخلي ويمكن إيقافها وتغيير لغتها من المشغّل', 'Added as a track; toggle or switch language in the player', 'Ajoutés comme piste; activables dans le lecteur');
  String get softB2 => _t('بلا إعادة ترميز: جودة الفيديو والصوت كما هي وسرعة عالية', 'No re-encoding: original quality and fast', 'Sans réencodage : qualité intacte et rapide');
  String get softB3 => _t('يدعم عدة مسارات ولغات في ملف واحد', 'Supports several tracks and languages in one file', 'Plusieurs pistes et langues dans un fichier');
  String get hardTitle => _t('حرق الترجمة في الصورة (Hard)', 'Burned-in subtitles (Hard)', 'Sous-titres incrustés (Hard)');
  String get hardB1 => _t('تصبح جزءاً دائماً من الصورة وتظهر في أي مشغّل', 'Permanently part of the picture, shown in any player', "Intégrés à l'image, visibles partout");
  String get hardB2 => _t('تعيد ترميز الفيديو: أبطأ وقد تتغيّر الجودة والحجم', 'Re-encodes the video: slower, quality/size change', 'Réencode la vidéo : plus lent');
  String get hardWarn => _t('لن تستطيع إيقاف الترجمة بعد الحرق. تُحرق الترجمة الافتراضية فقط.', 'You cannot turn the subtitles off afterwards. Only the default track is burned.', 'Impossible de désactiver ensuite. Seule la piste par défaut est incrustée.');
  String get recommended => _t('موصى به', 'Recommended', 'Recommandé');

  // ── إعدادات Soft ──
  String get container => _t('الحاوية', 'Container', 'Conteneur');
  String get mkvNote => _t('MKV: أوسع دعماً للمسارات والصيغ (ASS وغيرها)', 'MKV: widest support for tracks and formats (ASS etc.)', 'MKV : le plus large support (ASS, etc.)');
  String get mp4Note => _t('MP4: توافق أفضل مع بعض الأجهزة، والترجمة تُحوَّل لنص بسيط', 'MP4: better device compatibility; subtitles become plain text', 'MP4 : meilleure compatibilité ; texte simple');
  String get keepOriginal => _t('الاحتفاظ بترجمات الفيديو الأصلية', 'Keep the video\'s original subtitles', 'Conserver les sous-titres d\'origine');
  String get delay => _t('تأخير / تقديم الترجمة', 'Subtitle delay', 'Décalage des sous-titres');
  String get delayHint => _t('موجب: تتأخر الترجمة · سالب: تتقدّم', 'Positive: later · Negative: earlier', 'Positif : plus tard · Négatif : plus tôt');
  String get reset => _t('تصفير', 'Reset', 'Réinitialiser');

  // ── إعدادات Hard ──
  String get preview => _t('معاينة', 'Preview', 'Aperçu');
  String get previewSample => _t('نموذج الترجمة · Sample text', 'Sample text · نموذج', 'Texte exemple · Sample');
  String get fontSize => _t('حجم الخط', 'Font size', 'Taille');
  String get textColor => _t('لون النص', 'Text colour', 'Couleur');
  String get outline => _t('سمك الحدود', 'Outline', 'Contour');
  String get shadow => _t('ظل', 'Shadow', 'Ombre');
  String get box => _t('خلفية خلف النص', 'Background box', 'Fond derrière le texte');
  String get boxOpacity => _t('شفافية الخلفية', 'Box opacity', 'Opacité du fond');
  String get position => _t('الموضع', 'Position', 'Position');
  String get posBottom => _t('أسفل', 'Bottom', 'Bas');
  String get posTop => _t('أعلى', 'Top', 'Haut');
  String get margin => _t('الهامش', 'Margin', 'Marge');
  String get font => _t('الخط', 'Font', 'Police');
  String get fontArabic => _t('عربي (Naskh)', 'Arabic (Naskh)', 'Arabe (Naskh)');
  String get fontSans => _t('Sans', 'Sans', 'Sans');
  String get quality => _t('جودة الإخراج', 'Output quality', 'Qualité');
  String get qHigh => _t('عالية', 'High', 'Haute');
  String get qBalanced => _t('متوازنة', 'Balanced', 'Équilibrée');
  String get qSmall => _t('أصغر حجماً', 'Smaller', 'Plus petit');
  String get codec => _t('ترميز الفيديو', 'Video codec', 'Codec vidéo');
  String get codecH264 => 'H.264';
  String get codecMpeg4 => _t('MPEG-4 (احتياطي)', 'MPEG-4 (fallback)', 'MPEG-4 (secours)');

  // ── الإخراج ──
  String get outName => _t('اسم الملف الناتج', 'Output file name', 'Nom du fichier');
  String get outTemplate => _t('قالب الاسم ({name} = اسم الفيديو)', 'Name template ({name} = video name)', 'Modèle ({name} = nom de la vidéo)');
  String get saveTo => _t('الحفظ في', 'Save to', 'Enregistrer dans');
  String get saveToValue => _t('المعرض › Movies/SR Player', 'Gallery › Movies/SR Player', 'Galerie › Movies/SR Player');
  String get keepOriginalNote => _t('يبقى الفيديو الأصلي كما هو ولا يُستبدل', 'The original video is kept untouched', "La vidéo d'origine reste intacte");
  String get freeSpace => _t('المساحة المتاحة', 'Free space', 'Espace libre');
  String get needSpace => _t('المطلوبة تقريباً', 'Needed (approx.)', 'Nécessaire (approx.)');
  String get notEnoughSpace => _t('المساحة المتاحة غير كافية', 'Not enough free space', 'Espace insuffisant');
  String get nameExists => _t('يوجد ملف بنفس الاسم في مكتبتك؛ سيُضاف رقم تلقائياً', 'A file with this name exists; a number will be added', 'Un fichier du même nom existe ; un numéro sera ajouté');

  // ── الملخص ──
  String sumVideos(int n) => _t('$n فيديو', '$n video(s)', '$n vidéo(s)');
  String sumTracks(int n) => _t('$n مسار ترجمة', '$n subtitle track(s)', '$n piste(s)');
  String get sumType => _t('النوع', 'Type', 'Type');
  String get sumFormat => _t('الصيغة', 'Format', 'Format');
  String get sumLangs => _t('اللغات', 'Languages', 'Langues');
  String get typeSoft => 'Soft';
  String get typeHard => 'Hard';

  // ── أسفل الشاشة ──
  String get startMerge => _t('ابدأ الدمج', 'Start merge', 'Démarrer la fusion');
  String get needTracks => _t('أضف ترجمة لكل فيديو أولاً', 'Add a subtitle to every video first', "Ajoutez d'abord un sous-titre à chaque vidéo");

  // ── التقدم ──
  String get merging => _t('جارٍ الدمج', 'Merging', 'Fusion en cours');
  String fileOf(int i, int n) => _t('ملف $i من $n', 'File $i of $n', 'Fichier $i sur $n');
  String get elapsed => _t('المنقضي', 'Elapsed', 'Écoulé');
  String get remaining => _t('المتبقي', 'Remaining', 'Restant');
  String get approx => _t('النسبة تقريبية', 'Progress is approximate', 'Progression approximative');
  String get cancel => _t('إلغاء العملية', 'Cancel', 'Annuler');
  String get cancelling => _t('جارٍ الإلغاء…', 'Cancelling…', 'Annulation…');
  String get waiting => _t('بالانتظار', 'Waiting', 'En attente');
  String get cancelConfirm => _t('إلغاء العملية؟ ستُحذف الملفات المؤقتة ويبقى الأصل كما هو.', 'Cancel? Temporary files are removed; originals stay untouched.', 'Annuler ? Les fichiers temporaires seront supprimés.');
  String get keepGoing => _t('متابعة الدمج', 'Keep merging', 'Continuer');

  // ── النتيجة ──
  String get doneTitle => _t('اكتمل الدمج', 'Merge complete', 'Fusion terminée');
  String doneSummary(int ok, int fail) => fail == 0
      ? _t('نجح دمج $ok', '$ok merged successfully', '$ok fusionné(s)')
      : _t('نجح $ok · فشل $fail', '$ok succeeded · $fail failed', '$ok réussi(s) · $fail échec(s)');
  String get openVideo => _t('فتح الفيديو', 'Open video', 'Ouvrir la vidéo');
  String get viewLibrary => _t('عرض في المكتبة', 'View in library', 'Voir dans la bibliothèque');
  String get mergeAnother => _t('دمج آخر', 'Merge another', 'Autre fusion');
  String get stCancelled => _t('أُلغي', 'Cancelled', 'Annulé');
  String get errFfmpeg => _t('فشل الدمج. قد لا تدعم حزمة ffmpeg هذا النوع، جرّب Soft مع MKV.', 'Merge failed. This ffmpeg build may not support it; try Soft with MKV.', 'Échec. Essayez Soft avec MKV.');
  String get errSave => _t('تعذّر حفظ الملف في المعرض', 'Could not save to gallery', "Impossible d'enregistrer dans la galerie");
  String get errVerify => _t('الملف الناتج غير سليم فلم يُحفظ', 'Output looks invalid; not saved', 'Fichier invalide, non enregistré');
  String get containerChanged => _t('حُفظ بصيغة MKV لأن MP4 لا يدعم هذه المسارات', 'Saved as MKV because MP4 cannot hold these tracks', 'Enregistré en MKV (MP4 non compatible)');
}
