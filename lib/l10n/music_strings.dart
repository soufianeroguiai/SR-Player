import 'package:flutter/widgets.dart';

/// نصوص ميزات الموسيقى الجديدة (عربي / إنجليزي / فرنسي). مكتوبة هنا مباشرة
/// حتى لا يلزم إعادة توليد ملفات l10n؛ يمكن نقلها لاحقاً إلى ملفات ARB.
class MusicStrings {
  final String code;
  const MusicStrings._(this.code);

  static MusicStrings of(BuildContext context) =>
      MusicStrings._(Localizations.localeOf(context).languageCode);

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

  // ── التبويبات ──
  String get playlists => _t('القوائم', 'Playlists', 'Playlists');
  String get artists => _t('الفنانون', 'Artists', 'Artistes');
  String get albums => _t('الألبومات', 'Albums', 'Albums');
  String get unknownArtist =>
      _t('فنان غير معروف', 'Unknown artist', 'Artiste inconnu');
  String get unknownAlbum =>
      _t('ألبوم غير معروف', 'Unknown album', 'Album inconnu');

  String songsCount(int n) {
    switch (code) {
      case 'ar':
        if (n == 1) return 'أغنية واحدة';
        if (n == 2) return 'أغنيتان';
        if (n >= 3 && n <= 10) return '$n أغانٍ';
        return '$n أغنية';
      case 'fr':
        return n <= 1 ? '$n titre' : '$n titres';
      default:
        return n == 1 ? '1 song' : '$n songs';
    }
  }

  // ── قوائم التشغيل ──
  String get newPlaylist => _t('قائمة جديدة', 'New playlist', 'Nouvelle playlist');
  String get playlistNameHint =>
      _t('اسم القائمة', 'Playlist name', 'Nom de la playlist');
  String get create => _t('إنشاء', 'Create', 'Créer');
  String get save => _t('حفظ', 'Save', 'Enregistrer');
  String get cancel => _t('إلغاء', 'Cancel', 'Annuler');
  String get rename => _t('إعادة تسمية', 'Rename', 'Renommer');
  String get delete => _t('حذف', 'Delete', 'Supprimer');
  String get addToPlaylist =>
      _t('إضافة إلى قائمة', 'Add to playlist', 'Ajouter à une playlist');
  String get removeFromPlaylist =>
      _t('إزالة من القائمة', 'Remove from playlist', 'Retirer de la playlist');
  String get emptyPlaylist =>
      _t('القائمة فارغة', 'This playlist is empty', 'Cette playlist est vide');
  String get noPlaylists => _t('لا توجد قوائم تشغيل بعد',
      'No playlists yet', 'Aucune playlist pour le moment');
  String deletePlaylistQ(String name) => _t(
      'حذف القائمة «$name»؟',
      'Delete playlist “$name”?',
      'Supprimer la playlist « $name » ?');
  String addedToPlaylist(String name) => _t('تمت الإضافة إلى «$name»',
      'Added to “$name”', 'Ajouté à « $name »');
  String get addToFavorites =>
      _t('إضافة إلى المفضلة', 'Add to favorites', 'Ajouter aux favoris');
  String get removeFromFavorites => _t(
      'إزالة من المفضلة', 'Remove from favorites', 'Retirer des favoris');

  // ── الكلمات ──
  String get lyrics => _t('الكلمات', 'Lyrics', 'Paroles');
  String get noLyrics => _t('لا توجد كلمات لهذه الأغنية',
      'No lyrics for this song', 'Pas de paroles pour ce titre');
  String get noLyricsHint => _t(
      'ضع ملف .lrc بنفس اسم الأغنية في نفس المجلد.',
      'Put a .lrc file with the same name as the song in the same folder.',
      'Placez un fichier .lrc du même nom que le titre dans le même dossier.');

  // ── المعادل والسرعة ──
  String get equalizer => _t('المعادل', 'Equalizer', 'Égaliseur');
  String get playbackSpeed =>
      _t('سرعة التشغيل', 'Playback speed', 'Vitesse de lecture');
  String get reset => _t('إعادة ضبط', 'Reset', 'Réinitialiser');
  String get soundSettings =>
      _t('الصوت والسرعة', 'Sound & speed', 'Son et vitesse');

  String presetName(String key) {
    switch (key) {
      case 'off':
        return _t('بدون', 'Off', 'Aucun');
      case 'bass':
        return _t('باس', 'Bass', 'Basses');
      case 'rock':
        return _t('روك', 'Rock', 'Rock');
      case 'pop':
        return _t('بوب', 'Pop', 'Pop');
      case 'classical':
        return _t('كلاسيكي', 'Classical', 'Classique');
      case 'jazz':
        return _t('جاز', 'Jazz', 'Jazz');
      case 'vocal':
        return _t('صوت بشري', 'Vocal', 'Voix');
      case 'custom':
        return _t('مخصص', 'Custom', 'Perso');
      default:
        return key;
    }
  }

  // ── إيماءات المشغّل المصغّر ──
  String get musicStopped =>
      _t('تم إيقاف الموسيقى', 'Music stopped', 'Musique arrêtée');
  String get undo => _t('تراجع', 'Undo', 'Annuler');
  String get miniGestureHint => _t(
      'اسحب جانباً للتبديل · للأعلى للفتح · للأسفل للإخفاء',
      'Swipe sideways to skip · up to open · down to dismiss',
      'Glissez sur le côté pour changer · en haut pour ouvrir · en bas pour masquer');

  // ── مؤقت النوم / المسح ──
  String get sleepEndOfSong => _t('حتى نهاية الأغنية', 'Until the song ends',
      'Jusqu’à la fin du titre');
  String get scanning =>
      _t('جارٍ مسح المكتبة…', 'Scanning library…', 'Analyse de la bibliothèque…');
  String get readingTags => _t('جارٍ قراءة بيانات الأغاني…',
      'Reading song info…', 'Lecture des infos des titres…');
}
