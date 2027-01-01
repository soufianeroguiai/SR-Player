import 'settings_widgets.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../providers/settings_provider.dart';
import '../../models/models.dart';
import '../../services/media_services.dart';
import '../../services/file_services.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/stream_strings.dart';
import '../../widgets/subtitle_view.dart';
import '../../theme/app_theme.dart';
import '../../providers/library_provider.dart';
import 'settings_pages.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Accordion state: group index currently expanded (-1 = all closed)
  int _openAccordion = 1;
  bool _searchOpen = false;
  bool _inAccordion = false;

  int _openSection = -1;
  int? _cacheSizeBytes;
  bool _leaving = false;
  int? _dragTargetTab;
  int? _navPointer;

  final ScrollController _scrollCtrl = ScrollController();
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  int _group = -1;
  int _subTab = 0;

  @override
  void initState() {
    super.initState();
    _loadCacheSize();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCacheSize() async {
    final size = await ThumbnailService().getCacheSizeBytes();
    await TrashService.instance.ensureLoaded();
    if (mounted) {
      setState(() {
        _cacheSizeBytes = size;
      });
    }
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    final mb = bytes / (1024 * 1024);
    if (mb < 1) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${mb.toStringAsFixed(1)} MB';
  }

  String _trashCountText(AppLocalizations t) {
    final count = TrashService.instance.count;
    if (count == 0) return t.trashEmptyShort;
    return t.trashItemCountShort(count);
  }

  static final List<
      ({int group, int id, String Function(AppLocalizations) title})>
      _searchIndex = [
    (group: 1, id: 100, title: (t) => t.playbackSection),
    (group: 1, id: 102, title: (t) => t.videoDisplaySection),
    (group: 7, id: 103, title: (t) => t.gesturesSection),
    (group: 1, id: 105, title: (t) => t.uiSection),
    (group: 1, id: 108, title: (t) => t.controlSection),
    (group: 1, id: 109, title: (t) => t.advancedSection),
    (group: 2, id: 4, title: (t) => t.audioGeneralSection),
    (group: 2, id: 5, title: (t) => t.audioOutputSection),
    (group: 2, id: 7, title: (t) => t.equalizerSection),
    (group: 3, id: 0, title: (t) => t.subAppearanceSection),
    (group: 3, id: 1, title: (t) => t.subPositionSection),
    (group: 3, id: 2, title: (t) => t.subBehaviorSection),
    (group: 3, id: 3, title: (t) => t.subCompatibilitySection),
  ];

  ({Color bg, Color fg}) _groupColors(ColorScheme cs, int i) {
    switch (i % 4) {
      case 0:
        return (bg: cs.primaryContainer, fg: cs.onPrimaryContainer);
      case 1:
        return (bg: cs.tertiaryContainer, fg: cs.onTertiaryContainer);
      case 2:
        return (
          bg: Color.alphaBlend(
              cs.primary.withValues(alpha: 0.22), cs.surfaceContainerHighest),
          fg: cs.primary
        );
      default:
        return (bg: cs.secondaryContainer, fg: cs.onSecondaryContainer);
    }
  }

  static const List<IconData> _groupIcons = [
    Symbols.settings_rounded,
    Symbols.play_circle_rounded,
    Symbols.graphic_eq_rounded,
    Symbols.subtitles_rounded,
    Symbols.video_library_rounded,
    Symbols.storage_rounded,
    Symbols.backup_rounded,
    Symbols.swipe_rounded,
  ];

  String _groupTitle(int g, AppLocalizations t) {
    switch (g) {
      case 0:
        return t.generalSection;
      case 1:
        return t.playerSection;
      case 2:
        return t.audioSection;
      case 3:
        return t.subtitlesSection;
      case 4:
        return t.librarySection;
      case 5:
        return t.storageSection;
      case 7:
        return t.gesturesSection;
      default:
        return t.backupSection;
    }
  }

  String? _groupSubtitle(int g, SettingsProvider s, AppLocalizations t) {
    switch (g) {
      case 1:
        return '${s.defaultSpeed}x';
      case 2:
        return '${s.defaultAudioBoost.round()}%';
      case 3:
        return s.subtitleSettings.autoLanguage.toUpperCase();
      default:
        return null;
    }
  }

  List<Widget> _groupChildren(int g, BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    switch (g) {
      case 0:
        return _groupBody0(context, s, cs, t);
      case 1:
        return _groupBody1(context, s, cs, t);
      case 2:
        return _groupBody2(context, s, cs, t);
      case 3:
        return _groupBody3(context, s, cs, t);
      case 4:
        return _groupBody4(context, s, cs, t);
      case 5:
        return _groupBody5(context, s, cs, t);
      case 7:
        return _gesturesBody(context, s);
      default:
        return _groupBody6(context, s, cs, t);
    }
  }

  Widget _roundBtn(ColorScheme cs, IconData icon, VoidCallback onTap) {
    return Material(
      color: cs.secondaryContainer,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, size: 22, color: cs.onSecondaryContainer),
        ),
      ),
    );
  }

  Widget _groupRow(ColorScheme cs, int i, int count, String title,
      String? subtitle, VoidCallback onTap,
      {IconData? iconOverride}) {
    final colors = _groupColors(cs, i);
    final first = i == 0;
    final last = i == count - 1;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 3),
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(first ? 28 : 8),
          bottom: Radius.circular(last ? 28 : 8),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 68),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: colors.bg,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Icon(iconOverride ?? _groupIcons[i],
                        size: 23, color: colors.fg),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: cs.onSurface,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600)),
                        if (subtitle != null && subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: cs.onSurfaceVariant, fontSize: 12.5)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    rtl
                        ? Symbols.chevron_left_rounded
                        : Symbols.chevron_right_rounded,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==================== HEADER ====================

  Widget _buildHeader(BuildContext context, SettingsProvider s, ColorScheme cs,
      AppLocalizations t) {
    if (_searchOpen) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Row(
          children: [
            _roundBtn(cs, Symbols.close_rounded, () {
              setState(() {
                _searchOpen = false;
                _query = '';
                _searchCtrl.clear();
              });
            }),
            const SizedBox(width: 12),
            Expanded(
              child: Material(
                color: cs.surfaceContainerHigh,
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  height: 52,
                  child: TextField(
                    controller: _searchCtrl,
                    autofocus: true,
                    onChanged: (v) => setState(() => _query = v),
                    style: TextStyle(color: cs.onSurface, fontSize: 14.5),
                    decoration: InputDecoration(
                      hintText: t.searchSettingsHint,
                      hintStyle: TextStyle(
                          color: cs.onSurfaceVariant, fontSize: 14.5),
                      prefixIcon: Icon(Symbols.search_rounded,
                          color: cs.onSurfaceVariant),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 15),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              t.settingsTitle,
              style: TextStyle(
                color: cs.onSurface,
                fontSize: 32,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                height: 1.15,
              ),
            ),
          ),
          _roundBtn(cs, Symbols.search_rounded, () {
            setState(() {
              _searchOpen = true;
              _query = '';
              _searchCtrl.clear();
            });
          }),
        ],
      ),
    );
  }

  // ==================== BENTO GRID ====================

  Widget _buildBentoGrid(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    return Column(
      children: [
        _bentoAppearCard(context, s, cs, t),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _bentoToggleCard(
                  context,
                  cs,
                  icon: Symbols.dark_mode_rounded,
                  label: _subLabel(context, 'Dark mode', 'Dark mode', 'Mode sombre'),
                  value: s.themeMode == ThemeMode.dark,
                  onChanged: (v) =>
                      s.setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _bentoToggleCard(
                  context,
                  cs,
                  icon: Symbols.play_arrow_rounded,
                  label: t.autoPlayOption,
                  value: s.autoPlay,
                  onChanged: s.setAutoPlay,
                  secondary: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _bentoSplitCard(
                  context,
                  cs,
                  icon: Symbols.subtitles_rounded,
                  label: t.subtitlesSection,
                  value: s.subtitleSettings.autoLanguage.toUpperCase(),
                  onMainTap: () {
                    setState(() => _openAccordion = 3);
                  },
                  onChevronTap: () => showSubtitleLanguagePicker(context, s),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _bentoSplitCard(
                  context,
                  cs,
                  icon: Symbols.speed_rounded,
                  label: t.defaultSpeedOption,
                  value: '${s.defaultSpeed}x',
                  onMainTap: () => showSpeedPicker(context, s),
                  onChevronTap: () => showSpeedPicker(context, s),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bentoAppearCard(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    final modeIcon = switch (s.themeMode) {
      ThemeMode.dark => Symbols.dark_mode_rounded,
      ThemeMode.light => Symbols.light_mode_rounded,
      ThemeMode.system => Symbols.brightness_auto_rounded,
    };
    final modeText = themeName(s.themeMode, t);
    final colorText = (s.useSystemColor && AppTheme.systemColorAvailable)
        ? _subLabel(
            context, 'System colors', 'System colors', 'Couleurs système')
        : _subLabel(context, 'Custom color', 'Custom color', 'Couleur perso');

    return Material(
      color: cs.primary,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showAppearanceSheet(context, s),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(modeIcon, color: Colors.white, size: 23),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _subLabel(
                          context, 'Appearance', 'Appearance', 'Apparence'),
                      style: TextStyle(
                        color: cs.onPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: cs.primaryContainer,
                            shape: BoxShape.circle,
                            border:
                                Border.all(color: Colors.white70, width: 1.5),
                          ),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            '$modeText • $colorText',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: cs.onPrimary.withValues(alpha: 0.92),
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Symbols.chevron_left_rounded,
                  color: cs.onPrimary.withValues(alpha: 0.85), size: 22),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bentoToggleCard(
    BuildContext context,
    ColorScheme cs, {
    required IconData icon,
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
    bool secondary = false,
  }) {
    final iconBg = secondary ? cs.secondaryContainer : cs.primaryContainer;
    final iconFg = secondary ? cs.onSecondaryContainer : cs.onPrimaryContainer;

    return Material(
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onChanged(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 104),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, size: 20, color: iconFg),
                    ),
                    Switch(
                      value: value,
                      onChanged: onChanged,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _bentoSplitCard(
    BuildContext context,
    ColorScheme cs, {
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onMainTap,
    required VoidCallback onChevronTap,
  }) {
    return Material(
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 88),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: InkWell(
                onTap: onMainTap,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 8, 14),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child:
                            Icon(icon, size: 20, color: cs.onSurfaceVariant),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: cs.onSurfaceVariant,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.ltr,
                              style: TextStyle(
                                color: cs.onSurface,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Container(
                width: 1,
                color: cs.outlineVariant.withValues(alpha: 0.6),
              ),
            ),
            InkWell(
              onTap: onChevronTap,
              child: SizedBox(
                width: 40,
                child: Center(
                  child: Icon(Symbols.expand_more_rounded,
                      size: 20, color: cs.onSurfaceVariant),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAppearanceSheet(BuildContext context, SettingsProvider s) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) => SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (ctx, _) {
            final cs = Theme.of(ctx).colorScheme;
            final t = AppLocalizations.of(ctx)!;
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SheetHeader(
                    title: _subLabel(ctx, 'Appearance & Language',
                        'Appearance & Language', 'Apparence et langue'),
                    icon: Symbols.palette_rounded,
                  ),
                  ..._groupBody0(ctx, s, cs, t),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // ==================== ACCORDION ====================

  List<Widget> _buildAccordionList(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    final items = <
        ({
          int group,
          IconData icon,
          String title,
          String? subtitle
        })>[
      (
        group: 1,
        icon: Symbols.play_circle_rounded,
        title: t.playerSection,
        subtitle: '${t.defaultSpeedOption}: ${s.defaultSpeed}x'
      ),
      (
        group: 2,
        icon: Symbols.graphic_eq_rounded,
        title: t.audioSection,
        subtitle: '${s.defaultAudioBoost.round()}%'
      ),
      (
        group: 3,
        icon: Symbols.subtitles_rounded,
        title: t.subtitlesSection,
        subtitle: s.subtitleSettings.autoLanguage.toUpperCase()
      ),
      (
        group: 7,
        icon: Symbols.swipe_rounded,
        title: t.gesturesSection,
        subtitle: _subLabel(context, 'Enabled', 'Enabled', 'Enabled')
      ),
      (
        group: 4,
        icon: Symbols.video_library_rounded,
        title: t.librarySection,
        subtitle: null
      ),
      (
        group: 5,
        icon: Symbols.storage_rounded,
        title: t.storageSection,
        subtitle: null
      ),
      (
        group: 6,
        icon: Symbols.backup_rounded,
        title: t.backupSection,
        subtitle: null
      ),
      (
        group: 0,
        icon: Symbols.settings_rounded,
        title: t.generalSection,
        subtitle: languageDisplayName(s.appLanguageCode, t)
      ),
    ];

    return Column(
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _AccordionSection(
              title: item.title,
              subtitle: item.subtitle ?? '',
              icon: item.icon,
              isOpen: _openAccordion == item.group,
              onTap: () {
                setState(() {
                  _openAccordion =
                      _openAccordion == item.group ? -1 : item.group;
                });
              },
              builder: () {
                if (item.group == 3) {
                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: SizedBox(
                            height: 120,
                            width: double.infinity,
                            child: SubtitlePreview(
                                settings: s.subtitleSettings),
                          ),
                        ),
                      ),
                      ..._buildEmbeddedChildren(
                          context, item.group, s, cs, t),
                    ],
                  );
                }
                return Column(
                  children:
                      _buildEmbeddedChildren(context, item.group, s, cs, t),
                );
              },
            ),
          ),
      ],
    );
  }

  List<Widget> _buildEmbeddedChildren(BuildContext context, int group,
      SettingsProvider s, ColorScheme cs, AppLocalizations t) {
    _inAccordion = true;
    final children = _groupChildren(group, context, s, cs, t);
    _inAccordion = false;
    return children;
  }

  // ==================== MAIN PAGE ====================

  Widget _buildMainPage(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    return ListView(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 130),
      children: [
        _buildBentoGrid(context, s, cs, t),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
          child: Text(
            _subLabel(context, 'Sections', 'Sections', 'Sections'),
            style: TextStyle(
              color: cs.primary,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ),
        _buildAccordionList(context, s, cs, t),
      ],
    );
  }

  Widget _buildSearchResults(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    final q = _query.trim().toLowerCase();

    final results = <({int group, int id, String title})>[];
    for (var g = 0; g < _groupIcons.length; g++) {
      final title = _groupTitle(g, t);
      if (title.toLowerCase().contains(q)) {
        results.add((group: g, id: -1, title: title));
      }
    }
    for (final e in _searchIndex) {
      final title = e.title(t);
      if (title.toLowerCase().contains(q)) {
        results.add((group: e.group, id: e.id, title: title));
      }
    }

    if (results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            t.noSettingsFound,
            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14.5),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      children: [
        for (var i = 0; i < results.length; i++)
          _groupRow(
            cs,
            results[i].group,
            results.length,
            results[i].title,
            results[i].id == -1 ? null : _groupTitle(results[i].group, t),
            () {
              setState(() {
                _searchOpen = false;
                _query = '';
                _searchCtrl.clear();
                _openAccordion = results[i].group;
                if (results[i].group == 3 && results[i].id != -1) {
                  _subTab = const {1: 3, 2: 4, 3: 6}[results[i].id] ?? 0;
                }
              });
            },
          ),
      ],
    );
  }

  // ==================== FAB & SCAFFOLD ====================

  Widget _buildResetFab(BuildContext context, SettingsProvider s) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.secondaryContainer,
      borderRadius: BorderRadius.circular(17),
      elevation: 3,
      shadowColor: Colors.black26,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _confirmReset(context, s),
        child: SizedBox(
          width: 52,
          height: 52,
          child: Icon(
            Symbols.restart_alt_rounded,
            color: cs.onSecondaryContainer,
            size: 23,
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingNavBar(BuildContext context, AppLocalizations t,
      {VoidCallback? onSettingsTap}) {
    final cs = Theme.of(context).colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final items = [
      (
        label: t.libraryTab,
        active: Icons.video_library_rounded,
        inactive: Icons.video_library_outlined
      ),
      (
        label: t.myFilesTab,
        active: Icons.folder_rounded,
        inactive: Icons.folder_outlined
      ),
      (
        label: t.musicTab,
        active: Icons.music_note_rounded,
        inactive: Icons.music_note_outlined
      ),
      (
        label: t.settingsTitle,
        active: Icons.settings_rounded,
        inactive: Icons.settings_outlined
      ),
    ];
    final selected = items.length - 1;

    void goToTab(int index) {
      if (index == selected) {
        onSettingsTap?.call();
        return;
      }
      if (_leaving) return;
      _leaving = true;
      Navigator.pop(context, index);
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
        child: Container(
          height: 64,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(32),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final total = constraints.maxWidth;
              final selectedWidth = math.max(total * 0.34, 92.0);
              final otherWidth = (total - selectedWidth) / (items.length - 1);
              double widthOf(int i) =>
                  i == selected ? selectedWidth : otherWidth;

              int indexAt(double dx) {
                final clampedDx = dx.clamp(0.0, total - 0.01);
                final x = rtl ? total - clampedDx : clampedDx;
                var acc = 0.0;
                for (var i = 0; i < items.length; i++) {
                  acc += widthOf(i);
                  if (x < acc) return i;
                }
                return items.length - 1;
              }

              return Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (e) => _navPointer = e.pointer,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (d) {
                    _dragTargetTab = indexAt(d.localPosition.dx);
                  },
                  onHorizontalDragUpdate: (d) {
                    final i = indexAt(d.localPosition.dx);
                    if (i != selected && !_leaving && _navPointer != null) {
                      _leaving = true;
                      _dragTargetTab = null;
                      NavDragRelay.begin(_navPointer!, d.globalPosition);
                      Navigator.pop(context, i);
                      return;
                    }
                    if (i != _dragTargetTab) {
                      setState(() => _dragTargetTab = i);
                    }
                  },
                  onHorizontalDragEnd: (_) {
                    final target = _dragTargetTab;
                    _dragTargetTab = null;
                    if (target != null) {
                      goToTab(target);
                    }
                  },
                  onHorizontalDragCancel: () {
                    _dragTargetTab = null;
                  },
                  child: Row(
                    children: List.generate(items.length, (index) {
                      final item = items[index];
                      final active = (_dragTargetTab ?? selected) == index;
                      return Semantics(
                        button: true,
                        selected: active,
                        label: item.label,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => goToTab(index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            width: widthOf(index),
                            height: 48,
                            decoration: BoxDecoration(
                              color: active ? cs.primary : Colors.transparent,
                              borderRadius: BorderRadius.circular(24),
                            ),
                            alignment: Alignment.center,
                            child: ExcludeSemantics(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: active
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(item.active,
                                              size: 21, color: cs.onPrimary),
                                          const SizedBox(width: 6),
                                          Text(
                                            item.label,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: cs.onPrimary,
                                            ),
                                          ),
                                        ],
                                      )
                                    : Icon(item.inactive,
                                        size: 23, color: cs.onSurfaceVariant),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _expressiveTheme(Theme.of(context)),
      child: Builder(builder: _buildScaffold),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    final s = context.watch<SettingsProvider>();
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context)!;
    final searching = _searchOpen || _query.trim().isNotEmpty;

    void back() {
      if (_searchOpen || _query.isNotEmpty) {
        setState(() {
          _searchOpen = false;
          _query = '';
          _searchCtrl.clear();
        });
      } else if (_openAccordion != -1) {
        setState(() => _openAccordion = -1);
      } else {
        Navigator.pop(context);
      }
    }

    return PopScope(
      canPop: !(_searchOpen || _query.isNotEmpty),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) back();
      },
      child: Scaffold(
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Column(
                children: [
                  _buildHeader(context, s, cs, t),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeOut,
                      child: KeyedSubtree(
                        key: ValueKey('$searching-$_openAccordion'),
                        child: searching
                            ? _buildSearchResults(context, s, cs, t)
                            : _buildMainPage(context, s, cs, t),
                      ),
                    ),
                  ),
                ],
              ),
              if (!searching)
                Positioned(
                  left: 20,
                  bottom: 84,
                  child: _buildResetFab(context, s),
                ),
            ],
          ),
        ),
        bottomNavigationBar: _buildFloatingNavBar(
          context,
          t,
          onSettingsTap: () {
            if (_searchOpen || _query.isNotEmpty) {
              setState(() {
                _searchOpen = false;
                _query = '';
                _searchCtrl.clear();
              });
            } else if (_openAccordion != -1) {
              setState(() => _openAccordion = -1);
            }
          },
        ),
      ),
    );
  }

  // ==================== GROUP BODY 0 (Appearance & Language) ====================

  List<Widget> _groupBody0(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    const seeds = <int>[
      0xFF6750A4,
      0xFF0061A4,
      0xFF006C4C,
      0xFF9C4146,
      0xFF7D5700
    ];
    final systemOn = s.useSystemColor && AppTheme.systemColorAvailable;
    final current = systemOn ? 0 : s.themeSeedColor.toARGB32();

    Widget label(String title) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 20, 12, 8),
          child: Text(title,
              style: TextStyle(
                  color: cs.primary, fontSize: 13, fontWeight: FontWeight.w700)),
        );

    Widget modeButton(ThemeMode mode, IconData icon) {
      final selected = s.themeMode == mode;
      final color = selected ? cs.onPrimary : cs.onSurfaceVariant;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Semantics(
            button: true,
            selected: selected,
            child: GestureDetector(
              onTap: () => s.setThemeMode(mode),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                height: 84,
                decoration: BoxDecoration(
                  color: selected ? cs.primary : cs.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(selected ? 42 : 16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: color),
                    const SizedBox(height: 4),
                    Text(themeName(mode, t),
                        style: TextStyle(
                            color: color, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget swatch(Color color, bool selected, IconData? icon, String name,
            VoidCallback onTap) =>
        Semantics(
          button: true,
          selected: selected,
          label: name,
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(selected ? 14 : 22),
              ),
              child: selected || icon != null
                  ? Icon(
                      icon ?? Symbols.check_rounded,
                      size: 22,
                      color: ThemeData.estimateBrightnessForColor(color) ==
                              Brightness.dark
                          ? Colors.white
                          : Colors.black,
                    )
                  : null,
            ),
          ),
        );

    final custom = current != 0 && !seeds.contains(current);

    return [
      Row(children: [
        modeButton(ThemeMode.system, Symbols.brightness_auto_rounded),
        modeButton(ThemeMode.light, Symbols.light_mode_rounded),
        modeButton(ThemeMode.dark, Symbols.dark_mode_rounded),
      ]),
      label(t.themeColorOption),
      _card(context, [
        if (AppTheme.systemColorAvailable)
          _switchTile(
            context,
            Symbols.wallpaper_rounded,
            _subLabel(context, 'System colors', 'System colors',
                'Couleurs du système'),
            _subLabel(context, 'From your wallpaper', 'From your wallpaper',
                'Selon le fond d’écran'),
            s.useSystemColor,
            s.setUseSystemColor,
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final seed in seeds)
                swatch(
                    Color(seed), current == seed, null, '#${seed.toRadixString(16)}', () {
                  s.setUseSystemColor(false);
                  s.setThemeSeedColor(Color(seed));
                }),
              swatch(
                  custom ? s.themeSeedColor : cs.surfaceContainerHighest,
                  custom,
                  Symbols.colorize_rounded,
                  _subLabel(context, 'Custom color', 'Custom color',
                      'Couleur personnalisée'), () {
                s.setUseSystemColor(false);
                showThemeColorPicker(context, s);
              }),
            ],
          ),
        ),
        _switchTile(
          context,
          Symbols.contrast_rounded,
          _subLabel(context, 'Pure black', 'Pure black', 'Noir pur'),
          _subLabel(context, 'In dark mode', 'In dark mode', 'En mode sombre'),
          s.pureBlack,
          s.setPureBlack,
        ),
      ]),
      label(t.languageOption),
      _card(context, [
        _choiceTile(
          context,
          Symbols.language_rounded,
          t.languageOption,
          languageDisplayName(s.appLanguageCode, t),
          () => showLanguagePicker(context, s),
        ),
      ]),
    ];
  }

  // ==================== GESTURES ====================

  List<Widget> _gesturesBody(BuildContext context, SettingsProvider s) {
    final t = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    String tr(String en, String fr) => _subLabel(context, en, en, fr);

    Widget label(String title) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 20, 12, 8),
          child: Text(title,
              style: TextStyle(
                  color: cs.primary, fontSize: 13, fontWeight: FontWeight.w700)),
        );

    return [
      _gestureMap(context, s),
      label(tr('Swipe', 'Glisser')),
      _card(context, [
        _switchTile(
          context,
          Symbols.volume_up_rounded,
          t.gestureVolumeOption,
          tr('Vertically on the right half', 'Verticalement à droite'),
          s.gestureVolume,
          s.setGestureVolume,
        ),
        _switchTile(
          context,
          Symbols.brightness_6_rounded,
          t.gestureBrightnessOption,
          tr('Vertically on the left half', 'Verticalement à gauche'),
          s.gestureBrightness,
          s.setGestureBrightness,
        ),
        _switchTile(
          context,
          Symbols.fast_forward_rounded,
          t.gestureSeekOption,
          tr('Horizontally anywhere', 'Horizontalement, partout'),
          s.gestureSeek,
          s.setGestureSeek,
        ),
      ]),
      label(tr('Touch', 'Toucher')),
      _card(context, [
        _switchTile(
          context,
          Symbols.double_arrow_rounded,
          t.doubleTapOption,
          tr('Sides seek, center plays or pauses',
              'Côtés : avancer/reculer, centre : lecture/pause'),
          s.doubleTapSeek,
          s.setDoubleTapSeek,
        ),
        _choiceTile(
          context,
          Symbols.timeline_rounded,
          t.seekDurationOption,
          '${s.doubleTapSeekSeconds} s',
          () => showSeekSecondsPicker(context, s),
        ),
        _switchTile(
          context,
          Symbols.speed_rounded,
          tr('Long press', 'Appui long'),
          tr('Right half speeds up, left half rewinds',
              'Droite : accélérer, gauche : reculer'),
          s.longPressSpeed,
          s.setLongPressSpeed,
        ),
      ]),
      label(t.subtitlesSection),
      _card(context, [
        _switchTile(
          context,
          Symbols.format_size_rounded,
          tr('Size and position', 'Taille et position'),
          tr('While paused: pinch or drag with two fingers',
              'En pause : pincer ou glisser à deux doigts'),
          s.subGestureResize,
          s.setSubGestureResize,
        ),
        _switchTile(
          context,
          Symbols.swap_horiz_rounded,
          tr('Jump between lines', 'Changer de réplique'),
          tr('Swipe across the subtitle', 'Glisser sur le sous-titre'),
          s.subGestureSwipe,
          s.setSubGestureSwipe,
        ),
        _switchTile(
          context,
          Symbols.sync_rounded,
          tr('Adjust timing', 'Ajuster la synchro'),
          tr('Swipe sideways with two fingers', 'Glisser à deux doigts'),
          s.subGestureSync,
          s.setSubGestureSync,
        ),
        _switchTile(
          context,
          Symbols.replay_rounded,
          tr('Repeat line', 'Répéter la réplique'),
          tr('Double tap the subtitle', 'Double appui sur le sous-titre'),
          s.subGestureRepeat,
          s.setSubGestureRepeat,
        ),
      ]),
    ];
  }

  Widget _gestureMap(BuildContext context, SettingsProvider s) {
    final cs = Theme.of(context).colorScheme;
    Widget zone(IconData icon, bool on, Color bg, Color fg) => Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            decoration: BoxDecoration(
              color: on ? bg : cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(on ? 36 : 16),
            ),
            child: Center(
              child: Icon(icon, size: 30, color: on ? fg : cs.onSurfaceVariant),
            ),
          ),
        );

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        height: 150,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(32),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            zone(Symbols.brightness_6_rounded, s.gestureBrightness,
                cs.tertiaryContainer, cs.onTertiaryContainer),
            const SizedBox(width: 8),
            zone(Symbols.swap_horiz_rounded, s.gestureSeek,
                cs.secondaryContainer, cs.onSecondaryContainer),
            const SizedBox(width: 8),
            zone(Symbols.volume_up_rounded, s.gestureVolume,
                cs.primaryContainer, cs.onPrimaryContainer),
          ],
        ),
      ),
    );
  }

  // ==================== GROUP BODY 1 (Player) ====================

  List<Widget> _groupBody1(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    Widget label(String title) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 20, 12, 8),
          child: Text(title,
              style: TextStyle(
                  color: cs.primary, fontSize: 13, fontWeight: FontWeight.w700)),
        );

    return [
      label(t.playbackSection),
      _card(context, [
        _switchTile(context, Symbols.play_arrow_rounded, t.autoPlayOption, '',
            s.autoPlay, s.setAutoPlay),
        _divider(),
        _switchTile(context, Symbols.resume_rounded, t.resumePositionOption,
            '', s.rememberPosition, s.setRememberPosition),
        _divider(),
        _choiceTile(context, Symbols.repeat_rounded, t.repeatModeOption,
            loopModeName(s.loopMode, t), () => _showLoopModePicker(context, s)),
        _divider(),
        _switchTile(context, Symbols.skip_next_rounded, t.autoNextOption, '',
            s.autoNextVideo, s.setAutoNextVideo),
        _divider(),
        _switchTile(
            context,
            Symbols.picture_in_picture_rounded,
            t.autoPipOption,
            '',
            s.autoPipOnBackground,
            s.setAutoPipOnBackground),
        _divider(),
        _choiceTile(context, Symbols.speed_rounded, t.defaultSpeedOption,
            '${s.defaultSpeed}x', () => showSpeedPicker(context, s)),
        _divider(),
        _switchTile(
          context,
          Symbols.history_rounded,
          t.rememberLastSpeedOption,
          '',
          s.rememberSpeed || s.rememberPlaybackSpeed,
          (v) {
            s.setRememberSpeed(v);
            s.setRememberPlaybackSpeed(v);
          },
        ),
        _divider(),
        _switchTile(context, Symbols.fast_forward_rounded, t.allow4xOption, '',
            s.allowSpeedUpTo4x, s.setAllowSpeedUpTo4x),
        _divider(),
        _switchTile(context, Symbols.music_note_rounded,
            t.pitchCorrectionOption, '', s.pitchCorrection, s.setPitchCorrection),
        _divider(),
        _switchTile(context, Symbols.auto_mode_rounded,
            t.continuousPlaybackOption, '', s.continuousPlayback,
            s.setContinuousPlayback),
        _divider(),
        _switchTile(context, Symbols.shuffle_rounded, t.shufflePlaylistOption,
            '', s.shufflePlaylist, s.setShufflePlaylist),
        _divider(),
        _switchTile(context, Symbols.history_rounded, t.rememberPlaylistOption,
            '', s.rememberLastPlaylist, s.setRememberLastPlaylist),
        _divider(),
        _switchTile(context, Symbols.save_rounded, t.savePlaylistOrderOption,
            '', s.savePlaylistOrder, s.setSavePlaylistOrder),
        _divider(),
        _switchTile(
            context,
            Symbols.delete_rounded,
            t.removeAfterPlaybackOption,
            '',
            s.removeVideoAfterPlayback,
            s.setRemoveVideoAfterPlayback),
        _divider(),
        _switchTile(context, Symbols.vibration_rounded, t.vibrateOnEndOption,
            '', s.vibrateOnEnd, s.setVibrateOnEnd),
        _divider(),
        _switchTile(context, Symbols.stop_rounded, t.stopAfterVideoOption, '',
            s.stopAfterVideo, s.setStopAfterVideo),
        _divider(),
        _choiceTile(
            context,
            Symbols.bedtime_rounded,
            t.sleepTimerOption,
            s.sleepTimerMinutes == 0
                ? t.sleepTimerDisabled
                : t.sleepTimerMinutes(s.sleepTimerMinutes),
            () => _showSleepTimerPicker(context, s)),
      ]),
      label(t.videoDisplaySection),
      _card(context, [
        _choiceTile(
            context,
            Symbols.aspect_ratio_rounded,
            t.defaultVideoModeOption,
            _videoModeName(s.defaultVideoMode, t),
            () => _showVideoModePicker(context, s)),
        _divider(),
        _switchTile(context, Symbols.history_rounded, t.rememberVideoModeOption,
            '', s.rememberVideoMode, s.setRememberVideoMode),
        _divider(),
        _switchTile(context, Symbols.screen_rotation_rounded, t.autoRotateOption,
            '', s.autoRotate, s.setAutoRotate),
        _divider(),
        _switchTile(context, Symbols.fullscreen_rounded, t.autoFullscreenOption,
            '', s.autoFullscreen, s.setAutoFullscreen),
        _divider(),
        _switchTile(
          context,
          Symbols.screen_lock_landscape_rounded,
          t.keepScreenOnOption,
          '',
          s.keepScreenOn && s.preventScreenLock,
          (v) {
            // keepScreenOn stays on so the in-player toggle keeps working
            s.setKeepScreenOn(true);
            s.setPreventScreenLock(v);
          },
        ),
        _divider(),
        _switchTile(
            context,
            Symbols.brightness_4_rounded,
            t.reduceBrightnessOption,
            '',
            s.reduceBrightnessOnPause,
            s.setReduceBrightnessOnPause),
      ]),
      label(t.controlSection),
      _card(context, [
        _switchTile(context, Symbols.image_rounded, t.seekPreviewOption, '',
            s.showSeekPreview, s.setShowSeekPreview),
        _divider(),
        _switchTile(context, Symbols.timer_rounded, t.seekTimeOption, '',
            s.showSeekTime, s.setShowSeekTime),
        _divider(),
        _switchTile(context, Symbols.volume_up_rounded, t.volumeKeysSeekOption,
            '', s.volumeKeysSeek, s.setVolumeKeysSeek),
        _divider(),
        _switchTile(context, Symbols.keyboard_rounded, t.keyboardSupportOption,
            '', s.keyboardSupport, s.setKeyboardSupport),
        _divider(),
        _switchTile(context, Symbols.gamepad_rounded, t.gamepadSupportOption,
            '', s.gamepadSupport, s.setGamepadSupport),
      ]),
      label(t.uiSection),
      _card(context, [
        _switchTile(context, Symbols.visibility_off_rounded,
            t.autoHideControlsOption, '', s.autoHideControls, s.setAutoHideControls),
        if (s.autoHideControls) ...[
          _divider(),
          _choiceTile(context, Symbols.timer_rounded, t.hideDelayOption,
              '${s.controlsHideSeconds} s', () => showHideDelayPicker(context, s)),
        ],
        _divider(),
        _switchTile(context, Symbols.timer_off_rounded,
            t.showRemainingTimeOption, '', s.showRemainingTime, s.setShowRemainingTime),
        _divider(),
        _switchTile(context, Symbols.timer_rounded, t.showElapsedTimeOption, '',
            s.showElapsedTime, s.setShowElapsedTime),
        _divider(),
        _switchTile(context, Symbols.title_rounded, t.showVideoTitleOption, '',
            s.showVideoTitle, s.setShowVideoTitle),
        _divider(),
        _switchTile(context, Symbols.battery_full_rounded, t.showBatteryOption,
            '', s.showBattery, s.setShowBattery),
        _divider(),
        _switchTile(context, Symbols.schedule_rounded, t.showClockOption, '',
            s.showClock, s.setShowClock),
      ]),
      label(t.advancedSection),
      _card(context, [
        _choiceTile(context, Symbols.memory_rounded, t.decoderModeOption,
            hwDecoderName(s.hwDecoderMode, t), () => _showDecoderPicker(context, s)),
        _divider(),
        _switchTile(context, Symbols.auto_fix_high_rounded,
            t.fallbackSoftwareOption, '', s.fallbackToSoftware, s.setFallbackToSoftware),
        _divider(),
        _switchTile(context, Symbols.speed_rounded, t.lowLatencyOption, '',
            s.lowLatencyPlayback, s.setLowLatencyPlayback),
        _divider(),
        _switchTile(context, Symbols.video_stable_rounded, t.frameDroppingOption,
            '', s.frameDropping, s.setFrameDropping),
        _divider(),
        _switchTile(context, Symbols.video_settings_rounded, t.vsyncOption, '',
            s.vsync, s.setVsync),
        _divider(),
        _switchTile(context, Symbols.bug_report_rounded, t.loggingOption, '',
            s.loggingEnabled, s.setLoggingEnabled),
        _divider(),
        _switchTile(context, Symbols.info_rounded, t.showVideoInfoOption, '',
            s.showVideoInfo, s.setShowVideoInfo),
      ]),
    ];
  }

  // ==================== GROUP BODY 2 (Audio) ====================

  List<Widget> _groupBody2(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    Widget label(String title) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 20, 12, 8),
          child: Text(title,
              style: TextStyle(
                  color: cs.primary, fontSize: 13, fontWeight: FontWeight.w700)),
        );

    return [
      label(t.audioGeneralSection),
      _card(context, [
        _choiceTile(context, Symbols.volume_up_rounded, t.audioBoostOption,
            '${s.defaultAudioBoost.round()}%', () => showBoostDialog(context, s)),
        _switchTile(context, Symbols.volume_up_rounded, t.rememberVolumeOption,
            '', s.rememberVolumePerVideo, s.setRememberVolumePerVideo),
        if (s.rememberVolumePerVideo)
          _switchTile(context, Symbols.restart_alt_rounded, t.resetVolumeOption,
              '', s.resetVolumePerVideo, s.setResetVolumePerVideo),
        _choiceTile(
            context,
            Symbols.language_rounded,
            t.preferredAudioLanguageOption,
            langName(s.preferredAudioLanguage),
            () => showAudioLanguagePicker(context, s)),
        ValueSettingTile(
          title: t.audioDelayOption,
          icon: Icons.timer_rounded,
          value: s.audioDelayMs.toDouble(),
          min: -5000,
          max: 5000,
          step: 50,
          defaultValue: 0,
          format: (v) => '${v.toInt()} ms',
          onChanged: (v) => s.setAudioDelayMs(v.toInt()),
        ),
      ]),
      label(t.audioOutputSection),
      _card(context, [
        _choiceTile(context, Symbols.speaker_rounded, t.audioOutputModeOption,
            audioModeName(s.audioOutputMode, t), () => _showAudioModePicker(context, s)),
        if (s.audioOutputMode != 'surround')
          _switchTile(context, Symbols.surround_sound_rounded,
              t.surroundSoundOption, t.surroundSoundSubtitle, s.surroundSound,
              s.setSurroundSound),
        ValueSettingTile(
          title: t.audioBalanceOption,
          icon: Icons.balance_rounded,
          value: s.audioBalance,
          min: -1.0,
          max: 1.0,
          step: 0.1,
          defaultValue: 0,
          format: (v) => v.toStringAsFixed(1),
          onChanged: (v) => s.setAudioBalance(v),
        ),
        _switchTile(context, Symbols.equalizer_rounded, t.bassBoostOption,
            t.bassBoostSubtitle, s.bassBoost, s.setBassBoost),
        _switchTile(context, Symbols.graphic_eq_rounded, t.normalizeVolumeLabel,
            t.normalizeVolumeDesc, s.normalizeVolume, s.setNormalizeVolume),
        _switchTile(context, Symbols.volume_up_rounded, t.replayGainLabel,
            t.replayGainDesc, s.replayGain, s.setReplayGain),
        _switchTile(context, Symbols.fast_forward_rounded, t.skipSilenceLabel,
            t.skipSilenceDesc, s.skipSilence, s.setSkipSilence),
      ]),
      label(t.equalizerSection),
      _card(context, [
        _switchTile(
          context,
          Symbols.equalizer_rounded,
          t.equalizerEnabledOption,
          '',
          s.equalizerPreset != 'off',
          (v) => s.setEqualizerPreset(v ? 'custom' : 'off'),
        ),
        if (s.equalizerPreset != 'off') ...[
          _choiceTile(context, Symbols.tune_rounded, t.openEqualizerOption,
              t.equalizerBandsSubtitle, () => _showEqualizerDialog(context, s)),
        ],
      ]),
    ];
  }

  // ==================== GROUP BODY 3 (Subtitles) ====================

  List<Widget> _groupBody3(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    final sub = s.subtitleSettings;
    final names = [
      _subLabel(context, 'Text', 'Text', 'Texte'),
      _subLabel(context, 'Colors', 'Colors', 'Couleurs'),
      _subLabel(context, 'Outline', 'Outline', 'Contour'),
      t.subPositionSection,
      _subLabel(context, 'Display', 'Display', 'Affichage'),
      _subLabel(context, 'Files', 'Files', 'Fichiers'),
      t.subCompatibilitySection,
    ];
    final tabs = <List<Widget>>[
      <Widget>[
        _fontSection(context, s, sub),
        _switchTile(context, Symbols.format_italic_rounded, t.italicOption,
            t.italicSubtitle, s.subtitleItalic, s.setSubtitleItalic),
        Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: Center(
            child: TextButton.icon(
              onPressed: () {
                s.updateSubtitleSettings(sub.copyWith(
                  fontSize: 30.0,
                  subtitleScale: 1.0,
                  fontFamily: 'Roboto',
                  textColor: const Color(0xFFFFFFFF),
                  textOpacity: 1.0,
                  fontWeightIndex: 2,
                  outlineColor: const Color(0xFF000000),
                  outlineWidth: 2.0,
                  outlineScale: 1.0,
                  shadowEnabled: false,
                  shadowColor: const Color(0xFF000000),
                  shadowOpacity: 0.5,
                  shadowOffsetX: 2.0,
                  shadowOffsetY: 2.0,
                  shadowBlurRadius: 4.0,
                  bgColor: const Color(0xFF000000),
                  bgOpacity: 0.0,
                  bgBorderRadius: 4.0,
                  bgBorderColor: const Color(0xFFFFFFFF),
                  bgBorderWidth: 0.0,
                  bgPadding: 8.0,
                  bgShape: SubtitleBgShape.rounded,
                  letterSpacing: 0.0,
                  wordSpacing: 0.0,
                  lineHeight: 1.2,
                  lineSpacing: 1.0,
                  autoWrap: true,
                  maxLines: 2,
                ));
                s.setSubtitleItalic(false);
              },
              icon: Icon(Symbols.restart_alt_rounded, color: cs.primary),
              label: Text(t.resetAppearanceButton,
                  style: TextStyle(color: cs.primary)),
            ),
          ),
        ),
      ],
      <Widget>[
        _colorSection(context, s, sub),
        if (sub.bgOpacity > 0) _bgSection(context, s, sub),
      ],
      <Widget>[
        _effectsSection(context, s, sub),
      ],
      <Widget>[
        _positionSection(context, s, sub),
        _alignmentChips(context, s, sub, t),
        Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: Center(
            child: TextButton.icon(
              onPressed: () {
                s.updateSubtitleSettings(sub.copyWith(
                  position: SubtitlePosition.bottom,
                  bottomMargin: 48.0,
                  alignment: SubtitleAlignment.center,
                  horizontalMargin: 24.0,
                  verticalMargin: 24.0,
                  safeAreaPadding: 20.0,
                  respectNotch: true,
                  keepInsideVideo: true,
                ));
              },
              icon: Icon(Symbols.restart_alt_rounded, color: cs.primary),
              label: Text(t.resetPositionButton,
                  style: TextStyle(color: cs.primary)),
            ),
          ),
        ),
      ],
      <Widget>[
        _switchTile(
          context,
          Symbols.subtitles_rounded,
          t.autoShowSubtitlesOption,
          t.autoShowSubtitlesSubtitle,
          s.showSubtitlesByDefault,
          s.setShowSubtitlesByDefault,
        ),
        _choiceTile(
          context,
          Symbols.language_rounded,
          t.preferredSubtitleLanguageOption,
          langName(s.preferredSubtitleLanguage),
          () => showSubtitleLanguagePicker(context, s),
        ),
        _choiceTile(
          context,
          Symbols.timeline_rounded,
          t.defaultSyncOption,
          '${s.defaultSubtitleSync.toStringAsFixed(1)} s',
          () => showSyncDialog(context, s),
        ),
        _behaviorSection(context, s, sub),
        Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: Center(
            child: TextButton.icon(
              onPressed: () {
                s.setShowSubtitlesByDefault(true);
                s.setExternalSubtitlesEnabled(true);
                s.updateSubtitleSettings(sub.copyWith(
                  scaleMode: SubtitleScaleMode.smart,
                  autoShow: true,
                  autoLanguage: 'ara',
                  loadLastUsed: true,
                  hideWhenNoDialog: false,
                ));
              },
              icon: Icon(Symbols.restart_alt_rounded, color: cs.primary),
              label: Text(t.resetBehaviorButton,
                  style: TextStyle(color: cs.primary)),
            ),
          ),
        ),
      ],
      <Widget>[
        _switchTile(
          context,
          Symbols.subtitles_off_rounded,
          StreamStrings.of(context).externalSubtitlesOption,
          StreamStrings.of(context).externalSubtitlesHint,
          s.externalSubtitlesEnabled,
          s.setExternalSubtitlesEnabled,
        ),
        _switchTile(
          context,
          Symbols.link_rounded,
          StreamStrings.of(context).actAutoPairTitle,
          StreamStrings.of(context).actAutoPairHint,
          s.autoPairSubtitles,
          s.setAutoPairSubtitles,
        ),
        _choiceTile(
          context,
          Symbols.folder_open_rounded,
          t.subtitleFolderOption,
          s.subtitleFolder.isEmpty ? '---' : s.subtitleFolder,
          () async {
            final uri = await FilePicker.pickDirectory();
            if (uri == null) return;
            s.setSubtitleFolder(uri.toString());
          },
        ),
        _choiceTile(
          context,
          Symbols.text_fields_rounded,
          t.subtitleEncodingOption,
          s.subtitleEncoding,
          () => showEncodingPicker(context, s),
        ),
        _choiceTile(
          context,
          Symbols.vpn_key_rounded,
          t.openSubtitlesApiKeyOption,
          s.openSubtitlesApiKey.isEmpty
              ? t.openSubtitlesApiKeyNotSet
              : t.openSubtitlesApiKeySet,
          () => showOpenSubtitlesApiKeyDialog(context, s),
        ),
      ],
      <Widget>[
        _renderingSection(context, s, sub),
        Padding(
          padding: const EdgeInsets.only(bottom: 8.0),
          child: Center(
            child: TextButton.icon(
              onPressed: () {
                s.updateSubtitleSettings(sub.copyWith(
                  improveAnimation: true,
                  complexTextRendering: true,
                  improveSsaAss: true,
                  ignoreAssFonts: false,
                  ignoreAssEffects: false,
                  fullUnicodeRtlSupport: true,
                  improveAntiAliasing: true,
                  hdrSupport: false,
                ));
              },
              icon: Icon(Symbols.restart_alt_rounded, color: cs.primary),
              label: Text(t.resetCompatibilityButton,
                  style: TextStyle(color: cs.primary)),
            ),
          ),
        ),
      ],
    ];

    return [
      _presetChips(context, s, sub),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (var i = 0; i < names.length; i++)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: ChoiceChip(
                label: Text(names[i]),
                selected: _subTab == i,
                showCheckmark: false,
                shape: const StadiumBorder(),
                onSelected: (_) => setState(() => _subTab = i),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(children: tabs[_subTab]),
        ),
      ),
    ];
  }

  String _subLabel(BuildContext context, String a, String b, String c) {
    switch (Localizations.localeOf(context).languageCode) {
      case 'ar':
        return a;
      case 'fr':
        return c;
      default:
        return b;
    }
  }

  Widget _presetChips(
      BuildContext context, SettingsProvider s, SubtitleSettings sub) {
    // Each preset sets the same four properties, so presets never stack.
    SubtitleSettings preset({
      Color color = const Color(0xFFFFFFFF),
      double size = 30,
      double bg = 0,
      double outline = 2,
    }) =>
        sub.copyWith(
          textColor: color,
          fontSize: size,
          bgOpacity: bg,
          bgColor: const Color(0xFF000000),
          outlineColor: const Color(0xFF000000),
          outlineWidth: outline,
        );

    final presets = <(String, SubtitleSettings)>[
      (_subLabel(context, 'Classic', 'Classic', 'Classique'), preset()),
      (_subLabel(context, 'Yellow', 'Yellow', 'Jaune'),
          preset(color: const Color(0xFFFFE45C))),
      (_subLabel(context, 'Boxed', 'Boxed', 'Encadré'),
          preset(bg: 0.65, outline: 0)),
      (_subLabel(context, 'Large', 'Large', 'Grand'), preset(size: 42)),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(spacing: 8, children: [
        for (final (name, value) in presets)
          ActionChip(
            avatar: const Icon(Symbols.auto_awesome_rounded, size: 18),
            label: Text(name),
            onPressed: () => s.updateSubtitleSettings(value),
          ),
      ]),
    );
  }

  Widget _alignmentChips(BuildContext context, SettingsProvider s,
      SubtitleSettings sub, AppLocalizations t) {
    const values = [
      SubtitleAlignment.right,
      SubtitleAlignment.center,
      SubtitleAlignment.left,
    ];
    return _chipsRow(
      context,
      _subLabel(context, 'Alignment', 'Alignment', 'Alignement'),
      [
        _subLabel(context, 'Right', 'Right', 'Droite'),
        t.positionCenter,
        _subLabel(context, 'Left', 'Left', 'Gauche'),
      ],
      values.indexOf(sub.alignment),
      (i) => s.updateSubtitleSettings(sub.copyWith(alignment: values[i])),
    );
  }

  // ==================== GROUP BODY 4 (Library) ====================

  List<Widget> _groupBody4(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    String tr(String en, String fr) => _subLabel(context, en, en, fr);

    Widget label(String title) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 20, 12, 8),
          child: Text(title,
              style: TextStyle(
                  color: cs.primary, fontSize: 13, fontWeight: FontWeight.w700)),
        );

    Widget viewRow(String title, bool grid, ValueChanged<bool> onChanged) =>
        ListTile(
          title: Text(title),
          trailing: SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: false,
                icon: const Icon(Symbols.view_list_rounded),
                tooltip: tr('List', 'Liste'),
              ),
              ButtonSegment(
                value: true,
                icon: const Icon(Symbols.grid_view_rounded),
                tooltip: tr('Grid', 'Grille'),
              ),
            ],
            selected: {grid},
            onSelectionChanged: (v) => onChanged(v.first),
          ),
        );

    return [
      label(tr('Video sorting', 'Tri des vidéos')),
      _card(context, [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final key in const ['date', 'name', 'size', 'duration'])
                    ChoiceChip(
                      label: Text(sortName(key, t)),
                      selected: s.sortBy == key,
                      shape: const StadiumBorder(),
                      onSelected: (_) => s.setSortBy(key),
                    ),
                ]),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: t.sortDescOption,
                isSelected: s.sortDesc,
                icon: const Icon(Symbols.arrow_upward_rounded),
                selectedIcon: const Icon(Symbols.arrow_downward_rounded),
                onPressed: () => s.setSortDesc(!s.sortDesc),
              ),
            ],
          ),
        ),
      ]),
      label(tr('View', 'Affichage')),
      _viewPreview(cs, s.libraryGridView),
      const SizedBox(height: 8),
      _card(context, [
        viewRow(tr('Videos', 'Vidéos'), s.libraryGridView, s.setLibraryGridView),
        viewRow(tr('Folders', 'Dossiers'), s.foldersGridView,
            s.setFoldersGridView),
        viewRow(tr('Recent', 'Récents'), s.recentGridView, s.setRecentGridView),
      ]),
      label(tr('Privacy', 'Confidentialité')),
      _card(context, [
        _choiceTile(
          context,
          Symbols.visibility_off_rounded,
          t.hiddenFilesOption,
          '',
          () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const HiddenFilesScreen()),
          ),
        ),
      ]),
    ];
  }

  /// Sketch of how the videos tab is laid out.
  Widget _viewPreview(ColorScheme cs, bool grid) {
    Widget block(Color color) => Expanded(
          child: Container(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
    Widget row() => Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: grid
                ? [
                    block(cs.primaryContainer),
                    const SizedBox(width: 8),
                    block(cs.secondaryContainer),
                    const SizedBox(width: 8),
                    block(cs.tertiaryContainer),
                  ]
                : [
                    SizedBox(
                      width: 56,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [block(cs.primaryContainer)],
                      ),
                    ),
                    const SizedBox(width: 8),
                    block(cs.surfaceContainerHighest),
                  ],
          ),
        );

    return Container(
      height: 132,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(children: [row(), const SizedBox(height: 8), row()]),
    );
  }

  // ==================== GROUP BODY 5 (Storage) ====================

  List<Widget> _groupBody5(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    return [
      _storageSummary(cs, t),
      const SizedBox(height: 12),
      _card(context, [
        ListTile(
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Symbols.image_rounded,
                color: cs.onSurfaceVariant, size: 22),
          ),
          title: Text(t.thumbnailCacheOption),
          subtitle: Text(_cacheSizeBytes == null
              ? t.calculatingSize
              : _formatBytes(_cacheSizeBytes!)),
          trailing: TextButton(
            onPressed: _confirmClearCache,
            child: Text(t.clearCacheButton),
          ),
        ),
        _divider(),
        ListTile(
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Symbols.delete_rounded,
                color: cs.onSurfaceVariant, size: 22),
          ),
          title: Text(t.trashOpenTrash),
          subtitle: Text(_trashCountText(t)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (TrashService.instance.count > 0)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: cs.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${TrashService.instance.count}',
                    style: TextStyle(
                      color: cs.onErrorContainer,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              Icon(
                Directionality.of(context) == TextDirection.rtl
                    ? Symbols.chevron_left_rounded
                    : Symbols.chevron_right_rounded,
                color: cs.onSurfaceVariant,
                size: 22,
              ),
            ],
          ),
          onTap: () async {
            await TrashService.instance.ensureLoaded();
            if (!mounted) return;
            await Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TrashScreen()),
            );
            if (mounted) {
              await TrashService.instance.ensureLoaded();
              setState(() {});
            }
          },
        ),
      ]),
    ];
  }

  // ==================== GROUP BODY 6 (Backup) ====================

  List<Widget> _groupBody6(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    Widget big(IconData icon, String title, String body, Color bg, Color fg,
            VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: bg,
            borderRadius: BorderRadius.circular(32),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(children: [
                  Icon(icon, size: 40, color: fg),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: TextStyle(
                                color: fg,
                                fontSize: 18,
                                fontWeight: FontWeight.w700)),
                        Text(body, style: TextStyle(color: fg, fontSize: 13)),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
          ),
        );

    return [
      big(
        Symbols.upload_rounded,
        t.exportSettingsOption,
        _subLabel(
          context,
          'Settings, plus library data if chosen. No PIN.',
          'Settings, plus library data if chosen. No PIN.',
          'Réglages, et bibliothèque au choix. Sans code PIN.',
        ),
        cs.primaryContainer,
        cs.onPrimaryContainer,
        _exportSettings,
      ),
      big(
        Symbols.download_rounded,
        t.importSettingsOption,
        _subLabel(
          context,
          'Replaces current data after you confirm.',
          'Replaces current data after you confirm.',
          'Remplace les données après confirmation.',
        ),
        cs.secondaryContainer,
        cs.onSecondaryContainer,
        _importSettings,
      ),
    ];
  }

  // ==================== DIALOGS & ACTIONS ====================

  void _confirmReset(BuildContext context, SettingsProvider s) {
    final t = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.resetAllDialogTitle),
        content: Text(t.resetAllDialogBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(t.cancelButton)),
          TextButton(
            onPressed: () {
              s.resetAll();
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(t.settingsSavedMessage)));
            },
            child: Text(t.confirmResetButton,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        ],
      ),
    );
  }

  void _confirmClearCache() {
    final t = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.clearCacheDialogTitle),
        content: Text(t.clearCacheDialogBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(t.cancelButton)),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await ThumbnailService().clearCache();
              await _loadCacheSize();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(t.cacheClearedMessage)));
              }
            },
            child: Text(t.clearCacheButton,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        ],
      ),
    );
  }

  Widget _storageSummary(ColorScheme cs, AppLocalizations t) {
    final cache = _cacheSizeBytes ?? 0;
    final trash = TrashService.instance.totalSize;
    Widget bar(int bytes, Color color) => Expanded(
          // A small floor keeps a tiny value visible.
          flex: (bytes * 100 ~/ (cache + trash)).clamp(3, 100),
          child: Container(height: 16, color: color),
        );
    Widget legend(String name, int bytes, Color color) => Row(children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(name)),
          Text(_formatBytes(bytes), textDirection: TextDirection.ltr),
        ]);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _formatBytes(cache + trash),
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          if (cache + trash > 0)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Row(children: [
                if (cache > 0) bar(cache, cs.primary),
                if (trash > 0) bar(trash, cs.tertiary),
              ]),
            ),
          const SizedBox(height: 12),
          legend(
            _subLabel(context, 'Thumbnails', 'Thumbnails', 'Miniatures'),
            cache,
            cs.primary,
          ),
          legend(
            _subLabel(context, 'Trash', 'Trash', 'Corbeille'),
            trash,
            cs.tertiary,
          ),
          const SizedBox(height: 8),
          Text(
            _subLabel(
              context,
              'Uninstalling the app erases the trash for good.',
              'Uninstalling the app erases the trash for good.',
              'Désinstaller l’application vide la corbeille.',
            ),
            style: TextStyle(color: cs.error, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  /// Null when cancelled, otherwise whether to include library data.
  Future<bool?> _askBackupContent() {
    var withLibrary = true;
    final t = AppLocalizations.of(context)!;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(t.exportSettingsOption),
          content: CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: withLibrary,
            onChanged: (v) => setDialogState(() => withLibrary = v ?? false),
            title: Text(_subLabel(
              context,
              'Include library data',
              'Include library data',
              'Inclure la bibliothèque',
            )),
            subtitle: Text(_subLabel(
              context,
              'Favorites, playlists, bookmarks, positions, hidden files',
              'Favorites, playlists, bookmarks, positions, hidden files',
              'Favoris, listes, signets, positions, fichiers masqués',
            )),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(t.cancelButton)),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, withLibrary),
              child: Text(t.okButton),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmImport(bool hasLibrary) async {
    final t = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.importSettingsOption),
        content: Text(
          hasLibrary
              ? _subLabel(
                  context,
                  'Your current settings and library data will be replaced.',
                  'Your current settings and library data will be replaced.',
                  'Vos réglages et votre bibliothèque seront remplacés.',
                )
              : _subLabel(
                  context,
                  'Your current settings will be replaced.',
                  'Your current settings will be replaced.',
                  'Vos réglages actuels seront remplacés.',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t.cancelButton),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t.okButton),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _exportSettings() async {
    final s = context.read<SettingsProvider>();
    final t = AppLocalizations.of(context)!;
    final withLibrary = await _askBackupContent();
    if (withLibrary == null || !mounted) return;
    try {
      final data = s.exportToJson();
      if (withLibrary) data['library'] = await BackupService.collectLibrary();
      final jsonStr = const JsonEncoder.withIndent('  ').convert(data);
      final bytes = Uint8List.fromList(utf8.encode(jsonStr));

      final uri = await FilePicker.saveFile(
        dialogTitle: t.exportSettingsOption,
        fileName: 'sr_player_settings.json',
        bytes: bytes,
      );
      if (uri == null || uri.path.isEmpty) return;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t.exportSuccessMessage(uri.path))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t.exportFailMessage(e.toString()))),
        );
      }
    }
  }

  Future<void> _importSettings() async {
    final s = context.read<SettingsProvider>();
    final t = AppLocalizations.of(context)!;
    try {
      final result = await FilePicker.pickFiles(
          type: FileType.custom, allowedExtensions: ['json']);
      if (result.isEmpty) return;
      final path = result.first.path;
      if (path == null) return;

      final content = await File(path).readAsString();
      final Map<String, dynamic> jsonMap =
          json.decode(content) as Map<String, dynamic>;
      if (!jsonMap.containsKey('themeMode')) {
        throw const FormatException('SR Player backup expected');
      }
      final library = jsonMap['library'] as Map<String, dynamic>?;
      if (!mounted || !await _confirmImport(library != null)) return;

      await s.importFromJson(jsonMap);
      if (library != null) {
        await BackupService.restoreLibrary(library);
        if (mounted) {
          final lib = context.read<LibraryProvider>();
          await lib.loadCachedVideos();
          await lib.loadBookmarks();
        }
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
            library == null
                ? t.importSuccessMessage
                : '${t.importSuccessMessage} ${_subLabel(context, 'Restart the app.', 'Restart the app.', 'Redémarrez l’application.')}',
          ),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t.importFailMessage(e.toString()))),
        );
      }
    }
  }

  void _showDecoderPicker(BuildContext context, SettingsProvider s) {
    final t = AppLocalizations.of(context)!;
    final items = [
      (value: 'auto', label: t.decoderAuto),
      (value: 'hw', label: t.decoderHW),
      (value: 'sw', label: t.decoderSW),
    ];
    _showSimpleMenu(
        context, items, s.hwDecoderMode, (v) => s.setHwDecoderMode(v));
  }

  void _showSimpleMenu(
    BuildContext context,
    List<({String value, String label})> items,
    String currentValue,
    ValueChanged<String> onSelected,
  ) {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: items.map((e) {
            final isSelected = e.value == currentValue;
            return ListTile(
              title: Text(e.label),
              trailing: isSelected
                  ? Icon(Symbols.check_rounded, color: cs.primary)
                  : null,
              onTap: () {
                onSelected(e.value);
                Navigator.pop(sheetCtx);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  String hwDecoderName(String mode, AppLocalizations t) {
    switch (mode) {
      case 'hw':
        return t.decoderHW;
      case 'sw':
        return t.decoderSW;
      default:
        return t.decoderAuto;
    }
  }

  // ==================== SUBTITLE SECTIONS ====================

  Widget _fontSection(
      BuildContext context, SettingsProvider s, SubtitleSettings sub) {
    final t = AppLocalizations.of(context)!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sliderRow(
        context,
        t.fontSizeOption,
        sub.fontSize,
        10,
        100,
        '${sub.fontSize.toInt()} px',
        (v) => s.updateSubtitleSettings(sub.copyWith(fontSize: v)),
      ),
      const SizedBox(height: 8),
      _choiceTile(context, Symbols.font_download_rounded, t.fontFamilyOption,
          sub.fontFamily, () => showFontPicker(context, s)),
      const SizedBox(height: 8),
      ValueSettingTile(
        title: t.subScaleOption,
        icon: Icons.zoom_in_rounded,
        value: sub.subtitleScale,
        min: 0.5,
        max: 3.0,
        step: 0.1,
        defaultValue: 1,
        format: (v) => '${v.toStringAsFixed(1)}x',
        onChanged: (v) =>
            s.updateSubtitleSettings(sub.copyWith(subtitleScale: v)),
      ),
      const SizedBox(height: 8),
      ValueSettingTile(
        title: t.lineSpacingOption,
        icon: Icons.format_line_spacing_rounded,
        value: sub.lineSpacing,
        min: 0.8,
        max: 2.0,
        step: 0.1,
        defaultValue: 1,
        format: (v) => '${v.toStringAsFixed(1)}x',
        onChanged: (v) => s.updateSubtitleSettings(sub.copyWith(lineSpacing: v)),
      ),
      const SizedBox(height: 8),
      _chipsRow(
        context,
        t.maxLinesOption,
        const ['1', '2', '3', '4', '5', '6'],
        sub.maxLines - 1,
        (i) => s.updateSubtitleSettings(sub.copyWith(maxLines: i + 1)),
      ),
      const SizedBox(height: 8),
      _switchTile(
        context,
        Symbols.wrap_text_rounded,
        t.wrapTextOption,
        t.wrapTextSubtitle,
        sub.autoWrap,
        (v) => s.updateSubtitleSettings(sub.copyWith(autoWrap: v)),
      ),
      const SizedBox(height: 8),
      ValueSettingTile(
        title: t.letterSpacingOption,
        icon: Icons.text_fields_rounded,
        value: sub.letterSpacing,
        min: -2,
        max: 10,
        step: 0.5,
        defaultValue: 0,
        format: (v) => v.toStringAsFixed(1),
        onChanged: (v) =>
            s.updateSubtitleSettings(sub.copyWith(letterSpacing: v)),
      ),
      const SizedBox(height: 8),
      ValueSettingTile(
        title: t.wordSpacingOption,
        icon: Icons.space_bar_rounded,
        value: sub.wordSpacing,
        min: -5,
        max: 20,
        step: 0.5,
        defaultValue: 0,
        format: (v) => v.toStringAsFixed(1),
        onChanged: (v) =>
            s.updateSubtitleSettings(sub.copyWith(wordSpacing: v)),
      ),
      const SizedBox(height: 8),
      _chipsRow(
        context,
        t.fontWeightOption,
        [for (var i = 0; i < 4; i++) _fontWeightName(i, t)],
        sub.fontWeightIndex,
        (i) => s.updateSubtitleSettings(sub.copyWith(fontWeightIndex: i)),
      ),
      const SizedBox(height: 8),
      ValueSettingTile(
        title: t.textOpacityOption,
        icon: Icons.opacity_rounded,
        value: sub.textOpacity,
        min: 0.1,
        max: 1.0,
        step: 0.05,
        defaultValue: 1,
        format: (v) => '${(v * 100).toInt()}%',
        onChanged: (v) =>
            s.updateSubtitleSettings(sub.copyWith(textOpacity: v)),
      ),
    ]);
  }

  String _fontWeightName(int index, AppLocalizations t) {
    switch (index) {
      case 0:
        return t.fontWeightLight;
      case 1:
        return t.fontWeightNormal;
      case 2:
        return t.fontWeightSemiBold;
      case 3:
        return t.fontWeightBold;
      default:
        return t.fontWeightNormal;
    }
  }

  Widget _colorSection(
      BuildContext context, SettingsProvider s, SubtitleSettings sub) {
    final t = AppLocalizations.of(context)!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _colorRow(context, t.textColorOption, sub.textColor,
          (c) => s.updateSubtitleSettings(sub.copyWith(textColor: c))),
      const SizedBox(height: 8),
      _switchTile(
        context,
        Symbols.format_paint_rounded,
        t.backgroundSwitch,
        '',
        sub.bgOpacity > 0,
        (v) => s.updateSubtitleSettings(
            sub.copyWith(bgOpacity: v ? 0.65 : 0.0)),
      ),
      if (sub.bgOpacity > 0) ...[
        const SizedBox(height: 8),
        _colorRow(context, t.backgroundColorOption, sub.bgColor,
            (c) => s.updateSubtitleSettings(sub.copyWith(bgColor: c))),
        const SizedBox(height: 8),
        ValueSettingTile(
          title: t.backgroundOpacityOption,
          icon: Icons.opacity_rounded,
          value: sub.bgOpacity,
          min: 0.1,
          max: 1.0,
          step: 0.05,
          defaultValue: 0.65,
          format: (v) => '${(v * 100).toInt()}%',
          onChanged: (v) =>
              s.updateSubtitleSettings(sub.copyWith(bgOpacity: v)),
        ),
        const SizedBox(height: 8),
        ValueSettingTile(
          title: t.backgroundRadiusOption,
          icon: Icons.rounded_corner_rounded,
          value: sub.bgBorderRadius,
          min: 0,
          max: 20,
          step: 1,
          defaultValue: 4,
          format: (v) => '${v.toInt()}',
          onChanged: (v) =>
              s.updateSubtitleSettings(sub.copyWith(bgBorderRadius: v)),
        ),
      ],
    ]);
  }

  Widget _effectsSection(
      BuildContext context, SettingsProvider s, SubtitleSettings sub) {
    final t = AppLocalizations.of(context)!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _switchTile(
        context,
        Symbols.border_color_rounded,
        t.outlineSwitch,
        t.outlineSubtitle,
        sub.outlineWidth > 0,
        (v) => s.updateSubtitleSettings(
            sub.copyWith(outlineWidth: v ? 2.0 : 0.0)),
      ),
      if (sub.outlineWidth > 0) ...[
        const SizedBox(height: 8),
        _colorRow(context, t.outlineColorOption, sub.outlineColor,
            (c) => s.updateSubtitleSettings(sub.copyWith(outlineColor: c))),
        const SizedBox(height: 8),
        ValueSettingTile(
          title: t.outlineWidthOption,
          icon: Icons.line_weight_rounded,
          value: sub.outlineWidth,
          min: 0.5,
          max: 6.0,
          step: 0.5,
          defaultValue: 2,
          format: (v) => v.toStringAsFixed(1),
          onChanged: (v) =>
              s.updateSubtitleSettings(sub.copyWith(outlineWidth: v)),
        ),
        const SizedBox(height: 8),
        ValueSettingTile(
          title: t.outlineScaleOption,
          icon: Icons.zoom_out_map_rounded,
          value: sub.outlineScale,
          min: 0.5,
          max: 3.0,
          step: 0.1,
          defaultValue: 1,
          format: (v) => '${v.toStringAsFixed(1)}x',
          onChanged: (v) =>
              s.updateSubtitleSettings(sub.copyWith(outlineScale: v)),
        ),
      ],
      const SizedBox(height: 8),
      _switchTile(
        context,
        Symbols.blur_on_rounded,
        t.shadowSwitch,
        t.shadowSubtitle,
        sub.shadowEnabled,
        (v) => s.updateSubtitleSettings(sub.copyWith(shadowEnabled: v)),
      ),
      if (sub.shadowEnabled) ...[
        const SizedBox(height: 8),
        _colorRow(context, t.shadowColorOption, sub.shadowColor,
            (c) => s.updateSubtitleSettings(sub.copyWith(shadowColor: c))),
        const SizedBox(height: 8),
        ValueSettingTile(
          title: t.shadowOpacityOption,
          icon: Icons.opacity_rounded,
          value: sub.shadowOpacity,
          min: 0.1,
          max: 1.0,
          step: 0.05,
          defaultValue: 0.5,
          format: (v) => '${(v * 100).toInt()}%',
          onChanged: (v) =>
              s.updateSubtitleSettings(sub.copyWith(shadowOpacity: v)),
        ),
        const SizedBox(height: 8),
        ValueSettingTile(
          title: t.shadowOffsetXOption,
          icon: Icons.swap_horiz_rounded,
          value: sub.shadowOffsetX,
          min: -10,
          max: 10,
          step: 1,
          defaultValue: 2,
          format: (v) => '${v.toInt()}',
          onChanged: (v) =>
              s.updateSubtitleSettings(sub.copyWith(shadowOffsetX: v)),
        ),
        const SizedBox(height: 8),
        ValueSettingTile(
          title: t.shadowOffsetYOption,
          icon: Icons.swap_vert_rounded,
          value: sub.shadowOffsetY,
          min: -10,
          max: 10,
          step: 1,
          defaultValue: 2,
          format: (v) => '${v.toInt()}',
          onChanged: (v) =>
              s.updateSubtitleSettings(sub.copyWith(shadowOffsetY: v)),
        ),
        const SizedBox(height: 8),
        ValueSettingTile(
          title: t.shadowBlurOption,
          icon: Icons.blur_on_rounded,
          value: sub.shadowBlurRadius,
          min: 0,
          max: 20,
          step: 1,
          defaultValue: 4,
          format: (v) => '${v.toInt()}',
          onChanged: (v) =>
              s.updateSubtitleSettings(sub.copyWith(shadowBlurRadius: v)),
        ),
      ],
    ]);
  }

  Widget _bgSection(
      BuildContext context, SettingsProvider s, SubtitleSettings sub) {
    final t = AppLocalizations.of(context)!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(
        t.backgroundSection,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      _choiceTile(context, Symbols.shape_line_rounded, t.backgroundShapeOption,
          _bgShapeName(sub.bgShape, t), () => _showBgShapePicker(context, s, sub)),
      const SizedBox(height: 8),
      _switchTile(
        context,
        Symbols.border_style_rounded,
        t.backgroundBorderSwitch,
        '',
        sub.bgBorderWidth > 0,
        (v) => s.updateSubtitleSettings(
            sub.copyWith(bgBorderWidth: v ? 2.0 : 0.0)),
      ),
      if (sub.bgBorderWidth > 0) ...[
        const SizedBox(height: 8),
        _colorRow(context, t.backgroundBorderColorOption, sub.bgBorderColor,
            (c) => s.updateSubtitleSettings(sub.copyWith(bgBorderColor: c))),
        const SizedBox(height: 8),
        ValueSettingTile(
          title: t.backgroundBorderWidthOption,
          icon: Icons.line_weight_rounded,
          value: sub.bgBorderWidth,
          min: 0.5,
          max: 6.0,
          step: 0.5,
          defaultValue: 2,
          format: (v) => v.toStringAsFixed(1),
          onChanged: (v) =>
              s.updateSubtitleSettings(sub.copyWith(bgBorderWidth: v)),
        ),
      ],
      const SizedBox(height: 8),
      ValueSettingTile(
        title: t.backgroundPaddingOption,
        icon: Icons.padding_rounded,
        value: sub.bgPadding,
        min: 0,
        max: 20,
        step: 1,
        defaultValue: 8,
        format: (v) => '${v.toInt()} px',
        onChanged: (v) => s.updateSubtitleSettings(sub.copyWith(bgPadding: v)),
      ),
    ]);
  }

  String _bgShapeName(SubtitleBgShape shape, AppLocalizations t) {
    switch (shape) {
      case SubtitleBgShape.rectangle:
        return t.backgroundShapeRectangle;
      case SubtitleBgShape.rounded:
        return t.backgroundShapeRounded;
      case SubtitleBgShape.capsule:
        return t.backgroundShapeCapsule;
    }
  }

  void _showBgShapePicker(
      BuildContext context, SettingsProvider s, SubtitleSettings sub) {
    final t = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(t.backgroundShapeOption,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            title: Text(t.backgroundShapeRectangle),
            leading: const Icon(Symbols.rectangle_rounded),
            trailing: sub.bgShape == SubtitleBgShape.rectangle
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.updateSubtitleSettings(
                  sub.copyWith(bgShape: SubtitleBgShape.rectangle));
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.backgroundShapeRounded),
            leading: const Icon(Symbols.rounded_corner_rounded),
            trailing: sub.bgShape == SubtitleBgShape.rounded
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.updateSubtitleSettings(
                  sub.copyWith(bgShape: SubtitleBgShape.rounded));
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.backgroundShapeCapsule),
            leading: const Icon(Symbols.circle_rounded),
            trailing: sub.bgShape == SubtitleBgShape.capsule
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.updateSubtitleSettings(
                  sub.copyWith(bgShape: SubtitleBgShape.capsule));
              Navigator.pop(ctx);
            },
          ),
        ]),
      ),
    );
  }

  Widget _positionSection(
      BuildContext context, SettingsProvider s, SubtitleSettings sub) {
    final t = AppLocalizations.of(context)!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _choiceTile(context, Symbols.vertical_align_center_rounded,
          t.positionOption, _positionName(sub.position, t),
          () => _showPositionPicker(context, s, sub)),
      const SizedBox(height: 8),
      ValueSettingTile(
        title: t.bottomMarginOption,
        icon: Icons.vertical_align_bottom_rounded,
        value: sub.bottomMargin,
        min: 0,
        max: 300,
        step: 2,
        defaultValue: 48,
        format: (v) => '${v.toInt()} px',
        onChanged: (v) =>
            s.updateSubtitleSettings(sub.copyWith(bottomMargin: v)),
      ),
      const SizedBox(height: 8),
      ValueSettingTile(
        title: t.horizontalMarginOption,
        icon: Icons.swap_horiz_rounded,
        value: sub.horizontalMargin,
        min: 0,
        max: 120,
        step: 2,
        defaultValue: 24,
        format: (v) => '${v.toInt()} px',
        onChanged: (v) =>
            s.updateSubtitleSettings(sub.copyWith(horizontalMargin: v)),
      ),
      const SizedBox(height: 8),
      ValueSettingTile(
        title: t.verticalMarginOption,
        icon: Icons.swap_vert_rounded,
        value: sub.verticalMargin,
        min: 0,
        max: 120,
        step: 2,
        defaultValue: 24,
        format: (v) => '${v.toInt()} px',
        onChanged: (v) =>
            s.updateSubtitleSettings(sub.copyWith(verticalMargin: v)),
      ),
      const SizedBox(height: 8),
      ValueSettingTile(
        title: t.safeAreaPaddingOption,
        icon: Icons.padding_rounded,
        value: sub.safeAreaPadding,
        min: 0,
        max: 60,
        step: 1,
        defaultValue: 20,
        format: (v) => '${v.toInt()} px',
        onChanged: (v) =>
            s.updateSubtitleSettings(sub.copyWith(safeAreaPadding: v)),
      ),
      const SizedBox(height: 8),
      _switchTile(
        context,
        Symbols.videocam_rounded,
        t.keepInsideVideoOption,
        t.keepInsideVideoSubtitle,
        sub.keepInsideVideo,
        (v) => s.updateSubtitleSettings(sub.copyWith(keepInsideVideo: v)),
      ),
      const SizedBox(height: 8),
      _switchTile(
        context,
        Symbols.smartphone_rounded,
        t.respectNotchOption,
        t.respectNotchSubtitle,
        sub.respectNotch,
        (v) => s.updateSubtitleSettings(sub.copyWith(respectNotch: v)),
      ),
    ]);
  }

  String _positionName(SubtitlePosition pos, AppLocalizations t) {
    switch (pos) {
      case SubtitlePosition.top:
        return t.positionTop;
      case SubtitlePosition.center:
        return t.positionCenter;
      case SubtitlePosition.bottom:
        return t.positionBottom;
    }
  }

  void _showPositionPicker(
      BuildContext context, SettingsProvider s, SubtitleSettings sub) {
    final t = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(t.positionOption,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            title: Text(t.positionTop),
            leading: const Icon(Symbols.vertical_align_top_rounded),
            trailing: sub.position == SubtitlePosition.top
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.updateSubtitleSettings(
                  sub.copyWith(position: SubtitlePosition.top));
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.positionCenter),
            leading: const Icon(Symbols.vertical_align_center_rounded),
            trailing: sub.position == SubtitlePosition.center
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.updateSubtitleSettings(
                  sub.copyWith(position: SubtitlePosition.center));
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.positionBottom),
            leading: const Icon(Symbols.vertical_align_bottom_rounded),
            trailing: sub.position == SubtitlePosition.bottom
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.updateSubtitleSettings(
                  sub.copyWith(position: SubtitlePosition.bottom));
              Navigator.pop(ctx);
            },
          ),
        ]),
      ),
    );
  }

  Widget _behaviorSection(
      BuildContext context, SettingsProvider s, SubtitleSettings sub) {
    final t = AppLocalizations.of(context)!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _choiceTile(context, Symbols.aspect_ratio_rounded, t.scaleModeOption,
          _scaleModeName(sub.scaleMode, t), () => _showScaleModePicker(context, s, sub)),
      const SizedBox(height: 8),
      _switchTile(context, Symbols.history_rounded, t.loadLastUsedOption, '',
          sub.loadLastUsed,
          (v) => s.updateSubtitleSettings(sub.copyWith(loadLastUsed: v))),
      const SizedBox(height: 8),
      _switchTile(
        context,
        Symbols.voice_over_off_rounded,
        t.hideWhenNoDialogOption,
        '',
        sub.hideWhenNoDialog,
        (v) => s.updateSubtitleSettings(sub.copyWith(hideWhenNoDialog: v)),
      ),
    ]);
  }

  String _scaleModeName(SubtitleScaleMode mode, AppLocalizations t) {
    switch (mode) {
      case SubtitleScaleMode.fixed:
        return t.scaleModeFixed;
      case SubtitleScaleMode.byResolution:
        return t.scaleModeResolution;
      case SubtitleScaleMode.byWindow:
        return t.scaleModeWindow;
      case SubtitleScaleMode.smart:
        return t.scaleModeSmart;
    }
  }

  void _showScaleModePicker(
      BuildContext context, SettingsProvider s, SubtitleSettings sub) {
    final t = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(t.scaleModeOption,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            title: Text(t.scaleModeFixed),
            leading: const Icon(Symbols.lock_rounded),
            trailing: sub.scaleMode == SubtitleScaleMode.fixed
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.updateSubtitleSettings(
                  sub.copyWith(scaleMode: SubtitleScaleMode.fixed));
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.scaleModeResolution),
            leading: const Icon(Symbols.hd_rounded),
            trailing: sub.scaleMode == SubtitleScaleMode.byResolution
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.updateSubtitleSettings(
                  sub.copyWith(scaleMode: SubtitleScaleMode.byResolution));
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.scaleModeWindow),
            leading: const Icon(Symbols.smartphone_rounded),
            trailing: sub.scaleMode == SubtitleScaleMode.byWindow
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.updateSubtitleSettings(
                  sub.copyWith(scaleMode: SubtitleScaleMode.byWindow));
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.scaleModeSmart),
            leading: const Icon(Symbols.auto_awesome_rounded),
            trailing: sub.scaleMode == SubtitleScaleMode.smart
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.updateSubtitleSettings(
                  sub.copyWith(scaleMode: SubtitleScaleMode.smart));
              Navigator.pop(ctx);
            },
          ),
        ]),
      ),
    );
  }

  Widget _renderingSection(
      BuildContext context, SettingsProvider s, SubtitleSettings sub) {
    final t = AppLocalizations.of(context)!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _switchTile(context, Symbols.animation_rounded, t.improveAnimationOption,
          '', sub.improveAnimation,
          (v) => s.updateSubtitleSettings(sub.copyWith(improveAnimation: v))),
      const SizedBox(height: 8),
      _switchTile(context, Symbols.text_fields_rounded, t.complexTextOption, '',
          sub.complexTextRendering,
          (v) =>
              s.updateSubtitleSettings(sub.copyWith(complexTextRendering: v))),
      const SizedBox(height: 8),
      _switchTile(context, Symbols.closed_caption_rounded,
          t.improveSsaAssOption, '', sub.improveSsaAss,
          (v) => s.updateSubtitleSettings(sub.copyWith(improveSsaAss: v))),
      const SizedBox(height: 8),
      _switchTile(context, Symbols.font_download_off_rounded,
          t.ignoreAssFontsOption, '', sub.ignoreAssFonts,
          (v) => s.updateSubtitleSettings(sub.copyWith(ignoreAssFonts: v))),
      const SizedBox(height: 8),
      _switchTile(context, Symbols.movie_edit_rounded, t.ignoreAssEffectsOption,
          '', sub.ignoreAssEffects,
          (v) => s.updateSubtitleSettings(sub.copyWith(ignoreAssEffects: v))),
      const SizedBox(height: 8),
      _switchTile(context, Symbols.language_rounded, t.unicodeSupportOption, '',
          sub.fullUnicodeRtlSupport,
          (v) =>
              s.updateSubtitleSettings(sub.copyWith(fullUnicodeRtlSupport: v))),
      const SizedBox(height: 8),
      _switchTile(context, Symbols.blur_on_rounded, t.antiAliasingOption, '',
          sub.improveAntiAliasing,
          (v) => s.updateSubtitleSettings(sub.copyWith(improveAntiAliasing: v))),
      const SizedBox(height: 8),
      _switchTile(context, Symbols.hdr_on_rounded, t.hdrSupportOption, '',
          sub.hdrSupport,
          (v) => s.updateSubtitleSettings(sub.copyWith(hdrSupport: v))),
    ]);
  }

  // ==================== THEME ====================

  ThemeData _expressiveTheme(ThemeData base) {
    final cs = base.colorScheme;
    return base.copyWith(
      switchTheme: SwitchThemeData(
        thumbIcon: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? const Icon(Icons.check_rounded)
              : null,
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        minVerticalPadding: 10,
        horizontalTitleGap: 16,
        iconColor: cs.onSurfaceVariant,
        titleTextStyle: TextStyle(
          color: cs.onSurface,
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
        subtitleTextStyle: TextStyle(
          color: cs.onSurfaceVariant,
          fontSize: 12.5,
          height: 1.3,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: cs.outlineVariant.withValues(alpha: 0.35),
        space: 1,
        thickness: 1,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        backgroundColor: cs.surfaceContainerLow,
        dragHandleColor: cs.onSurfaceVariant.withValues(alpha: 0.4),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cs.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      ),
    );
  }

  // ==================== HELPERS ====================

  Widget _leading(BuildContext ctx, IconData icon, {bool active = false}) {
    final cs = Theme.of(ctx).colorScheme;
    final c = _groupColors(cs, _group < 0 ? 0 : _group);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutBack,
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: active ? c.bg : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(active ? 20 : 14),
      ),
      child: Icon(icon, size: 21, color: active ? c.fg : cs.onSurfaceVariant),
    );
  }

  Widget _sectionFoldHeader(BuildContext context, String title, IconData icon,
      bool isOpen, VoidCallback onTap) {
    final cs = Theme.of(context).colorScheme;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return _FoldHeader(
      title: title,
      icon: icon,
      child: ListTile(
        leading: _leading(context, icon),
        title: Text(
          title,
          style: TextStyle(
            color: cs.onSurface,
            fontSize: 15.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        trailing: Icon(
          rtl
              ? Symbols.chevron_left_rounded
              : Symbols.chevron_right_rounded,
          color: cs.onSurfaceVariant,
          size: 22,
        ),
        onTap: onTap,
      ),
    );
  }

  Widget _foldGroupRow(
    BuildContext context, {
    required String title,
    required IconData icon,
    required int id,
    required bool first,
    required bool last,
    required Widget Function() builder,
  }) {
    final cs = Theme.of(context).colorScheme;
    final isOpen = _openSection == id;
    if (isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _openSection == -1) return;
        setState(() => _openSection = -1);
        _showSectionSheet(title, icon, builder);
      });
    }
    return _connectedRow(
      cs,
      _sectionFoldHeader(
        context,
        title,
        icon,
        isOpen,
        () => setState(() => _openSection = _openSection == id ? -1 : id),
      ),
      first,
      last,
    );
  }

  /// Single row inside a connected group: 28 corners on ends, 8 between rows.
  Widget _connectedRow(ColorScheme cs, Widget child, bool first, bool last) {
    if (_inAccordion) {
      return child;
    }
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 3),
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(first ? 28 : 8),
          bottom: Radius.circular(last ? 28 : 8),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }

  /// Bottom sheet for a settings section; rebuilt on settings change to stay live.
  void _showSectionSheet(
      String title, IconData icon, Widget Function() builder) {
    final settings = context.read<SettingsProvider>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) => SafeArea(
        child: ListenableBuilder(
          listenable: settings,
          builder: (ctx, _) {
            final cs = Theme.of(ctx).colorScheme;
            final body = builder();
            final rows = (body is Column
                    ? body.children.where((w) => w is! Divider).toList()
                    : <Widget>[body])
                .toList();
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SheetHeader(title: title, icon: icon),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                    children: [
                      for (var i = 0; i < rows.length; i++)
                        _connectedRow(
                          cs,
                          rows[i],
                          i == 0,
                          i == rows.length - 1,
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _card(BuildContext context, List<Widget> children) {
    final cs = Theme.of(context).colorScheme;
    final items = children.where((w) => w is! Divider).toList();

    if (_inAccordion) {
      return Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 64,
                endIndent: 16,
                color: cs.outlineVariant.withValues(alpha: 0.35),
              ),
            _connectedRow(cs, items[i], i == 0, i == items.length - 1),
          ],
        ],
      );
    }

    final foldIdx = items.indexWhere((w) => w is _FoldBody);
    if (foldIdx == 1 && items.length == 2 && items[0] is _FoldHeader) {
      final header = items[0] as _FoldHeader;
      final fold = items[1] as _FoldBody;
      if (fold.open) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _openSection == -1) return;
          setState(() => _openSection = -1);
          _showSectionSheet(header.title, header.icon, fold.builder);
        });
      }
      return _connectedRow(cs, header, true, true);
    }

    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          _connectedRow(cs, items[i], i == 0, i == items.length - 1),
      ],
    );
  }

  Widget _divider() => const Divider(height: 1, indent: 72, endIndent: 16);

  Widget _switchTile(BuildContext ctx, IconData icon, String title,
      String subtitle, bool value, ValueChanged<bool> onChanged) {
    return ListTile(
      leading: _leading(ctx, icon, active: value),
      title: Text(title),
      subtitle: subtitle.isNotEmpty ? Text(subtitle) : null,
      trailing: Switch(value: value, onChanged: onChanged),
      onTap: () => onChanged(!value),
    );
  }

  Widget _choiceTile(BuildContext ctx, IconData icon, String title,
      String subtitle, VoidCallback onTap) {
    final cs = Theme.of(ctx).colorScheme;
    return ListTile(
      leading: _leading(ctx, icon),
      title: Text(title),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (subtitle.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 130),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                decoration: BoxDecoration(
                  color: cs.secondaryContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: cs.onSecondaryContainer,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          const SizedBox(width: 4),
          Icon(
            Directionality.of(ctx) == TextDirection.rtl
                ? Symbols.chevron_left_rounded
                : Symbols.chevron_right_rounded,
            color: cs.onSurfaceVariant,
            size: 22,
          ),
        ],
      ),
      onTap: onTap,
    );
  }

  Widget _colorRow(BuildContext ctx, String label, Color color,
      ValueChanged<Color> onChanged) {
    void pick() {
      final t = AppLocalizations.of(ctx)!;
      Color selected = color;
      showDialog(
        context: ctx,
        builder: (dialogCtx) => AlertDialog(
          title: Text(label),
          content: SingleChildScrollView(
            child: ColorPicker(
              color: selected,
              onColorChanged: (c) => selected = c,
              pickersEnabled: const <ColorPickerType, bool>{
                ColorPickerType.both: false,
                ColorPickerType.primary: true,
                ColorPickerType.accent: false,
                ColorPickerType.wheel: true,
              },
              enableShadesSelection: true,
              showColorName: false,
              showColorCode: false,
              heading: null,
              subheading: null,
              wheelSubheading: null,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: Text(t.cancelButton),
            ),
            ElevatedButton(
              onPressed: () {
                onChanged(selected);
                Navigator.pop(dialogCtx);
              },
              child: Text(t.okButton),
            ),
          ],
        ),
      );
    }

    return ListTile(
      leading: _leading(ctx, Symbols.palette_rounded),
      title: Text(label),
      trailing: GestureDetector(
        onTap: pick,
        child: ColorIndicator(
            color: color, width: 32, height: 32, borderRadius: 12),
      ),
      onTap: pick,
    );
  }

  Widget _chipsRow(BuildContext ctx, String label, List<String> options,
      int selected, ValueChanged<int> onSelected) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (var i = 0; i < options.length; i++)
            ChoiceChip(
              label: Text(options[i]),
              selected: i == selected,
              shape: const StadiumBorder(),
              onSelected: (_) => onSelected(i),
            ),
        ]),
      ]),
    );
  }

  Widget _sliderRow(BuildContext ctx, String label, double value, double min,
      double max, String display, ValueChanged<double> onChanged) {
    final cs = Theme.of(ctx).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Expanded(
            child: Text(label,
                style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.w500)),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: cs.secondaryContainer.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(display,
                style: TextStyle(
                    color: cs.onSecondaryContainer,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5)),
          ),
        ]),
        ExpressiveSlider(
            value: value, min: min, max: max, onChanged: onChanged),
      ]),
    );
  }

  String loopModeName(String mode, AppLocalizations t) {
    switch (mode) {
      case 'video':
        return t.repeatVideo;
      case 'playlist':
        return t.repeatPlaylist;
      default:
        return t.repeatNone;
    }
  }

  String _videoModeName(String mode, AppLocalizations t) {
    switch (mode) {
      case 'cover':
        return t.videoModeCover;
      case 'fill':
        return t.videoModeFill;
      case 'stretch':
        return t.videoModeStretch;
      default:
        return t.videoModeContain;
    }
  }

  void _showLoopModePicker(BuildContext context, SettingsProvider s) {
    final t = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(t.repeatModeOption,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            title: Text(t.repeatNone),
            leading: const Icon(Symbols.block_rounded),
            trailing: s.loopMode == 'none'
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.setLoopMode('none');
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.repeatVideo),
            leading: const Icon(Symbols.repeat_one_rounded),
            trailing: s.loopMode == 'video'
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.setLoopMode('video');
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.repeatPlaylist),
            leading: const Icon(Symbols.repeat_rounded),
            trailing: s.loopMode == 'playlist'
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.setLoopMode('playlist');
              Navigator.pop(ctx);
            },
          ),
        ]),
      ),
    );
  }

  void _showVideoModePicker(BuildContext context, SettingsProvider s) {
    final t = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(t.defaultVideoModeOption,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            title: Text(t.videoModeContain),
            leading: const Icon(Symbols.fit_screen_rounded),
            trailing: s.defaultVideoMode == 'contain'
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.setDefaultVideoMode('contain');
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.videoModeCover),
            leading: const Icon(Symbols.fullscreen_rounded),
            trailing: s.defaultVideoMode == 'cover'
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.setDefaultVideoMode('cover');
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.videoModeFill),
            leading: const Icon(Symbols.aspect_ratio_rounded),
            trailing: s.defaultVideoMode == 'fill'
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.setDefaultVideoMode('fill');
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.videoModeStretch),
            leading: const Icon(Symbols.zoom_out_map_rounded),
            trailing: s.defaultVideoMode == 'stretch'
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.setDefaultVideoMode('stretch');
              Navigator.pop(ctx);
            },
          ),
        ]),
      ),
    );
  }

  void _showSleepTimerPicker(BuildContext context, SettingsProvider s) {
    final t = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(t.sleepTimerOption,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            title: Text(t.sleepTimerDisabled),
            leading: const Icon(Symbols.block_rounded),
            trailing: s.sleepTimerMinutes == 0
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.setSleepTimerMinutes(0);
              Navigator.pop(ctx);
            },
          ),
          for (final mins in [15, 30, 60, 90, 120])
            ListTile(
              title: Text(t.sleepTimerMinutes(mins)),
              leading: const Icon(Symbols.bedtime_rounded),
              trailing: s.sleepTimerMinutes == mins
                  ? Icon(Symbols.check_rounded,
                      color: Theme.of(context).colorScheme.primary)
                  : null,
              onTap: () {
                s.setSleepTimerMinutes(mins);
                Navigator.pop(ctx);
              },
            ),
        ]),
      ),
    );
  }

  String audioModeName(String mode, AppLocalizations t) {
    switch (mode) {
      case 'mono':
        return t.audioModeMono;
      case 'surround':
        return t.audioModeSurround;
      default:
        return t.audioModeStereo;
    }
  }

  void _showAudioModePicker(BuildContext context, SettingsProvider s) {
    final t = AppLocalizations.of(context)!;
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(t.audioOutputModeOption,
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          ListTile(
            title: Text(t.audioModeStereo),
            leading: const Icon(Symbols.speaker_rounded),
            trailing: s.audioOutputMode == 'stereo'
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.setAudioOutputMode('stereo');
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.audioModeMono),
            leading: const Icon(Symbols.speaker_rounded),
            trailing: s.audioOutputMode == 'mono'
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.setAudioOutputMode('mono');
              Navigator.pop(ctx);
            },
          ),
          ListTile(
            title: Text(t.audioModeSurround),
            leading: const Icon(Symbols.surround_sound_rounded),
            trailing: s.audioOutputMode == 'surround'
                ? Icon(Symbols.check_rounded,
                    color: Theme.of(context).colorScheme.primary)
                : null,
            onTap: () {
              s.setAudioOutputMode('surround');
              Navigator.pop(ctx);
            },
          ),
        ]),
      ),
    );
  }

  void _showEqualizerDialog(BuildContext context, SettingsProvider s) {
    final t = AppLocalizations.of(context)!;
    final List<int> bandFrequencies = [
      60, 170, 310, 600, 1000, 3000, 6000, 12000, 14000, 16000
    ];
    final bands = List<double>.from(s.equalizerBands);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: StatefulBuilder(
          builder: (ctx, setDialogState) {
            return SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
                      child: Text(
                        t.equalizerDialogTitle,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    for (int i = 0; i < bands.length; i++)
                      _sliderRow(
                        ctx,
                        '${bandFrequencies[i]} Hz',
                        bands[i],
                        -20,
                        20,
                        '${bands[i].toStringAsFixed(1)} dB',
                        (v) {
                          bands[i] = v;
                          setDialogState(() {});
                        },
                      ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(t.cancelButton),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            s.setEqualizerBands(bands);
                            s.setEqualizerPreset('custom');
                            Navigator.pop(ctx);
                          },
                          child: Text(t.applyButton),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Holder for expandable section content: `_card` reads it and displays it in a sheet.
/// [builder] is called on each rebuild of the sheet so values stay live.
class _FoldBody extends StatelessWidget {
  final bool open;
  final Widget Function() builder;
  const _FoldBody({required this.open, required this.builder});

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Section header: carries title and icon so `_card` can use them in the sheet header.
class _FoldHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  const _FoldHeader(
      {required this.title, required this.icon, required this.child});

  @override
  Widget build(BuildContext context) => child;
}

/// Expandable accordion section with animated size and rotating chevron.
class _AccordionSection extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isOpen;
  final VoidCallback onTap;
  final Widget Function() builder;

  const _AccordionSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isOpen,
    required this.onTap,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(26),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: cs.primaryContainer,
                      borderRadius: BorderRadius.circular(isOpen ? 22 : 15),
                    ),
                    child: Icon(icon, size: 22, color: cs.onPrimaryContainer),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: cs.onSurface,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: isOpen ? 0.5 : 0,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutBack,
                    child: Icon(
                      Symbols.expand_more_rounded,
                      color: cs.onSurfaceVariant,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),
          ),
          ClipRect(
            child: AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: isOpen
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: builder(),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ),
        ],
      ),
    );
  }
}