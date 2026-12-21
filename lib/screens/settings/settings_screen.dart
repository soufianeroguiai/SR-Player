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
import '../../models/subtitle_settings.dart';
import '../../services/nav_drag_relay.dart';
import '../../services/thumbnail_service.dart';
import '../../services/trash_service.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/stream_strings.dart';
import 'settings_widgets.dart';
import 'settings_dialogs.dart';
import 'hidden_files_screen.dart';
import 'trash_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _openSection = -1;
  int? _cacheSizeBytes;
  bool _leaving = false;
  int? _dragTargetTab;
  int? _navPointer;

  @override
  void initState() {
    super.initState();
    _loadCacheSize();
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

  ThemeMode _nextThemeMode(ThemeMode current) {
    switch (current) {
      case ThemeMode.system:
        return ThemeMode.dark;
      case ThemeMode.dark:
        return ThemeMode.light;
      case ThemeMode.light:
        return ThemeMode.system;
    }
  }

  IconData _themeModeIcon(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.system:
        return Symbols.brightness_auto_rounded;
      case ThemeMode.dark:
        return Symbols.dark_mode_rounded;
      case ThemeMode.light:
        return Symbols.light_mode_rounded;
    }
  }

  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  int _group = -1;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  static final List<({int group, int id, String Function(AppLocalizations) title})> _searchIndex = [
    (group: 1, id: 100, title: (t) => t.playbackSection),
    (group: 1, id: 101, title: (t) => t.speedSection),
    (group: 1, id: 102, title: (t) => t.videoDisplaySection),
    (group: 1, id: 103, title: (t) => t.gesturesSection),
    (group: 1, id: 104, title: (t) => t.seekSection),
    (group: 1, id: 105, title: (t) => t.uiSection),
    (group: 1, id: 106, title: (t) => t.playlistSection),
    (group: 1, id: 107, title: (t) => t.energySection),
    (group: 1, id: 108, title: (t) => t.controlSection),
    (group: 1, id: 109, title: (t) => t.advancedSection),
    (group: 2, id: 4, title: (t) => t.audioGeneralSection),
    (group: 2, id: 5, title: (t) => t.audioOutputSection),
    (group: 2, id: 6, title: (t) => t.audioTracksSection),
    (group: 2, id: 7, title: (t) => t.equalizerSection),
    (group: 2, id: 8, title: (t) => t.audioSyncSection),
    (group: 2, id: 9, title: (t) => t.audioProcessingSection),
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
      default:
        return t.backupSection;
    }
  }

  String? _groupSubtitle(int g, SettingsProvider s, AppLocalizations t) {
    switch (g) {
      case 0:
        return '${themeName(s.themeMode, t)} · ${languageDisplayName(s.appLanguageCode, t)}';
      case 1:
        return '${s.defaultSpeed}x · ${loopModeName(s.loopMode, t)}';
      case 2:
        return '${s.defaultAudioBoost}%';
      case 3:
        return s.subtitleSettings.autoLanguage.toUpperCase();
      case 5:
        return _cacheSizeBytes == null ? null : _formatBytes(_cacheSizeBytes!);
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

  Widget _quickTile(ColorScheme cs, IconData icon, String label, bool on,
      VoidCallback onTap) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(on ? 30 : 20)),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutBack,
            height: 96,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: on ? cs.primary : cs.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(on ? 30 : 20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon,
                    size: 24,
                    fill: on ? 1 : 0,
                    color: on ? cs.onPrimary : cs.onSurfaceVariant),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    color: on ? cs.onPrimary : cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _groupRow(ColorScheme cs, int i, int count, String title,
      String? subtitle, VoidCallback onTap, {IconData? iconOverride}) {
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

  Widget _buildMainPage(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    final q = _query.trim().toLowerCase();
    final mode = s.themeMode;
    final isHighlight = mode != ThemeMode.light;

    final searchField = Material(
      color: cs.surfaceContainerHigh,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: 52,
        child: TextField(
          controller: _searchCtrl,
          onChanged: (v) => setState(() => _query = v),
          style: TextStyle(color: cs.onSurface, fontSize: 14),
          decoration: InputDecoration(
            hintText: t.searchSettingsHint,
            hintStyle: TextStyle(color: cs.onSurfaceVariant, fontSize: 14),
            prefixIcon: Icon(Symbols.search_rounded, color: cs.onSurfaceVariant),
            suffixIcon: q.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Symbols.close_rounded),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                  ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            contentPadding: const EdgeInsets.symmetric(vertical: 15),
          ),
        ),
      ),
    );

    final List<Widget> content;
    if (q.isNotEmpty) {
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
        content = [
          Padding(
            padding: const EdgeInsets.only(top: 48),
            child: Center(
              child: Text(t.noSettingsFound,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 14)),
            ),
          ),
        ];
      } else {
        content = [
          for (var i = 0; i < results.length; i++)
            _groupRow(
              cs,
              results[i].group,
              results.length,
              results[i].title,
              results[i].id == -1 ? null : _groupTitle(results[i].group, t),
              () => setState(() {
                _group = results[i].group;
                _openSection = results[i].id;
                _query = '';
                _searchCtrl.clear();
              }),
            ),
        ];
      }
    } else {
      content = [
        Row(
          children: [
            _quickTile(
              cs,
              _themeModeIcon(mode),
              themeName(mode, t),
              isHighlight,
              () => s.setThemeMode(_nextThemeMode(mode)),
            ),
            const SizedBox(width: 8),
            _quickTile(cs, Symbols.play_arrow_rounded, t.autoPlayOption,
                s.autoPlay, () => s.setAutoPlay(!s.autoPlay)),
            const SizedBox(width: 8),
            _quickTile(
                cs,
                Symbols.picture_in_picture_rounded,
                t.autoPipOption,
                s.autoPipOnBackground,
                () => s.setAutoPipOnBackground(!s.autoPipOnBackground)),
          ],
        ),
        const SizedBox(height: 14),
        for (var g = 0; g < _groupIcons.length; g++)
          _groupRow(cs, g, _groupIcons.length, _groupTitle(g, t),
              _groupSubtitle(g, s, t), () => setState(() => _group = g)),
        const SizedBox(height: 24),
        FilledButton.tonalIcon(
          onPressed: () => _confirmReset(context, s),
          icon: const Icon(Symbols.restart_alt_rounded),
          label: Text(t.resetAllButton),
          style: FilledButton.styleFrom(
            backgroundColor: cs.errorContainer,
            foregroundColor: cs.onErrorContainer,
            minimumSize: const Size.fromHeight(54),
            shape: const StadiumBorder(),
            textStyle:
                const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 32),
      ];
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [searchField, const SizedBox(height: 12), ...content],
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
              double widthOf(int i) => i == selected ? selectedWidth : otherWidth;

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
                  // عبور الإصبع إلى تبويب آخر: نغادر فوراً (دون انتظار الرفع)
                  // ونسلّم السحب لشريط الرئيسية ليكمل التبديل الحي.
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
    final inGroup = _group >= 0;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    void back() {
      if (inGroup) {
        setState(() {
          _group = -1;
          _openSection = -1;
        });
      } else {
        Navigator.pop(context);
      }
    }

    final groupColors = _groupColors(cs, inGroup ? _group : 0);
    final headerSubtitle = inGroup ? _groupSubtitle(_group, s, t) : null;

    return PopScope(
      canPop: !inGroup,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && inGroup) back();
      },
      child: Scaffold(
        extendBody: true,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: Row(
                  children: [
                    _roundBtn(cs, Symbols.arrow_back_rounded, back),
                    const SizedBox(width: 14),
                    if (inGroup) ...[
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: groupColors.bg,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Icon(_groupIcons[_group],
                            size: 26, color: groupColors.fg),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            inGroup ? _groupTitle(_group, t) : t.settingsTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: cs.onSurface,
                              fontSize: inGroup ? 24 : 32,
                              fontWeight: FontWeight.w600,
                              height: 1.15,
                            ),
                          ),
                          if (headerSubtitle != null &&
                              headerSubtitle.isNotEmpty)
                            Text(
                              headerSubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: cs.onSurfaceVariant, fontSize: 13),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                              begin: Offset(rtl ? -0.05 : 0.05, 0),
                              end: Offset.zero)
                          .animate(anim),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_group),
                    child: inGroup
                        ? ListView(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                            children: _groupChildren(_group, context, s, cs, t),
                          )
                        : _buildMainPage(context, s, cs, t),
                  ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar:
            _buildFloatingNavBar(context, t, onSettingsTap: inGroup ? back : null),
      ),
    );
  }

  List<Widget> _groupBody0(BuildContext context, SettingsProvider s, ColorScheme cs, AppLocalizations t) {
    return [
        _card(context, [
          _choiceTile(context, Symbols.dark_mode_rounded, t.appearanceOption,
              themeName(s.themeMode, t), () => showThemePicker(context, s)),
          _divider(),
          _choiceTile(context, Symbols.language_rounded, t.languageOption,
              languageDisplayName(s.appLanguageCode, t),
              () => showLanguagePicker(context, s)),
          _divider(),
          ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12)),
              child: Icon(Symbols.palette_rounded,
                  color: cs.onSurfaceVariant, size: 22),
            ),
            title: Text(t.themeColorOption),
            subtitle: Text(t.themeColorSubtitle),
            trailing: GestureDetector(
              onTap: () => showThemeColorPicker(context, s),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: s.themeSeedColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: cs.outlineVariant),
                ),
              ),
            ),
            onTap: () => showThemeColorPicker(context, s),
          ),
        ]),
    ];
  }

  List<Widget> _groupBody1(BuildContext context, SettingsProvider s, ColorScheme cs, AppLocalizations t) {
    return [
        _card(context, [
          _sectionFoldHeader(
              context,
              t.playbackSection,
              Symbols.play_arrow_rounded,
              _openSection == 100,
              () => setState(() =>
                  _openSection = _openSection == 100 ? -1 : 100)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 100
                ? Column(children: [
                    _switchTile(context, Symbols.play_arrow_rounded,
                        t.autoPlayOption, '', s.autoPlay, s.setAutoPlay),
                    _divider(),
                    _switchTile(context, Symbols.resume_rounded,
                        t.resumePositionOption, '', s.rememberPosition,
                        s.setRememberPosition),
                    _divider(),
                    _switchTile(context, Symbols.speed_rounded,
                        t.rememberSpeedOption, '', s.rememberPlaybackSpeed,
                        s.setRememberPlaybackSpeed),
                    _divider(),
                    _choiceTile(context, Symbols.repeat_rounded,
                        t.repeatModeOption, loopModeName(s.loopMode, t),
                        () => _showLoopModePicker(context, s)),
                    _divider(),
                    _switchTile(context, Symbols.skip_next_rounded,
                        t.autoNextOption, '', s.autoNextVideo,
                        s.setAutoNextVideo),
                    _divider(),
                    _switchTile(context, Symbols.picture_in_picture_rounded,
                        t.autoPipOption, '', s.autoPipOnBackground,
                        s.setAutoPipOnBackground),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.speedSection,
              Symbols.speed_rounded,
              _openSection == 101,
              () => setState(() =>
                  _openSection = _openSection == 101 ? -1 : 101)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 101
                ? Column(children: [
                    _choiceTile(context, Symbols.speed_rounded,
                        t.defaultSpeedOption, '${s.defaultSpeed}x',
                        () => showSpeedPicker(context, s)),
                    _divider(),
                    _switchTile(context, Symbols.history_rounded,
                        t.rememberLastSpeedOption, '', s.rememberSpeed,
                        s.setRememberSpeed),
                    _divider(),
                    _switchTile(context, Symbols.fast_forward_rounded,
                        t.allow4xOption, '', s.allowSpeedUpTo4x,
                        s.setAllowSpeedUpTo4x),
                    _divider(),
                    _switchTile(context, Symbols.music_note_rounded,
                        t.pitchCorrectionOption, '', s.pitchCorrection,
                        s.setPitchCorrection),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.videoDisplaySection,
              Symbols.aspect_ratio_rounded,
              _openSection == 102,
              () => setState(() =>
                  _openSection = _openSection == 102 ? -1 : 102)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 102
                ? Column(children: [
                    _choiceTile(context, Symbols.aspect_ratio_rounded,
                        t.defaultVideoModeOption,
                        _videoModeName(s.defaultVideoMode, t),
                        () => _showVideoModePicker(context, s)),
                    _divider(),
                    _switchTile(context, Symbols.history_rounded,
                        t.rememberVideoModeOption, '', s.rememberVideoMode,
                        s.setRememberVideoMode),
                    _divider(),
                    _switchTile(context, Symbols.screen_rotation_rounded,
                        t.autoRotateOption, '', s.autoRotate, s.setAutoRotate),
                    _divider(),
                    _switchTile(context, Symbols.fullscreen_rounded,
                        t.autoFullscreenOption, '', s.autoFullscreen,
                        s.setAutoFullscreen),
                    _divider(),
                    _switchTile(
                        context,
                        Symbols.screen_lock_landscape_rounded,
                        t.keepScreenOnOption,
                        '',
                        s.keepScreenOn,
                        s.setKeepScreenOn),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.gesturesSection,
              Symbols.touch_app_rounded,
              _openSection == 103,
              () => setState(() =>
                  _openSection = _openSection == 103 ? -1 : 103)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 103
                ? Column(children: [
                    _switchTile(context, Symbols.volume_up_rounded,
                        t.gestureVolumeOption, '', s.gestureVolume,
                        s.setGestureVolume),
                    _divider(),
                    _switchTile(context, Symbols.brightness_6_rounded,
                        t.gestureBrightnessOption, '', s.gestureBrightness,
                        s.setGestureBrightness),
                    _divider(),
                    _switchTile(context, Symbols.fast_forward_rounded,
                        t.gestureSeekOption, '', s.gestureSeek,
                        s.setGestureSeek),
                    _divider(),
                    _switchTile(context, Symbols.touch_app_rounded,
                        t.tapToPauseOption, '', s.tapToPause,
                        s.setTapToPause),
                    _divider(),
                    _switchTile(context, Symbols.double_arrow_rounded,
                        t.doubleTapOption, '', s.doubleTapSeek,
                        s.setDoubleTapSeek),
                    _divider(),
                    _switchTile(context, Symbols.speed_rounded,
                        t.longPressSpeedOption, '', s.longPressSpeed,
                        s.setLongPressSpeed),
                    _divider(),
                    _switchTile(context, Symbols.vibration_rounded,
                        t.vibrateOnEndOption, '', s.vibrateOnEnd,
                        s.setVibrateOnEnd),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.seekSection,
              Symbols.fast_rewind_rounded,
              _openSection == 104,
              () => setState(() =>
                  _openSection = _openSection == 104 ? -1 : 104)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 104
                ? Column(children: [
                    _choiceTile(context, Symbols.timeline_rounded,
                        t.seekDurationOption,
                        '${s.doubleTapSeekSeconds} s',
                        () => showSeekSecondsPicker(context, s)),
                    _divider(),
                    _switchTile(context, Symbols.image_rounded,
                        t.seekPreviewOption, '', s.showSeekPreview,
                        s.setShowSeekPreview),
                    _divider(),
                    _switchTile(context, Symbols.timer_rounded,
                        t.seekTimeOption, '', s.showSeekTime,
                        s.setShowSeekTime),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.uiSection,
              Symbols.layers_rounded,
              _openSection == 105,
              () => setState(() =>
                  _openSection = _openSection == 105 ? -1 : 105)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 105
                ? Column(children: [
                    _switchTile(context, Symbols.visibility_off_rounded,
                        t.autoHideControlsOption, '', s.autoHideControls,
                        s.setAutoHideControls),
                    if (s.autoHideControls) ...[
                      _divider(),
                      _choiceTile(context, Symbols.timer_rounded,
                          t.hideDelayOption, '${s.controlsHideSeconds} s',
                          () => showHideDelayPicker(context, s)),
                    ],
                    _divider(),
                    _switchTile(context, Symbols.timer_off_rounded,
                        t.showRemainingTimeOption, '', s.showRemainingTime,
                        s.setShowRemainingTime),
                    _divider(),
                    _switchTile(context, Symbols.timer_rounded,
                        t.showElapsedTimeOption, '', s.showElapsedTime,
                        s.setShowElapsedTime),
                    _divider(),
                    _switchTile(context, Symbols.title_rounded,
                        t.showVideoTitleOption, '', s.showVideoTitle,
                        s.setShowVideoTitle),
                    _divider(),
                    _switchTile(context, Symbols.battery_full_rounded,
                        t.showBatteryOption, '', s.showBattery,
                        s.setShowBattery),
                    _divider(),
                    _switchTile(context, Symbols.schedule_rounded,
                        t.showClockOption, '', s.showClock, s.setShowClock),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.playlistSection,
              Symbols.queue_music_rounded,
              _openSection == 106,
              () => setState(() =>
                  _openSection = _openSection == 106 ? -1 : 106)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 106
                ? Column(children: [
                    _switchTile(context, Symbols.auto_mode_rounded,
                        t.continuousPlaybackOption, '', s.continuousPlayback,
                        s.setContinuousPlayback),
                    _divider(),
                    _switchTile(context, Symbols.delete_rounded,
                        t.removeAfterPlaybackOption, '',
                        s.removeVideoAfterPlayback,
                        s.setRemoveVideoAfterPlayback),
                    _divider(),
                    _switchTile(context, Symbols.history_rounded,
                        t.rememberPlaylistOption, '', s.rememberLastPlaylist,
                        s.setRememberLastPlaylist),
                    _divider(),
                    _switchTile(context, Symbols.save_rounded,
                        t.savePlaylistOrderOption, '', s.savePlaylistOrder,
                        s.setSavePlaylistOrder),
                    _divider(),
                    _switchTile(context, Symbols.shuffle_rounded,
                        t.shufflePlaylistOption, '', s.shufflePlaylist,
                        s.setShufflePlaylist),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.energySection,
              Symbols.battery_saver_rounded,
              _openSection == 107,
              () => setState(() =>
                  _openSection = _openSection == 107 ? -1 : 107)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 107
                ? Column(children: [
                    _switchTile(
                        context,
                        Symbols.screen_lock_landscape_rounded,
                        t.preventLockOption,
                        '',
                        s.preventScreenLock,
                        s.setPreventScreenLock),
                    _divider(),
                    _switchTile(context, Symbols.brightness_4_rounded,
                        t.reduceBrightnessOption, '',
                        s.reduceBrightnessOnPause,
                        s.setReduceBrightnessOnPause),
                    _divider(),
                    _switchTile(context, Symbols.stop_rounded,
                        t.stopAfterVideoOption, '', s.stopAfterVideo,
                        s.setStopAfterVideo),
                    _divider(),
                    _choiceTile(
                        context,
                        Symbols.bedtime_rounded,
                        t.sleepTimerOption,
                        s.sleepTimerMinutes == 0
                            ? t.sleepTimerDisabled
                            : t.sleepTimerMinutes(s.sleepTimerMinutes),
                        () => _showSleepTimerPicker(context, s)),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.controlSection,
              Symbols.gamepad_rounded,
              _openSection == 108,
              () => setState(() =>
                  _openSection = _openSection == 108 ? -1 : 108)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 108
                ? Column(children: [
                    _switchTile(context, Symbols.volume_up_rounded,
                        t.volumeKeysSeekOption, '', s.volumeKeysSeek,
                        s.setVolumeKeysSeek),
                    _divider(),
                    _switchTile(context, Symbols.keyboard_rounded,
                        t.keyboardSupportOption, '', s.keyboardSupport,
                        s.setKeyboardSupport),
                    _divider(),
                    _switchTile(context, Symbols.gamepad_rounded,
                        t.gamepadSupportOption, '', s.gamepadSupport,
                        s.setGamepadSupport),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.advancedSection,
              Symbols.settings_rounded,
              _openSection == 109,
              () => setState(() =>
                  _openSection = _openSection == 109 ? -1 : 109)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 109
                ? Column(children: [
                    _choiceTile(context, Symbols.memory_rounded,
                        t.decoderModeOption, hwDecoderName(s.hwDecoderMode, t),
                        () => _showDecoderPicker(context, s)),
                    _divider(),
                    _switchTile(context, Symbols.auto_fix_high_rounded,
                        t.fallbackSoftwareOption, '', s.fallbackToSoftware,
                        s.setFallbackToSoftware),
                    _divider(),
                    _switchTile(context, Symbols.speed_rounded,
                        t.lowLatencyOption, '', s.lowLatencyPlayback,
                        s.setLowLatencyPlayback),
                    _divider(),
                    _switchTile(context, Symbols.video_stable_rounded,
                        t.frameDroppingOption, '', s.frameDropping,
                        s.setFrameDropping),
                    _divider(),
                    _switchTile(context, Symbols.video_settings_rounded,
                        t.vsyncOption, '', s.vsync, s.setVsync),
                    _divider(),
                    _switchTile(context, Symbols.bug_report_rounded,
                        t.loggingOption, '', s.loggingEnabled,
                        s.setLoggingEnabled),
                    _divider(),
                    _switchTile(context, Symbols.info_rounded,
                        t.showVideoInfoOption, '', s.showVideoInfo,
                        s.setShowVideoInfo),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
    ];
  }

  List<Widget> _groupBody2(BuildContext context, SettingsProvider s, ColorScheme cs, AppLocalizations t) {
    return [
        _card(context, [
          _sectionFoldHeader(
              context,
              t.audioGeneralSection,
              Symbols.volume_up_rounded,
              _openSection == 4,
              () =>
                  setState(() => _openSection = _openSection == 4 ? -1 : 4)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 4
                ? Column(children: [
                    _choiceTile(context, Symbols.volume_up_rounded,
                        t.audioBoostOption, '${s.defaultAudioBoost.round()}%',
                        () => showBoostDialog(context, s)),
                    _divider(),
                    _sliderRow(
                        context,
                        t.audioBalanceOption,
                        s.audioBalance,
                        -1.0,
                        1.0,
                        s.audioBalance.toStringAsFixed(1),
                        (v) => s.setAudioBalance(v)),
                    _divider(),
                    _switchTile(context, Symbols.volume_up_rounded,
                        t.rememberVolumeOption, '',
                        s.rememberVolumePerVideo, s.setRememberVolumePerVideo),
                    _divider(),
                    _switchTile(context, Symbols.restart_alt_rounded,
                        t.resetVolumeOption, '', s.resetVolumePerVideo,
                        s.setResetVolumePerVideo),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.audioOutputSection,
              Symbols.speaker_rounded,
              _openSection == 5,
              () =>
                  setState(() => _openSection = _openSection == 5 ? -1 : 5)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 5
                ? Column(children: [
                    _choiceTile(context, Symbols.speaker_rounded,
                        t.audioOutputModeOption,
                        audioModeName(s.audioOutputMode, t),
                        () => _showAudioModePicker(context, s)),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.audioTracksSection,
              Symbols.playlist_play_rounded,
              _openSection == 6,
              () =>
                  setState(() => _openSection = _openSection == 6 ? -1 : 6)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 6
                ? Column(children: [
                    _choiceTile(context, Symbols.language_rounded,
                        t.preferredAudioLanguageOption,
                        langName(s.preferredAudioLanguage),
                        () => showAudioLanguagePicker(context, s)),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.equalizerSection,
              Symbols.equalizer_rounded,
              _openSection == 7,
              () =>
                  setState(() => _openSection = _openSection == 7 ? -1 : 7)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 7
                ? Column(children: [
                    _switchTile(context, Symbols.equalizer_rounded,
                        t.equalizerEnabledOption, '', s.equalizerPreset != 'off',
                        (v) => s.setEqualizerPreset(v ? 'custom' : 'off')),
                    if (s.equalizerPreset != 'off') ...[
                      _divider(),
                      _choiceTile(context, Symbols.tune_rounded,
                          t.openEqualizerOption, t.equalizerBandsSubtitle,
                          () => _showEqualizerDialog(context, s)),
                    ],
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.audioSyncSection,
              Symbols.timeline_rounded,
              _openSection == 8,
              () =>
                  setState(() => _openSection = _openSection == 8 ? -1 : 8)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 8
                ? Column(children: [
                    _sliderRow(
                        context,
                        t.audioDelayOption,
                        s.audioDelayMs.toDouble(),
                        -5000,
                        5000,
                        '${s.audioDelayMs} ms',
                        (v) => s.setAudioDelayMs(v.toInt())),
                    _divider(),
                    Center(
                      child: TextButton.icon(
                        onPressed: () => s.setAudioDelayMs(0),
                        icon: Icon(Symbols.restart_alt_rounded,
                            color: cs.primary),
                        label: Text(t.resetButton,
                            style: TextStyle(color: cs.primary)),
                      ),
                    ),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.audioProcessingSection,
              Symbols.hearing_rounded,
              _openSection == 9,
              () =>
                  setState(() => _openSection = _openSection == 9 ? -1 : 9)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 9
                ? Column(children: [
                    _switchTile(context, Symbols.surround_sound_rounded,
                        t.surroundSoundOption, t.surroundSoundSubtitle,
                        s.surroundSound, s.setSurroundSound),
                    _divider(),
                    _switchTile(context, Symbols.equalizer_rounded,
                        t.bassBoostOption, t.bassBoostSubtitle, s.bassBoost,
                        s.setBassBoost),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
    ];
  }

  List<Widget> _groupBody3(BuildContext context, SettingsProvider s, ColorScheme cs, AppLocalizations t) {
    final sub = s.subtitleSettings;
    return [
        _card(context, [
          _sectionFoldHeader(
              context,
              t.subAppearanceSection,
              Symbols.palette_rounded,
              _openSection == 0,
              () =>
                  setState(() => _openSection = _openSection == 0 ? -1 : 0)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 0
                ? Column(children: [
                    _fontSection(context, s, sub),
                    const SizedBox(height: 12),
                    _colorSection(context, s, sub),
                    const SizedBox(height: 12),
                    _effectsSection(context, s, sub),
                    const SizedBox(height: 12),
                    _bgSection(context, s, sub),
                    const SizedBox(height: 12),
                    _switchTile(
                        context,
                        Symbols.format_italic_rounded,
                        t.italicOption,
                        t.italicSubtitle,
                        s.subtitleItalic,
                        s.setSubtitleItalic),
                    const Divider(height: 1),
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
                          icon: Icon(Symbols.restart_alt_rounded,
                              color: cs.primary),
                          label: Text(t.resetAppearanceButton,
                              style: TextStyle(color: cs.primary)),
                        ),
                      ),
                    ),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.subPositionSection,
              Symbols.open_with_rounded,
              _openSection == 1,
              () =>
                  setState(() => _openSection = _openSection == 1 ? -1 : 1)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 1
                ? Column(children: [
                    _positionSection(context, s, sub),
                    const SizedBox(height: 12),
                    _switchTile(
                        context,
                        Symbols.format_textdirection_r_to_l_rounded,
                        t.textDirectionOption,
                        sub.alignment == SubtitleAlignment.right
                            ? t.textDirectionRTL
                            : t.textDirectionLTR,
                        sub.alignment == SubtitleAlignment.right,
                        (v) => s.updateSubtitleSettings(sub.copyWith(
                            alignment: v
                                ? SubtitleAlignment.right
                                : SubtitleAlignment.left))),
                    const Divider(height: 1),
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
                          icon: Icon(Symbols.restart_alt_rounded,
                              color: cs.primary),
                          label: Text(t.resetPositionButton,
                              style: TextStyle(color: cs.primary)),
                        ),
                      ),
                    ),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.subBehaviorSection,
              Symbols.settings_rounded,
              _openSection == 2,
              () =>
                  setState(() => _openSection = _openSection == 2 ? -1 : 2)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 2
                ? Column(children: [
                    _switchTile(
                        context,
                        Symbols.subtitles_rounded,
                        t.autoShowSubtitlesOption,
                        t.autoShowSubtitlesSubtitle,
                        s.showSubtitlesByDefault,
                        s.setShowSubtitlesByDefault),
                    _divider(),
                    _switchTile(
                        context,
                        Symbols.subtitles_off_rounded,
                        StreamStrings.of(context).externalSubtitlesOption,
                        StreamStrings.of(context).externalSubtitlesHint,
                        s.externalSubtitlesEnabled,
                        s.setExternalSubtitlesEnabled),
                    _divider(),
                    _switchTile(
                        context,
                        Symbols.link_rounded,
                        StreamStrings.of(context).actAutoPairTitle,
                        StreamStrings.of(context).actAutoPairHint,
                        s.autoPairSubtitles,
                        s.setAutoPairSubtitles),
                    _divider(),
                    _choiceTile(
                        context,
                        Symbols.folder_open_rounded,
                        t.subtitleFolderOption,
                        s.subtitleFolder.isEmpty ? '---' : s.subtitleFolder,
                        () async {
                      final uri = await FilePicker.pickDirectory();
                      if (uri == null) return;
                      s.setSubtitleFolder(uri.toString());
                    }),
                    _divider(),
                    _choiceTile(
                        context,
                        Symbols.text_fields_rounded,
                        t.subtitleEncodingOption,
                        s.subtitleEncoding,
                        () => showEncodingPicker(context, s)),
                    _divider(),
                    _choiceTile(
                        context,
                        Symbols.language_rounded,
                        t.preferredSubtitleLanguageOption,
                        langName(s.preferredSubtitleLanguage),
                        () => showSubtitleLanguagePicker(context, s)),
                    _divider(),
                    _choiceTile(
                        context,
                        Symbols.timeline_rounded,
                        t.defaultSyncOption,
                        '${s.defaultSubtitleSync.toStringAsFixed(1)} s',
                        () => showSyncDialog(context, s)),
                    _divider(),
                    _choiceTile(
                        context,
                        Symbols.vpn_key_rounded,
                        t.openSubtitlesApiKeyOption,
                        s.openSubtitlesApiKey.isEmpty
                            ? t.openSubtitlesApiKeyNotSet
                            : t.openSubtitlesApiKeySet,
                        () => showOpenSubtitlesApiKeyDialog(context, s)),
                    const SizedBox(height: 12),
                    _behaviorSection(context, s, sub),
                    const Divider(height: 1),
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
                          icon: Icon(Symbols.restart_alt_rounded,
                              color: cs.primary),
                          label: Text(t.resetBehaviorButton,
                              style: TextStyle(color: cs.primary)),
                        ),
                      ),
                    ),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
        const SizedBox(height: 12),
        _card(context, [
          _sectionFoldHeader(
              context,
              t.subCompatibilitySection,
              Symbols.tune_rounded,
              _openSection == 3,
              () =>
                  setState(() => _openSection = _openSection == 3 ? -1 : 3)),
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: _openSection == 3
                ? Column(children: [
                    _renderingSection(context, s, sub),
                    const Divider(height: 1),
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
                          icon: Icon(Symbols.restart_alt_rounded,
                              color: cs.primary),
                          label: Text(t.resetCompatibilityButton,
                              style: TextStyle(color: cs.primary)),
                        ),
                      ),
                    ),
                  ])
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ]),
    ];
  }

  List<Widget> _groupBody4(BuildContext context, SettingsProvider s, ColorScheme cs, AppLocalizations t) {
    return [
        _card(context, [
          _choiceTile(context, Symbols.sort_rounded, t.sortByOption,
              sortName(s.sortBy, t), () => showSortPicker(context, s)),
          _divider(),
          _switchTile(context, Symbols.arrow_downward_rounded,
              t.sortDescOption, '', s.sortDesc, s.setSortDesc),
          _divider(),
          _switchTile(context, Symbols.grid_view_rounded,
              t.libraryGridViewOption, '', s.libraryGridView,
              s.setLibraryGridView),
          _divider(),
          _switchTile(context, Symbols.grid_view_rounded,
              t.foldersGridViewOption, '', s.foldersGridView,
              s.setFoldersGridView),
          _divider(),
          _switchTile(context, Symbols.grid_view_rounded,
              t.recentGridViewOption, '', s.recentGridView,
              s.setRecentGridView),
          _divider(),
          _choiceTile(
              context,
              Symbols.visibility_off_rounded,
              t.hiddenFilesOption,
              '',
              () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const HiddenFilesScreen()))),
        ]),
    ];
  }

  List<Widget> _groupBody5(BuildContext context, SettingsProvider s,
      ColorScheme cs, AppLocalizations t) {
    return [
        _card(context, [
          ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12)),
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
                  borderRadius: BorderRadius.circular(12)),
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
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: cs.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${TrashService.instance.count}',
                      style: TextStyle(
                          color: cs.onErrorContainer,
                          fontSize: 11,
                          fontWeight: FontWeight.w600),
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

  List<Widget> _groupBody6(BuildContext context, SettingsProvider s, ColorScheme cs, AppLocalizations t) {
    return [
        _card(context, [
          _choiceTile(context, Symbols.upload_rounded, t.exportSettingsOption,
              '', _exportSettings),
          _divider(),
          _choiceTile(context, Symbols.download_rounded, t.importSettingsOption,
              '', _importSettings),
        ]),
    ];
  }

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

  Future<void> _exportSettings() async {
    final s = context.read<SettingsProvider>();
    final t = AppLocalizations.of(context)!;
    try {
      final jsonStr =
          const JsonEncoder.withIndent('  ').convert(s.exportToJson());
      final bytes = Uint8List.fromList(utf8.encode(jsonStr));

      final uri = await FilePicker.saveFile(
        dialogTitle: t.exportSettingsOption,
        fileName: 'sr_player_settings.json',
        bytes: bytes,
      );
      if (uri == null) return;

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
      await s.importFromJson(jsonMap);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(t.importSuccessMessage)));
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
      {'value': 'auto', 'label': t.decoderAuto},
      {'value': 'hw', 'label': t.decoderHW},
      {'value': 'sw', 'label': t.decoderSW},
    ];
    _showSimpleMenu(context, items, s.hwDecoderMode, (v) => s.setHwDecoderMode(v));
  }

  void _showSimpleMenu(
    BuildContext context,
    List items,
    String currentValue,
    ValueChanged<String> onSelected,
  ) {
    final cs = Theme.of(context).colorScheme;
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: items.map((e) {
            final isSelected = e['value'] == currentValue;
            return ListTile(
              title: Text(e['label']!),
              trailing: isSelected
                  ? Icon(Symbols.check_rounded, color: cs.primary)
                  : null,
              onTap: () {
                onSelected(e['value']!);
                Navigator.pop(context);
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
          (v) => s.updateSubtitleSettings(sub.copyWith(fontSize: v))),
      const SizedBox(height: 8),
      _choiceTile(context, Symbols.font_download_rounded, t.fontFamilyOption,
          sub.fontFamily, () => showFontPicker(context, s)),
      const SizedBox(height: 8),
      _sliderRow(
          context,
          t.subScaleOption,
          sub.subtitleScale,
          0.5,
          3.0,
          '${sub.subtitleScale.toStringAsFixed(1)}x',
          (v) => s.updateSubtitleSettings(sub.copyWith(subtitleScale: v))),
      const SizedBox(height: 8),
      _sliderRow(
          context,
          t.lineSpacingOption,
          sub.lineSpacing,
          0.8,
          2.0,
          '${sub.lineSpacing.toStringAsFixed(1)}x',
          (v) => s.updateSubtitleSettings(sub.copyWith(lineSpacing: v))),
      const SizedBox(height: 8),
      _sliderRow(
          context,
          t.maxLinesOption,
          sub.maxLines.toDouble(),
          1,
          6,
          '${sub.maxLines}',
          (v) => s.updateSubtitleSettings(sub.copyWith(maxLines: v.toInt()))),
      const SizedBox(height: 8),
      _switchTile(context, Symbols.wrap_text_rounded, t.wrapTextOption,
          t.wrapTextSubtitle, sub.autoWrap,
          (v) => s.updateSubtitleSettings(sub.copyWith(autoWrap: v))),
      const SizedBox(height: 8),
      _sliderRow(
          context,
          t.letterSpacingOption,
          sub.letterSpacing,
          -2,
          10,
          '${sub.letterSpacing.toStringAsFixed(1)}',
          (v) => s.updateSubtitleSettings(sub.copyWith(letterSpacing: v))),
      const SizedBox(height: 8),
      _sliderRow(
          context,
          t.wordSpacingOption,
          sub.wordSpacing,
          -5,
          20,
          '${sub.wordSpacing.toStringAsFixed(1)}',
          (v) => s.updateSubtitleSettings(sub.copyWith(wordSpacing: v))),
      const SizedBox(height: 8),
      _sliderRow(
          context,
          t.fontWeightOption,
          sub.fontWeightIndex.toDouble(),
          0,
          3,
          _fontWeightName(sub.fontWeightIndex, t),
          (v) =>
              s.updateSubtitleSettings(sub.copyWith(fontWeightIndex: v.toInt()))),
      const SizedBox(height: 8),
      _sliderRow(
          context,
          t.textOpacityOption,
          sub.textOpacity,
          0.1,
          1.0,
          '${(sub.textOpacity * 100).toInt()}%',
          (v) => s.updateSubtitleSettings(sub.copyWith(textOpacity: v))),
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
              sub.copyWith(bgOpacity: v ? 0.65 : 0.0))),
      if (sub.bgOpacity > 0) ...[
        const SizedBox(height: 8),
        _colorRow(context, t.backgroundColorOption, sub.bgColor,
            (c) => s.updateSubtitleSettings(sub.copyWith(bgColor: c))),
        const SizedBox(height: 8),
        _sliderRow(
            context,
            t.backgroundOpacityOption,
            sub.bgOpacity,
            0.1,
            1.0,
            '${(sub.bgOpacity * 100).toInt()}%',
            (v) => s.updateSubtitleSettings(sub.copyWith(bgOpacity: v))),
        const SizedBox(height: 8),
        _sliderRow(
            context,
            t.backgroundRadiusOption,
            sub.bgBorderRadius,
            0,
            20,
            '${sub.bgBorderRadius.toInt()}',
            (v) => s.updateSubtitleSettings(sub.copyWith(bgBorderRadius: v))),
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
              sub.copyWith(outlineWidth: v ? 2.0 : 0.0))),
      if (sub.outlineWidth > 0) ...[
        const SizedBox(height: 8),
        _colorRow(context, t.outlineColorOption, sub.outlineColor,
            (c) => s.updateSubtitleSettings(sub.copyWith(outlineColor: c))),
        const SizedBox(height: 8),
        _sliderRow(
            context,
            t.outlineWidthOption,
            sub.outlineWidth,
            0.5,
            6.0,
            sub.outlineWidth.toStringAsFixed(1),
            (v) => s.updateSubtitleSettings(sub.copyWith(outlineWidth: v))),
        const SizedBox(height: 8),
        _sliderRow(
            context,
            t.outlineScaleOption,
            sub.outlineScale,
            0.5,
            3.0,
            '${sub.outlineScale.toStringAsFixed(1)}x',
            (v) => s.updateSubtitleSettings(sub.copyWith(outlineScale: v))),
      ],
      const SizedBox(height: 8),
      _switchTile(context, Symbols.blur_on_rounded, t.shadowSwitch,
          t.shadowSubtitle, sub.shadowEnabled,
          (v) => s.updateSubtitleSettings(sub.copyWith(shadowEnabled: v))),
      if (sub.shadowEnabled) ...[
        const SizedBox(height: 8),
        _colorRow(context, t.shadowColorOption, sub.shadowColor,
            (c) => s.updateSubtitleSettings(sub.copyWith(shadowColor: c))),
        const SizedBox(height: 8),
        _sliderRow(
            context,
            t.shadowOpacityOption,
            sub.shadowOpacity,
            0.1,
            1.0,
            '${(sub.shadowOpacity * 100).toInt()}%',
            (v) => s.updateSubtitleSettings(sub.copyWith(shadowOpacity: v))),
        const SizedBox(height: 8),
        _sliderRow(
            context,
            t.shadowOffsetXOption,
            sub.shadowOffsetX,
            -10,
            10,
            '${sub.shadowOffsetX.toInt()}',
            (v) => s.updateSubtitleSettings(sub.copyWith(shadowOffsetX: v))),
        const SizedBox(height: 8),
        _sliderRow(
            context,
            t.shadowOffsetYOption,
            sub.shadowOffsetY,
            -10,
            10,
            '${sub.shadowOffsetY.toInt()}',
            (v) => s.updateSubtitleSettings(sub.copyWith(shadowOffsetY: v))),
        const SizedBox(height: 8),
        _sliderRow(
            context,
            t.shadowBlurOption,
            sub.shadowBlurRadius,
            0,
            20,
            '${sub.shadowBlurRadius.toInt()}',
            (v) => s.updateSubtitleSettings(sub.copyWith(shadowBlurRadius: v))),
      ],
    ]);
  }

  Widget _bgSection(
      BuildContext context, SettingsProvider s, SubtitleSettings sub) {
    final t = AppLocalizations.of(context)!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(t.backgroundSection,
          style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      _choiceTile(context, Symbols.shape_line_rounded,
          t.backgroundShapeOption, _bgShapeName(sub.bgShape, t),
          () => _showBgShapePicker(context, s, sub)),
      const SizedBox(height: 8),
      _switchTile(
          context,
          Symbols.border_style_rounded,
          t.backgroundBorderSwitch,
          '',
          sub.bgBorderWidth > 0,
          (v) => s.updateSubtitleSettings(
              sub.copyWith(bgBorderWidth: v ? 2.0 : 0.0))),
      if (sub.bgBorderWidth > 0) ...[
        const SizedBox(height: 8),
        _colorRow(context, t.backgroundBorderColorOption, sub.bgBorderColor,
            (c) => s.updateSubtitleSettings(sub.copyWith(bgBorderColor: c))),
        const SizedBox(height: 8),
        _sliderRow(
            context,
            t.backgroundBorderWidthOption,
            sub.bgBorderWidth,
            0.5,
            6.0,
            '${sub.bgBorderWidth.toStringAsFixed(1)}',
            (v) => s.updateSubtitleSettings(sub.copyWith(bgBorderWidth: v))),
      ],
      const SizedBox(height: 8),
      _sliderRow(
          context,
          t.backgroundPaddingOption,
          sub.bgPadding,
          0,
          20,
          '${sub.bgPadding.toInt()} px',
          (v) => s.updateSubtitleSettings(sub.copyWith(bgPadding: v))),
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
      _sliderRow(
          context,
          t.bottomMarginOption,
          sub.bottomMargin,
          0,
          300,
          '${sub.bottomMargin.toInt()} px',
          (v) => s.updateSubtitleSettings(sub.copyWith(bottomMargin: v))),
      const SizedBox(height: 8),
      _sliderRow(
          context,
          t.horizontalMarginOption,
          sub.horizontalMargin,
          0,
          120,
          '${sub.horizontalMargin.toInt()} px',
          (v) => s.updateSubtitleSettings(sub.copyWith(horizontalMargin: v))),
      const SizedBox(height: 8),
      _sliderRow(
          context,
          t.verticalMarginOption,
          sub.verticalMargin,
          0,
          120,
          '${sub.verticalMargin.toInt()} px',
          (v) => s.updateSubtitleSettings(sub.copyWith(verticalMargin: v))),
      const SizedBox(height: 8),
      _sliderRow(
          context,
          t.safeAreaPaddingOption,
          sub.safeAreaPadding,
          0,
          60,
          '${sub.safeAreaPadding.toInt()} px',
          (v) => s.updateSubtitleSettings(sub.copyWith(safeAreaPadding: v))),
      const SizedBox(height: 8),
      _switchTile(
          context,
          Symbols.videocam_rounded,
          t.keepInsideVideoOption,
          t.keepInsideVideoSubtitle,
          sub.keepInsideVideo,
          (v) => s.updateSubtitleSettings(sub.copyWith(keepInsideVideo: v))),
      const SizedBox(height: 8),
      _switchTile(context, Symbols.smartphone_rounded, t.respectNotchOption,
          t.respectNotchSubtitle, sub.respectNotch,
          (v) => s.updateSubtitleSettings(sub.copyWith(respectNotch: v))),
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
          _scaleModeName(sub.scaleMode, t),
          () => _showScaleModePicker(context, s, sub)),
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
          (v) => s.updateSubtitleSettings(sub.copyWith(hideWhenNoDialog: v))),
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
            color: cs.onSurface, fontSize: 15, fontWeight: FontWeight.w500),
        subtitleTextStyle:
            TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5, height: 1.3),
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
      child: Icon(icon,
          size: 21, color: active ? c.fg : cs.onSurfaceVariant),
    );
  }

  Widget _sectionFoldHeader(BuildContext context, String title, IconData icon,
      bool isOpen, VoidCallback onTap) {
    final cs = Theme.of(context).colorScheme;
    final c = _groupColors(cs, _group < 0 ? 0 : _group);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      color: isOpen ? c.bg.withValues(alpha: 0.38) : Colors.transparent,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  _leading(context, icon, active: true),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: cs.onSurface,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: isOpen ? 0.5 : 0,
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    child: Icon(Symbols.expand_more_rounded,
                        color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// صف واحد داخل مجموعة متصلة: زوايا 28 للأطراف و8 بين الصفوف.
  Widget _connectedRow(ColorScheme cs, Widget child, bool first, bool last) {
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

  Widget _card(BuildContext context, List<Widget> children) {
    final cs = Theme.of(context).colorScheme;
    final items = children.where((w) => w is! Divider).toList();

    final foldIdx = items.indexWhere((w) => w is AnimatedSize);
    if (foldIdx >= 0) {
      // قسم قابل للطي: الرأس + الصفوف الداخلية تُعرض بنفس نمط
      // الصفوف المتصلة المستخدم في المكتبة والتخزين والنسخ الاحتياطي.
      final anim = items[foldIdx] as AnimatedSize;
      final body = anim.child;
      List<Widget> inner;
      if (body is Column) {
        inner = body.children.where((w) => w is! Divider).toList();
      } else if (body is SizedBox && (body.height ?? 1) == 0) {
        inner = const [];
      } else if (body != null) {
        inner = [body];
      } else {
        inner = const [];
      }
      final rows = <Widget>[
        ...items.sublist(0, foldIdx),
        ...inner,
        ...items.sublist(foldIdx + 1),
      ];
      return AnimatedSize(
        duration: anim.duration,
        curve: anim.curve,
        alignment: Alignment.topCenter,
        child: Column(
          children: [
            for (var i = 0; i < rows.length; i++)
              _connectedRow(cs, rows[i], i == 0, i == rows.length - 1),
          ],
        ),
      );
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
              size: 22),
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
                      child: Text(t.equalizerDialogTitle,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontWeight: FontWeight.w700,
                              fontSize: 16)),
                    ),
                    const Divider(height: 1),
                    for (int i = 0; i < bands.length; i++)
                      _sliderRow(ctx, '${bandFrequencies[i]} Hz', bands[i], -20,
                          20, '${bands[i].toStringAsFixed(1)} dB', (v) {
                        bands[i] = v;
                        setDialogState(() {});
                      }),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: Text(t.cancelButton)),
                        const SizedBox(width: 8),
                        ElevatedButton(
                            onPressed: () {
                              s.setEqualizerBands(bands);
                              s.setEqualizerPreset('custom');
                              Navigator.pop(ctx);
                            },
                            child: Text(t.applyButton)),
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