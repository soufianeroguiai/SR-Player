import 'dart:math' as math;
import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/stream_strings.dart';
import '../../models/subtitle_settings.dart';
import '../../providers/settings_provider.dart';
import '../../services/equalizer_service.dart';
import '../../services/player_services.dart';
import '../../services/subtitles.dart';
import 'player_controls.dart';

// ───────── player panel kit ─────────

class PlayerPalette {
  static Color? _seed;
  static ColorScheme? _scheme;

  static ColorScheme darkFor(Color seed) {
    if (_scheme == null || _seed != seed) {
      _seed = seed;
      _scheme =
          ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark);
    }
    return _scheme!;
  }

  static ColorScheme of(BuildContext context) => darkFor(
      context.select<SettingsProvider, Color>((s) => s.themeSeedColor));
}

class PanelFrame extends StatefulWidget {
  final bool open;
  final IconData icon;
  final String title;
  final VoidCallback onClose;
  final Widget child;

  const PanelFrame({
    super.key,
    required this.open,
    required this.icon,
    required this.title,
    required this.onClose,
    required this.child,
  });

  @override
  State<PanelFrame> createState() => _PanelFrameState();
}

class _PanelFrameState extends State<PanelFrame> {
  ColorScheme _schemeFor(Color seed) => PlayerPalette.darkFor(seed);

  @override
  Widget build(BuildContext context) {
    final seed =
        context.select<SettingsProvider, Color>((s) => s.themeSeedColor);
    final scheme = _schemeFor(seed);

    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: scheme,
        dividerColor: scheme.outlineVariant,
      ),
      child: AnimatedOpacity(
        opacity: widget.open ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        child: IgnorePointer(
          ignoring: !widget.open,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainer.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.55),
                ),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(widget.icon,
                              size: 22, color: scheme.onPrimaryContainer),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        PanelIconButton(
                          icon: Symbols.close_rounded,
                          color: scheme.onSurfaceVariant,
                          onTap: widget.onClose,
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: widget.child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PanelSummaryCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const PanelSummaryCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cs.primary.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 22, color: cs.onPrimaryContainer),
          ),
          const SizedBox(width: 12),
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
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: cs.primary, fontSize: 12),
                  ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class PanelSectionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isOpen;
  final VoidCallback onTap;
  final Widget child;

  const PanelSectionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isOpen,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: isOpen
              ? cs.surfaceContainerHighest.withValues(alpha: 0.85)
              : cs.surfaceContainerHigh.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isOpen ? cs.primary.withValues(alpha: 0.35) : Colors.transparent,
          ),
        ),
        child: Column(
          children: [
            Semantics(
              button: true,
              expanded: isOpen,
              label: title,
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: isOpen
                                ? cs.primaryContainer
                                : cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            icon,
                            size: 20,
                            color: isOpen
                                ? cs.onPrimaryContainer
                                : cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 3,
                          child: Text(
                            title,
                            style: TextStyle(
                              color: cs.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (subtitle.isNotEmpty)
                          Flexible(
                            flex: 2,
                            child: Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: isOpen ? cs.primary : cs.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        const SizedBox(width: 6),
                        AnimatedRotation(
                          turns: isOpen ? 0.5 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: Icon(Symbols.expand_more_rounded,
                              size: 22, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: isOpen
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: child,
                    )
                  : const SizedBox(width: double.infinity, height: 0),
            ),
          ],
        ),
      ),
    );
  }
}

class PanelSlider extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final ColorScheme cs;
  final String Function(double)? display;

  const PanelSlider(this.label, this.value, this.min, this.max, this.onChanged,
      this.cs,
      {super.key, this.display});

  @override
  Widget build(BuildContext context) {
    final shown = display != null ? display!(value) : value.toStringAsFixed(1);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  shown,
                  style: TextStyle(
                    color: cs.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 6,
              thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 9, elevation: 0, pressedElevation: 0),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
              activeTrackColor: cs.primary,
              inactiveTrackColor: cs.onSurface.withValues(alpha: 0.14),
              thumbColor: cs.primary,
              overlayColor: cs.primary.withValues(alpha: 0.16),
            ),
            child: Slider(
              value: value.clamp(min, max).toDouble(),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class PanelIconButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? tooltip;

  const PanelIconButton({
    super.key,
    required this.icon,
    required this.color,
    required this.onTap,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return IconButton.filledTonal(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon, color: color, size: 22),
      style: IconButton.styleFrom(
        backgroundColor: cs.surfaceContainerHighest.withValues(alpha: 0.7),
        minimumSize: const Size(48, 48),
      ),
    );
  }
}

class PanelActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool showChevron;
  final Color? iconColor;
  final VoidCallback onTap;

  const PanelActionTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.showChevron = false,
    this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final active = iconColor != null && iconColor != Colors.white70;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: cs.surfaceContainerHigh.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: active
                          ? iconColor!.withValues(alpha: 0.2)
                          : cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon,
                        size: 20,
                        color: active ? iconColor : cs.onSurfaceVariant),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: cs.onSurface,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (subtitle != null && subtitle!.isNotEmpty)
                          Text(
                            subtitle!,
                            style: TextStyle(
                                color: cs.onSurfaceVariant, fontSize: 11.5),
                          ),
                      ],
                    ),
                  ),
                  if (showChevron)
                    Icon(Symbols.chevron_right_rounded,
                        size: 22, color: cs.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PanelSwitchTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const PanelSwitchTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          color: cs.onSurface,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty)
                        Text(
                          subtitle!,
                          style: TextStyle(
                              color: cs.onSurfaceVariant, fontSize: 11.5),
                        ),
                    ],
                  ),
                ),
                Switch(value: value, onChanged: onChanged),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PanelOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  const PanelOptionTile(this.icon, this.title, this.selected, this.onTap,
      {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: selected ? cs.primary.withValues(alpha: 0.14) : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Icon(icon,
                    size: 20, color: selected ? cs.primary : cs.onSurfaceVariant),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: selected ? cs.primary : cs.onSurface,
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                if (selected)
                  Icon(Symbols.check_rounded, size: 20, color: cs.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────── player audio panel ─────────

class AudioSettingsPanel extends StatefulWidget {
  final Player player;
  final PlayerControlService service;
  final double volumeLevel;
  final double audioBoost;
  final ValueChanged<double> onVolumeChanged;
  final ValueChanged<double> onAudioBoostChanged;
  final List<AudioTrack> audioTracks;
  final AudioTrack? currentAudioTrack;
  final void Function(AudioTrack) onTrackSelected;
  final double audioDelay;
  final ValueChanged<double> onAudioDelayChanged;
  final VoidCallback onAudioFilterSettingsChanged;
  final bool audioOnly;
  final ValueChanged<bool>? onAudioOnlyChanged;
  final VoidCallback onClose;

  const AudioSettingsPanel({
    super.key,
    required this.player,
    required this.service,
    required this.volumeLevel,
    required this.audioBoost,
    required this.onVolumeChanged,
    required this.onAudioBoostChanged,
    required this.audioTracks,
    required this.currentAudioTrack,
    required this.onTrackSelected,
    required this.audioDelay,
    required this.onAudioDelayChanged,
    required this.onAudioFilterSettingsChanged,
    this.audioOnly = false,
    this.onAudioOnlyChanged,
    required this.onClose,
  });

  @override
  State<AudioSettingsPanel> createState() => _AudioSettingsPanelState();
}

class _AudioSettingsPanelState extends State<AudioSettingsPanel> {
  final Set<int> _openSections = {};

  void _toggleSection(int index) {
    setState(() {
      if (_openSections.contains(index)) {
        _openSections.remove(index);
      } else {
        _openSections
          ..clear()
          ..add(index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = context.watch<SettingsProvider>();
    final t = AppLocalizations.of(context)!;

    final activeAudioName = widget.currentAudioTrack?.title ??
        widget.currentAudioTrack?.language ??
        t.noActiveTrack;
    final isMuted = widget.volumeLevel <= 0.0;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        children: [
          PanelSummaryCard(
            icon: Symbols.audiotrack_rounded,
            title: t.audioLabel,
            subtitle: widget.currentAudioTrack != null ? activeAudioName : null,
            trailing: PanelIconButton(
              icon: isMuted
                  ? Symbols.volume_off_rounded
                  : Symbols.volume_up_rounded,
              color: isMuted ? Colors.redAccent : cs.onSurfaceVariant,
              onTap: widget.service.toggleMute,
            ),
          ),
          if (widget.onAudioOnlyChanged != null)
            PanelSwitchTile(
              title: StreamStrings.of(context).audioOnlyTitle,
              subtitle: StreamStrings.of(context).audioOnlyDesc,
              value: widget.audioOnly,
              onChanged: widget.onAudioOnlyChanged!,
            ),
          if (widget.audioTracks.isNotEmpty) ...[
            PanelSectionTile(
              icon: Symbols.audiotrack_rounded,
              title: t.audioTracks,
              subtitle: t.audioTracksCount(widget.audioTracks.length),
              isOpen: _openSections.contains(0),
              onTap: () => _toggleSection(0),
              child: _buildAudioTrackSection(cs, t),
            ),
          ],
          PanelSectionTile(
            icon: Symbols.volume_up_rounded,
            title: t.volumeLevel,
            subtitle: '${(widget.volumeLevel * 100).round()}%',
            isOpen: _openSections.contains(1),
            onTap: () => _toggleSection(1),
            child: _buildVolumeSection(t),
          ),
          PanelSectionTile(
            icon: Symbols.trending_up_rounded,
            title: t.audioBoostLabel,
            subtitle: '${(widget.audioBoost * 100).round()}%',
            isOpen: _openSections.contains(5),
            onTap: () => _toggleSection(5),
            child: _buildAudioBoostSection(t),
          ),
          PanelSectionTile(
            icon: Symbols.equalizer_rounded,
            title: t.equalizerLabel,
            subtitle: s.equalizerPreset == 'custom'
                ? t.presetCustom
                : _presetName(s.equalizerPreset, t),
            isOpen: _openSections.contains(4),
            onTap: () => _toggleSection(4),
            child: _buildEqualizerSection(cs, s, t),
          ),
          PanelSectionTile(
            icon: Symbols.timeline_rounded,
            title: t.audioSyncLabel,
            subtitle:
                '${widget.audioDelay > 0 ? '+' : ''}${widget.audioDelay.toStringAsFixed(0)} ms',
            isOpen: _openSections.contains(2),
            onTap: () => _toggleSection(2),
            child: _buildAudioSyncSection(t),
          ),
          PanelSectionTile(
            icon: Symbols.speaker_group_rounded,
            title: t.outputSectionLabel,
            subtitle: _outputName(s.audioOutputMode, t),
            isOpen: _openSections.contains(6),
            onTap: () => _toggleSection(6),
            child: _buildOutputSection(cs, s, t),
          ),
          PanelSectionTile(
            icon: Symbols.translate_rounded,
            title: t.preferredAudioSectionLabel,
            subtitle: _langName(s.preferredAudioLanguage, t),
            isOpen: _openSections.contains(7),
            onTap: () => _toggleSection(7),
            child: _buildLanguageSection(cs, s, t),
          ),
          PanelSectionTile(
            icon: Symbols.tune_rounded,
            title: t.playbackSectionLabel,
            subtitle: '',
            isOpen: _openSections.contains(8),
            onTap: () => _toggleSection(8),
            child: _buildPlaybackSection(cs, s, t),
          ),
          PanelSectionTile(
            icon: Symbols.info_rounded,
            title: t.audioInfo,
            subtitle: '',
            isOpen: _openSections.contains(3),
            onTap: () => _toggleSection(3),
            child: _buildAudioInfoSection(t),
          ),
        ],
      ),
    );
  }

  String _presetName(String preset, AppLocalizations t) {
    switch (preset) {
      case 'rock':
        return t.presetRock;
      case 'pop':
        return t.presetPop;
      case 'movie':
        return t.presetMovie;
      case 'classical':
        return t.presetClassical;
      case 'jazz':
        return t.presetJazz;
      case 'speech':
        return t.presetSpeech;
      case 'custom':
        return t.presetCustom;
      case 'off':
      default:
        return t.presetOff;
    }
  }

  String _outputName(String mode, AppLocalizations t) {
    switch (mode) {
      case 'mono':
        return t.outputMono;
      case 'left':
        return t.outputLeft;
      case 'right':
        return t.outputRight;
      case 'downmix51':
        return t.output51Downmix;
      case 'passthrough':
        return t.outputPassthrough;
      case 'stereo':
      default:
        return t.outputStereo;
    }
  }

  String _langName(String code, AppLocalizations t) {
    switch (code) {
      case 'ara':
        return t.arabicLanguageOption;
      case 'eng':
        return t.englishLanguageOption;
      case 'jpn':
        return '日本語';
      case 'auto':
      default:
        return t.autoOption;
    }
  }

  Widget _buildAudioTrackSection(ColorScheme cs, AppLocalizations t) {
    return Column(
      children: widget.audioTracks.asMap().entries.map((entry) {
        final index = entry.key;
        final track = entry.value;
        final name =
            track.title ?? track.language ?? t.audioTrackNumber(index + 1);
        final isActive = widget.currentAudioTrack == track;
        final details = <String>[
          if (track.codec != null && track.codec!.isNotEmpty)
            track.codec!.toUpperCase(),
          if (track.channels != null) t.channelsCount(track.channels!),
          if (track.bitrate != null) '${(track.bitrate! / 1000).round()} kbps',
        ].join(' • ');
        return ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          title: Text(name,
              style: TextStyle(
                  color: isActive ? cs.primary : Colors.white, fontSize: 13)),
          subtitle: details.isNotEmpty
              ? Text(details,
                  style:
                      const TextStyle(color: Colors.white38, fontSize: 11))
              : null,
          trailing: isActive
              ? Icon(Symbols.check_rounded, color: cs.primary, size: 18)
              : null,
          onTap: () => widget.onTrackSelected(track),
        );
      }).toList(),
    );
  }

  Widget _buildVolumeSection(AppLocalizations t) {
    final cs = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PanelSlider(t.volumeLevel, widget.volumeLevel, 0.0, 1.0,
          widget.onVolumeChanged, cs,
          display: (v) => '${(v * 100).round()}%'),
    ]);
  }

  Widget _buildAudioBoostSection(AppLocalizations t) {
    final cs = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PanelSlider(t.audioBoostLabel, widget.audioBoost, 1.0, 3.0,
          widget.onAudioBoostChanged, cs,
          display: (v) => '${(v * 100).round()}%'),
    ]);
  }

  List<double> _gainsFor(SettingsProvider s) {
    final src = s.equalizerPreset == 'custom'
        ? s.equalizerBands
        : (EqualizerService.presets[s.equalizerPreset] ??
            EqualizerService.presets['off']!);
    return List<double>.generate(
        EqualizerService.frequencies.length,
        (i) => i < src.length ? src[i] : 0.0);
  }

  static const List<String> _eqPresets = [
    'off',
    'rock',
    'pop',
    'movie',
    'classical',
    'jazz',
    'speech',
    'custom'
  ];

  Widget _buildEqualizerSection(
      ColorScheme cs, SettingsProvider s, AppLocalizations t) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        height: 64,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(16),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: CustomPaint(
            size: Size.infinite,
            painter: _EqCurvePainter(
              gains: _gainsFor(s),
              color: cs.primary,
              baseline: cs.onSurface.withValues(alpha: 0.2),
            ),
          ),
        ),
      ),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: _eqPresets.map((p) {
          return ChoiceChip(
            label:
                Text(_presetName(p, t), style: const TextStyle(fontSize: 12)),
            selected: s.equalizerPreset == p,
            showCheckmark: false,
            visualDensity: VisualDensity.compact,
            onSelected: (_) {
              s.setEqualizerPreset(p);
              widget.onAudioFilterSettingsChanged();
            },
          );
        }).toList(),
      ),
      const SizedBox(height: 10),
      PanelSwitchTile(
        title: t.bassBoostLabel,
        subtitle: t.bassBoostDesc,
        value: s.bassBoost,
        onChanged: (v) {
          s.setBassBoost(v);
          widget.onAudioFilterSettingsChanged();
        },
      ),
      PanelSwitchTile(
        title: t.trebleBoostLabel,
        subtitle: t.trebleBoostDesc,
        value: s.surroundSound,
        onChanged: (v) {
          s.setSurroundSound(v);
          widget.onAudioFilterSettingsChanged();
        },
      ),
      PanelSwitchTile(
        title: t.normalizeVolumeLabel,
        subtitle: t.normalizeVolumeDesc,
        value: s.normalizeVolume,
        onChanged: (v) {
          s.setNormalizeVolume(v);
          widget.onAudioFilterSettingsChanged();
        },
      ),
      PanelActionTile(
        icon: Symbols.equalizer_rounded,
        title: t.openGraphicEqualizer,
        subtitle: t.bands10,
        showChevron: true,
        onTap: () => _openGraphicEqualizerPanel(context, s, t),
      ),
    ]);
  }

  Widget _buildAudioSyncSection(AppLocalizations t) {
    final cs = Theme.of(context).colorScheme;
    void nudge(double deltaMs) {
      final next = (widget.audioDelay + deltaMs).clamp(-2000.0, 2000.0);
      widget.onAudioDelayChanged(next);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PanelSlider(
          t.audioDelay, widget.audioDelay, -500.0, 500.0,
          widget.onAudioDelayChanged, cs,
          display: (v) => '${v > 0 ? '+' : ''}${v.toStringAsFixed(0)} ms'),
      const SizedBox(height: 6),
      Text(t.audioDelayHelp,
          style:
              TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 11)),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _DelayStepButton(label: '-500', onTap: () => nudge(-500)),
        _DelayStepButton(label: '-50', onTap: () => nudge(-50)),
        _DelayStepButton(label: '+50', onTap: () => nudge(50)),
        _DelayStepButton(label: '+500', onTap: () => nudge(500)),
      ]),
      const SizedBox(height: 8),
      Center(
        child: TextButton.icon(
          onPressed: () => widget.onAudioDelayChanged(0),
          icon: const Icon(Symbols.restart_alt_rounded, size: 18),
          label: Text(t.resetButton),
          style: TextButton.styleFrom(foregroundColor: cs.primary),
        ),
      ),
    ]);
  }

  Widget _buildOutputSection(
      ColorScheme cs, SettingsProvider s, AppLocalizations t) {
    final options = [
      ('stereo', t.outputStereo, Symbols.speaker_group_rounded),
      ('mono', t.outputMono, Symbols.speaker_rounded),
      ('left', t.outputLeft, Symbols.speaker_notes_rounded),
      ('right', t.outputRight, Symbols.speaker_notes_rounded),
      ('downmix51', t.output51Downmix, Symbols.surround_sound_rounded),
      ('passthrough', t.outputPassthrough, Symbols.sync_alt_rounded),
    ];
    return Column(
      children: options.map((opt) {
        final selected = s.audioOutputMode == opt.$1;
        return ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading:
              Icon(opt.$3, size: 18, color: selected ? cs.primary : Colors.white54),
          title: Text(opt.$2,
              style: TextStyle(
                  color: selected ? cs.primary : Colors.white, fontSize: 13)),
          trailing: selected
              ? Icon(Symbols.check_rounded, color: cs.primary, size: 18)
              : null,
          onTap: () {
            s.setAudioOutputMode(opt.$1);
            widget.onAudioFilterSettingsChanged();
          },
        );
      }).toList(),
    );
  }

  Widget _buildLanguageSection(
      ColorScheme cs, SettingsProvider s, AppLocalizations t) {
    final options = [
      ('auto', t.autoOption),
      ('ara', t.arabicLanguageOption),
      ('eng', t.englishLanguageOption),
      ('jpn', '日本語'),
    ];
    return Column(
      children: options.map((opt) {
        final selected = s.preferredAudioLanguage == opt.$1;
        return ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(opt.$2,
              style: TextStyle(
                  color: selected ? cs.primary : Colors.white, fontSize: 13)),
          trailing: selected
              ? Icon(Symbols.check_rounded, color: cs.primary, size: 18)
              : null,
          onTap: () => s.setPreferredAudioLanguage(opt.$1),
        );
      }).toList(),
    );
  }

  Widget _buildPlaybackSection(
      ColorScheme cs, SettingsProvider s, AppLocalizations t) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(t.pitchCorrectionOption,
            style: const TextStyle(color: Colors.white, fontSize: 13)),
        value: s.pitchCorrection,
        onChanged: (v) {
          s.setPitchCorrection(v);
          widget.onAudioFilterSettingsChanged();
        },
        activeColor: cs.primary,
      ),
      const Divider(height: 1, color: Colors.white12),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(t.replayGainLabel,
            style: const TextStyle(color: Colors.white, fontSize: 13)),
        subtitle: Text(t.replayGainDesc,
            style: const TextStyle(color: Colors.white38, fontSize: 11)),
        value: s.replayGain,
        onChanged: (v) {
          s.setReplayGain(v);
          widget.onAudioFilterSettingsChanged();
        },
        activeColor: cs.primary,
      ),
      const Divider(height: 1, color: Colors.white12),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(t.skipSilenceLabel,
            style: const TextStyle(color: Colors.white, fontSize: 13)),
        subtitle: Text(t.skipSilenceDesc,
            style: const TextStyle(color: Colors.white38, fontSize: 11)),
        value: s.skipSilence,
        onChanged: (v) {
          s.setSkipSilence(v);
          widget.onAudioFilterSettingsChanged();
        },
        activeColor: cs.primary,
      ),
    ]);
  }

  Widget _buildAudioInfoSection(AppLocalizations t) {
    final track = widget.currentAudioTrack;
    if (track == null) {
      return Text(t.noAudioInfo,
          style: const TextStyle(color: Colors.white38));
    }
    final params = widget.player.state.audioParams;
    return Column(children: [
      _infoTile(t.language, track.language ?? t.unknown),
      _infoTile(t.titleLabel, track.title ?? t.unknown),
      _infoTile(t.codec, track.codec ?? t.unknown),
      _infoTile(t.channel,
          track.channels != null ? '${track.channels}' : t.unknown),
      _infoTile(
          t.bitrate,
          track.bitrate != null
              ? '${(track.bitrate! / 1000).round()} kbps'
              : t.unknown),
      _infoTile(
          t.sampleRate,
          params?.sampleRate != null
              ? '${params!.sampleRate} Hz'
              : t.unknown),
      _infoTile(t.bitDepth,
          params?.format != null ? params!.format! : t.unknown),
    ]);
  }

  Widget _infoTile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(label,
            style: const TextStyle(color: Colors.white70, fontSize: 12)),
        Flexible(
          child: Text(value,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600),
              textAlign: TextAlign.left),
        ),
      ]),
    );
  }

  void _openGraphicEqualizerPanel(
      BuildContext context, SettingsProvider s, AppLocalizations t) {
    const freqLabels = [
      '60',
      '170',
      '310',
      '600',
      '1k',
      '3k',
      '6k',
      '12k',
      '14k',
      '16k'
    ];
    final scheme = PlayerPalette.darkFor(s.themeSeedColor);
    var presetName = s.equalizerPreset;
    final bands = _gainsFor(s);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: scheme.surfaceContainer,
      constraints: const BoxConstraints(maxWidth: 900),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Theme(
        data: Theme.of(context).copyWith(colorScheme: scheme),
        child: StatefulBuilder(
          builder: (ctx, setSheet) {
            final height =
                math.min(420.0, MediaQuery.of(ctx).size.height * 0.88);
            return SizedBox(
              height: height,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        t.graphicEqualizerPanelTitle,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _eqPresets.map((p) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text(_presetName(p, t),
                                  style: const TextStyle(fontSize: 12)),
                              selected: presetName == p,
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) {
                                if (p != 'custom') {
                                  final g = EqualizerService.presets[p] ??
                                      EqualizerService.presets['off']!;
                                  for (var i = 0; i < bands.length; i++) {
                                    bands[i] = i < g.length ? g[i] : 0.0;
                                  }
                                }
                                presetName = p;
                                setSheet(() {});
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color:
                              scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: List.generate(bands.length, (i) {
                            final v = bands[i];
                            return Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    '${v > 0 ? '+' : ''}${v.toStringAsFixed(1)}',
                                    style: TextStyle(
                                      color: v.abs() < 0.05
                                          ? scheme.onSurfaceVariant
                                          : scheme.primary,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Expanded(
                                    child: RotatedBox(
                                      quarterTurns: 3,
                                      child: SliderTheme(
                                        data: SliderTheme.of(ctx).copyWith(
                                          trackHeight: 6,
                                          thumbShape:
                                              const RoundSliderThumbShape(
                                                  enabledThumbRadius: 8,
                                                  elevation: 0,
                                                  pressedElevation: 0),
                                          overlayShape:
                                              const RoundSliderOverlayShape(
                                                  overlayRadius: 16),
                                          activeTrackColor: scheme.primary,
                                          inactiveTrackColor: scheme.onSurface
                                              .withValues(alpha: 0.14),
                                          thumbColor: scheme.primary,
                                          overlayColor: scheme.primary
                                              .withValues(alpha: 0.16),
                                        ),
                                        child: Slider(
                                          value:
                                              v.clamp(-20.0, 20.0).toDouble(),
                                          min: -20,
                                          max: 20,
                                          divisions: 80,
                                          onChanged: (nv) {
                                            bands[i] = nv;
                                            presetName = 'custom';
                                            setSheet(() {});
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    freqLabels[i],
                                    style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 11),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(t.cancel),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            if (presetName == 'custom') {
                              s.setEqualizerBands(List<double>.from(bands));
                            }
                            s.setEqualizerPreset(presetName);
                            widget.onAudioFilterSettingsChanged();
                            Navigator.pop(ctx);
                          },
                          child: Text(t.apply),
                        ),
                      ),
                    ]),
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

class _DelayStepButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _DelayStepButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: cs.primary,
        side: BorderSide(color: cs.primary.withOpacity(0.4)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: Size.zero,
      ),
      child: Text(label,
          style:
              const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }
}

class _EqCurvePainter extends CustomPainter {
  final List<double> gains;
  final Color color;
  final Color baseline;
  const _EqCurvePainter(
      {required this.gains, required this.color, required this.baseline});

  @override
  void paint(Canvas canvas, Size size) {
    final n = gains.length;
    if (n < 2) return;
    const range = 12.0;
    final w = size.width;
    final h = size.height;
    final pts = <Offset>[
      for (var i = 0; i < n; i++)
        Offset(
          w * (i + 0.5) / n,
          h / 2 - (gains[i].clamp(-range, range) / range) * (h / 2 - 8),
        ),
    ];

    canvas.drawLine(Offset(0, h / 2), Offset(w, h / 2),
        Paint()
          ..color = baseline
          ..strokeWidth = 1);

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < n - 1; i++) {
      final p0 = pts[i == 0 ? 0 : i - 1];
      final p1 = pts[i];
      final p2 = pts[i + 1];
      final p3 = pts[i + 2 < n ? i + 2 : n - 1];
      path.cubicTo(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
        p2.dx,
        p2.dy,
      );
    }

    final fill = Path.from(path)
      ..lineTo(pts.last.dx, h / 2)
      ..lineTo(pts.first.dx, h / 2)
      ..close();
    canvas.drawPath(fill, Paint()..color = color.withValues(alpha: 0.18));
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final dot = Paint()..color = color;
    for (final p in pts) {
      canvas.drawCircle(p, 2.5, dot);
    }
  }

  @override
  bool shouldRepaint(covariant _EqCurvePainter old) {
    if (old.color != color || old.baseline != baseline) return true;
    if (old.gains.length != gains.length) return true;
    for (var i = 0; i < gains.length; i++) {
      if ((old.gains[i] - gains[i]).abs() > 0.01) return true;
    }
    return false;
  }
}

// ───────── player settings panel ─────────

class PlayerSettingsPanel extends StatefulWidget {
  final bool isFavorite;
  final VoidCallback onToggleFavorite;
  final VoidCallback onAddToPlaylist;
  final VoidCallback onCaptureScreenshot;
  final VoidCallback onToggleFit;
  final void Function(VideoFitMode mode)? onSetFitMode;
  final VideoFitMode fitMode;
  final VoidCallback onEnterPip;
  final VoidCallback onShowInfo;
  final VoidCallback? onRenameVideo;
  final VoidCallback? onSleepTimer;
  final VoidCallback? onShowSpeedPicker;
  final VoidCallback? onToggleRememberPosition;
  final VoidCallback? onOpenPlaylistEditor;
  final bool rememberPosition;
  final double currentSpeed;
  final String currentFitMode;
  final VoidCallback onClose;

  final Duration? repeatPointA;
  final Duration? repeatPointB;
  final VoidCallback? onSetRepeatA;
  final VoidCallback? onSetRepeatB;
  final VoidCallback? onClearRepeat;

  final bool showStats;
  final VoidCallback? onToggleStats;

  final List<Duration> bookmarks;
  final VoidCallback? onAddBookmark;
  final void Function(Duration)? onJumpToBookmark;
  final void Function(Duration)? onRemoveBookmark;

  const PlayerSettingsPanel({
    super.key,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.onAddToPlaylist,
    required this.onCaptureScreenshot,
    required this.onToggleFit,
    this.onSetFitMode,
    this.fitMode = VideoFitMode.contain,
    required this.onEnterPip,
    required this.onShowInfo,
    this.onRenameVideo,
    this.onSleepTimer,
    this.onShowSpeedPicker,
    this.onToggleRememberPosition,
    this.onOpenPlaylistEditor,
    this.rememberPosition = false,
    this.currentSpeed = 1.0,
    this.currentFitMode = 'احتواء',
    required this.onClose,
    this.repeatPointA,
    this.repeatPointB,
    this.onSetRepeatA,
    this.onSetRepeatB,
    this.onClearRepeat,
    this.showStats = false,
    this.onToggleStats,
    this.bookmarks = const [],
    this.onAddBookmark,
    this.onJumpToBookmark,
    this.onRemoveBookmark,
  });

  @override
  State<PlayerSettingsPanel> createState() => _PlayerSettingsPanelState();
}

class _PlayerSettingsPanelState extends State<PlayerSettingsPanel> {
  int _openSection = -1;

  void _toggleSection(int index) {
    setState(() {
      _openSection = _openSection == index ? -1 : index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = context.watch<SettingsProvider>();
    final t = AppLocalizations.of(context)!;

    String loopModeText() {
      switch (s.loopMode) {
        case 'video':
          return t.repeatVideo;
        case 'playlist':
          return t.repeatPlaylist;
        default:
          return t.repeatOff;
      }
    }

    String fitModeText() {
      switch (widget.fitMode) {
        case VideoFitMode.cover:
          return t.cover;
        case VideoFitMode.fill:
          return t.fill;
        case VideoFitMode.stretch:
          return t.stretch;
        default:
          return t.contain;
      }
    }

    String repeatABSubtitle() {
      if (widget.repeatPointA == null) return t.repeatABDisabled;
      if (widget.repeatPointB == null) return t.repeatABSetA;
      return t.repeatABActive;
    }

    return Directionality(
      // بقيت الواجهة بنفس الجهة دائماً (بلا مرآة)، مطابقة لباقي شاشة المشغل.
      textDirection: TextDirection.ltr,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        children: [
          if (widget.onRenameVideo != null) ...[
            PanelActionTile(
              icon: Symbols.drive_file_rename_outline_rounded,
              title: 'Rename Video',
              onTap: widget.onRenameVideo!,
            ),
            const SizedBox(height: 4),
          ],
          if (widget.onOpenPlaylistEditor != null) ...[
            PanelActionTile(
              icon: Symbols.queue_music_rounded,
              title: t.playlistEditor,
              onTap: widget.onOpenPlaylistEditor!,
            ),
            const SizedBox(height: 4),
          ],
          PanelActionTile(
            icon: Symbols.favorite_rounded,
            title: widget.isFavorite ? t.removeFromFavorites : t.addToFavorites,
            iconColor: widget.isFavorite ? Colors.amber : Colors.white70,
            onTap: widget.onToggleFavorite,
          ),
          const SizedBox(height: 4),
          PanelActionTile(
            icon: Symbols.playlist_add_rounded,
            title: t.addToPlaylist,
            onTap: widget.onAddToPlaylist,
          ),
          const SizedBox(height: 4),
          PanelActionTile(
            icon: Symbols.camera_rounded,
            title: t.screenshot,
            onTap: widget.onCaptureScreenshot,
          ),
          const SizedBox(height: 8),
          PanelActionTile(
            icon: Symbols.repeat_rounded,
            title: loopModeText(),
            iconColor: s.loopMode != 'none' ? Colors.amber : Colors.white70,
            onTap: () {
              if (s.loopMode == 'none') {
                s.setLoopMode('video');
              } else if (s.loopMode == 'video') {
                s.setLoopMode('playlist');
              } else {
                s.setLoopMode('none');
              }
            },
          ),
          const SizedBox(height: 4),
          PanelActionTile(
            icon: Symbols.screen_lock_landscape_rounded,
            title: s.preventScreenLock
                ? t.screenLockDisabled
                : t.screenLockEnabled,
            iconColor: s.preventScreenLock ? Colors.amber : Colors.white70,
            onTap: () => s.setPreventScreenLock(!s.preventScreenLock),
          ),
          const SizedBox(height: 4),
          if (widget.onToggleStats != null)
            PanelActionTile(
              icon: Symbols.info_rounded,
              title: widget.showStats ? t.hideVideoInfo : t.showVideoInfo,
              iconColor: widget.showStats ? Colors.amber : Colors.white70,
              onTap: widget.onToggleStats!,
            ),
          const SizedBox(height: 8),
          PanelSectionTile(
            icon: Symbols.aspect_ratio_rounded,
            title: t.aspectRatio,
            subtitle: fitModeText(),
            isOpen: _openSection == 1,
            onTap: () => _toggleSection(1),
            child: Column(children: [
              PanelOptionTile(
                Icons.fit_screen_rounded,
                t.contain,
                widget.fitMode == VideoFitMode.contain,
                () => _pickFit(VideoFitMode.contain),
              ),
              PanelOptionTile(
                Icons.fullscreen_rounded,
                t.cover,
                widget.fitMode == VideoFitMode.cover,
                () => _pickFit(VideoFitMode.cover),
              ),
              PanelOptionTile(
                Icons.aspect_ratio_rounded,
                t.fill,
                widget.fitMode == VideoFitMode.fill,
                () => _pickFit(VideoFitMode.fill),
              ),
              PanelOptionTile(
                Icons.zoom_out_map_rounded,
                t.stretch,
                widget.fitMode == VideoFitMode.stretch,
                () => _pickFit(VideoFitMode.stretch),
              ),
            ]),
          ),
          const SizedBox(height: 4),
          PanelActionTile(
            icon: Symbols.picture_in_picture_rounded,
            title: t.pip,
            onTap: widget.onEnterPip,
          ),
          const SizedBox(height: 4),
          if (widget.onSleepTimer != null) ...[
            PanelActionTile(
              icon: Symbols.bedtime_rounded,
              title: t.sleepTimer,
              onTap: widget.onSleepTimer!,
            ),
            const SizedBox(height: 4),
          ],
          PanelActionTile(
            icon: Symbols.info_rounded,
            title: t.videoInfo,
            onTap: widget.onShowInfo,
          ),
          const SizedBox(height: 8),
          if (widget.onSetRepeatA != null) ...[
            PanelSectionTile(
              icon: Icons.repeat_rounded,
              title: t.repeatAB,
              subtitle: repeatABSubtitle(),
              isOpen: _openSection == 3,
              onTap: () => _toggleSection(3),
              child: Column(children: [
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.flag_rounded,
                      color: Colors.white70, size: 20),
                  title: Text(
                    widget.repeatPointA == null ? t.setPointA : t.resetPointA,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  onTap: widget.onSetRepeatA,
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.sports_score_rounded,
                      color: Colors.white70, size: 20),
                  title: Text(
                    t.setPointB,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  enabled: widget.repeatPointA != null,
                  onTap: widget.onSetRepeatB,
                ),
                if (widget.repeatPointA != null)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.close_rounded,
                        color: Colors.redAccent, size: 20),
                    title: Text(
                      t.cancelRepeat,
                      style: const TextStyle(
                          color: Colors.redAccent, fontSize: 13),
                    ),
                    onTap: widget.onClearRepeat,
                  ),
              ]),
            ),
            const SizedBox(height: 4),
          ],
          if (widget.onAddBookmark != null) ...[
            PanelSectionTile(
              icon: Icons.bookmark_rounded,
              title: t.bookmarks,
              subtitle:
                  widget.bookmarks.isEmpty ? '' : '${widget.bookmarks.length}',
              isOpen: _openSection == 4,
              onTap: () => _toggleSection(4),
              child: Column(children: [
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.add_rounded,
                      color: Colors.white70, size: 20),
                  title: Text(
                    t.addBookmark,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  onTap: widget.onAddBookmark,
                ),
                if (widget.bookmarks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      t.noBookmarks,
                      style:
                          const TextStyle(color: Colors.white38, fontSize: 12),
                    ),
                  )
                else
                  ...widget.bookmarks.map((d) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.play_circle_rounded,
                            color: Colors.white70, size: 20),
                        title: Text(
                          _fmtDuration(d),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_rounded,
                              color: Colors.redAccent, size: 18),
                          onPressed: widget.onRemoveBookmark == null
                              ? null
                              : () => widget.onRemoveBookmark!(d),
                        ),
                        onTap: widget.onJumpToBookmark == null
                            ? null
                            : () => widget.onJumpToBookmark!(d),
                      )),
              ]),
            ),
            const SizedBox(height: 8),
          ],
          PanelSectionTile(
            icon: Symbols.settings_rounded,
            title: t.playerSettings,
            subtitle: '',
            isOpen: _openSection == 2,
            onTap: () => _toggleSection(2),
            child: Column(children: [
              if (widget.onShowSpeedPicker != null)
                ListTile(
                  dense: true,
                  leading: const Icon(Symbols.speed_rounded,
                      color: Colors.white70, size: 20),
                  title: Text(
                    t.playbackSpeedWithValue(widget.currentSpeed),
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  onTap: widget.onShowSpeedPicker!,
                ),
              if (widget.onToggleRememberPosition != null)
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    t.rememberPosition,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  value: widget.rememberPosition,
                  onChanged: (_) => widget.onToggleRememberPosition!(),
                  activeColor: cs.primary,
                ),
              if (widget.onToggleStats != null)
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    t.statsForNerds,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                  ),
                  value: widget.showStats,
                  onChanged: (_) => widget.onToggleStats!(),
                  activeColor: cs.primary,
                ),
            ]),
          ),
        ],
      ),
    );
  }

  void _pickFit(VideoFitMode mode) {
    if (widget.onSetFitMode != null) {
      widget.onSetFitMode!(mode);
    } else {
      widget.onToggleFit();
    }
  }

  String _fmtDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }
}

// ───────── player subtitle panel ─────────

class SubtitleAppearancePanel extends StatefulWidget {
  final List<SubtitleTrack> subtitleTracks;
  final SubtitleTrack? currentSubtitleTrack;
  final void Function(SubtitleTrack) onTrackSelected;
  final VoidCallback onPickSubtitle;
  final VoidCallback onRemoveExternal;
  final bool hasExternalSubtitle;
  final bool showSubtitles;
  final ValueChanged<bool> onToggleSubtitles;
  final double subtitleSync;
  final ValueChanged<double> onSyncChanged;
  final String videoName;
  final void Function(String path, String encoding) onLoadSrt;

  const SubtitleAppearancePanel({
    super.key,
    required this.subtitleTracks,
    required this.currentSubtitleTrack,
    required this.onTrackSelected,
    required this.onPickSubtitle,
    required this.onRemoveExternal,
    required this.hasExternalSubtitle,
    required this.showSubtitles,
    required this.onToggleSubtitles,
    required this.subtitleSync,
    required this.onSyncChanged,
    required this.videoName,
    required this.onLoadSrt,
  });

  @override
  State<SubtitleAppearancePanel> createState() =>
      _SubtitleAppearancePanelState();
}

class _SubtitleAppearancePanelState extends State<SubtitleAppearancePanel> {
  int _openSection = -1;

  static const _fontList = [
    ('sans-serif', 'System Default', false),
    ('Roboto', 'Roboto', false),
    ('monospace', 'Monospace', false),
    ('Cairo', 'Cairo', true),
    ('Amiri', 'Amiri', true),
    ('Noto Naskh Arabic', 'Noto Naskh', true),
    ('Noto Kufi Arabic', 'Noto Kufi', true),
    ('Lateef', 'Lateef', true),
    ('Tajawal', 'Tajawal', true),
    ('Scheherazade New', 'Scheherazade', true),
  ];

  void _toggleSection(int index) {
    setState(() {
      _openSection = _openSection == index ? -1 : index;
    });
  }

  Future<void> _showOnlineSearch(BuildContext context) async {
    final t = AppLocalizations.of(context)!;
    final apiKey = context.read<SettingsProvider>().openSubtitlesApiKey;

    if (apiKey.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.openSubtitlesApiKeyMissingMessage)),
      );
      return;
    }

    final service = OpenSubtitlesService(apiKey: apiKey);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: FutureBuilder<List<SubtitleResult>>(
          future: service.search(query: widget.videoName),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              final isAuthError = snapshot.error.toString().contains('401') ||
                  snapshot.error is MissingApiKeyException;
              return Center(
                child: Text(isAuthError
                    ? t.openSubtitlesApiKeyInvalidMessage
                    : t.noSubtitlesFound),
              );
            }
            if (!snapshot.hasData || snapshot.data!.isEmpty) {
              return Center(child: Text(t.noSubtitlesFound));
            }
            final results = snapshot.data!;
            return ListView.builder(
              itemCount: results.length,
              itemBuilder: (_, i) {
                final item = results[i];
                return ListTile(
                  title: Text(item.fileName),
                  subtitle: Text('${item.language}  ★ ${item.rating}'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    try {
                      final file = await service.download(
                          item.downloadUrl, '${item.id}.srt');
                      widget.onLoadSrt(file.path, 'UTF-8');
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(t.downloadFailed(e.toString()))),
                        );
                      }
                    }
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = context.watch<SettingsProvider>();
    final sub = s.subtitleSettings;
    final t = AppLocalizations.of(context)!;

    final activeSubtitleName = widget.currentSubtitleTrack?.title ??
        widget.currentSubtitleTrack?.language ??
        t.noActiveTrack;

    return Directionality(
      textDirection: Directionality.of(context),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        children: [
          PanelSummaryCard(
            icon: Symbols.subtitles_rounded,
            title: t.subtitleLabel,
            subtitle: (widget.showSubtitles && widget.currentSubtitleTrack != null)
                ? activeSubtitleName
                : null,
            trailing: Switch(
              value: widget.showSubtitles,
              onChanged: widget.onToggleSubtitles,
            ),
          ),
          if (widget.subtitleTracks.isNotEmpty) ...[
            PanelSectionTile(
              icon: Symbols.video_file_rounded,
              title: t.embeddedSubtitles,
              subtitle:
                  t.embeddedSubtitlesCount(widget.subtitleTracks.length),
              isOpen: _openSection == 1,
              onTap: () => _toggleSection(1),
              child: _buildEmbeddedTracksSection(cs, t),
            ),
          ],
          PanelSectionTile(
            icon: Symbols.folder_open_rounded,
            title: t.externalSubtitles,
            subtitle:
                widget.hasExternalSubtitle ? t.externalFile : t.none,
            isOpen: _openSection == 2,
            onTap: () => _toggleSection(2),
            child: _buildExternalSubtitleSection(t),
          ),
          PanelSectionTile(
            icon: Symbols.palette_rounded,
            title: t.appearance,
            subtitle: '${sub.fontSize.toInt()}px',
            isOpen: _openSection == 3,
            onTap: () => _toggleSection(3),
            child: _buildAppearanceSection(s, sub, cs, t),
          ),
          PanelSectionTile(
            icon: Symbols.open_with_rounded,
            title: t.position,
            subtitle:
                '${sub.bottomMargin.toInt()}px / ${sub.horizontalMargin.toInt()}px',
            isOpen: _openSection == 7,
            onTap: () => _toggleSection(7),
            child: _buildPositionSection(s, sub, cs, t),
          ),
          PanelSectionTile(
            icon: Symbols.timeline_rounded,
            title: t.sync,
            subtitle:
                '${widget.subtitleSync > 0 ? '+' : ''}${widget.subtitleSync.toStringAsFixed(1)}s',
            isOpen: _openSection == 4,
            onTap: () => _toggleSection(4),
            child: _buildSyncSection(cs, t),
          ),
          PanelSectionTile(
            icon: Symbols.text_fields_rounded,
            title: t.encoding,
            subtitle: s.subtitleEncoding,
            isOpen: _openSection == 5,
            onTap: () => _toggleSection(5),
            child: _buildEncodingSection(s),
          ),
          PanelSectionTile(
            icon: Symbols.tune_rounded,
            title: t.advancedOptions,
            subtitle: '',
            isOpen: _openSection == 6,
            onTap: () => _toggleSection(6),
            child: _buildAdvancedSection(s, t),
          ),
        ],
      ),
    );
  }

  Widget _buildEmbeddedTracksSection(ColorScheme cs, AppLocalizations t) {
    return Column(
      children: widget.subtitleTracks.asMap().entries.map((entry) {
        final index = entry.key;
        final track = entry.value;
        final name = track.title ??
            track.language ??
            t.subtitleTrackNumber(index + 1);
        final isActive = widget.currentSubtitleTrack == track;
        return ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          title: Text(name,
              style: TextStyle(
                  color: isActive ? cs.primary : Colors.white,
                  fontSize: 13)),
          trailing: isActive
              ? Icon(Symbols.check_rounded, color: cs.primary, size: 18)
              : null,
          onTap: () => widget.onTrackSelected(track),
        );
      }).toList(),
    );
  }

  Widget _buildExternalSubtitleSection(AppLocalizations t) {
    return Column(children: [
      ListTile(
        dense: true,
        leading: const Icon(Symbols.folder_open_rounded,
            color: Colors.white70, size: 18),
        title: Text(t.pickSubtitleFile,
            style: const TextStyle(color: Colors.white, fontSize: 13)),
        onTap: widget.onPickSubtitle,
      ),
      ListTile(
        dense: true,
        leading: const Icon(Icons.cloud_download_rounded,
            color: Colors.white70, size: 18),
        title: Text(t.searchOnlineSubtitles,
            style: const TextStyle(color: Colors.white, fontSize: 13)),
        onTap: () => _showOnlineSearch(context),
      ),
      if (widget.hasExternalSubtitle)
        ListTile(
          dense: true,
          leading: const Icon(Symbols.close_rounded,
              color: Colors.redAccent, size: 18),
          title: Text(t.removeExternalSubtitle,
              style: const TextStyle(
                  color: Colors.redAccent, fontSize: 13)),
          onTap: widget.onRemoveExternal,
        ),
    ]);
  }

  Widget _buildAppearanceSection(
      SettingsProvider s, SubtitleSettings sub, ColorScheme cs, AppLocalizations t) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PanelSlider(t.fontSize, sub.fontSize, 12, 80,
          (v) => s.updateSubtitleSettings(sub.copyWith(fontSize: v)), cs),
      const SizedBox(height: 14),
      SizedBox(
        height: 40,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: _fontList.length,
          itemBuilder: (_, i) {
            final (id, label, _) = _fontList[i];
            final displayLabel =
                label == 'System Default' ? t.systemDefaultFont : label;
            final sel = sub.fontFamily == id;
            return GestureDetector(
              onTap: () =>
                  s.updateSubtitleSettings(sub.copyWith(fontFamily: id)),
              child: Container(
                margin: const EdgeInsets.only(right: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: sel
                      ? cs.primary.withValues(alpha: 0.2)
                      : Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: sel ? cs.primary : Colors.white24,
                      width: sel ? 1.5 : 1),
                ),
                child: Text(displayLabel,
                    style: TextStyle(
                        color: sel ? cs.primary : Colors.white54,
                        fontSize: 11)),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 14),
      _ColorPickerRow(
          currentColor: sub.textColor,
          onColorChanged: (c) =>
              s.updateSubtitleSettings(sub.copyWith(textColor: c)),
          t: t),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(
            child: Text(t.textBackground,
                style: const TextStyle(
                    color: Colors.white70, fontSize: 12))),
        Switch(
          value: sub.bgOpacity > 0,
          onChanged: (v) => s.updateSubtitleSettings(
              sub.copyWith(bgOpacity: v ? 0.65 : 0.0)),
          activeColor: cs.primary,
        ),
      ]),
      if (sub.bgOpacity > 0) ...[
        const SizedBox(height: 6),
        _ColorPickerRow(
            currentColor: sub.bgColor,
            onColorChanged: (c) =>
                s.updateSubtitleSettings(sub.copyWith(bgColor: c)),
            t: t),
        const SizedBox(height: 6),
        PanelSlider(
            t.backgroundOpacity,
            sub.bgOpacity,
            0.1,
            1.0,
            (v) => s.updateSubtitleSettings(sub.copyWith(bgOpacity: v)),
            cs,
            display: (v) => '${(v * 100).toInt()}%'),
      ],
      const SizedBox(height: 14),
      SwitchListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: Text(t.italic,
            style: const TextStyle(color: Colors.white, fontSize: 13)),
        value: s.subtitleItalic,
        onChanged: s.setSubtitleItalic,
        activeColor: cs.primary,
      ),
    ]);
  }

  Widget _buildPositionSection(
      SettingsProvider s, SubtitleSettings sub, ColorScheme cs, AppLocalizations t) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PanelSlider(
          t.bottomMargin,
          sub.bottomMargin,
          0,
          300,
          (v) => s.updateSubtitleSettings(sub.copyWith(bottomMargin: v)),
          cs,
          display: (v) => '${v.toInt()} px'),
      const SizedBox(height: 14),
      PanelSlider(
          t.horizontalMargin,
          sub.horizontalMargin,
          0,
          120,
          (v) => s.updateSubtitleSettings(sub.copyWith(horizontalMargin: v)),
          cs,
          display: (v) => '${v.toInt()} px'),
    ]);
  }

  Widget _buildSyncSection(ColorScheme cs, AppLocalizations t) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      PanelSlider(
          t.subtitleDelay,
          widget.subtitleSync,
          -5.0,
          5.0,
          widget.onSyncChanged,
          cs,
          display: (v) =>
              '${v > 0 ? '+' : ''}${v.toStringAsFixed(1)} s'),
      const SizedBox(height: 6),
      Text(t.subtitleDelayHelp,
          style: TextStyle(
              color: Colors.white.withValues(alpha: 0.4), fontSize: 11)),
    ]);
  }

  Widget _buildEncodingSection(SettingsProvider s) {
    const encodings = ['UTF-8', 'UTF-16', 'Windows-1256', 'ISO-8859-6'];
    return Column(
      children: encodings.map((enc) {
        final sel = s.subtitleEncoding == enc;
        return ListTile(
          dense: true,
          title: Text(enc,
              style: TextStyle(
                  color: sel
                      ? Theme.of(context).colorScheme.primary
                      : Colors.white,
                  fontSize: 13)),
          trailing: sel
              ? Icon(Symbols.check_rounded,
                  color: Theme.of(context).colorScheme.primary, size: 18)
              : null,
          onTap: () => s.setSubtitleEncoding(enc),
        );
      }).toList(),
    );
  }

  Widget _buildAdvancedSection(SettingsProvider s, AppLocalizations t) {
    return SwitchListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(t.saveAsDefault,
          style: const TextStyle(color: Colors.white, fontSize: 13)),
      subtitle: Text(t.saveAsDefaultDesc,
          style: const TextStyle(color: Colors.white38, fontSize: 11)),
      value: s.rememberPosition,
      onChanged: s.setRememberPosition,
      activeColor: Theme.of(context).colorScheme.primary,
    );
  }
}

class _ColorPickerRow extends StatelessWidget {
  final Color currentColor;
  final ValueChanged<Color> onColorChanged;
  final AppLocalizations t;

  const _ColorPickerRow({
    required this.currentColor,
    required this.onColorChanged,
    required this.t,
  });

  static const _colors = [
    Colors.white,
    Colors.yellow,
    Color(0xFFFFE680),
    Color(0xFF80FF80),
    Color(0xFF80D4FF),
    Color(0xFFFFB3B3)
  ];

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      ..._colors.map((c) => GestureDetector(
            onTap: () => onColorChanged(c),
            child: Container(
              margin: const EdgeInsets.only(right: 6),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(
                      color:
                          currentColor.toARGB32() == c.toARGB32()
                              ? Colors.white
                              : Colors.white30,
                      width: currentColor.toARGB32() == c.toARGB32()
                          ? 2.5
                          : 1)),
            ),
          )),
      const SizedBox(width: 6),
      GestureDetector(
        onTap: () async {
          final picked = await showColorPickerDialog(context, currentColor,
              title: Text(t.pickColor,
                  style: const TextStyle(fontWeight: FontWeight.bold)));
          onColorChanged(picked);
        },
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white38),
              gradient: const SweepGradient(colors: [
                Colors.red,
                Colors.yellow,
                Colors.green,
                Colors.cyan,
                Colors.blue,
                Colors.purple,
                Colors.red
              ])),
          child: const Icon(Icons.add_rounded, color: Colors.white, size: 16),
        ),
      ),
    ]);
  }
}

// ───────── color adjustment panel ─────────

class ColorAdjustmentPanel extends StatefulWidget {
  final double brightness, contrast, saturation, hue, gamma;
  final Function(String type, double value) onChanged;
  final VoidCallback onReset;
  final VoidCallback onClose;

  const ColorAdjustmentPanel({
    super.key,
    required this.brightness,
    required this.contrast,
    required this.saturation,
    required this.hue,
    required this.gamma,
    required this.onChanged,
    required this.onReset,
    required this.onClose,
  });

  @override
  State<ColorAdjustmentPanel> createState() => _ColorAdjustmentPanelState();
}

class _ColorAdjustmentPanelState extends State<ColorAdjustmentPanel> {
  late double _brightness;
  late double _contrast;
  late double _saturation;
  late double _hue;
  late double _gamma;

  @override
  void initState() {
    super.initState();
    _brightness = widget.brightness;
    _contrast   = widget.contrast;
    _saturation = widget.saturation;
    _hue        = widget.hue;
    _gamma      = widget.gamma;
  }

  void _onChange(String type, double value) {
    setState(() {
      switch (type) {
        case 'brightness': _brightness = value; break;
        case 'contrast':   _contrast   = value; break;
        case 'saturation': _saturation = value; break;
        case 'hue':        _hue        = value; break;
        case 'gamma':      _gamma      = value; break;
      }
    });
    widget.onChanged(type, value);
  }

  void _onReset() {
    setState(() {
      _brightness = 0;
      _contrast   = 0;
      _saturation = 0;
      _hue        = 0;
      _gamma      = 0;
    });
    widget.onReset();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context)!;

    return Directionality(
      // بقيت الواجهة بنفس الجهة دائماً (بلا مرآة)، مطابقة لباقي شاشة المشغل.
      textDirection: TextDirection.ltr,
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.88),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cs.primary.withOpacity(0.4), width: 1),
            boxShadow: const [
              BoxShadow(color: Colors.black54, blurRadius: 16, spreadRadius: 2)
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                    onPressed: widget.onClose,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  Text(
                    t.colorAdjustmentTitle,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh, color: Colors.white70, size: 20),
                    onPressed: _onReset,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _Slider(t.brightness, _brightness, cs.primary, (v) => _onChange('brightness', v)),
              _Slider(t.contrast,   _contrast,   cs.primary, (v) => _onChange('contrast',   v)),
              _Slider(t.saturation, _saturation, cs.primary, (v) => _onChange('saturation', v)),
              _Slider(t.hue,        _hue,        cs.primary, (v) => _onChange('hue',        v)),
              _Slider('Gamma',      _gamma,      cs.primary, (v) => _onChange('gamma',      v)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Slider extends StatelessWidget {
  final String label;
  final double value;
  final Color color;
  final ValueChanged<double> onChanged;

  const _Slider(this.label, this.value, this.color, this.onChanged);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(label,
                style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 3,
                thumbShape:
                    const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape:
                    const RoundSliderOverlayShape(overlayRadius: 16),
                activeTrackColor: color,
                inactiveTrackColor: Colors.white24,
                thumbColor: color,
                overlayColor: color.withOpacity(0.2),
              ),
              child: Slider(
                value: value.clamp(-100.0, 100.0),
                min: -100,
                max: 100,
                onChanged: onChanged,
              ),
            ),
          ),
          SizedBox(
            width: 34,
            child: Text(
              value.toInt().toString(),
              style: TextStyle(
                  color: value != 0 ? color : Colors.white38,
                  fontSize: 11,
                  fontWeight: FontWeight.bold),
              textAlign: TextAlign.left,
            ),
          ),
        ],
      ),
    );
  }
}
