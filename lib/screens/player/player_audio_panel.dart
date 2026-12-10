import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/equalizer_service.dart';
import '../../services/player_control_service.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/stream_strings.dart';
import 'player_panel_kit.dart';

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