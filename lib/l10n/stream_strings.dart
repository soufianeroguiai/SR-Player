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

  // ── محرر القص / GIF (من قائمة ⋮ في بطاقة الفيديو) ──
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
  String get accurateCut => _t('قص دقيق (أبطأ)', 'Accurate cut (slower)', 'Coupe précise (plus lent)');
  String get accurateHint => _t(
      'إعادة ترميز: يبدأ المقطع تماماً عند النقطة. بدونه يكون فورياً بلا فقد جودة',
      'Re-encodes so the clip starts exactly at the point. Off = instant, lossless',
      'Réencode pour démarrer exactement au point. Désactivé = instantané, sans perte');
  String get saveToGallery => _t('حفظ في المعرض', 'Save to gallery', 'Enregistrer dans la galerie');

  // ── صوتيات: قص أغنية / نغمة رنين / فيديو إلى موسيقى ──
  String get menuTrimAudio => _t('قص جزء من الأغنية', 'Trim song', 'Couper le morceau');
  String get menuRingtone => _t('تعيين كنغمة رنين', 'Set as ringtone', 'Définir comme sonnerie');
  String get menuToMusic => _t('تحويل إلى موسيقى', 'Convert to music', 'Convertir en musique');
  String get saveToMusic => _t('حفظ في الموسيقى', 'Save to music', 'Enregistrer dans la musique');
  String get savedToMusic => _t('تم الحفظ في مجلد Music/SR Player', 'Saved to Music/SR Player', 'Enregistré dans Music/SR Player');
  String get audioQuality => _t('جودة الصوت', 'Audio quality', 'Qualité audio');
  String get ringtoneHint => _t('الحد الأقصى 40 ثانية (يُفضّل 30)', 'max 40 s (30 recommended)', 'max 40 s (30 conseillé)');
  String get typeRingtone => _t('رنين', 'Ringtone', 'Sonnerie');
  String get typeNotification => _t('إشعار', 'Notification', 'Notification');
  String get typeAlarm => _t('منبّه', 'Alarm', 'Alarme');
  String setAs(String kind) {
    switch (kind) {
      case 'notification':
        return _t('تعيين كنغمة إشعار', 'Set as notification sound', 'Définir comme son de notification');
      case 'alarm':
        return _t('تعيين كنغمة منبّه', 'Set as alarm sound', "Définir comme son d'alarme");
      default:
        return _t('تعيين كنغمة رنين', 'Set as ringtone', 'Définir comme sonnerie');
    }
  }
  String get ringtoneDone => _t('تم تعيين النغمة بنجاح', 'Sound set successfully', 'Son défini avec succès');
  String get ringtoneFailed => _t('تعذّر تعيين النغمة', 'Could not set the sound', 'Impossible de définir le son');
  String get permTitle => _t('إذن تعديل إعدادات النظام', 'Modify system settings', 'Modifier les paramètres système');
  String get permBody => _t(
      'لتعيين النغمة يحتاج التطبيق إذن "تعديل إعدادات النظام". افتح الإعدادات وفعّل الإذن ثم ارجع واضغط الزر مرة أخرى.',
      'Setting a ringtone needs the "Modify system settings" permission. Open settings, allow it, then come back and tap the button again.',
      'Pour définir une sonnerie, autorisez « Modifier les paramètres système », puis revenez et appuyez à nouveau.');
  String get openSettings => _t('فتح الإعدادات', 'Open settings', 'Ouvrir les paramètres');

  // ── دمج الترجمة مع الفيديو ──
  String get menuMergeSubs => _t('دمج ترجمة مع الفيديو', 'Merge subtitles into video', 'Fusionner des sous-titres');
  String get noSubtitle => _t('لم يتم اختيار ترجمة', 'No subtitle selected', 'Aucun sous-titre choisi');
  String get pickSubtitle => _t('اختيار', 'Pick', 'Choisir');
  String get encodingLabel => _t('الترميز', 'Encoding', 'Encodage');
  String get previewEmpty => _t('تعذّر قراءة الترجمة. جرّب ترميزاً آخر.', 'Could not read the subtitle. Try another encoding.', "Lecture impossible. Essayez un autre encodage.");
  String get delayLabel => _t('تأخير الترجمة', 'Subtitle delay', 'Décalage des sous-titres');
  String get modeSoft => _t('مسار ترجمة', 'Subtitle track', 'Piste de sous-titres');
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
  String get mergeAction => _t('دمج وحفظ', 'Merge & save', 'Fusionner et enregistrer');
  String get mergeDone => _t('تم حفظ الفيديو مع الترجمة في المعرض', 'Video with subtitles saved to gallery', 'Vidéo avec sous-titres enregistrée dans la galerie');
  String get mergeFailed => _t('فشل دمج الترجمة', 'Subtitle merge failed', 'Échec de la fusion');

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
