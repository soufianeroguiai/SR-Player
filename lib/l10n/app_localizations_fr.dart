// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String mediaKitInitError(String error) {
    return 'Échec de l\'initialisation de MediaKit :\n$error';
  }

  @override
  String ffmpegInitError(String error) {
    return 'Échec de l\'initialisation de FFmpeg :\n$error';
  }

  @override
  String settingsLoadError(String error) {
    return 'Échec du chargement des paramètres :\n$error';
  }

  @override
  String get errorOccurredTitle => 'Désolé, une erreur est survenue';

  @override
  String get retryButton => 'Réessayer';

  @override
  String get requestingPermissions => 'Demande des autorisations...';

  @override
  String get permissionsRequiredTitle => 'Autorisations requises';

  @override
  String get permissionsRequiredBody =>
      'L\'application a besoin de l\'autorisation d\'accès aux médias pour afficher les vidéos.';

  @override
  String get grantPermissionsButton => 'Accorder les autorisations';

  @override
  String get scanFailedMessage =>
      'Impossible de charger les vidéos. Tirez vers le bas ou appuyez pour réessayer.';

  @override
  String get createNewPlaylistOption => 'Créer une nouvelle playlist';

  @override
  String get noPlaylistsYetMessage => 'Aucune playlist pour le moment';

  @override
  String get renamePlaylistTitle => 'Renommer la playlist';

  @override
  String get deletePlaylistTitle => 'Supprimer la playlist';

  @override
  String deletePlaylistConfirmMessage(String name) {
    return 'Supprimer la playlist « $name » ?';
  }

  @override
  String get newPlaylistNameHint => 'Nom de la playlist';

  @override
  String get createPlaylistTitle => 'Nouvelle playlist';

  @override
  String get addToPlaylistSheetTitle => 'Ajouter à la playlist';

  @override
  String get removeFromPlaylist => 'Retirer de la playlist';

  @override
  String get skipButton => 'Ignorer';

  @override
  String get favoritesTitle => 'Favoris';

  @override
  String get noFavoriteVideos => 'Aucune vidéo favorite';

  @override
  String get languageSettingLabel => 'Langue';

  @override
  String get systemLanguageOption => 'Langue du système';

  @override
  String get arabicLanguageOption => 'Arabe';

  @override
  String get englishLanguageOption => 'Anglais';

  @override
  String get frenchLanguageOption => 'Français';

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get generalSection => 'Général';

  @override
  String get appearanceOption => 'Apparence';

  @override
  String get languageOption => 'Langue';

  @override
  String get themeColorOption => 'Couleur de l\'application';

  @override
  String get themeColorSubtitle =>
      'Couleur principale de l\'interface (Material You)';

  @override
  String get playerSection => 'Lecteur';

  @override
  String get playbackSection => 'Lecture';

  @override
  String get autoPlayOption => 'Lecture automatique';

  @override
  String get resumePositionOption => 'Reprendre la dernière position';

  @override
  String get rememberSpeedOption => 'Mémoriser la vitesse';

  @override
  String get repeatModeOption => 'Mode répétition';

  @override
  String get repeatNone => 'Aucune';

  @override
  String get repeatVideo => 'Répétition : vidéo';

  @override
  String get repeatPlaylist => 'Répétition : playlist';

  @override
  String get autoNextOption => 'Vidéo suivante automatique';

  @override
  String get autoPipOption => 'Picture-in-picture automatique';

  @override
  String get speedSection => 'Vitesse de lecture';

  @override
  String get defaultSpeedOption => 'Vitesse par défaut';

  @override
  String get rememberLastSpeedOption => 'Mémoriser la dernière vitesse';

  @override
  String get allow4xOption => 'Autoriser la vitesse jusqu\'à 4×';

  @override
  String get pitchCorrectionOption => 'Correction de la tonalité';

  @override
  String get videoDisplaySection => 'Affichage vidéo';

  @override
  String get defaultVideoModeOption => 'Mode par défaut';

  @override
  String get rememberVideoModeOption => 'Mémoriser le dernier mode';

  @override
  String get autoRotateOption => 'Rotation automatique';

  @override
  String get autoFullscreenOption => 'Plein écran automatique';

  @override
  String get keepScreenOnOption => 'Garder l\'écran allumé';

  @override
  String get gesturesSection => 'Gestes';

  @override
  String get gestureVolumeOption => 'Glisser pour le volume';

  @override
  String get gestureBrightnessOption => 'Glisser pour la luminosité';

  @override
  String get gestureSeekOption => 'Glisser pour avancer/reculer';

  @override
  String get tapToPauseOption => 'Appuyer pour pause';

  @override
  String get doubleTapOption => 'Double appui';

  @override
  String get longPressSpeedOption => 'Appui long = vitesse temporaire ×2';

  @override
  String get vibrateOnEndOption => 'Vibrer à la fin';

  @override
  String get seekSection => 'Recherche';

  @override
  String get seekDurationOption => 'Durée du saut';

  @override
  String get seekPreviewOption => 'Afficher l\'aperçu pendant le glissement';

  @override
  String get seekTimeOption => 'Afficher le temps pendant le glissement';

  @override
  String get uiSection => 'Interface du lecteur';

  @override
  String get autoHideControlsOption => 'Masquer automatiquement les boutons';

  @override
  String get hideDelayOption => 'Délai de masquage';

  @override
  String get showRemainingTimeOption => 'Afficher le temps restant';

  @override
  String get showElapsedTimeOption => 'Afficher le temps écoulé';

  @override
  String get showVideoTitleOption => 'Afficher le titre de la vidéo';

  @override
  String get showBatteryOption => 'Afficher la batterie';

  @override
  String get showClockOption => 'Afficher l\'horloge';

  @override
  String get playlistSection => 'Listes de lecture';

  @override
  String get continuousPlaybackOption => 'Lecture en continu';

  @override
  String get removeAfterPlaybackOption => 'Supprimer après lecture';

  @override
  String get rememberPlaylistOption => 'Mémoriser la dernière liste';

  @override
  String get savePlaylistOrderOption => 'Enregistrer l\'ordre de lecture';

  @override
  String get shufflePlaylistOption => 'Lecture aléatoire';

  @override
  String get energySection => 'Énergie';

  @override
  String get preventLockOption => 'Empêcher le verrouillage de l\'écran';

  @override
  String get reduceBrightnessOption => 'Réduire la luminosité en pause';

  @override
  String get stopAfterVideoOption => 'Arrêter après la fin de la vidéo';

  @override
  String get sleepTimerOption => 'Minuterie';

  @override
  String get sleepTimerDisabled => 'Désactivé';

  @override
  String sleepTimerMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get controlSection => 'Contrôle';

  @override
  String get volumeKeysSeekOption => 'Touches volume pour avancer';

  @override
  String get keyboardSupportOption => 'Prise en charge du clavier';

  @override
  String get gamepadSupportOption => 'Prise en charge de la manette';

  @override
  String get advancedSection => 'Avancé';

  @override
  String get decoderModeOption => 'Mode de décodage';

  @override
  String get fallbackSoftwareOption => 'Repli sur logiciel';

  @override
  String get lowLatencyOption => 'Lecture à faible latence';

  @override
  String get frameDroppingOption => 'Abandon d\'images';

  @override
  String get vsyncOption => 'VSync';

  @override
  String get loggingOption => 'Journalisation';

  @override
  String get showVideoInfoOption => 'Afficher les infos vidéo';

  @override
  String get audioSection => 'Audio';

  @override
  String get audioGeneralSection => 'Général';

  @override
  String get audioBoostOption => 'Amplification par défaut';

  @override
  String get audioBalanceOption => 'Balance';

  @override
  String get rememberVolumeOption => 'Mémoriser le volume par vidéo';

  @override
  String get resetVolumeOption => 'Réinitialiser le volume par vidéo';

  @override
  String get audioOutputSection => 'Sortie audio';

  @override
  String get audioOutputModeOption => 'Mode de sortie';

  @override
  String get autoBluetoothOption => 'Basculer automatiquement en Bluetooth';

  @override
  String get audioTracksSection => 'Pistes audio';

  @override
  String get preferredAudioLanguageOption => 'Langue audio préférée';

  @override
  String get equalizerSection => 'Égaliseur';

  @override
  String get equalizerEnabledOption => 'Activer l\'égaliseur';

  @override
  String get openEqualizerOption => 'Ouvrir l\'égaliseur graphique';

  @override
  String get equalizerBandsSubtitle => '10 bandes';

  @override
  String get audioSyncSection => 'Synchronisation audio';

  @override
  String get audioDelayOption => 'Délai audio (ms)';

  @override
  String get resetButton => 'Réinitialiser';

  @override
  String get audioProcessingSection => 'Traitement audio';

  @override
  String get surroundSoundOption => 'Son surround';

  @override
  String get surroundSoundSubtitle => 'Simulation surround virtuelle';

  @override
  String get bassBoostOption => 'Amplificateur de basses';

  @override
  String get bassBoostSubtitle => 'Amplifier les basses fréquences';

  @override
  String get subtitlesSection => 'Sous-titres';

  @override
  String get subAppearanceSection => 'Apparence';

  @override
  String get subPositionSection => 'Position';

  @override
  String get subBehaviorSection => 'Comportement';

  @override
  String get subCompatibilitySection => 'Compatibilité';

  @override
  String get fontSizeOption => 'Taille de police';

  @override
  String get fontFamilyOption => 'Police';

  @override
  String get subScaleOption => 'Échelle des sous-titres';

  @override
  String get lineSpacingOption => 'Interligne';

  @override
  String get maxLinesOption => 'Nombre max de lignes';

  @override
  String get wrapTextOption => 'Retour à la ligne';

  @override
  String get wrapTextSubtitle => 'Retour à la ligne automatique';

  @override
  String get letterSpacingOption => 'Espacement des lettres';

  @override
  String get wordSpacingOption => 'Espacement des mots';

  @override
  String get fontWeightOption => 'Poids de la police';

  @override
  String get fontWeightLight => 'Léger';

  @override
  String get fontWeightNormal => 'Normal';

  @override
  String get fontWeightSemiBold => 'Demi-gras';

  @override
  String get fontWeightBold => 'Gras';

  @override
  String get textOpacityOption => 'Opacité du texte';

  @override
  String get textColorOption => 'Couleur du texte';

  @override
  String get backgroundSwitch => 'Arrière-plan du texte';

  @override
  String get backgroundColorOption => 'Couleur d\'arrière-plan';

  @override
  String get backgroundOpacityOption => 'Opacité d\'arrière-plan';

  @override
  String get backgroundRadiusOption => 'Rayon d\'arrière-plan';

  @override
  String get outlineSwitch => 'Contour du texte';

  @override
  String get outlineSubtitle => 'Contour autour de chaque caractère';

  @override
  String get outlineColorOption => 'Couleur du contour';

  @override
  String get outlineWidthOption => 'Épaisseur du contour';

  @override
  String get outlineScaleOption => 'Échelle du contour';

  @override
  String get shadowSwitch => 'Ombre du texte';

  @override
  String get shadowSubtitle => 'Ombre derrière le texte';

  @override
  String get shadowColorOption => 'Couleur de l\'ombre';

  @override
  String get shadowOpacityOption => 'Opacité de l\'ombre';

  @override
  String get shadowOffsetXOption => 'Décalage horizontal';

  @override
  String get shadowOffsetYOption => 'Décalage vertical';

  @override
  String get shadowBlurOption => 'Flou de l\'ombre';

  @override
  String get backgroundSection => 'Arrière-plan';

  @override
  String get backgroundShapeOption => 'Forme de l\'arrière-plan';

  @override
  String get backgroundShapeRectangle => 'Rectangle';

  @override
  String get backgroundShapeRounded => 'Arrondi';

  @override
  String get backgroundShapeCapsule => 'Capsule';

  @override
  String get backgroundBorderSwitch => 'Bordure d\'arrière-plan';

  @override
  String get backgroundBorderColorOption => 'Couleur de la bordure';

  @override
  String get backgroundBorderWidthOption => 'Épaisseur de la bordure';

  @override
  String get backgroundPaddingOption => 'Marge intérieure';

  @override
  String get italicOption => 'Effet italique';

  @override
  String get italicSubtitle =>
      'Activer la police italique pour les sous-titres';

  @override
  String get resetAppearanceButton => 'Réinitialiser l\'apparence';

  @override
  String get positionOption => 'Position des sous-titres';

  @override
  String get positionTop => 'Haut';

  @override
  String get positionCenter => 'Centre';

  @override
  String get positionBottom => 'Bas';

  @override
  String get bottomMarginOption => 'Marge inférieure';

  @override
  String get horizontalMarginOption => 'Marge horizontale';

  @override
  String get verticalMarginOption => 'Marge verticale';

  @override
  String get safeAreaPaddingOption => 'Marge de sécurité';

  @override
  String get keepInsideVideoOption => 'Rester dans la vidéo';

  @override
  String get keepInsideVideoSubtitle =>
      'Empêcher les sous-titres de sortir des limites vidéo';

  @override
  String get respectNotchOption => 'Respecter l\'encoche';

  @override
  String get respectNotchSubtitle => 'Éviter la zone de l\'encoche';

  @override
  String get textDirectionOption => 'Direction du texte';

  @override
  String get textDirectionRTL => 'De droite à gauche';

  @override
  String get textDirectionLTR => 'De gauche à droite';

  @override
  String get resetPositionButton => 'Réinitialiser la position';

  @override
  String get autoShowSubtitlesOption =>
      'Afficher automatiquement les sous-titres';

  @override
  String get autoShowSubtitlesSubtitle => 'Activer au démarrage de la lecture';

  @override
  String get subtitleFolderOption => 'Dossier des sous-titres';

  @override
  String get subtitleEncodingOption => 'Encodage des caractères';

  @override
  String get preferredSubtitleLanguageOption => 'Langue de sous-titre préférée';

  @override
  String get defaultSyncOption => 'Synchronisation par défaut';

  @override
  String get openSubtitlesApiKeyOption => 'Clé API OpenSubtitles';

  @override
  String get openSubtitlesApiKeyDialogHint =>
      'Requis pour rechercher des sous-titres en ligne. Créez un compte gratuit sur opensubtitles.com pour obtenir votre clé.';

  @override
  String get openSubtitlesApiKeyNotSet => 'Non défini';

  @override
  String get openSubtitlesApiKeySet => 'Défini';

  @override
  String get openSubtitlesApiKeyMissingMessage =>
      'Entrez votre clé API OpenSubtitles dans les paramètres pour rechercher des sous-titres en ligne';

  @override
  String get openSubtitlesApiKeyInvalidMessage =>
      'Clé API invalide - vérifiez-la dans les paramètres';

  @override
  String get scaleModeOption => 'Mode d\'échelle';

  @override
  String get scaleModeFixed => 'Taille fixe';

  @override
  String get scaleModeResolution => 'Par résolution';

  @override
  String get scaleModeWindow => 'Par fenêtre';

  @override
  String get scaleModeSmart => 'Intelligent (recommandé)';

  @override
  String get loadLastUsedOption => 'Charger le dernier sous-titre utilisé';

  @override
  String get hideWhenNoDialogOption => 'Masquer quand pas de dialogue';

  @override
  String get resetBehaviorButton => 'Réinitialiser le comportement';

  @override
  String get improveAnimationOption => 'Améliorer l\'animation de la police';

  @override
  String get complexTextOption => 'Rendu de texte complexe';

  @override
  String get improveSsaAssOption => 'Améliorer le rendu SSA/ASS';

  @override
  String get ignoreAssFontsOption => 'Ignorer les polices ASS';

  @override
  String get ignoreAssEffectsOption => 'Ignorer les effets ASS';

  @override
  String get unicodeSupportOption => 'Support Unicode complet';

  @override
  String get antiAliasingOption => 'Anti-crénelage';

  @override
  String get hdrSupportOption => 'Support HDR';

  @override
  String get resetCompatibilityButton => 'Réinitialiser la compatibilité';

  @override
  String get librarySection => 'Bibliothèque';

  @override
  String get sortByOption => 'Tri par défaut';

  @override
  String get sortDescOption => 'Ordre décroissant';

  @override
  String get libraryGridViewOption => 'Vue en grille de la bibliothèque';

  @override
  String get foldersGridViewOption => 'Vue en grille des dossiers';

  @override
  String get recentGridViewOption => 'Vue en grille des récents';

  @override
  String get hiddenFilesOption => 'Fichiers cachés';

  @override
  String get storageSection => 'Stockage';

  @override
  String get thumbnailCacheOption => 'Cache des miniatures';

  @override
  String get calculatingSize => 'Calcul en cours...';

  @override
  String get clearCacheButton => 'Effacer';

  @override
  String get backupSection => 'Sauvegarde';

  @override
  String get exportSettingsOption => 'Exporter les paramètres';

  @override
  String get importSettingsOption => 'Importer les paramètres';

  @override
  String get resetAllButton => 'Réinitialiser tous les paramètres';

  @override
  String get resetAllDialogTitle => 'Réinitialiser les paramètres';

  @override
  String get resetAllDialogBody =>
      'Voulez-vous vraiment réinitialiser tous les paramètres par défaut ?';

  @override
  String get cancelButton => 'Annuler';

  @override
  String get confirmResetButton => 'Réinitialiser';

  @override
  String get settingsSavedMessage => 'Paramètres restaurés';

  @override
  String get clearCacheDialogTitle => 'Effacer le cache des miniatures';

  @override
  String get clearCacheDialogBody =>
      'Toutes les miniatures en cache seront supprimées et régénérées à la prochaine ouverture de la bibliothèque.';

  @override
  String get cacheClearedMessage => 'Cache des miniatures effacé';

  @override
  String exportSuccessMessage(String path) {
    return 'Paramètres enregistrés dans : $path';
  }

  @override
  String exportFailMessage(String error) {
    return 'Échec de l\'exportation : $error';
  }

  @override
  String get importSuccessMessage => 'Paramètres importés avec succès';

  @override
  String importFailMessage(String error) {
    return 'Échec de l\'importation : $error';
  }

  @override
  String get decoderAuto => 'Auto (recommandé)';

  @override
  String get decoderHW => 'HW+ (matériel)';

  @override
  String get decoderSW => 'SW (logiciel)';

  @override
  String get colorFormatYCbCr => 'YCbCr (défaut)';

  @override
  String get colorFormatRGBFull => 'RGB Full (couleurs vives)';

  @override
  String get colorFormatRGBLimited => 'RGB Limited';

  @override
  String get themeDark => 'Sombre';

  @override
  String get themeLight => 'Clair';

  @override
  String get themeSystem => 'Système';

  @override
  String get sortByName => 'Nom';

  @override
  String get sortBySize => 'Taille';

  @override
  String get sortByDuration => 'Durée';

  @override
  String get sortByDate => 'Date';

  @override
  String get videoModeContain => 'Contenir';

  @override
  String get videoModeCover => 'Couvrir';

  @override
  String get videoModeFill => 'Remplir';

  @override
  String get videoModeStretch => 'Étirer';

  @override
  String get audioModeStereo => 'Stéréo';

  @override
  String get audioModeMono => 'Mono';

  @override
  String get audioModeSurround => 'Surround';

  @override
  String get equalizerDialogTitle => 'Égaliseur graphique';

  @override
  String get applyButton => 'Appliquer';

  @override
  String get appTitle => 'SR Player';

  @override
  String get searchSettingsHint => 'Rechercher dans les réglages';

  @override
  String get noSettingsFound => 'Aucun résultat';

  @override
  String get continueWatching => 'Reprendre la lecture';

  @override
  String get musicTab => 'Musique';

  @override
  String get searchSongsHint => 'Rechercher des morceaux';

  @override
  String get playAllSongs => 'Tout lire';

  @override
  String get shuffleSongs => 'Aléatoire';

  @override
  String get nowPlaying => 'En cours de lecture';

  @override
  String get queueTitle => 'File d\'attente';

  @override
  String get sleepTimerTitle => 'Minuteur de veille';

  @override
  String get sleepTimerOff => 'Désactiver le minuteur';

  @override
  String get minutesUnit => 'min';

  @override
  String get noSongsFound => 'Aucun morceau sur cet appareil';

  @override
  String get foldersChip => 'Dossiers';

  @override
  String get playNextAction => 'Lire ensuite';

  @override
  String get addToQueueAction => 'Ajouter à la file';

  @override
  String get stopMusicAction => 'Arrêter la lecture';

  @override
  String get musicPermissionNeeded =>
      'L\'autorisation d\'accès à l\'audio est requise';

  @override
  String get musicOpenSettings => 'Ouvrir les paramètres';

  @override
  String get allSongsChip => 'Tout';

  @override
  String get searchVideosHint => 'Rechercher des vidéos';

  @override
  String get libraryTab => 'Bibliothèque';

  @override
  String get videosTab => 'Vidéos';

  @override
  String get seriesTab => 'Séries';

  @override
  String get noSeriesFound => 'Aucun épisode à regrouper';

  @override
  String get seasonLabel => 'Saison';

  @override
  String get episodeLabel => 'épisodes';

  @override
  String get watchedStatus => 'Vu';

  @override
  String get continueLabel => 'Continuer';

  @override
  String get newEpisodeStatus => 'Nouveau';

  @override
  String get myFilesTab => 'Mes fichiers';

  @override
  String get recentTab => 'Récents';

  @override
  String get personalTab => 'Personnel';

  @override
  String get collectionsTooltip => 'Collections';

  @override
  String get viewOptionsTooltip => 'Options d\'affichage et de tri';

  @override
  String get searchTooltip => 'Rechercher';

  @override
  String get favoritesLabel => 'Favoris';

  @override
  String get playlistLabel => 'Liste de lecture';

  @override
  String get queueLabel => 'File d\'attente';

  @override
  String get gridView => 'Grille';

  @override
  String get listView => 'Liste';

  @override
  String get descending => 'Décroissant';

  @override
  String get ascending => 'Croissant';

  @override
  String get noPreviousVideo => 'Aucune vidéo précédente';

  @override
  String selectedCount(int selected, int total) {
    return '$selected / $total sélectionné(s)';
  }

  @override
  String get shareFiles => 'Partager les fichiers';

  @override
  String hiddenFilesToast(int count) {
    return '$count fichier(s) masqué(s)';
  }

  @override
  String get backToFolders => 'Retour aux dossiers';

  @override
  String videosCount(int count) {
    return '$count vidéo(s)';
  }

  @override
  String get playVideo => 'Lire';

  @override
  String get videoInfo => 'Infos vidéo';

  @override
  String get addToFavorites => 'Ajouter aux favoris';

  @override
  String get removeFromFavorites => 'Retirer des favoris';

  @override
  String get addToPlaylist => 'Ajouter à la playlist';

  @override
  String get alreadyInPlaylist => 'Déjà dans la liste';

  @override
  String get addedToPlaylist => 'Ajouté à la liste';

  @override
  String get alreadyInPlaylistToast => 'Fichier déjà dans la liste';

  @override
  String get renameFile => 'Renommer';

  @override
  String get share => 'Partager';

  @override
  String get copyPath => 'Copier le chemin';

  @override
  String get openInFileManager => 'Ouvrir dans le gestionnaire';

  @override
  String get hide => 'Masquer';

  @override
  String get unhide => 'Afficher';

  @override
  String get delete => 'Supprimer';

  @override
  String get playAll => 'Tout lire';

  @override
  String get shufflePlay => 'Lecture aléatoire';

  @override
  String get hideAll => 'Tout masquer';

  @override
  String get unhideAll => 'Tout afficher';

  @override
  String get deleteFolder => 'Supprimer le dossier';

  @override
  String get renameDialogTitle => 'Renommer';

  @override
  String get newNameHint => 'Nouveau nom';

  @override
  String get okButton => 'OK';

  @override
  String get deleteFileTitle => 'Supprimer le fichier';

  @override
  String deleteFileConfirm(String name) {
    return 'Voulez-vous vraiment supprimer \"$name\" ?';
  }

  @override
  String get deleteFilesTitle => 'Supprimer les fichiers';

  @override
  String deleteFilesConfirm(int count) {
    return 'Voulez-vous vraiment supprimer $count vidéo(s) ?';
  }

  @override
  String get deleteFolderTitle => 'Supprimer le dossier';

  @override
  String deleteFolderConfirm(int count) {
    return 'Voulez-vous vraiment supprimer $count vidéo(s) ?';
  }

  @override
  String fileDeletedToast(String name) {
    return '\"$name\" supprimé';
  }

  @override
  String filesDeletedToast(int count) {
    return '$count vidéo(s) supprimée(s)';
  }

  @override
  String get renameSuccess => 'Renommé avec succès';

  @override
  String renameFailed(String error) {
    return 'Échec du renommage : $error';
  }

  @override
  String get pathCopiedToast => 'Chemin copié';

  @override
  String get fileManagerError =>
      'Impossible d\'ouvrir le gestionnaire de fichiers';

  @override
  String get comingSoon => 'Bientôt disponible';

  @override
  String get cancel => 'Annuler';

  @override
  String hideFilesToast(int count) {
    return '$count fichier(s) masqué(s)';
  }

  @override
  String folderVideosCount(int count, String size) {
    return '$count vidéo(s)  •  $size';
  }

  @override
  String get screenLocked => 'Écran verrouillé';

  @override
  String get colorAdjustment => 'Réglage des couleurs';

  @override
  String get playbackSpeed => 'Vitesse de lecture';

  @override
  String get speed => 'Vitesse';

  @override
  String get custom => 'Personnalisé';

  @override
  String get apply => 'Appliquer';

  @override
  String get sleepTimer => 'Minuteur';

  @override
  String get selectTimeMinutes => 'Sélectionnez la durée (minutes)';

  @override
  String get customMinute => 'Personnalisé (minute)';

  @override
  String get start => 'Démarrer';

  @override
  String resumeFrom(String time) {
    return 'Reprendre à $time';
  }

  @override
  String get tapToStartFromBeginning => 'Appuyez pour revenir au début';

  @override
  String get subtitleSettings => 'Paramètres des sous-titres';

  @override
  String get audioSettings => 'Paramètres audio';

  @override
  String get more => 'Plus';

  @override
  String get playingQueue => 'File de lecture';

  @override
  String get playlistEditor => 'Éditeur de playlist';

  @override
  String get releaseToOpen => 'Relâchez pour ouvrir';

  @override
  String get slideToUnlock => 'Glissez pour déverrouiller →';

  @override
  String get subtitleLoaded => '✅ Sous-titre chargé';

  @override
  String subtitleLoadFailed(String error) {
    return 'Échec du chargement du sous-titre : $error';
  }

  @override
  String get externalSubtitleRemoved => 'Sous-titre externe supprimé';

  @override
  String playerError(String error) {
    return 'Impossible de lire le fichier : $error';
  }

  @override
  String statsResolution(String width, String height, String res) {
    return 'Résolution : $width×$height ($res)';
  }

  @override
  String statsCodec(String codec) {
    return 'Codec : $codec';
  }

  @override
  String statsFps(String fps) {
    return 'Images par seconde : $fps fps';
  }

  @override
  String statsHdr(String status) {
    return 'HDR : $status';
  }

  @override
  String statsHw(String status) {
    return 'Accélération matérielle : $status';
  }

  @override
  String statsPosition(String pos, String dur) {
    return 'Position : $pos / $dur';
  }

  @override
  String statsSpeed(String speed) {
    return 'Vitesse : ${speed}x';
  }

  @override
  String statsAudioDelay(String delay) {
    return 'Délai audio : ${delay}s';
  }

  @override
  String statsSubSync(String sync) {
    return 'Synchro sous-titres : ${sync}s';
  }

  @override
  String get yes => 'Oui';

  @override
  String get no => 'Non';

  @override
  String get enabled => 'Activé';

  @override
  String get disabled => 'Désactivé';

  @override
  String get nightModeOn => 'Mode nuit activé';

  @override
  String get nightModeOff => 'Mode nuit désactivé';

  @override
  String get sleepTimerStopped => 'Lecture arrêtée par le minuteur';

  @override
  String get noActiveTrack => 'Aucune piste active';

  @override
  String get audioLabel => 'Audio';

  @override
  String get audioTracks => 'Pistes audio';

  @override
  String audioTracksCount(int count) {
    return '$count pistes';
  }

  @override
  String get volumeLevel => 'Niveau de volume';

  @override
  String get equalizerLabel => 'Égaliseur';

  @override
  String get audioSyncLabel => 'Synchronisation audio';

  @override
  String get audioInfo => 'Infos audio';

  @override
  String audioTrackNumber(int number) {
    return 'Piste audio $number';
  }

  @override
  String get mute => 'Couper le son';

  @override
  String get bassBoostLabel => 'Bass Boost';

  @override
  String get trebleBoostLabel => 'Treble Boost';

  @override
  String get bassBoostDesc => 'Amplifie les basses fréquences';

  @override
  String get trebleBoostDesc => 'Amplifie les hautes fréquences';

  @override
  String get openGraphicEqualizer => 'Ouvrir l\'égaliseur graphique';

  @override
  String get bands10 => '10 bandes';

  @override
  String get audioDelay => 'Délai audio';

  @override
  String get audioDelayHelp =>
      'Valeur négative avance l\'audio, positive le retarde';

  @override
  String get language => 'Langue';

  @override
  String get titleLabel => 'Titre';

  @override
  String get codec => 'Codec';

  @override
  String get channel => 'Canal';

  @override
  String get bitrate => 'Débit';

  @override
  String get unknown => 'Inconnu';

  @override
  String get noAudioInfo => 'Aucune information audio';

  @override
  String get subtitleLabel => 'Sous-titres';

  @override
  String get embeddedSubtitles => 'Sous-titres intégrés';

  @override
  String embeddedSubtitlesCount(int count) {
    return '$count pistes';
  }

  @override
  String get externalSubtitles => 'Sous-titres externes';

  @override
  String get externalFile => 'Fichier externe';

  @override
  String get none => 'Aucun';

  @override
  String get appearance => 'Apparence';

  @override
  String get position => 'Position';

  @override
  String get sync => 'Synchronisation';

  @override
  String get encoding => 'Encodage';

  @override
  String get advancedOptions => 'Options avancées';

  @override
  String subtitleTrackNumber(int number) {
    return 'Sous-titre $number';
  }

  @override
  String get pickSubtitleFile => 'Choisir un fichier de sous-titres';

  @override
  String get removeExternalSubtitle => 'Supprimer le sous-titre externe';

  @override
  String get fontSize => 'Taille de police';

  @override
  String get systemDefaultFont => 'Système par défaut';

  @override
  String get textBackground => 'Arrière-plan du texte';

  @override
  String get backgroundOpacity => 'Opacité de l\'arrière-plan';

  @override
  String get italic => 'Italique';

  @override
  String get bottomMargin => 'Marge inférieure';

  @override
  String get horizontalMargin => 'Marge horizontale';

  @override
  String get subtitleDelay => 'Délai des sous-titres';

  @override
  String get subtitleDelayHelp =>
      'Valeur négative avance les sous-titres, positive les retarde';

  @override
  String get saveAsDefault => 'Enregistrer par défaut';

  @override
  String get saveAsDefaultDesc => 'Appliquer à toutes les vidéos';

  @override
  String get screenshot => 'Capture d\'écran';

  @override
  String get repeatOff => 'Répétition : désactivée';

  @override
  String get screenLockDisabled => 'Verrouillage écran : désactivé';

  @override
  String get screenLockEnabled => 'Verrouillage écran : activé';

  @override
  String get hideVideoInfo => 'Masquer les infos vidéo';

  @override
  String get showVideoInfo => 'Afficher les infos vidéo';

  @override
  String get aspectRatio => 'Ratio d\'affichage';

  @override
  String get contain => 'Contenir';

  @override
  String get cover => 'Couvrir';

  @override
  String get fill => 'Remplir';

  @override
  String get stretch => 'Étirer';

  @override
  String get free => 'Libre (Glisser/Pincer)';

  @override
  String get pip => 'Picture-in-Picture';

  @override
  String get repeatAB => 'Répétition A-B';

  @override
  String get repeatABDisabled => 'Désactivé';

  @override
  String get repeatABSetA => 'A défini';

  @override
  String get repeatABActive => 'A-B actif';

  @override
  String get setPointA => 'Définir le point de départ (A)';

  @override
  String get resetPointA => 'Redéfinir A à la position actuelle';

  @override
  String get setPointB => 'Définir le point de fin (B)';

  @override
  String get cancelRepeat => 'Annuler la répétition';

  @override
  String get bookmarks => 'Signets';

  @override
  String get addBookmark => 'Ajouter un signet à la position actuelle';

  @override
  String get noBookmarks => 'Aucun signet enregistré';

  @override
  String get playerSettings => 'Paramètres du lecteur';

  @override
  String playbackSpeedWithValue(num speed) {
    return 'Vitesse de lecture (${speed}x)';
  }

  @override
  String get rememberPosition => 'Mémoriser la position de lecture';

  @override
  String get statsForNerds => 'Stats pour les curieux';

  @override
  String get graphicEqualizerTitle => 'Égaliseur graphique';

  @override
  String get pickColor => 'Choisir une couleur';

  @override
  String get searchHint => 'Rechercher une vidéo...';

  @override
  String get noResults => 'Aucun résultat';

  @override
  String get noVideosFound => 'Aucune vidéo trouvée';

  @override
  String get noRecentVideos => 'Aucune vidéo regardée';

  @override
  String fileCount(int count) {
    return '$count fichier(s)';
  }

  @override
  String get clear => 'Effacer';

  @override
  String get noFoldersFound => 'Aucun dossier trouvé';

  @override
  String folderVideoCount(int count, String size) {
    return '$count vidéo(s)  •  $size';
  }

  @override
  String get openFileHint =>
      'Appuyez sur \"Ouvrir un fichier\" pour sélectionner une vidéo';

  @override
  String get chooseFont => 'Choisir la police';

  @override
  String get chooseBoost => 'Amplification par défaut (%)';

  @override
  String get chooseAudioLanguage => 'Choisir la langue audio préférée';

  @override
  String get chooseEncoding => 'Choisir l\'encodage';

  @override
  String get chooseSubtitleLanguage =>
      'Choisir la langue de sous-titre préférée';

  @override
  String get syncDefault => 'Synchro par défaut (secondes)';

  @override
  String get exampleSync => 'ex: -0.5 ou 1.0';

  @override
  String get chooseAppearance => 'Choisir l\'apparence';

  @override
  String get chooseLanguage => 'Choisir la langue / Choose language';

  @override
  String get playbackSpeedTitle => 'Vitesse de lecture';

  @override
  String get sortByTitle => 'Trier par';

  @override
  String get doubleTapSeekTitle => 'Durée du saut double appui';

  @override
  String get controlsHideDelayTitle => 'Délai masquage commandes';

  @override
  String get longPressSpeedTitle => 'Vitesse appui long';

  @override
  String get gestureSensitivityTitle => 'Sensibilité gestes';

  @override
  String get seconds5 => '5 secondes';

  @override
  String get seconds10 => '10 secondes';

  @override
  String get seconds15 => '15 secondes';

  @override
  String get seconds30 => '30 secondes';

  @override
  String get seconds2 => '2 secondes';

  @override
  String get seconds4 => '4 secondes';

  @override
  String get seconds6 => '6 secondes';

  @override
  String get seconds10b => '10 secondes';

  @override
  String get hiddenFilesTitle => 'Fichiers cachés';

  @override
  String get showAll => 'Tout afficher';

  @override
  String get noHiddenFiles => 'Aucun fichier caché';

  @override
  String get show => 'Afficher';

  @override
  String get unhideAllConfirmTitle => 'Afficher tous les fichiers';

  @override
  String get unhideAllConfirmBody =>
      'Voulez-vous afficher tous les fichiers cachés ?';

  @override
  String get fileInfo => 'Informations fichier';

  @override
  String get sizeLabel => 'Taille';

  @override
  String get folderLabel => 'Dossier';

  @override
  String get dateLabel => 'Date';

  @override
  String get extensionLabel => 'Extension';

  @override
  String get videoInfoLabel => 'Infos vidéo';

  @override
  String get durationLabel => 'Durée';

  @override
  String get pathLabel => 'Chemin';

  @override
  String get playlistTitle => 'Liste de lecture';

  @override
  String get emptyPlaylist => 'Liste de lecture vide';

  @override
  String get colorAdjustmentTitle => 'Réglage des couleurs';

  @override
  String get brightness => 'Luminosité';

  @override
  String get contrast => 'Contraste';

  @override
  String get saturation => 'Saturation';

  @override
  String get hue => 'Teinte';

  @override
  String get subtitlePreviewText => 'Bienvenue sur SR Player';

  @override
  String get thumbnailError => 'Échec du chargement de l\'image';

  @override
  String get sleepTimerStoppedMessage =>
      'Lecture arrêtée par la minuterie de veille';

  @override
  String get smartEnhanceWaitMessage =>
      'Smart Enhance : attendez d\'abord le début de la lecture';

  @override
  String get hwDecodeFallbackMessage =>
      'Le matériel de l\'appareil ne prend pas en charge le décodage automatique de ce format ; basculé sur le décodage logiciel.';

  @override
  String get snapshotSavedMessage => 'Capture enregistrée dans la galerie';

  @override
  String get snapshotSaveFailedMessage =>
      'Échec de l\'enregistrement dans la galerie';

  @override
  String get addedToFavoritesMessage => 'Ajouté aux favoris';

  @override
  String get removedFromFavoritesMessage => 'Retiré des favoris';

  @override
  String get thumbnailExtractFailed => 'Impossible d\'extraire la miniature';

  @override
  String get fileNotFoundMessage => 'Fichier introuvable';

  @override
  String get outputFileEmptyMessage => 'Le fichier de sortie est vide';

  @override
  String get ffmpegFailedMessage => 'Échec du traitement de la vidéo';

  @override
  String get timeoutMessage => 'Délai dépassé';

  @override
  String get externalSubtitleLabel => 'Sous-titre externe';

  @override
  String get searchOnlineSubtitles => 'Rechercher des sous-titres en ligne';

  @override
  String get noSubtitlesFound => 'Aucun sous-titre trouvé';

  @override
  String downloadFailed(String error) {
    return 'Échec du téléchargement : $error';
  }

  @override
  String get audioBoostLabel => 'Amplification audio';

  @override
  String get equalizerPresetLabel => 'Préréglage';

  @override
  String get presetOff => 'Désactivé';

  @override
  String get presetRock => 'Rock';

  @override
  String get presetPop => 'Pop';

  @override
  String get presetMovie => 'Cinéma';

  @override
  String get presetClassical => 'Classique';

  @override
  String get presetJazz => 'Jazz';

  @override
  String get presetSpeech => 'Parole';

  @override
  String get presetCustom => 'Personnalisé';

  @override
  String get normalizeVolumeLabel => 'Normaliser le volume';

  @override
  String get normalizeVolumeDesc =>
      'Uniformiser automatiquement le volume entre les clips';

  @override
  String get skipSilenceLabel => 'Ignorer les silences';

  @override
  String get skipSilenceDesc =>
      'Ignorer automatiquement les passages silencieux pendant la lecture';

  @override
  String get replayGainLabel => 'ReplayGain';

  @override
  String get replayGainDesc => 'Ajuster le volume selon les données du fichier';

  @override
  String get outputSectionLabel => 'Sortie';

  @override
  String get outputStereo => 'Stéréo';

  @override
  String get outputMono => 'Mono';

  @override
  String get outputLeft => 'Canal gauche';

  @override
  String get outputRight => 'Canal droit';

  @override
  String get output51Downmix => 'Downmix 5.1';

  @override
  String get outputPassthrough => 'Passthrough';

  @override
  String get preferredAudioSectionLabel => 'Audio préféré';

  @override
  String get autoOption => 'Auto';

  @override
  String get playbackSectionLabel => 'Lecture';

  @override
  String get sampleRate => 'Fréquence d\'échantillonnage';

  @override
  String get bitDepth => 'Profondeur de bits';

  @override
  String get restorePreviousVolume => 'Restaurer le volume précédent';

  @override
  String get graphicEqualizerPanelTitle => 'Égaliseur graphique (10 bandes)';

  @override
  String channelsCount(String count) {
    return '$count canaux';
  }

  @override
  String get privateFilesTitle => 'Fichiers privés';

  @override
  String get privateFilesLocked => 'Cette section est protégée par un code PIN';

  @override
  String get setPinTitle => 'Définir un code PIN';

  @override
  String get setPinBody =>
      'Entrez un code PIN de 4 à 6 chiffres pour protéger les fichiers privés';

  @override
  String get enterPinTitle => 'Entrer le code PIN';

  @override
  String get enterPinBody =>
      'Entrez votre code PIN pour accéder aux fichiers privés';

  @override
  String get pinLabel => 'Code PIN';

  @override
  String get pinConfirmLabel => 'Confirmer le code PIN';

  @override
  String get pinMismatch => 'Les codes PIN ne correspondent pas';

  @override
  String get pinInvalidLength => 'Le code PIN doit comporter 4 à 6 chiffres';

  @override
  String get pinIncorrect => 'Code PIN incorrect';

  @override
  String get unlockButton => 'Déverrouiller';

  @override
  String get setPinButton => 'Définir';

  @override
  String get pinSetSuccess => 'Code PIN défini avec succès';

  @override
  String get privateFilesNoFiles => 'Aucun fichier privé';

  @override
  String get trashTitle => 'Corbeille';

  @override
  String get trashOpenTrash => 'Corbeille';

  @override
  String get trashEmptyShort => 'Vide';

  @override
  String trashItemCountShort(int count) {
    return '$count élément(s)';
  }

  @override
  String get trashEmptyTitle => 'La corbeille est vide';

  @override
  String get trashEmptyDesc =>
      'Les vidéos supprimées apparaîtront ici. Les éléments sont conservés pendant 30 jours avant la suppression définitive.';

  @override
  String trashItemCount(int count, String size) {
    return '$count élément(s)  •  $size';
  }

  @override
  String get trashRestore => 'Restaurer';

  @override
  String trashRestored(String name) {
    return '« $name » restauré';
  }

  @override
  String trashRestoreFailed(String error) {
    return 'Échec de la restauration : $error';
  }

  @override
  String get trashDeleteForever => 'Supprimer définitivement';

  @override
  String get trashDeleteForeverConfirm =>
      'Êtes-vous sûr ? Cette action est irréversible.';

  @override
  String get trashEmptyTrash => 'Vider la corbeille';

  @override
  String trashEmptyTrashConfirm(int count) {
    return 'Supprimer définitivement $count élément(s) ?';
  }

  @override
  String trashMovedSingle(String name) {
    return '« $name » déplacé vers la corbeille';
  }

  @override
  String trashMovedMultiple(int count) {
    return '$count élément(s) déplacé(s) vers la corbeille';
  }

  @override
  String get trashMoveFailed =>
      'Impossible de déplacer le fichier vers la corbeille';

  @override
  String get undo => 'Annuler';
}
