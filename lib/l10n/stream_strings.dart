import 'package:flutter/widgets.dart';

/// نصوص ميزات Stream (عربي / إنجليزي / فرنسي).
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
  String get title =>
      _t('تشغيل رابط', 'Play network stream', 'Lire un flux réseau');
  String get hint =>
      _t('الصق رابط الفيديو', 'Paste video URL', "Collez l'URL de la vidéo");
  String get paste => _t('لصق', 'Paste', 'Coller');
  String get play => _t('تشغيل', 'Play', 'Lire');
  String get cancel => _t('إلغاء', 'Cancel', 'Annuler');
  String get recent => _t('روابط سابقة', 'Recent links', 'Liens récents');
  String get invalidUrl => _t(
      'رابط غير صالح (http / https / rtsp / rtmp)',
      'Invalid link (http / https / rtsp / rtmp)',
      'Lien invalide (http / https / rtsp / rtmp)');

  // ── قص مقطع / GIF ──
  String get clipSaveVideo =>
      _t('حفظ المقطع (A→B)', 'Save clip (A→B)', "Enregistrer l'extrait (A→B)");
  String get clipSaveGif =>
      _t('حفظ كـ GIF', 'Save as GIF', 'Enregistrer en GIF');
  String get clipExporting => _t('جارٍ التصدير…', 'Exporting…', 'Exportation…');
  String get clipSavedVideo => _t('تم حفظ المقطع في المعرض',
      'Clip saved to gallery', 'Extrait enregistré dans la galerie');
  String get clipSavedGif => _t('تم حفظ الـ GIF في المعرض',
      'GIF saved to gallery', 'GIF enregistré dans la galerie');
  String get clipFailed =>
      _t('فشل تصدير المقطع', 'Clip export failed', "Échec de l'exportation");
  String get clipNeedPoints => _t('حدّد النقطتين A و B أولاً',
      'Set points A and B first', "Définissez d'abord les points A et B");
  String get clipGifLimited => _t(
      'الـ GIF محدود بـ 15 ثانية، قُصّ المقطع',
      'GIF is limited to 15 s, clip was trimmed',
      'GIF limité à 15 s, extrait raccourci');

  // ── محرر القص / GIF ──
  String get menuCut => _t('قص الفيديو', 'Trim video', 'Couper la vidéo');
  String get menuGif => _t('استخراج GIF', 'Extract GIF', 'Extraire un GIF');
  String get setStartHere => _t('البداية هنا', 'Start here', 'Début ici');
  String get setEndHere => _t('النهاية هنا', 'End here', 'Fin ici');
  String get lengthLabel => _t('المدة', 'Length', 'Durée');
  String get gifMaxHint => _t('الحد الأقصى 15 ثانية', 'max 15 s', 'max 15 s');
  String get gifQuality => _t('جودة GIF', 'GIF quality', 'Qualité GIF');
  String get qLow => _t('منخفضة', 'Low', 'Basse');
  String get qMid => _t('متوسطة', 'Medium', 'Moyenne');
  String get qHigh => _t('عالية', 'High', 'Haute');
  String get accurateCut =>
      _t('قص دقيق (أبطأ)', 'Accurate cut (slower)', 'Coupe précise (plus lent)');
  String get accurateHint => _t(
      'إعادة ترميز: يبدأ المقطع تماماً عند النقطة. بدونه يكون فورياً بلا فقد جودة',
      'Re-encodes so the clip starts exactly at the point. Off = instant, lossless',
      'Réencode pour démarrer exactement au point. Désactivé = instantané, sans perte');
  String get saveToGallery =>
      _t('حفظ في المعرض', 'Save to gallery', 'Enregistrer dans la galerie');

  // ── صوتيات ──
  String get menuTrimAudio =>
      _t('قص جزء من الأغنية', 'Trim song', 'Couper le morceau');
  String get menuRingtone =>
      _t('تعيين كنغمة رنين', 'Set as ringtone', 'Définir comme sonnerie');
  String get menuToMusic =>
      _t('تحويل إلى موسيقى', 'Convert to music', 'Convertir en musique');
  String get saveToMusic =>
      _t('حفظ في الموسيقى', 'Save to music', 'Enregistrer dans la musique');
  String get savedToMusic => _t('تم الحفظ في مجلد Music/SR Player',
      'Saved to Music/SR Player', 'Enregistré dans Music/SR Player');
  String get audioQuality =>
      _t('جودة الصوت', 'Audio quality', 'Qualité audio');
  String get ringtoneHint => _t('الحد الأقصى 40 ثانية (يُفضّل 30)',
      'max 40 s (30 recommended)', 'max 40 s (30 conseillé)');
  String get typeRingtone => _t('رنين', 'Ringtone', 'Sonnerie');
  String get typeNotification =>
      _t('إشعار', 'Notification', 'Notification');
  String get typeAlarm => _t('منبّه', 'Alarm', 'Alarme');
  String setAs(String kind) {
    switch (kind) {
      case 'notification':
        return _t('تعيين كنغمة إشعار', 'Set as notification sound',
            'Définir comme son de notification');
      case 'alarm':
        return _t('تعيين كنغمة منبّه', 'Set as alarm sound',
            "Définir comme son d'alarme");
      default:
        return _t('تعيين كنغمة رنين', 'Set as ringtone',
            'Définir comme sonnerie');
    }
  }

  String get ringtoneDone => _t('تم تعيين النغمة بنجاح',
      'Sound set successfully', 'Son défini avec succès');
  String get ringtoneFailed => _t('تعذّر تعيين النغمة',
      'Could not set the sound', 'Impossible de définir le son');
  String get permTitle => _t('إذن تعديل إعدادات النظام',
      'Modify system settings', 'Modifier les paramètres système');
  String get permBody => _t(
      'لتعيين النغمة يحتاج التطبيق إذن "تعديل إعدادات النظام". افتح الإعدادات وفعّل الإذن ثم ارجع واضغط الزر مرة أخرى.',
      'Setting a ringtone needs the "Modify system settings" permission. Open settings, allow it, then come back and tap the button again.',
      'Pour définir une sonnerie, autorisez « Modifier les paramètres système », puis revenez et appuyez à nouveau.');
  String get openSettings =>
      _t('فتح الإعدادات', 'Open settings', 'Ouvrir les paramètres');

  // ── دمج الترجمة مع الفيديو ──
  String get menuMergeSubs => _t('دمج ترجمة مع الفيديو',
      'Merge subtitles into video', 'Fusionner des sous-titres');
  String get noSubtitle => _t('لم يتم اختيار ترجمة',
      'No subtitle selected', 'Aucun sous-titre choisi');
  String get pickSubtitle => _t('اختيار', 'Pick', 'Choisir');
  String get encodingLabel => _t('الترميز', 'Encoding', 'Encodage');
  String get previewEmpty => _t(
      'تعذّر قراءة الترجمة. جرّب ترميزاً آخر.',
      'Could not read the subtitle. Try another encoding.',
      'Lecture impossible. Essayez un autre encodage.');
  String get delayLabel =>
      _t('تأخير الترجمة', 'Subtitle delay', 'Décalage des sous-titres');
  String get modeSoft =>
      _t('مسار ترجمة', 'Subtitle track', 'Piste de sous-titres');
  String get modeBurn => _t('مدموجة بالصورة', 'Burned in', 'Incrustés');
  String get modeSoftHint => _t(
      'سريع وبلا فقد جودة، ويمكن إيقاف الترجمة من المشغّل',
      'Fast, lossless, and can be turned off in the player',
      'Rapide, sans perte, désactivable dans le lecteur');
  String get modeBurnHint => _t(
      'تُرسم على الصورة نفسها وتظهر في أي مشغّل (إعادة ترميز أبطأ)',
      'Drawn onto the picture so it shows in any player (slower re-encode)',
      "Dessinés dans l'image, visibles partout (réencodage plus lent)");
  String get langLabel => _t('اللغة', 'Language', 'Langue');
  String get langAr => _t('العربية', 'Arabic', 'Arabe');
  String get mergeAction =>
      _t('دمج وحفظ', 'Merge & save', 'Fusionner et enregistrer');
  String get mergeDone => _t('تم حفظ الفيديو مع الترجمة في المعرض',
      'Video with subtitles saved to gallery',
      'Vidéo avec sous-titres enregistrée dans la galerie');
  String get mergeFailed =>
      _t('فشل دمج الترجمة', 'Subtitle merge failed', 'Échec de la fusion');

  String get modeFullCtrl =>
      _t('تحكم كامل (MKV)', 'Full control (MKV)', 'Contrôle complet (MKV)');
  String get modeCompat => _t(
      'توافق عالٍ (MP4)', 'Max compatibility (MP4)', 'Compatibilité max (MP4)');
  String get modeFullCtrlHint => _t(
      'يفتح المشغّل كل خيارات الترجمة: تكبير الخط، تغيير اللون، إيقاف/تشغيل. صوت الفيديو لا يُمسّ إطلاقاً (copy).',
      'Unlocks all subtitle options: font size, color, on/off. Audio is untouched (copy).',
      'Toutes les options de sous-titres : taille, couleur, activer/désactiver. Audio intact (copie).');
  String get modeCompatHint => _t(
      'يعمل على أجهزة قديمة. لا يمكن تكبير الخط. صوت الفيديو لا يُمسّ إطلاقاً (copy).',
      'Works on older devices. Font size cannot be changed. Audio is untouched (copy).',
      'Fonctionne sur les anciens appareils. Taille non modifiable. Audio intact (copie).');

  // ── دمج دفعي ──
  String get batchMergeTitle =>
      _t('دمج ترجمات السلسلة', 'Batch subtitle merge', 'Fusion par lot');
  String get batchMergeNoSub =>
      _t('لا توجد ترجمة', 'No subtitle', 'Aucun sous-titre');
  String batchMergeIntro(int withSub, int total) => _t(
      '$withSub من $total حلقة لها ترجمة مطابقة',
      '$withSub of $total episodes have matching subtitles',
      '$withSub sur $total épisodes ont des sous-titres');
  String batchMergeStart(int n) => _t(
      'بدء الدمج ($n حلقة)',
      'Start merge ($n episodes)',
      'Démarrer ($n épisodes)');
  String get batchMergeCancel => _t('إلغاء', 'Cancel', 'Annuler');
  String get batchMergeDone =>
      _t('اكتمل الدمج', 'Merge complete', 'Fusion terminée');
  String batchMergeSummary(int ok, int fail) => _t(
      'نجح: $ok  ·  فشل: $fail',
      'Succeeded: $ok  ·  Failed: $fail',
      'Réussis : $ok  ·  Échoués : $fail');
  String get batchMergeOk => _t('حسناً', 'OK', 'OK');
  String get batchMergeCancelled =>
      _t('تم الإلغاء', 'Cancelled', 'Annulé');

  String get batchSelectAll =>
      _t('تحديد الكل', 'Select all', 'Tout sélectionner');
  String get batchSelectNone =>
      _t('إلغاء التحديد', 'Deselect all', 'Tout désélectionner');
  String batchSelectedCount(int selected, int total) => _t(
      '$selected من $total محدد',
      '$selected of $total selected',
      '$selected sur $total sélectionnés');

  // ── إضافات تحسينات ──
  String batchEstimateSize(String size) => _t(
      'الحجم المتوقع: ~$size',
      'Estimated size: ~$size',
      'Taille estimée : ~$size');
  String batchMergeSavedTo(String dir) => _t(
      'حُفظت في: $dir', 'Saved to: $dir', 'Enregistré dans : $dir');
  String get batchEtaLabel => _t('متبقي', 'Remaining', 'Restant');
  String batchEtaSeconds(int s) => _t('~$s ث', '~$s s', '~$s s');
  String batchEtaMinutes(int m) => _t('~$m دقيقة', '~$m min', '~$m min');
  String get batchBurnWarningTitle =>
      _t('تحذير: حرق طويل', 'Warning: long burn', 'Attention : gravure longue');
  String batchBurnWarningBody(int count, int minutes) => _t(
      'ستُعاد ترميز $count حلقة. المتوقع ~$minutes دقيقة. تأكد من:\n• المساحة كافية\n• الجهاز متصل بالشاحن\n• لن تحتاج الجهاز خلال هذه الفترة',
      'You are about to re-encode $count episodes. Estimated ~$minutes minutes. Please ensure:\n• Enough storage\n• Device is charging\n• You won\'t need the device during this time',
      'Vous allez réencoder $count épisodes. Estimation ~$minutes minutes. Assurez-vous que :\n• Espace suffisant\n• Appareil en charge\n• Vous n\'aurez pas besoin de l\'appareil');
  String get batchBurnWarningConfirm =>
      _t('متابعة', 'Continue', 'Continuer');

  // ── شاشة مجلد الملفات (FolderFilesScreen) ──
  String get batchRenameAction =>
      _t('إعادة تسمية', 'Rename', 'Renommer');
  String batchMergeAction(int n) => _t(
      'دمج ($n)', 'Merge ($n)', 'Fusionner ($n)');
  String get batchRenameTitle =>
      _t('إعادة تسمية جماعية', 'Batch rename', 'Renommage par lot');
  String get renamePatternLabel =>
      _t('نمط الاسم', 'Name pattern', 'Modèle de nom');
  String get renamePatternHelp => _t(
      'المتغيرات: {name} الاسم، {n} رقم، {n:02d} رقم مع صفر، {season} الموسم، {episode} الحلقة',
      'Variables: {name} name, {n} number, {n:02d} padded, {season}, {episode}',
      'Variables : {name} nom, {n} numéro, {n:02d} complété, {season}, {episode}');
  String get presetKeepName =>
      _t('إبقاء الاسم', 'Keep name', 'Garder le nom');
  String get presetNumberedName =>
      _t('رقم - اسم', 'Number - Name', 'Numéro - Nom');
  String get presetSeasonEpisode =>
      _t('موسم-حلقة', 'Season-Episode', 'Saison-Épisode');
  String get presetNameNumbered =>
      _t('اسم - رقم', 'Name - Number', 'Nom - Numéro');
  String get renameBatchApply => _t('تطبيق', 'Apply', 'Appliquer');
  String renameBatchDone(int n) => _t(
      'تمت إعادة تسمية $n ملف',
      '$n file(s) renamed',
      '$n fichier(s) renommé(s)');
  String renameBatchPartial(int ok, int fail) => _t(
      'نجح: $ok · فشل: $fail',
      'Succeeded: $ok · Failed: $fail',
      'Réussis : $ok · Échoués : $fail');
  String get renameBatchErrorsTitle =>
      _t('أخطاء إعادة التسمية', 'Rename errors', 'Erreurs de renommage');
  String renameBatchConflictWarning(int n) => _t(
      '$n تعارض في الأسماء. غيّر النمط أو ألغِ بعض الملفات.',
      '$n name conflict(s). Adjust the pattern or deselect files.',
      '$n conflit(s) de noms. Changez le modèle ou désélectionnez.');

  // ── ربط تلقائي ──
  String get autoPairShort => _t('ربط تلقائي', 'Auto-pair', 'Auto-associer');
  String get autoPairTitle =>
      _t('ربط الترجمة بالفيديو', 'Pair subtitles with videos', 'Associer les sous-titres');
  String autoPairIntro(int n) => _t(
      'سيتم إعادة تسمية $n ملف ترجمة لتطابق أسماء فيديوهاتها.',
      '$n subtitle file(s) will be renamed to match their video names.',
      '$n fichier(s) de sous-titres seront renommés pour correspondre aux vidéos.');
  String get autoPairApply => _t('تطبيق', 'Apply', 'Appliquer');
  String get autoPairNone => _t(
      'لا توجد فيديوهات وتراجم متاحة للربط.',
      'No videos/subtitles available to pair.',
      'Aucune vidéo/sous-titre à associer.');
  String get autoPairAllMatched => _t(
      'كل الترجمات مطابقة بالفعل.',
      'All subtitles already match.',
      'Tous les sous-titres correspondent déjà.');
  String autoPairDone(int n) => _t(
      'تم ربط $n ملف ترجمة',
      '$n subtitle(s) paired',
      '$n sous-titre(s) associé(s)');

  // ── شاشة المجلد ──
  String get folderEmpty =>
      _t('المجلد فارغ', 'Folder is empty', 'Dossier vide');
  String get folderEmptyHint => _t(
      'لا توجد فيديوهات أو ترجمات في هذا المجلد.',
      'No videos or subtitles in this folder.',
      'Aucune vidéo ni sous-titre dans ce dossier.');
  String get sortByName => _t('الاسم', 'Name', 'Nom');
  String get sortByDate => _t('التاريخ', 'Date', 'Date');
  String get sortBySize => _t('الحجم', 'Size', 'Taille');
  String get sortByKind => _t('النوع', 'Kind', 'Type');

  // ── دمج/حذف من الشاشة ──
  String get mergeNoVideosSelected => _t(
      'لم تختر فيديو للدمج',
      'No videos selected for merge',
      'Aucune vidéo sélectionnée');
  String get deleteSelectedTitle =>
      _t('حذف المحدد', 'Delete selected', 'Supprimer sélection');
  String deleteSelectedBody(int n) => _t(
      'حذف $n ملف إلى سلة المهملات؟',
      'Move $n file(s) to trash?',
      'Déplacer $n fichier(s) vers la corbeille ?');
  String deleteSelectedDone(int n) => _t(
      'نُقل $n ملف إلى سلة المهملات',
      '$n file(s) moved to trash',
      '$n fichier(s) déplacé(s) vers la corbeille');

  // ── نصوص عامة تستعملها شاشة المجلدات ──
  String get delete => _t('حذف', 'Delete', 'Supprimer');
  String get retryButton => _t('إعادة المحاولة', 'Retry', 'Réessayer');
  String get renameBatchTitle => _t('إعادة تسمية جماعية', 'Batch rename', 'Renommer en lot');

  // ── إجراءات الفيديو (قائمة ⋮ وشريط التحديد) ──
  String get actPlay => _t('تشغيل', 'Play', 'Lire');
  String get actInfo => _t('الخصائص', 'Properties', 'Propriétés');
  String get actFavorite => _t('إضافة إلى المفضلة', 'Add to favorites', 'Ajouter aux favoris');
  String get actUnfavorite => _t('إزالة من المفضلة', 'Remove from favorites', 'Retirer des favoris');
  String get actAddToPlaylist => _t('إضافة إلى قائمة تشغيل', 'Add to playlist', 'Ajouter à une liste');
  String get actRename => _t('إعادة تسمية', 'Rename', 'Renommer');
  String get actShare => _t('مشاركة', 'Share', 'Partager');
  String get actCopyPath => _t('نسخ المسار', 'Copy path', 'Copier le chemin');
  String get actOpenFolder => _t('فتح في مدير الملفات', 'Open in file manager', 'Ouvrir dans le gestionnaire');
  String get actHide => _t('إخفاء', 'Hide', 'Masquer');
  String get actUnhide => _t('إظهار', 'Unhide', 'Afficher');
  String get actDelete => _t('حذف', 'Delete', 'Supprimer');
  String get actCopiedPath => _t('تم نسخ المسار', 'Path copied', 'Chemin copié');
  String get actFolderOpenFailed => _t('تعذّر فتح مدير الملفات', 'Could not open file manager', "Impossible d'ouvrir le gestionnaire");
  String get actNewPlaylist => _t('قائمة تشغيل جديدة', 'New playlist', 'Nouvelle liste');
  String get actPlaylistNameHint => _t('اسم القائمة', 'Playlist name', 'Nom de la liste');
  String get actCreate => _t('إنشاء', 'Create', 'Créer');
  String get actNoPlaylists => _t('لا توجد قوائم بعد', 'No playlists yet', 'Aucune liste');
  String actAddedToPlaylist(int n, String name) => _t('أُضيف $n إلى «$name»', 'Added $n to "$name"', '$n ajouté(s) à « $name »');
  String get actDeleteConfirmTitle => _t('نقل إلى سلة المحذوفات؟', 'Move to trash?', 'Déplacer vers la corbeille ?');
  String actDeleteConfirmBody(int n) => _t('سيُنقل $n ملفات إلى السلة ويمكن استعادتها', '$n files will be moved to trash and can be restored', '$n fichiers iront à la corbeille (restaurables)');
  String actMovedToTrash(int n) => _t('نُقل $n إلى السلة', '$n moved to trash', '$n déplacé(s) vers la corbeille');
  String get actUndo => _t('تراجع', 'Undo', 'Annuler');
  String actHiddenDone(int n) => _t('تم إخفاء $n', '$n hidden', '$n masqué(s)');
  String actFavDone(int n, bool added) => added
      ? _t('أُضيف $n إلى المفضلة', '$n added to favorites', '$n ajouté(s) aux favoris')
      : _t('أُزيل $n من المفضلة', '$n removed from favorites', '$n retiré(s) des favoris');
  String get actMore => _t('المزيد', 'More', 'Plus');
  String get actPlaySelected => _t('تشغيل', 'Play', 'Lire');
  String get actGrid => _t('عرض شبكي', 'Grid view', 'Vue grille');
  String get actList => _t('عرض قائمة', 'List view', 'Vue liste');
  String get actSort => _t('الفرز', 'Sort', 'Trier');
  String get actAutoPairTitle => _t('ربط الترجمات تلقائياً', 'Auto-pair subtitles', 'Associer les sous-titres');
  String get actAutoPairHint => _t(
      'يعيد تسمية ملفات الترجمة لتطابق أسماء الفيديوهات، فيحمّلها المشغّل تلقائياً',
      'Renames subtitle files to match video names so the player loads them automatically',
      'Renomme les sous-titres comme les vidéos pour un chargement automatique');
  String get actSelectAll => _t('تحديد الكل', 'Select all', 'Tout sélectionner');

  String get actSearch => _t('بحث', 'Search', 'Rechercher');
  String get actNoResults => _t('لا توجد نتائج', 'No results', 'Aucun résultat');

  String actDeletedCount(int n) => _t('تم حذف $n', '$n deleted', '$n supprimé(s)');
  String get sortByCount => _t('عدد الفيديوهات', 'Video count', 'Nombre de vidéos');

  // ── وضع الصوت فقط ──
  String get audioOnlyTitle =>
      _t('وضع الصوت فقط', 'Audio only', 'Audio uniquement');
  String get audioOnlyDesc => _t(
      'إيقاف عرض الفيديو وتوفير البطارية',
      'Stop video output and save battery',
      'Désactive la vidéo pour économiser la batterie');
  String get audioOnlyHint => _t(
      'وضع الصوت فقط — يمكنك قفل الشاشة',
      'Audio only — you can lock the screen',
      "Audio uniquement — vous pouvez verrouiller l'écran");

  // ── الترجمات الخارجية ──
  String get externalSubtitlesOption =>
      _t('الترجمات الخارجية', 'External subtitles', 'Sous-titres externes');
  String get externalSubtitlesHint => _t(
      'تحميل ملفات .srt / .ass / .ssa المجاورة للفيديو تلقائياً، وربطها عند الدمج',
      'Auto-load .srt / .ass / .ssa files next to the video, and pair them during merge',
      'Charger automatiquement les fichiers .srt / .ass / .ssa à côté de la vidéo');
}