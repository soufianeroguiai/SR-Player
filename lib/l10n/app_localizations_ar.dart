// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'SR Player';

  @override
  String get homeTab => 'الرئيسية';

  @override
  String get myFilesTab => 'ملفاتي';

  @override
  String get recentTab => 'حديثة';

  @override
  String get personalTab => 'شخصي';

  @override
  String get libraryTab => 'مكتبتي';

  @override
  String get favoritesLabel => 'المفضلة';

  @override
  String get playlistLabel => 'قوائم التشغيل';

  @override
  String get queueLabel => 'قائمة الانتظار';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get allTab => 'الكل';

  @override
  String get foldersLabel => 'المجلدات';

  @override
  String get playlistTab => 'بلاي ليست';

  @override
  String get viewAll => 'عرض الكل';

  @override
  String get videosTab => 'فيديوهات';

  @override
  String get seriesTab => 'مسلسلات';

  @override
  String get searchVideosHint => 'ابحث في الفيديوهات';

  @override
  String get searchHint => 'بحث...';

  @override
  String get noResults => 'لا توجد نتائج';

  @override
  String get noPreviousVideo => 'لا يوجد فيديو سابق للتشغيل';

  @override
  String get backToFolders => 'العودة للمجلدات';

  @override
  String videosCount(int count) {
    return '$count فيديو';
  }

  @override
  String folderVideoCount(int count, String size) {
    return '$count فيديو ($size)';
  }

  @override
  String folderVideosCount(int count, String size) {
    return '$count فيديو ($size)';
  }

  @override
  String fileCount(int count) {
    return '$count ملف';
  }

  @override
  String get playVideo => 'تشغيل الفيديو';

  @override
  String get videoInfo => 'معلومات الفيديو';

  @override
  String get addToFavorites => 'إضافة للمفضلة';

  @override
  String get removeFromFavorites => 'إزالة من المفضلة';

  @override
  String get addToPlaylist => 'إضافة لقائمة تشغيل';

  @override
  String get renameFile => 'إعادة تسمية';

  @override
  String get share => 'مشاركة';

  @override
  String get copyPath => 'نسخ المسار';

  @override
  String get openInFileManager => 'فتح في مدير الملفات';

  @override
  String get hide => 'إخفاء';

  @override
  String get unhide => 'إظهار';

  @override
  String get delete => 'حذف';

  @override
  String get cancel => 'إلغاء';

  @override
  String get okButton => 'موافق';

  @override
  String get applyButton => 'تطبيق';

  @override
  String get cancelButton => 'إلغاء';

  @override
  String get save => 'حفظ';

  @override
  String get clear => 'مسح';

  @override
  String get comingSoon => 'قريباً';

  @override
  String get playAll => 'تشغيل الكل';

  @override
  String get shufflePlay => 'تشغيل عشوائي';

  @override
  String get hideAll => 'إخفاء الكل';

  @override
  String get unhideAll => 'إظهار الكل';

  @override
  String get deleteFolder => 'حذف المجلد';

  @override
  String hideFilesToast(int count) {
    return 'تم إخفاء $count ملفات';
  }

  @override
  String get deleteFilesTitle => 'حذف الملفات';

  @override
  String deleteFilesConfirm(int count) {
    return 'هل أنت متأكد من حذف $count ملفات؟';
  }

  @override
  String filesDeletedToast(int count) {
    return 'تم حذف $count ملفات';
  }

  @override
  String get deleteFileTitle => 'حذف الملف';

  @override
  String deleteFileConfirm(String name) {
    return 'هل أنت متأكد من حذف $name؟';
  }

  @override
  String fileDeletedToast(String name) {
    return 'تم حذف $name';
  }

  @override
  String get deleteFolderTitle => 'حذف المجلد';

  @override
  String deleteFolderConfirm(int count) {
    return 'هل أنت متأكد من حذف جميع الملفات الـ $count في هذا المجلد؟';
  }

  @override
  String get pathCopiedToast => 'تم نسخ المسار';

  @override
  String get fileManagerError => 'تعذر فتح مدير الملفات';

  @override
  String get renameDialogTitle => 'إعادة تسمية الملف';

  @override
  String get newNameHint => 'الاسم الجديد';

  @override
  String get renameSuccess => 'تمت إعادة التسمية بنجاح';

  @override
  String renameFailed(String error) {
    return 'فشل في إعادة التسمية: $error';
  }

  @override
  String get addToPlaylistSheetTitle => 'إضافة إلى قائمة التشغيل';

  @override
  String get noPlaylistsYetMessage => 'لا توجد قوائم تشغيل بعد';

  @override
  String get createNewPlaylistOption => 'إنشاء قائمة تشغيل جديدة';

  @override
  String get createPlaylistTitle => 'قائمة تشغيل جديدة';

  @override
  String get newPlaylistNameHint => 'اسم القائمة';

  @override
  String selectedCount(int selected, int total) {
    return 'تم تحديد $selected من أصل $total';
  }

  @override
  String get shareFiles => 'مشاركة الملفات';

  @override
  String get noVideosFound => 'لم يتم العثور على فيديوهات';

  @override
  String get noRecentVideos => 'لا توجد فيديوهات حديثة';

  @override
  String get noFoldersFound => 'لم يتم العثور على مجلدات';

  @override
  String get noSeriesFound => 'لم يتم العثور على مسلسلات';

  @override
  String get noFavoriteVideos => 'لا توجد فيديوهات مفضلة بعد';

  @override
  String get emptyPlaylist => 'قائمة التشغيل فارغة';

  @override
  String get noHiddenFiles => 'لا توجد ملفات مخفية';

  @override
  String get openFileHint => 'افتح ملفاً لبدء المشاهدة';

  @override
  String get permissionsRequiredTitle => 'الصلاحيات مطلوبة';

  @override
  String get permissionsRequiredBody =>
      'يرجى منح الوصول للوسائط لعرض الفيديوهات.';

  @override
  String get grantPermissionsButton => 'منح الصلاحيات';

  @override
  String get requestingPermissions => 'جاري طلب الصلاحيات...';

  @override
  String get skipButton => 'تخطي';

  @override
  String get scanFailedMessage => 'فشل مسح مكتبة الوسائط.';

  @override
  String get retryButton => 'إعادة المحاولة';

  @override
  String get continueWatching => 'متابعة المشاهدة';

  @override
  String resumeFrom(String time) {
    return 'استئناف من $time';
  }

  @override
  String get watchedStatus => 'تمت مشاهدته';

  @override
  String get newEpisodeStatus => 'حلقة جديدة';

  @override
  String get continueLabel => 'استئناف';

  @override
  String get seasonLabel => 'الموسم';

  @override
  String get episodeLabel => 'الحلقة';

  @override
  String get favoritesTitle => 'المفضلة';

  @override
  String get hiddenFilesTitle => 'الملفات المخفية';

  @override
  String get showAll => 'إظهار الكل';

  @override
  String get show => 'إظهار';

  @override
  String get unhideAllConfirmTitle => 'إظهار الكل';

  @override
  String get unhideAllConfirmBody => 'هل أنت متأكد من إظهار جميع الملفات؟';

  @override
  String get removeFromPlaylist => 'إزالة من قائمة التشغيل';

  @override
  String get renamePlaylistTitle => 'إعادة تسمية القائمة';

  @override
  String get deletePlaylistTitle => 'حذف القائمة';

  @override
  String deletePlaylistConfirmMessage(String name) {
    return 'هل أنت متأكد من حذف \'$name\'؟';
  }

  @override
  String get fileInfo => 'معلومات الملف';

  @override
  String get sizeLabel => 'الحجم';

  @override
  String get folderLabel => 'المجلد';

  @override
  String get dateLabel => 'التاريخ';

  @override
  String get extensionLabel => 'الامتداد';

  @override
  String get videoInfoLabel => 'معلومات الفيديو';

  @override
  String get durationLabel => 'المدة';

  @override
  String get pathLabel => 'المسار';

  @override
  String get thumbnailError => 'خطأ في الصورة المصغرة';

  @override
  String get fileNotFoundMessage => 'الملف غير موجود';

  @override
  String get outputFileEmptyMessage => 'ملف الإخراج فارغ';

  @override
  String get ffmpegFailedMessage => 'فشل FFmpeg';

  @override
  String get timeoutMessage => 'انتهت المهلة';

  @override
  String get thumbnailExtractFailed => 'فشل الاستخراج';

  @override
  String get errorOccurredTitle => 'حدث خطأ';

  @override
  String mediaKitInitError(String error) {
    return 'خطأ في تهيئة MediaKit: $error';
  }

  @override
  String ffmpegInitError(String error) {
    return 'خطأ في تهيئة FFmpeg: $error';
  }

  @override
  String settingsLoadError(String error) {
    return 'خطأ في تحميل الإعدادات: $error';
  }

  @override
  String get generalSection => 'عام';

  @override
  String get playerSection => 'المشغل';

  @override
  String get audioSection => 'الصوت';

  @override
  String get subtitlesSection => 'الترجمة';

  @override
  String get librarySection => 'المكتبة';

  @override
  String get storageSection => 'التخزين';

  @override
  String get backupSection => 'النسخ الاحتياطي والاستعادة';

  @override
  String get searchSettingsHint => 'ابحث في الإعدادات...';

  @override
  String get noSettingsFound => 'لم يتم العثور على إعدادات';

  @override
  String get resetAllButton => 'إعادة تعيين الكل';

  @override
  String get resetAllDialogTitle => 'إعادة تعيين الإعدادات';

  @override
  String get resetAllDialogBody =>
      'هل أنت متأكد من إعادة تعيين جميع الإعدادات للوضع الافتراضي؟';

  @override
  String get confirmResetButton => 'إعادة تعيين';

  @override
  String get settingsSavedMessage => 'تم حفظ الإعدادات';

  @override
  String get appearanceOption => 'المظهر';

  @override
  String get languageOption => 'اللغة';

  @override
  String get themeColorOption => 'لون التطبيق';

  @override
  String get themeColorSubtitle => 'اختر اللون الأساسي للتطبيق';

  @override
  String get themeDark => 'داكن';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeSystem => 'النظام';

  @override
  String get playbackSection => 'التشغيل';

  @override
  String get speedSection => 'السرعة';

  @override
  String get videoDisplaySection => 'عرض الفيديو';

  @override
  String get gesturesSection => 'الإيماءات';

  @override
  String get seekSection => 'التقديم والترجيع';

  @override
  String get uiSection => 'الواجهة';

  @override
  String get playlistSection => 'قائمة التشغيل';

  @override
  String get energySection => 'الطاقة والبطارية';

  @override
  String get controlSection => 'أدوات التحكم';

  @override
  String get advancedSection => 'متقدم';

  @override
  String get autoPlayOption => 'التشغيل التلقائي';

  @override
  String get resumePositionOption => 'تذكر موضع التشغيل';

  @override
  String get rememberSpeedOption => 'تذكر السرعة';

  @override
  String get repeatModeOption => 'وضع التكرار';

  @override
  String get autoNextOption => 'الانتقال التلقائي للفيديو التالي';

  @override
  String get autoPipOption => 'صورة داخل صورة تلقائياً';

  @override
  String get defaultSpeedOption => 'السرعة الافتراضية';

  @override
  String get rememberLastSpeedOption => 'تذكر آخر سرعة';

  @override
  String get allow4xOption => 'السماح بسرعة تصل إلى 4x';

  @override
  String get pitchCorrectionOption => 'تصحيح حدة الصوت';

  @override
  String get defaultVideoModeOption => 'وضع ملء الشاشة الافتراضي';

  @override
  String get rememberVideoModeOption => 'تذكر وضع ملء الشاشة';

  @override
  String get autoRotateOption => 'التدوير التلقائي';

  @override
  String get autoFullscreenOption => 'ملء الشاشة تلقائياً';

  @override
  String get keepScreenOnOption => 'إبقاء الشاشة مضيئة';

  @override
  String get gestureVolumeOption => 'إيماءة الصوت';

  @override
  String get gestureBrightnessOption => 'إيماءة السطوع';

  @override
  String get gestureSeekOption => 'إيماءة التقديم';

  @override
  String get tapToPauseOption => 'نقرة للإيقاف المؤقت';

  @override
  String get doubleTapOption => 'نقرتان للتقديم';

  @override
  String get longPressSpeedOption => 'ضغطة مطولة للسرعة';

  @override
  String get vibrateOnEndOption => 'اهتزاز عند الانتهاء';

  @override
  String get seekDurationOption => 'مدة النقر المزدوج';

  @override
  String get seekPreviewOption => 'إظهار معاينة التقديم';

  @override
  String get seekTimeOption => 'إظهار وقت التقديم';

  @override
  String get autoHideControlsOption => 'إخفاء أدوات التحكم تلقائياً';

  @override
  String get hideDelayOption => 'تأخير الإخفاء';

  @override
  String get showRemainingTimeOption => 'إظهار الوقت المتبقي';

  @override
  String get showElapsedTimeOption => 'إظهار الوقت المنقضي';

  @override
  String get showVideoTitleOption => 'إظهار عنوان الفيديو';

  @override
  String get showBatteryOption => 'إظهار البطارية';

  @override
  String get showClockOption => 'إظهار الساعة';

  @override
  String get continuousPlaybackOption => 'التشغيل المتواصل';

  @override
  String get removeAfterPlaybackOption => 'الإزالة بعد التشغيل';

  @override
  String get rememberPlaylistOption => 'تذكر آخر قائمة تشغيل';

  @override
  String get savePlaylistOrderOption => 'حفظ ترتيب القائمة';

  @override
  String get shufflePlaylistOption => 'تشغيل عشوائي للقائمة';

  @override
  String get preventLockOption => 'منع قفل الشاشة';

  @override
  String get reduceBrightnessOption => 'تعتيم عند الإيقاف';

  @override
  String get stopAfterVideoOption => 'التوقف بعد الفيديو';

  @override
  String get sleepTimerOption => 'مؤقت النوم';

  @override
  String get sleepTimerDisabled => 'معطل';

  @override
  String sleepTimerMinutes(int count, Object minutes) {
    return '$count دقيقة';
  }

  @override
  String get volumeKeysSeekOption => 'أزرار الصوت للتقديم';

  @override
  String get keyboardSupportOption => 'دعم لوحة المفاتيح';

  @override
  String get gamepadSupportOption => 'دعم ذراع التحكم';

  @override
  String get decoderModeOption => 'وضع فك التشفير';

  @override
  String get fallbackSoftwareOption => 'الرجوع للبرمجي';

  @override
  String get lowLatencyOption => 'تشغيل منخفض التأخير';

  @override
  String get frameDroppingOption => 'إسقاط الإطارات';

  @override
  String get vsyncOption => 'مزامنة الإطارات (VSync)';

  @override
  String get loggingOption => 'تسجيل الأخطاء (Logging)';

  @override
  String get showVideoInfoOption => 'إظهار معلومات الفيديو';

  @override
  String get showVideoInfo => 'إظهار معلومات الفيديو';

  @override
  String get hideVideoInfo => 'إخفاء معلومات الفيديو';

  @override
  String get pip => 'صورة داخل صورة';

  @override
  String get screenshot => 'لقطة شاشة';

  @override
  String get screenLockDisabled => 'قفل الشاشة معطل';

  @override
  String get screenLockEnabled => 'قفل الشاشة مفعل';

  @override
  String get audioGeneralSection => 'إعدادات الصوت العامة';

  @override
  String get audioBoostOption => 'تعزيز الصوت';

  @override
  String get audioBalanceOption => 'توازن الصوت';

  @override
  String get rememberVolumeOption => 'تذكر مستوى الصوت لكل فيديو';

  @override
  String get resetVolumeOption => 'إعادة ضبط مستوى الصوت';

  @override
  String get audioOutputSection => 'المخرجات';

  @override
  String get audioOutputModeOption => 'وضع المخرجات';

  @override
  String get audioTracksSection => 'مسارات الصوت';

  @override
  String get preferredAudioLanguageOption => 'لغة الصوت المفضلة';

  @override
  String get equalizerSection => 'المعادل';

  @override
  String get equalizerEnabledOption => 'تفعيل المعادل';

  @override
  String get openEqualizerOption => 'فتح المعادل الرسومي';

  @override
  String get equalizerBandsSubtitle => '10 نطاقات';

  @override
  String get audioSyncSection => 'مزامنة الصوت';

  @override
  String get audioDelayOption => 'تأخير الصوت';

  @override
  String get resetButton => 'إعادة ضبط';

  @override
  String get audioProcessingSection => 'معالجة الصوت';

  @override
  String get surroundSoundOption => 'الصوت المحيطي';

  @override
  String get surroundSoundSubtitle => 'محاكاة الصوت المحيطي';

  @override
  String get bassBoostOption => 'تعزيز الباس';

  @override
  String get bassBoostSubtitle => 'تحسين الترددات المنخفضة';

  @override
  String get subAppearanceSection => 'المظهر';

  @override
  String get subPositionSection => 'الموضع';

  @override
  String get subBehaviorSection => 'السلوك';

  @override
  String get subCompatibilitySection => 'التوافق';

  @override
  String get italicOption => 'نص مائل';

  @override
  String get italicSubtitle => 'عرض الترجمة بخط مائل';

  @override
  String get textDirectionOption => 'اتجاه النص';

  @override
  String get textDirectionRTL => 'من اليمين لليسار (RTL)';

  @override
  String get textDirectionLTR => 'من اليسار لليمين (LTR)';

  @override
  String get resetAppearanceButton => 'إعادة ضبط المظهر';

  @override
  String get resetPositionButton => 'إعادة ضبط الموضع';

  @override
  String get autoShowSubtitlesOption => 'إظهار الترجمة تلقائياً';

  @override
  String get autoShowSubtitlesSubtitle => 'عرض الترجمة عند توفرها';

  @override
  String get subtitleFolderOption => 'مجلد الترجمات';

  @override
  String get subtitleEncodingOption => 'ترميز الترجمة';

  @override
  String get preferredSubtitleLanguageOption => 'لغة الترجمة المفضلة';

  @override
  String get defaultSyncOption => 'المزامنة الافتراضية';

  @override
  String get openSubtitlesApiKeyOption => 'مفتاح OpenSubtitles API';

  @override
  String get openSubtitlesApiKeyNotSet => 'غير محدد';

  @override
  String get openSubtitlesApiKeySet => 'تم التكوين';

  @override
  String get resetBehaviorButton => 'إعادة ضبط السلوك';

  @override
  String get resetCompatibilityButton => 'إعادة ضبط التوافق';

  @override
  String get sortByOption => 'الترتيب حسب';

  @override
  String get sortDescOption => 'تنازلي';

  @override
  String get libraryGridViewOption => 'عرض المكتبة كشبكة';

  @override
  String get foldersGridViewOption => 'عرض المجلدات كشبكة';

  @override
  String get recentGridViewOption => 'عرض الحديثة كشبكة';

  @override
  String get hiddenFilesOption => 'الملفات المخفية';

  @override
  String get thumbnailCacheOption => 'ذاكرة الصور المصغرة';

  @override
  String get calculatingSize => 'جاري الحساب...';

  @override
  String get clearCacheButton => 'مسح';

  @override
  String get clearCacheDialogTitle => 'مسح الذاكرة المؤقتة';

  @override
  String get clearCacheDialogBody => 'هل أنت متأكد من مسح ذاكرة الصور المصغرة؟';

  @override
  String get cacheClearedMessage => 'تم مسح الذاكرة المؤقتة';

  @override
  String get exportSettingsOption => 'تصدير الإعدادات';

  @override
  String get importSettingsOption => 'استيراد الإعدادات';

  @override
  String exportSuccessMessage(String path) {
    return 'تم تصدير الإعدادات إلى $path';
  }

  @override
  String exportFailMessage(String error) {
    return 'فشل التصدير: $error';
  }

  @override
  String get importSuccessMessage => 'تم استيراد الإعدادات بنجاح';

  @override
  String importFailMessage(String error) {
    return 'فشل الاستيراد: $error';
  }

  @override
  String get decoderAuto => 'تلقائي';

  @override
  String get decoderHW => 'عتاد (HW)';

  @override
  String get decoderSW => 'برمجي (SW)';

  @override
  String get fontSizeOption => 'حجم الخط';

  @override
  String get fontFamilyOption => 'نوع الخط';

  @override
  String get subScaleOption => 'المقياس';

  @override
  String get lineSpacingOption => 'تباعد الأسطر';

  @override
  String get maxLinesOption => 'أقصى عدد أسطر';

  @override
  String get wrapTextOption => 'التفاف النص';

  @override
  String get wrapTextSubtitle => 'السماح للنص بالالتفاف لعدة أسطر';

  @override
  String get letterSpacingOption => 'تباعد الحروف';

  @override
  String get wordSpacingOption => 'تباعد الكلمات';

  @override
  String get fontWeightOption => 'سماكة الخط';

  @override
  String get textOpacityOption => 'شفافية النص';

  @override
  String get fontWeightLight => 'خفيف';

  @override
  String get fontWeightNormal => 'عادي';

  @override
  String get fontWeightSemiBold => 'نصف عريض';

  @override
  String get fontWeightBold => 'عريض';

  @override
  String get textColorOption => 'لون النص';

  @override
  String get backgroundSwitch => 'خلفية النص';

  @override
  String get backgroundColorOption => 'لون الخلفية';

  @override
  String get backgroundOpacityOption => 'شفافية الخلفية';

  @override
  String get backgroundRadiusOption => 'انحناء الحواف';

  @override
  String get outlineSwitch => 'الحدود';

  @override
  String get outlineSubtitle => 'إضافة حدود للنص';

  @override
  String get outlineColorOption => 'لون الحدود';

  @override
  String get outlineWidthOption => 'سماكة الحدود';

  @override
  String get outlineScaleOption => 'مقياس الحدود';

  @override
  String get shadowSwitch => 'الظل';

  @override
  String get shadowSubtitle => 'إضافة ظل للنص';

  @override
  String get shadowColorOption => 'لون الظل';

  @override
  String get shadowOpacityOption => 'شفافية الظل';

  @override
  String get shadowOffsetXOption => 'إزاحة الظل أفقياً';

  @override
  String get shadowOffsetYOption => 'إزاحة الظل عمودياً';

  @override
  String get shadowBlurOption => 'تمويه الظل';

  @override
  String get backgroundSection => 'الخلفية';

  @override
  String get backgroundShapeOption => 'شكل الخلفية';

  @override
  String get backgroundBorderSwitch => 'حدود الخلفية';

  @override
  String get backgroundBorderColorOption => 'لون حدود الخلفية';

  @override
  String get backgroundBorderWidthOption => 'سماكة حدود الخلفية';

  @override
  String get backgroundPaddingOption => 'هوامش الخلفية';

  @override
  String get backgroundShapeRectangle => 'مستطيل';

  @override
  String get backgroundShapeRounded => 'حواف دائرية';

  @override
  String get backgroundShapeCapsule => 'كبسولة';

  @override
  String get positionOption => 'الموضع';

  @override
  String get bottomMarginOption => 'الهامش السفلي';

  @override
  String get horizontalMarginOption => 'الهامش الأفقي';

  @override
  String get verticalMarginOption => 'الهامش العمودي';

  @override
  String get safeAreaPaddingOption => 'هوامش المنطقة الآمنة';

  @override
  String get keepInsideVideoOption => 'البقاء داخل الفيديو';

  @override
  String get keepInsideVideoSubtitle => 'تقييد الترجمة داخل حدود الفيديو';

  @override
  String get respectNotchOption => 'احترام النوتش';

  @override
  String get respectNotchSubtitle => 'تجنب حواف الشاشة';

  @override
  String get positionTop => 'أعلى';

  @override
  String get positionCenter => 'وسط';

  @override
  String get positionBottom => 'أسفل';

  @override
  String get scaleModeOption => 'وضع المقياس';

  @override
  String get loadLastUsedOption => 'تحميل آخر استخدام';

  @override
  String get hideWhenNoDialogOption => 'إخفاء عند عدم وجود حوار';

  @override
  String get scaleModeFixed => 'ثابت';

  @override
  String get scaleModeResolution => 'حسب الدقة';

  @override
  String get scaleModeWindow => 'حسب النافذة';

  @override
  String get scaleModeSmart => 'ذكي';

  @override
  String get improveAnimationOption => 'تحسين الرسوم المتحركة';

  @override
  String get complexTextOption => 'عرض النصوص المعقدة';

  @override
  String get improveSsaAssOption => 'تحسين SSA/ASS';

  @override
  String get ignoreAssFontsOption => 'تجاهل خطوط ASS';

  @override
  String get ignoreAssEffectsOption => 'تجاهل تأثيرات ASS';

  @override
  String get unicodeSupportOption => 'دعم كامل للـ Unicode RTL';

  @override
  String get antiAliasingOption => 'تحسين وضوح الحواف';

  @override
  String get hdrSupportOption => 'دعم HDR';

  @override
  String get repeatNone => 'بدون';

  @override
  String get repeatVideo => 'تكرار الفيديو';

  @override
  String get repeatPlaylist => 'تكرار القائمة';

  @override
  String get videoModeContain => 'احتواء';

  @override
  String get videoModeCover => 'تغطية';

  @override
  String get videoModeFill => 'ملء';

  @override
  String get videoModeStretch => 'تمديد';

  @override
  String get audioModeStereo => 'ستيريو';

  @override
  String get audioModeMono => 'أحادي (مونو)';

  @override
  String get audioModeSurround => 'محيطي';

  @override
  String get equalizerDialogTitle => 'المعادل الرسومي';

  @override
  String get arabicLanguageOption => 'العربية';

  @override
  String get englishLanguageOption => 'English';

  @override
  String get frenchLanguageOption => 'Français';

  @override
  String get systemLanguageOption => 'لغة النظام';

  @override
  String get chooseFont => 'اختر الخط';

  @override
  String get chooseBoost => 'اختر تعزيز الصوت';

  @override
  String get chooseAudioLanguage => 'اختر لغة الصوت';

  @override
  String get chooseEncoding => 'اختر الترميز';

  @override
  String get chooseSubtitleLanguage => 'اختر لغة الترجمة';

  @override
  String get openSubtitlesApiKeyDialogHint =>
      'أدخل مفتاح OpenSubtitles API الخاص بك';

  @override
  String get syncDefault => 'المزامنة الافتراضية للترجمة';

  @override
  String get exampleSync => 'مثال: 0.0 أو -1.5';

  @override
  String get chooseAppearance => 'اختر المظهر';

  @override
  String get chooseLanguage => 'اختر اللغة';

  @override
  String get playbackSpeedTitle => 'سرعة التشغيل';

  @override
  String get sortByTitle => 'الترتيب حسب';

  @override
  String get doubleTapSeekTitle => 'ثواني التقديم بالنقر المزدوج';

  @override
  String get controlsHideDelayTitle => 'تأخير إخفاء أدوات التحكم';

  @override
  String get seconds2 => '2 ثانية';

  @override
  String get seconds4 => '4 ثواني';

  @override
  String get seconds5 => '5 ثواني';

  @override
  String get seconds6 => '6 ثواني';

  @override
  String get seconds10 => '10 ثواني';

  @override
  String get seconds10b => '10 ثواني';

  @override
  String get seconds15 => '15 ثانية';

  @override
  String get seconds30 => '30 ثانية';

  @override
  String get longPressSpeedTitle => 'مضاعف سرعة الضغط المطول';

  @override
  String get gestureSensitivityTitle => 'حساسية الإيماءات';

  @override
  String get subtitlePreviewText => 'نص معاينة الترجمة';

  @override
  String get noActiveTrack => 'لا يوجد';

  @override
  String get audioLabel => 'الصوت';

  @override
  String get audioTracks => 'مسارات الصوت';

  @override
  String audioTracksCount(int count) {
    return '$count مسارات';
  }

  @override
  String get volumeLevel => 'مستوى الصوت';

  @override
  String get audioBoostLabel => 'تعزيز الصوت';

  @override
  String get equalizerLabel => 'المعادل';

  @override
  String get presetOff => 'إيقاف';

  @override
  String get presetRock => 'روك';

  @override
  String get presetPop => 'بوب';

  @override
  String get presetMovie => 'أفلام';

  @override
  String get presetClassical => 'كلاسيكي';

  @override
  String get presetJazz => 'جاز';

  @override
  String get presetSpeech => 'خطاب';

  @override
  String get presetCustom => 'مخصص';

  @override
  String get audioSyncLabel => 'مزامنة الصوت';

  @override
  String get outputSectionLabel => 'المخرجات';

  @override
  String get outputStereo => 'ستيريو';

  @override
  String get outputMono => 'أحادي';

  @override
  String get outputLeft => 'يسار فقط';

  @override
  String get outputRight => 'يمين فقط';

  @override
  String get output51Downmix => 'خفض 5.1';

  @override
  String get outputPassthrough => 'تمرير مباشر';

  @override
  String get preferredAudioSectionLabel => 'اللغة المفضلة';

  @override
  String get playbackSectionLabel => 'التشغيل';

  @override
  String get audioInfo => 'معلومات الصوت';

  @override
  String channelsCount(String channels) {
    return '$channels قنوات';
  }

  @override
  String audioTrackNumber(int number) {
    return 'مسار الصوت $number';
  }

  @override
  String get openGraphicEqualizer => 'فتح المعادل الرسومي';

  @override
  String get bands10 => '10 نطاقات';

  @override
  String get trebleBoostLabel => 'تعزيز التريبل';

  @override
  String get trebleBoostDesc => 'تحسين الترددات العالية';

  @override
  String get normalizeVolumeLabel => 'تطبيع مستوى الصوت';

  @override
  String get normalizeVolumeDesc => 'الحفاظ على مستويات صوت متسقة';

  @override
  String get audioDelay => 'تأخير الصوت';

  @override
  String get audioDelayHelp => 'اضبط إذا كان الصوت غير متزامن';

  @override
  String get noAudioInfo => 'لا توجد معلومات صوت متاحة';

  @override
  String get language => 'اللغة';

  @override
  String get titleLabel => 'العنوان';

  @override
  String get codec => 'الترميز';

  @override
  String get channel => 'القناة';

  @override
  String get bitrate => 'معدل البت';

  @override
  String get sampleRate => 'معدل العينة';

  @override
  String get bitDepth => 'عمق البت';

  @override
  String get unknown => 'غير معروف';

  @override
  String get subtitleLabel => 'الترجمة';

  @override
  String get embeddedSubtitles => 'ترجمات مدمجة';

  @override
  String embeddedSubtitlesCount(int count) {
    return '$count مسارات';
  }

  @override
  String get externalSubtitles => 'ترجمات خارجية';

  @override
  String get externalFile => 'تم التحميل';

  @override
  String get none => 'لا يوجد';

  @override
  String get appearance => 'المظهر';

  @override
  String get position => 'الموضع';

  @override
  String get sync => 'المزامنة';

  @override
  String get encoding => 'الترميز';

  @override
  String get advancedOptions => 'خيارات متقدمة';

  @override
  String subtitleTrackNumber(int number) {
    return 'مسار الترجمة $number';
  }

  @override
  String get pickSubtitleFile => 'اختر ملف ترجمة';

  @override
  String get searchOnlineSubtitles => 'بحث عبر الإنترنت';

  @override
  String get removeExternalSubtitle => 'إزالة الترجمة الخارجية';

  @override
  String get fontSize => 'حجم الخط';

  @override
  String get textBackground => 'خلفية النص';

  @override
  String get backgroundOpacity => 'شفافية الخلفية';

  @override
  String get italic => 'مائل';

  @override
  String get bottomMargin => 'الهامش السفلي';

  @override
  String get horizontalMargin => 'الهامش الأفقي';

  @override
  String get subtitleDelay => 'تأخير الترجمة';

  @override
  String get subtitleDelayHelp => 'اضبط إذا كانت الترجمة غير متزامنة';

  @override
  String get saveAsDefault => 'حفظ كافتراضي';

  @override
  String get saveAsDefaultDesc => 'تطبيق هذه الإعدادات على الفيديوهات القادمة';

  @override
  String get pickColor => 'اختر لوناً';

  @override
  String get subtitlesLoaded => 'تم تحميل الترجمة';

  @override
  String subtitleLoadFailed(String error) {
    return 'فشل تحميل الترجمة: $error';
  }

  @override
  String get externalSubtitleLabel => 'ترجمة خارجية';

  @override
  String get externalSubtitleRemoved => 'تمت إزالة الترجمة الخارجية';

  @override
  String get systemDefaultFont => 'خط النظام الافتراضي';

  @override
  String get screenLocked => 'الشاشة مقفلة';

  @override
  String get subtitleSettings => 'إعدادات الترجمة';

  @override
  String get audioSettings => 'إعدادات الصوت';

  @override
  String get more => 'المزيد';

  @override
  String get playbackSpeed => 'سرعة التشغيل';

  @override
  String get speed => 'السرعة';

  @override
  String get custom => 'مخصص';

  @override
  String get apply => 'تطبيق';

  @override
  String get sleepTimer => 'مؤقت النوم';

  @override
  String get selectTimeMinutes => 'اختر الوقت (بالدقائق)';

  @override
  String get sleepTimerStopped => 'أوقف مؤقت النوم التشغيل';

  @override
  String get sleepTimerStoppedMessage => 'أوقف مؤقت النوم التشغيل';

  @override
  String get customMinute => 'مخصص';

  @override
  String get start => 'بدء';

  @override
  String get tapToStartFromBeginning => 'اضغط للبدء من البداية';

  @override
  String get openSubtitlesApiKeyMissingMessage =>
      'يرجى تعيين مفتاح OpenSubtitles API في الإعدادات أولاً.';

  @override
  String get openSubtitlesApiKeyInvalidMessage => 'مفتاح API غير صالح.';

  @override
  String get noSubtitlesFound => 'لم يتم العثور على ترجمات.';

  @override
  String downloadFailed(String error) {
    return 'فشل التنزيل: $error';
  }

  @override
  String get playlistEditor => 'محرر قائمة التشغيل';

  @override
  String get releaseToOpen => 'أفلت للفتح';

  @override
  String get slideToUnlock => 'اسحب للفتح';

  @override
  String get nightModeOn => 'الوضع الليلي مفعل';

  @override
  String get nightModeOff => 'الوضع الليلي معطل';

  @override
  String playerError(String error) {
    return 'خطأ في المشغل: $error';
  }

  @override
  String get smartEnhanceWaitMessage => 'يرجى الانتظار للتحسين الذكي...';

  @override
  String get hwDecodeFallbackMessage =>
      'فشل فك التشفير بالعتاد. تم التحويل للبرمجي.';

  @override
  String get snapshotSavedMessage => 'تم حفظ لقطة الشاشة';

  @override
  String get snapshotSaveFailedMessage => 'فشل حفظ لقطة الشاشة';

  @override
  String get addedToFavoritesMessage => 'أضيف للمفضلة';

  @override
  String get removedFromFavoritesMessage => 'أزيل من المفضلة';

  @override
  String get addedToPlaylist => 'أضيف لقائمة التشغيل';

  @override
  String get alreadyInPlaylistToast => 'موجود بالفعل في القائمة';

  @override
  String get colorAdjustment => 'تعديل الألوان';

  @override
  String get colorAdjustmentTitle => 'تعديل الألوان';

  @override
  String get brightness => 'السطوع';

  @override
  String get contrast => 'التباين';

  @override
  String get saturation => 'التشبع';

  @override
  String get hue => 'تدرج اللون';

  @override
  String get autoOption => 'تلقائي';

  @override
  String get bassBoostLabel => 'تعزيز الباس';

  @override
  String get bassBoostDesc => 'تحسين الترددات المنخفضة';

  @override
  String get replayGainLabel => 'ReplayGain';

  @override
  String get replayGainDesc => 'تطبيع مستوى الصوت بين المقاطع';

  @override
  String get skipSilenceLabel => 'تخطي الصمت';

  @override
  String get skipSilenceDesc => 'تخطي الأجزاء الصامتة من الصوت';

  @override
  String get graphicEqualizerPanelTitle => 'المعادل الرسومي';

  @override
  String get repeatOff => 'إيقاف';

  @override
  String get cover => 'تغطية';

  @override
  String get fill => 'ملء';

  @override
  String get stretch => 'تمديد';

  @override
  String get contain => 'احتواء';

  @override
  String get repeatABDisabled => 'تكرار A-B معطل';

  @override
  String get repeatABSetA => 'تم تعيين A، عين B';

  @override
  String get repeatABActive => 'تكرار A-B مفعل';

  @override
  String get aspectRatio => 'أبعاد الشاشة';

  @override
  String get repeatAB => 'تكرار A-B';

  @override
  String get setPointA => 'تعيين النقطة A';

  @override
  String get resetPointA => 'إعادة ضبط النقطة A';

  @override
  String get setPointB => 'تعيين النقطة B';

  @override
  String get cancelRepeat => 'إلغاء التكرار';

  @override
  String get bookmarks => 'العلامات المرجعية';

  @override
  String get addBookmark => 'إضافة علامة مرجعية';

  @override
  String get noBookmarks => 'لا توجد علامات مرجعية';

  @override
  String get playerSettings => 'إعدادات المشغل';

  @override
  String playbackSpeedWithValue(double speed) {
    return 'سرعة التشغيل: ${speed}x';
  }

  @override
  String get rememberPosition => 'تذكر الموضع';

  @override
  String get statsForNerds => 'إحصائيات متقدمة';

  @override
  String get sortByName => 'حسب الاسم';

  @override
  String get sortBySize => 'حسب الحجم';

  @override
  String get sortByDuration => 'حسب المدة';

  @override
  String get sortByDate => 'حسب التاريخ';

  @override
  String get yes => 'نعم';

  @override
  String get no => 'لا';

  @override
  String get enabled => 'مفعل';

  @override
  String get disabled => 'معطل';

  @override
  String statsResolution(String w, String h, String name, Object height,
      Object res, Object width) {
    return 'الدقة: ${w}x$h ($name)';
  }

  @override
  String statsCodec(String codec) {
    return 'الترميز: $codec';
  }

  @override
  String statsFps(String fps) {
    return 'الإطارات: $fps';
  }

  @override
  String statsHdr(String hdr, Object status) {
    return 'HDR: $hdr';
  }

  @override
  String statsHw(String hw, Object status) {
    return 'فك التشفير بالعتاد: $hw';
  }

  @override
  String statsPosition(String pos, String dur) {
    return 'الموضع: $pos / $dur';
  }

  @override
  String statsSpeed(String speed) {
    return 'السرعة: ${speed}x';
  }

  @override
  String statsAudioDelay(String delay) {
    return 'تأخير الصوت: ${delay}ms';
  }

  @override
  String statsSubSync(String sync) {
    return 'مزامنة الترجمة: ${sync}s';
  }
}
