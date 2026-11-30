// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'SR Player';

  @override
  String get homeTab => 'Home';

  @override
  String get myFilesTab => 'My Files';

  @override
  String get recentTab => 'Recent';

  @override
  String get personalTab => 'Personal';

  @override
  String get libraryTab => 'Library';

  @override
  String get favoritesLabel => 'Favorites';

  @override
  String get playlistLabel => 'Playlist';

  @override
  String get queueLabel => 'Queue';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get allTab => 'All';

  @override
  String get foldersLabel => 'Folders';

  @override
  String get playlistTab => 'Playlist';

  @override
  String get viewAll => 'View All';

  @override
  String get videosTab => 'Videos';

  @override
  String get seriesTab => 'Series';

  @override
  String get searchVideosHint => 'Search videos';

  @override
  String get searchHint => 'Search...';

  @override
  String get noResults => 'No results found';

  @override
  String get noPreviousVideo => 'No previous video to play';

  @override
  String get backToFolders => 'Back to folders';

  @override
  String videosCount(int count) {
    return '$count videos';
  }

  @override
  String folderVideoCount(int count, String size) {
    return '$count videos ($size)';
  }

  @override
  String folderVideosCount(int count, String size) {
    return '$count videos ($size)';
  }

  @override
  String fileCount(int count) {
    return '$count files';
  }

  @override
  String get playVideo => 'Play Video';

  @override
  String get videoInfo => 'Video Info';

  @override
  String get addToFavorites => 'Add to Favorites';

  @override
  String get removeFromFavorites => 'Remove from Favorites';

  @override
  String get addToPlaylist => 'Add to Playlist';

  @override
  String get renameFile => 'Rename';

  @override
  String get share => 'Share';

  @override
  String get copyPath => 'Copy Path';

  @override
  String get openInFileManager => 'Open in File Manager';

  @override
  String get hide => 'Hide';

  @override
  String get unhide => 'Unhide';

  @override
  String get delete => 'Delete';

  @override
  String get cancel => 'Cancel';

  @override
  String get okButton => 'OK';

  @override
  String get applyButton => 'Apply';

  @override
  String get cancelButton => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get clear => 'Clear';

  @override
  String get comingSoon => 'Coming Soon';

  @override
  String get playAll => 'Play All';

  @override
  String get shufflePlay => 'Shuffle Play';

  @override
  String get hideAll => 'Hide All';

  @override
  String get unhideAll => 'Unhide All';

  @override
  String get deleteFolder => 'Delete Folder';

  @override
  String hideFilesToast(int count) {
    return 'Hidden $count files';
  }

  @override
  String get deleteFilesTitle => 'Delete Files';

  @override
  String deleteFilesConfirm(int count) {
    return 'Are you sure you want to delete $count files?';
  }

  @override
  String filesDeletedToast(int count) {
    return 'Deleted $count files';
  }

  @override
  String get deleteFileTitle => 'Delete File';

  @override
  String deleteFileConfirm(String name) {
    return 'Are you sure you want to delete $name?';
  }

  @override
  String fileDeletedToast(String name) {
    return 'Deleted $name';
  }

  @override
  String get deleteFolderTitle => 'Delete Folder';

  @override
  String deleteFolderConfirm(int count) {
    return 'Are you sure you want to delete all $count files in this folder?';
  }

  @override
  String get pathCopiedToast => 'Path copied';

  @override
  String get fileManagerError => 'Could not open file manager';

  @override
  String get renameDialogTitle => 'Rename File';

  @override
  String get newNameHint => 'New name';

  @override
  String get renameSuccess => 'Renamed successfully';

  @override
  String renameFailed(String error) {
    return 'Failed to rename: $error';
  }

  @override
  String get addToPlaylistSheetTitle => 'Add to Playlist';

  @override
  String get noPlaylistsYetMessage => 'No playlists yet';

  @override
  String get createNewPlaylistOption => 'Create New Playlist';

  @override
  String get createPlaylistTitle => 'New Playlist';

  @override
  String get newPlaylistNameHint => 'Playlist name';

  @override
  String selectedCount(int selected, int total) {
    return '$selected selected of $total';
  }

  @override
  String get shareFiles => 'Share Files';

  @override
  String get noVideosFound => 'No videos found';

  @override
  String get noRecentVideos => 'No recent videos';

  @override
  String get noFoldersFound => 'No folders found';

  @override
  String get noSeriesFound => 'No series found';

  @override
  String get noFavoriteVideos => 'No favorite videos yet';

  @override
  String get emptyPlaylist => 'Playlist is empty';

  @override
  String get noHiddenFiles => 'No hidden files';

  @override
  String get openFileHint => 'Open a file to start watching';

  @override
  String get permissionsRequiredTitle => 'Permissions Required';

  @override
  String get permissionsRequiredBody =>
      'Please grant media access to view your videos.';

  @override
  String get grantPermissionsButton => 'Grant Permissions';

  @override
  String get requestingPermissions => 'Requesting permissions...';

  @override
  String get skipButton => 'Skip';

  @override
  String get scanFailedMessage => 'Failed to scan media library.';

  @override
  String get retryButton => 'Retry';

  @override
  String get continueWatching => 'Continue Watching';

  @override
  String resumeFrom(String time) {
    return 'Resume from $time';
  }

  @override
  String get watchedStatus => 'Watched';

  @override
  String get newEpisodeStatus => 'New Episode';

  @override
  String get continueLabel => 'Continue';

  @override
  String get seasonLabel => 'Season';

  @override
  String get episodeLabel => 'Episode';

  @override
  String get favoritesTitle => 'Favorites';

  @override
  String get hiddenFilesTitle => 'Hidden Files';

  @override
  String get showAll => 'Show All';

  @override
  String get show => 'Show';

  @override
  String get unhideAllConfirmTitle => 'Unhide All';

  @override
  String get unhideAllConfirmBody =>
      'Are you sure you want to unhide all files?';

  @override
  String get removeFromPlaylist => 'Remove from Playlist';

  @override
  String get renamePlaylistTitle => 'Rename Playlist';

  @override
  String get deletePlaylistTitle => 'Delete Playlist';

  @override
  String deletePlaylistConfirmMessage(String name) {
    return 'Are you sure you want to delete \'$name\'?';
  }

  @override
  String get fileInfo => 'File Info';

  @override
  String get sizeLabel => 'Size';

  @override
  String get folderLabel => 'Folder';

  @override
  String get dateLabel => 'Date';

  @override
  String get extensionLabel => 'Extension';

  @override
  String get videoInfoLabel => 'Video Info';

  @override
  String get durationLabel => 'Duration';

  @override
  String get pathLabel => 'Path';

  @override
  String get thumbnailError => 'Thumbnail Error';

  @override
  String get fileNotFoundMessage => 'File not found';

  @override
  String get outputFileEmptyMessage => 'Output file empty';

  @override
  String get ffmpegFailedMessage => 'FFmpeg failed';

  @override
  String get timeoutMessage => 'Timeout';

  @override
  String get thumbnailExtractFailed => 'Extraction failed';

  @override
  String get errorOccurredTitle => 'An Error Occurred';

  @override
  String mediaKitInitError(String error) {
    return 'MediaKit Init Error: $error';
  }

  @override
  String ffmpegInitError(String error) {
    return 'FFmpeg Init Error: $error';
  }

  @override
  String settingsLoadError(String error) {
    return 'Settings Load Error: $error';
  }

  @override
  String get generalSection => 'General';

  @override
  String get playerSection => 'Player';

  @override
  String get audioSection => 'Audio';

  @override
  String get subtitlesSection => 'Subtitles';

  @override
  String get librarySection => 'Library';

  @override
  String get storageSection => 'Storage';

  @override
  String get backupSection => 'Backup & Restore';

  @override
  String get searchSettingsHint => 'Search settings...';

  @override
  String get noSettingsFound => 'No settings found';

  @override
  String get resetAllButton => 'Reset All Settings';

  @override
  String get resetAllDialogTitle => 'Reset Settings';

  @override
  String get resetAllDialogBody =>
      'Are you sure you want to reset all settings to default?';

  @override
  String get confirmResetButton => 'Reset';

  @override
  String get settingsSavedMessage => 'Settings saved';

  @override
  String get appearanceOption => 'Appearance';

  @override
  String get languageOption => 'Language';

  @override
  String get themeColorOption => 'Theme Color';

  @override
  String get themeColorSubtitle => 'Choose app primary color';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get themeSystem => 'System';

  @override
  String get playbackSection => 'Playback';

  @override
  String get speedSection => 'Speed';

  @override
  String get videoDisplaySection => 'Video Display';

  @override
  String get gesturesSection => 'Gestures';

  @override
  String get seekSection => 'Seek';

  @override
  String get uiSection => 'Interface';

  @override
  String get playlistSection => 'Playlist';

  @override
  String get energySection => 'Energy & Battery';

  @override
  String get controlSection => 'Controls';

  @override
  String get advancedSection => 'Advanced';

  @override
  String get autoPlayOption => 'Auto Play';

  @override
  String get resumePositionOption => 'Remember Position';

  @override
  String get rememberSpeedOption => 'Remember Speed';

  @override
  String get repeatModeOption => 'Repeat Mode';

  @override
  String get autoNextOption => 'Auto Next Video';

  @override
  String get autoPipOption => 'Auto PiP on Background';

  @override
  String get defaultSpeedOption => 'Default Speed';

  @override
  String get rememberLastSpeedOption => 'Remember Last Speed';

  @override
  String get allow4xOption => 'Allow up to 4x';

  @override
  String get pitchCorrectionOption => 'Pitch Correction';

  @override
  String get defaultVideoModeOption => 'Default Fit Mode';

  @override
  String get rememberVideoModeOption => 'Remember Fit Mode';

  @override
  String get autoRotateOption => 'Auto Rotate';

  @override
  String get autoFullscreenOption => 'Auto Fullscreen';

  @override
  String get keepScreenOnOption => 'Keep Screen On';

  @override
  String get gestureVolumeOption => 'Volume Gesture';

  @override
  String get gestureBrightnessOption => 'Brightness Gesture';

  @override
  String get gestureSeekOption => 'Seek Gesture';

  @override
  String get tapToPauseOption => 'Tap to Pause';

  @override
  String get doubleTapOption => 'Double Tap to Seek';

  @override
  String get longPressSpeedOption => 'Long Press for Speed';

  @override
  String get vibrateOnEndOption => 'Vibrate on End';

  @override
  String get seekDurationOption => 'Double Tap Seek Duration';

  @override
  String get seekPreviewOption => 'Show Seek Preview';

  @override
  String get seekTimeOption => 'Show Seek Time';

  @override
  String get autoHideControlsOption => 'Auto Hide Controls';

  @override
  String get hideDelayOption => 'Hide Delay';

  @override
  String get showRemainingTimeOption => 'Show Remaining Time';

  @override
  String get showElapsedTimeOption => 'Show Elapsed Time';

  @override
  String get showVideoTitleOption => 'Show Video Title';

  @override
  String get showBatteryOption => 'Show Battery';

  @override
  String get showClockOption => 'Show Clock';

  @override
  String get continuousPlaybackOption => 'Continuous Playback';

  @override
  String get removeAfterPlaybackOption => 'Remove After Playback';

  @override
  String get rememberPlaylistOption => 'Remember Last Playlist';

  @override
  String get savePlaylistOrderOption => 'Save Playlist Order';

  @override
  String get shufflePlaylistOption => 'Shuffle Playlist';

  @override
  String get preventLockOption => 'Prevent Screen Lock';

  @override
  String get reduceBrightnessOption => 'Dim on Pause';

  @override
  String get stopAfterVideoOption => 'Stop After Video';

  @override
  String get sleepTimerOption => 'Sleep Timer';

  @override
  String get sleepTimerDisabled => 'Disabled';

  @override
  String sleepTimerMinutes(int count, Object minutes) {
    return '$count minutes';
  }

  @override
  String get volumeKeysSeekOption => 'Volume Keys to Seek';

  @override
  String get keyboardSupportOption => 'Keyboard Support';

  @override
  String get gamepadSupportOption => 'Gamepad Support';

  @override
  String get decoderModeOption => 'Decoder Mode';

  @override
  String get fallbackSoftwareOption => 'Fallback to Software';

  @override
  String get lowLatencyOption => 'Low Latency Playback';

  @override
  String get frameDroppingOption => 'Frame Dropping';

  @override
  String get vsyncOption => 'VSync';

  @override
  String get loggingOption => 'Logging';

  @override
  String get showVideoInfoOption => 'Show Video Info';

  @override
  String get showVideoInfo => 'Show Video Info';

  @override
  String get hideVideoInfo => 'Hide Video Info';

  @override
  String get pip => 'Picture in Picture';

  @override
  String get screenshot => 'Screenshot';

  @override
  String get screenLockDisabled => 'Screen Lock Disabled';

  @override
  String get screenLockEnabled => 'Screen Lock Enabled';

  @override
  String get audioGeneralSection => 'General Audio';

  @override
  String get audioBoostOption => 'Audio Boost';

  @override
  String get audioBalanceOption => 'Audio Balance';

  @override
  String get rememberVolumeOption => 'Remember Volume per Video';

  @override
  String get resetVolumeOption => 'Reset Volume per Video';

  @override
  String get audioOutputSection => 'Output';

  @override
  String get audioOutputModeOption => 'Output Mode';

  @override
  String get audioTracksSection => 'Audio Tracks';

  @override
  String get preferredAudioLanguageOption => 'Preferred Audio Language';

  @override
  String get equalizerSection => 'Equalizer';

  @override
  String get equalizerEnabledOption => 'Enable Equalizer';

  @override
  String get openEqualizerOption => 'Open Graphic Equalizer';

  @override
  String get equalizerBandsSubtitle => '10 bands';

  @override
  String get audioSyncSection => 'Audio Sync';

  @override
  String get audioDelayOption => 'Audio Delay';

  @override
  String get resetButton => 'Reset';

  @override
  String get audioProcessingSection => 'Audio Processing';

  @override
  String get surroundSoundOption => 'Surround Sound';

  @override
  String get surroundSoundSubtitle => 'Virtualize surround sound';

  @override
  String get bassBoostOption => 'Bass Boost';

  @override
  String get bassBoostSubtitle => 'Enhance low frequencies';

  @override
  String get subAppearanceSection => 'Appearance';

  @override
  String get subPositionSection => 'Position';

  @override
  String get subBehaviorSection => 'Behavior';

  @override
  String get subCompatibilitySection => 'Compatibility';

  @override
  String get italicOption => 'Italic Text';

  @override
  String get italicSubtitle => 'Render subtitles in italic';

  @override
  String get textDirectionOption => 'Text Direction';

  @override
  String get textDirectionRTL => 'Right to Left (RTL)';

  @override
  String get textDirectionLTR => 'Left to Right (LTR)';

  @override
  String get resetAppearanceButton => 'Reset Appearance';

  @override
  String get resetPositionButton => 'Reset Position';

  @override
  String get autoShowSubtitlesOption => 'Auto Show Subtitles';

  @override
  String get autoShowSubtitlesSubtitle => 'Show subtitles when available';

  @override
  String get subtitleFolderOption => 'Subtitle Folder';

  @override
  String get subtitleEncodingOption => 'Subtitle Encoding';

  @override
  String get preferredSubtitleLanguageOption => 'Preferred Subtitle Language';

  @override
  String get defaultSyncOption => 'Default Sync';

  @override
  String get openSubtitlesApiKeyOption => 'OpenSubtitles API Key';

  @override
  String get openSubtitlesApiKeyNotSet => 'Not set';

  @override
  String get openSubtitlesApiKeySet => 'Configured';

  @override
  String get resetBehaviorButton => 'Reset Behavior';

  @override
  String get resetCompatibilityButton => 'Reset Compatibility';

  @override
  String get sortByOption => 'Sort By';

  @override
  String get sortDescOption => 'Descending';

  @override
  String get libraryGridViewOption => 'Library Grid View';

  @override
  String get foldersGridViewOption => 'Folders Grid View';

  @override
  String get recentGridViewOption => 'Recent Grid View';

  @override
  String get hiddenFilesOption => 'Hidden Files';

  @override
  String get thumbnailCacheOption => 'Thumbnail Cache';

  @override
  String get calculatingSize => 'Calculating...';

  @override
  String get clearCacheButton => 'Clear';

  @override
  String get clearCacheDialogTitle => 'Clear Cache';

  @override
  String get clearCacheDialogBody =>
      'Are you sure you want to clear the thumbnail cache?';

  @override
  String get cacheClearedMessage => 'Cache cleared';

  @override
  String get exportSettingsOption => 'Export Settings';

  @override
  String get importSettingsOption => 'Import Settings';

  @override
  String exportSuccessMessage(String path) {
    return 'Settings exported to $path';
  }

  @override
  String exportFailMessage(String error) {
    return 'Export failed: $error';
  }

  @override
  String get importSuccessMessage => 'Settings imported successfully';

  @override
  String importFailMessage(String error) {
    return 'Import failed: $error';
  }

  @override
  String get decoderAuto => 'Auto';

  @override
  String get decoderHW => 'Hardware';

  @override
  String get decoderSW => 'Software';

  @override
  String get fontSizeOption => 'Font Size';

  @override
  String get fontFamilyOption => 'Font Family';

  @override
  String get subScaleOption => 'Scale';

  @override
  String get lineSpacingOption => 'Line Spacing';

  @override
  String get maxLinesOption => 'Max Lines';

  @override
  String get wrapTextOption => 'Wrap Text';

  @override
  String get wrapTextSubtitle => 'Allow text to wrap to multiple lines';

  @override
  String get letterSpacingOption => 'Letter Spacing';

  @override
  String get wordSpacingOption => 'Word Spacing';

  @override
  String get fontWeightOption => 'Font Weight';

  @override
  String get textOpacityOption => 'Text Opacity';

  @override
  String get fontWeightLight => 'Light';

  @override
  String get fontWeightNormal => 'Normal';

  @override
  String get fontWeightSemiBold => 'Semi Bold';

  @override
  String get fontWeightBold => 'Bold';

  @override
  String get textColorOption => 'Text Color';

  @override
  String get backgroundSwitch => 'Text Background';

  @override
  String get backgroundColorOption => 'Background Color';

  @override
  String get backgroundOpacityOption => 'Background Opacity';

  @override
  String get backgroundRadiusOption => 'Background Radius';

  @override
  String get outlineSwitch => 'Outline';

  @override
  String get outlineSubtitle => 'Add text outline';

  @override
  String get outlineColorOption => 'Outline Color';

  @override
  String get outlineWidthOption => 'Outline Width';

  @override
  String get outlineScaleOption => 'Outline Scale';

  @override
  String get shadowSwitch => 'Shadow';

  @override
  String get shadowSubtitle => 'Add text shadow';

  @override
  String get shadowColorOption => 'Shadow Color';

  @override
  String get shadowOpacityOption => 'Shadow Opacity';

  @override
  String get shadowOffsetXOption => 'Shadow Offset X';

  @override
  String get shadowOffsetYOption => 'Shadow Offset Y';

  @override
  String get shadowBlurOption => 'Shadow Blur';

  @override
  String get backgroundSection => 'Background';

  @override
  String get backgroundShapeOption => 'Background Shape';

  @override
  String get backgroundBorderSwitch => 'Background Border';

  @override
  String get backgroundBorderColorOption => 'Border Color';

  @override
  String get backgroundBorderWidthOption => 'Border Width';

  @override
  String get backgroundPaddingOption => 'Background Padding';

  @override
  String get backgroundShapeRectangle => 'Rectangle';

  @override
  String get backgroundShapeRounded => 'Rounded';

  @override
  String get backgroundShapeCapsule => 'Capsule';

  @override
  String get positionOption => 'Position';

  @override
  String get bottomMarginOption => 'Bottom Margin';

  @override
  String get horizontalMarginOption => 'Horizontal Margin';

  @override
  String get verticalMarginOption => 'Vertical Margin';

  @override
  String get safeAreaPaddingOption => 'Safe Area Padding';

  @override
  String get keepInsideVideoOption => 'Keep Inside Video';

  @override
  String get keepInsideVideoSubtitle => 'Constrain subtitles to video bounds';

  @override
  String get respectNotchOption => 'Respect Notch';

  @override
  String get respectNotchSubtitle => 'Avoid screen cutouts';

  @override
  String get positionTop => 'Top';

  @override
  String get positionCenter => 'Center';

  @override
  String get positionBottom => 'Bottom';

  @override
  String get scaleModeOption => 'Scale Mode';

  @override
  String get loadLastUsedOption => 'Load Last Used';

  @override
  String get hideWhenNoDialogOption => 'Hide When No Dialog';

  @override
  String get scaleModeFixed => 'Fixed';

  @override
  String get scaleModeResolution => 'By Resolution';

  @override
  String get scaleModeWindow => 'By Window';

  @override
  String get scaleModeSmart => 'Smart';

  @override
  String get improveAnimationOption => 'Improve Animation';

  @override
  String get complexTextOption => 'Complex Text Rendering';

  @override
  String get improveSsaAssOption => 'Improve SSA/ASS';

  @override
  String get ignoreAssFontsOption => 'Ignore ASS Fonts';

  @override
  String get ignoreAssEffectsOption => 'Ignore ASS Effects';

  @override
  String get unicodeSupportOption => 'Full Unicode RTL';

  @override
  String get antiAliasingOption => 'Improve Anti-Aliasing';

  @override
  String get hdrSupportOption => 'HDR Support';

  @override
  String get repeatNone => 'None';

  @override
  String get repeatVideo => 'Repeat Video';

  @override
  String get repeatPlaylist => 'Repeat Playlist';

  @override
  String get videoModeContain => 'Contain';

  @override
  String get videoModeCover => 'Cover';

  @override
  String get videoModeFill => 'Fill';

  @override
  String get videoModeStretch => 'Stretch';

  @override
  String get audioModeStereo => 'Stereo';

  @override
  String get audioModeMono => 'Mono';

  @override
  String get audioModeSurround => 'Surround';

  @override
  String get equalizerDialogTitle => 'Graphic Equalizer';

  @override
  String get arabicLanguageOption => 'Arabic';

  @override
  String get englishLanguageOption => 'English';

  @override
  String get frenchLanguageOption => 'French';

  @override
  String get systemLanguageOption => 'System Default';

  @override
  String get chooseFont => 'Choose Font';

  @override
  String get chooseBoost => 'Choose Audio Boost';

  @override
  String get chooseAudioLanguage => 'Choose Audio Language';

  @override
  String get chooseEncoding => 'Choose Encoding';

  @override
  String get chooseSubtitleLanguage => 'Choose Subtitle Language';

  @override
  String get openSubtitlesApiKeyDialogHint =>
      'Enter your OpenSubtitles API key';

  @override
  String get syncDefault => 'Default Subtitle Sync';

  @override
  String get exampleSync => 'e.g. 0.0 or -1.5';

  @override
  String get chooseAppearance => 'Choose Appearance';

  @override
  String get chooseLanguage => 'Choose Language';

  @override
  String get playbackSpeedTitle => 'Playback Speed';

  @override
  String get sortByTitle => 'Sort By';

  @override
  String get doubleTapSeekTitle => 'Double Tap Seek Seconds';

  @override
  String get controlsHideDelayTitle => 'Controls Hide Delay';

  @override
  String get seconds2 => '2 seconds';

  @override
  String get seconds4 => '4 seconds';

  @override
  String get seconds5 => '5 seconds';

  @override
  String get seconds6 => '6 seconds';

  @override
  String get seconds10 => '10 seconds';

  @override
  String get seconds10b => '10 seconds';

  @override
  String get seconds15 => '15 seconds';

  @override
  String get seconds30 => '30 seconds';

  @override
  String get longPressSpeedTitle => 'Long Press Speed Multiplier';

  @override
  String get gestureSensitivityTitle => 'Gesture Sensitivity';

  @override
  String get subtitlePreviewText => 'Subtitle preview text';

  @override
  String get noActiveTrack => 'None';

  @override
  String get audioLabel => 'Audio';

  @override
  String get audioTracks => 'Audio Tracks';

  @override
  String audioTracksCount(int count) {
    return '$count tracks';
  }

  @override
  String get volumeLevel => 'Volume';

  @override
  String get audioBoostLabel => 'Audio Boost';

  @override
  String get equalizerLabel => 'Equalizer';

  @override
  String get presetOff => 'Off';

  @override
  String get presetRock => 'Rock';

  @override
  String get presetPop => 'Pop';

  @override
  String get presetMovie => 'Movie';

  @override
  String get presetClassical => 'Classical';

  @override
  String get presetJazz => 'Jazz';

  @override
  String get presetSpeech => 'Speech';

  @override
  String get presetCustom => 'Custom';

  @override
  String get audioSyncLabel => 'Audio Sync';

  @override
  String get outputSectionLabel => 'Output';

  @override
  String get outputStereo => 'Stereo';

  @override
  String get outputMono => 'Mono';

  @override
  String get outputLeft => 'Left Only';

  @override
  String get outputRight => 'Right Only';

  @override
  String get output51Downmix => '5.1 Downmix';

  @override
  String get outputPassthrough => 'Passthrough';

  @override
  String get preferredAudioSectionLabel => 'Preferred Language';

  @override
  String get playbackSectionLabel => 'Playback';

  @override
  String get audioInfo => 'Audio Info';

  @override
  String channelsCount(String channels) {
    return '$channels channels';
  }

  @override
  String audioTrackNumber(int number) {
    return 'Audio Track $number';
  }

  @override
  String get openGraphicEqualizer => 'Open Graphic Equalizer';

  @override
  String get bands10 => '10 bands';

  @override
  String get trebleBoostLabel => 'Treble Boost';

  @override
  String get trebleBoostDesc => 'Enhance high frequencies';

  @override
  String get normalizeVolumeLabel => 'Normalize Volume';

  @override
  String get normalizeVolumeDesc => 'Maintain consistent audio levels';

  @override
  String get audioDelay => 'Audio Delay';

  @override
  String get audioDelayHelp => 'Adjust if audio is out of sync';

  @override
  String get noAudioInfo => 'No audio info available';

  @override
  String get language => 'Language';

  @override
  String get titleLabel => 'Title';

  @override
  String get codec => 'Codec';

  @override
  String get channel => 'Channel';

  @override
  String get bitrate => 'Bitrate';

  @override
  String get sampleRate => 'Sample Rate';

  @override
  String get bitDepth => 'Bit Depth';

  @override
  String get unknown => 'Unknown';

  @override
  String get subtitleLabel => 'Subtitles';

  @override
  String get embeddedSubtitles => 'Embedded Subtitles';

  @override
  String embeddedSubtitlesCount(int count) {
    return '$count tracks';
  }

  @override
  String get externalSubtitles => 'External Subtitles';

  @override
  String get externalFile => 'Loaded';

  @override
  String get none => 'None';

  @override
  String get appearance => 'Appearance';

  @override
  String get position => 'Position';

  @override
  String get sync => 'Sync';

  @override
  String get encoding => 'Encoding';

  @override
  String get advancedOptions => 'Advanced Options';

  @override
  String subtitleTrackNumber(int number) {
    return 'Subtitle Track $number';
  }

  @override
  String get pickSubtitleFile => 'Pick Subtitle File';

  @override
  String get searchOnlineSubtitles => 'Search Online';

  @override
  String get removeExternalSubtitle => 'Remove External Subtitle';

  @override
  String get fontSize => 'Font Size';

  @override
  String get textBackground => 'Text Background';

  @override
  String get backgroundOpacity => 'Background Opacity';

  @override
  String get italic => 'Italic';

  @override
  String get bottomMargin => 'Bottom Margin';

  @override
  String get horizontalMargin => 'Horizontal Margin';

  @override
  String get subtitleDelay => 'Subtitle Delay';

  @override
  String get subtitleDelayHelp => 'Adjust if subtitles are out of sync';

  @override
  String get saveAsDefault => 'Save as Default';

  @override
  String get saveAsDefaultDesc => 'Apply these settings to future videos';

  @override
  String get pickColor => 'Pick a Color';

  @override
  String get subtitlesLoaded => 'Subtitles loaded';

  @override
  String subtitleLoadFailed(String error) {
    return 'Failed to load subtitles: $error';
  }

  @override
  String get externalSubtitleLabel => 'External Subtitle';

  @override
  String get externalSubtitleRemoved => 'External subtitle removed';

  @override
  String get systemDefaultFont => 'System Default';

  @override
  String get screenLocked => 'Screen Locked';

  @override
  String get subtitleSettings => 'Subtitle Settings';

  @override
  String get audioSettings => 'Audio Settings';

  @override
  String get more => 'More';

  @override
  String get playbackSpeed => 'Playback Speed';

  @override
  String get speed => 'Speed';

  @override
  String get custom => 'Custom';

  @override
  String get apply => 'Apply';

  @override
  String get sleepTimer => 'Sleep Timer';

  @override
  String get selectTimeMinutes => 'Select Time (Minutes)';

  @override
  String get sleepTimerStopped => 'Sleep timer stopped playback';

  @override
  String get sleepTimerStoppedMessage => 'Sleep timer stopped playback';

  @override
  String get customMinute => 'Custom';

  @override
  String get start => 'Start';

  @override
  String get tapToStartFromBeginning => 'Tap to start from beginning';

  @override
  String get openSubtitlesApiKeyMissingMessage =>
      'Please set your OpenSubtitles API key in settings first.';

  @override
  String get openSubtitlesApiKeyInvalidMessage => 'Invalid API Key.';

  @override
  String get noSubtitlesFound => 'No subtitles found.';

  @override
  String downloadFailed(String error) {
    return 'Download failed: $error';
  }

  @override
  String get playlistEditor => 'Playlist Editor';

  @override
  String get releaseToOpen => 'Release to open';

  @override
  String get slideToUnlock => 'Slide to unlock';

  @override
  String get nightModeOn => 'Night Mode ON';

  @override
  String get nightModeOff => 'Night Mode OFF';

  @override
  String playerError(String error) {
    return 'Player Error: $error';
  }

  @override
  String get smartEnhanceWaitMessage => 'Please wait for Smart Enhance...';

  @override
  String get hwDecodeFallbackMessage =>
      'Hardware decoding failed. Reverted to software.';

  @override
  String get snapshotSavedMessage => 'Screenshot saved';

  @override
  String get snapshotSaveFailedMessage => 'Failed to save screenshot';

  @override
  String get addedToFavoritesMessage => 'Added to favorites';

  @override
  String get removedFromFavoritesMessage => 'Removed from favorites';

  @override
  String get addedToPlaylist => 'Added to playlist';

  @override
  String get alreadyInPlaylistToast => 'Already in playlist';

  @override
  String get colorAdjustment => 'Color Adjustment';

  @override
  String get colorAdjustmentTitle => 'Color Adjustment';

  @override
  String get brightness => 'Brightness';

  @override
  String get contrast => 'Contrast';

  @override
  String get saturation => 'Saturation';

  @override
  String get hue => 'Hue';

  @override
  String get autoOption => 'Auto';

  @override
  String get bassBoostLabel => 'Bass Boost';

  @override
  String get bassBoostDesc => 'Enhance low frequencies';

  @override
  String get replayGainLabel => 'ReplayGain';

  @override
  String get replayGainDesc => 'Normalize volume across tracks';

  @override
  String get skipSilenceLabel => 'Skip Silence';

  @override
  String get skipSilenceDesc => 'Skip silent parts of the audio';

  @override
  String get graphicEqualizerPanelTitle => 'Graphic Equalizer';

  @override
  String get repeatOff => 'Off';

  @override
  String get cover => 'Cover';

  @override
  String get fill => 'Fill';

  @override
  String get stretch => 'Stretch';

  @override
  String get contain => 'Contain';

  @override
  String get repeatABDisabled => 'Repeat A-B Disabled';

  @override
  String get repeatABSetA => 'A set, set B';

  @override
  String get repeatABActive => 'Repeat A-B Active';

  @override
  String get aspectRatio => 'Aspect Ratio';

  @override
  String get repeatAB => 'Repeat A-B';

  @override
  String get setPointA => 'Set Point A';

  @override
  String get resetPointA => 'Reset Point A';

  @override
  String get setPointB => 'Set Point B';

  @override
  String get cancelRepeat => 'Cancel Repeat';

  @override
  String get bookmarks => 'Bookmarks';

  @override
  String get addBookmark => 'Add Bookmark';

  @override
  String get noBookmarks => 'No bookmarks yet';

  @override
  String get playerSettings => 'Player Settings';

  @override
  String playbackSpeedWithValue(double speed) {
    return 'Playback Speed: ${speed}x';
  }

  @override
  String get rememberPosition => 'Remember Position';

  @override
  String get statsForNerds => 'Stats for Nerds';

  @override
  String get sortByName => 'By Name';

  @override
  String get sortBySize => 'By Size';

  @override
  String get sortByDuration => 'By Duration';

  @override
  String get sortByDate => 'By Date';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get enabled => 'Enabled';

  @override
  String get disabled => 'Disabled';

  @override
  String statsResolution(String w, String h, String name, Object height,
      Object res, Object width) {
    return 'Resolution: ${w}x$h ($name)';
  }

  @override
  String statsCodec(String codec) {
    return 'Codec: $codec';
  }

  @override
  String statsFps(String fps) {
    return 'FPS: $fps';
  }

  @override
  String statsHdr(String hdr, Object status) {
    return 'HDR: $hdr';
  }

  @override
  String statsHw(String hw, Object status) {
    return 'HW Decode: $hw';
  }

  @override
  String statsPosition(String pos, String dur) {
    return 'Position: $pos / $dur';
  }

  @override
  String statsSpeed(String speed) {
    return 'Speed: ${speed}x';
  }

  @override
  String statsAudioDelay(String delay) {
    return 'Audio Delay: ${delay}ms';
  }

  @override
  String statsSubSync(String sync) {
    return 'Sub Sync: ${sync}s';
  }
}
