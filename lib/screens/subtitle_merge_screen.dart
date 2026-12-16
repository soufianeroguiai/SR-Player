import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import '../l10n/stream_strings.dart';
import '../providers/settings_provider.dart';
import '../services/subtitle_encodings.dart';
import '../services/subtitle_merge_service.dart';
import '../services/subtitle_service.dart';
import '../widgets/expressive_header.dart';

class SubtitleMergeScreen extends StatefulWidget {
  final String path;
  final String name;
  const SubtitleMergeScreen({super.key, required this.path, required this.name});

  @override
  State<SubtitleMergeScreen> createState() => _SubtitleMergeScreenState();
}

class _SubtitleMergeScreenState extends State<SubtitleMergeScreen> {
  static const _langs = ['ara', 'eng', 'fra'];

  String? _subPath;
  String _encoding = 'UTF-8';
  List<SubtitleEntry> _entries = [];
  double _offsetSec = 0;
  bool _burn = false;
  int _langIdx = 0;
  bool _loading = false;
  bool _merging = false;

  @override
  void initState() {
    super.initState();
    final st = context.read<SettingsProvider>();
    _encoding = st.subtitleEncoding;
    if (st.externalSubtitlesEnabled) {
      final found = SubtitleService.findSrt(widget.path,
          extraFolder: st.subtitleFolder);
      if (found != null) {
        _subPath = found;
        _reload();
      }
    }
  }

  Future<void> _reload() async {
    final path = _subPath;
    if (path == null) return;
    setState(() => _loading = true);
    final settings = context.read<SettingsProvider>().subtitleSettings;
    final entries = await SubtitleMergeService.parse(path, _encoding, settings);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _loading = false;
    });
  }

  Future<void> _pick() async {
    final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['srt', 'SRT', 'ssa', 'ass']);
    if (result.isEmpty) return;
    final path = result.first.path;
    if (path == null) return;
    setState(() => _subPath = path);
    await _reload();
  }

  Future<void> _merge() async {
    if (_merging || _entries.isEmpty) return;
    final s = StreamStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _merging = true);
    final ok = await SubtitleMergeService.merge(
      videoPath: widget.path,
      videoName: widget.name,
      entries: _entries,
      offset: Duration(milliseconds: (_offsetSec * 1000).round()),
      burnIn: _burn,
      lang: _langs[_langIdx],
    );
    if (!mounted) return;
    setState(() => _merging = false);
    messenger.showSnackBar(
        SnackBar(content: Text(ok ? s.mergeDone : s.mergeFailed)));
  }

  Widget _card(ColorScheme cs, {required Widget child, EdgeInsets? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(28),
      ),
      child: child,
    );
  }

  Widget _iconBox(IconData icon, Color bg, Color fg) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Icon(icon, size: 23, color: fg),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = StreamStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final subName = _subPath?.split('/').last;
    final canMerge = _entries.isNotEmpty && !_merging;

    return PopScope(
      canPop: !_merging,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                ExpressiveHeader(title: s.menuMergeSubs),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      // الفيديو
                      _card(
                        cs,
                        child: Row(children: [
                          _iconBox(Symbols.movie_rounded,
                              cs.tertiaryContainer, cs.onTertiaryContainer),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(widget.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    color: cs.onSurface,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600)),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 12),

                      // الترجمة
                      _card(
                        cs,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              _iconBox(Symbols.subtitles_rounded,
                                  cs.primaryContainer, cs.onPrimaryContainer),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Text(subName ?? s.noSubtitle,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: cs.onSurface, fontSize: 14.5)),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.tonal(
                                onPressed: _merging ? null : _pick,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 40),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18),
                                  shape: const StadiumBorder(),
                                ),
                                child: Text(s.pickSubtitle),
                              ),
                            ]),
                            if (_subPath != null) ...[
                              const SizedBox(height: 14),
                              Row(children: [
                                Text(s.encodingLabel,
                                    style: TextStyle(
                                        color: cs.onSurfaceVariant,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(width: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16),
                                  decoration: BoxDecoration(
                                    color: cs.secondaryContainer,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      borderRadius: BorderRadius.circular(20),
                                      dropdownColor: cs.surfaceContainerHigh,
                                      style: TextStyle(
                                          color: cs.onSecondaryContainer,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 14),
                                      value: SubtitleEncodings.supportedNames
                                              .contains(_encoding)
                                          ? _encoding
                                          : 'UTF-8',
                                      items: [
                                        for (final e
                                            in SubtitleEncodings.supportedNames)
                                          DropdownMenuItem(
                                              value: e,
                                              child: Text(e,
                                                  style: TextStyle(
                                                      color: cs.onSurface))),
                                      ],
                                      onChanged: (v) {
                                        if (v == null) return;
                                        setState(() => _encoding = v);
                                        _reload();
                                      },
                                    ),
                                  ),
                                ),
                              ]),
                              const SizedBox(height: 12),
                              if (_loading)
                                const ClipRRect(
                                  borderRadius:
                                      BorderRadius.all(Radius.circular(8)),
                                  child: LinearProgressIndicator(minHeight: 6),
                                )
                              else if (_entries.isEmpty)
                                Text(s.previewEmpty,
                                    style: tt.bodySmall
                                        ?.copyWith(color: cs.error))
                              else
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (final e in _entries.take(3))
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 2),
                                          child: Text(
                                              e.text.replaceAll('\n', ' '),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: tt.bodyMedium),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // التأخير
                      _card(
                        cs,
                        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                        child: Row(children: [
                          _iconBox(Symbols.timer_rounded,
                              cs.secondaryContainer, cs.onSecondaryContainer),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(s.delayLabel,
                                style: TextStyle(
                                    color: cs.onSurface,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600)),
                          ),
                          IconButton.filledTonal(
                            icon: const Icon(Symbols.remove_rounded),
                            onPressed: () => setState(() => _offsetSec -= 0.5),
                          ),
                          SizedBox(
                            width: 68,
                            child: Text(
                              '${_offsetSec >= 0 ? '+' : ''}${_offsetSec.toStringAsFixed(1)}s',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                  color: cs.primary,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                          IconButton.filledTonal(
                            icon: const Icon(Symbols.add_rounded),
                            onPressed: () => setState(() => _offsetSec += 0.5),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 12),

                      // النمط واللغة
                      _card(
                        cs,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SegmentedButton<bool>(
                              showSelectedIcon: false,
                              segments: [
                                ButtonSegment(
                                    value: false, label: Text(s.modeSoft)),
                                ButtonSegment(
                                    value: true, label: Text(s.modeBurn)),
                              ],
                              selected: {_burn},
                              onSelectionChanged: (v) =>
                                  setState(() => _burn = v.first),
                            ),
                            const SizedBox(height: 10),
                            Padding(
                              padding:
                                  const EdgeInsetsDirectional.only(start: 4),
                              child: Text(_burn ? s.modeBurnHint : s.modeSoftHint,
                                  style: tt.bodySmall
                                      ?.copyWith(color: cs.onSurfaceVariant)),
                            ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeInOut,
                              alignment: Alignment.topCenter,
                              child: _burn
                                  ? const SizedBox(width: double.infinity)
                                  : Padding(
                                      padding: const EdgeInsets.only(top: 14),
                                      child: Row(children: [
                                        Text(s.langLabel,
                                            style: TextStyle(
                                                color: cs.onSurfaceVariant,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w600)),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: SegmentedButton<int>(
                                            showSelectedIcon: false,
                                            segments: [
                                              ButtonSegment(
                                                  value: 0,
                                                  label: Text(s.langAr)),
                                              const ButtonSegment(
                                                  value: 1,
                                                  label: Text('English')),
                                              const ButtonSegment(
                                                  value: 2,
                                                  label: Text('Français')),
                                            ],
                                            selected: {_langIdx},
                                            onSelectionChanged: (v) => setState(
                                                () => _langIdx = v.first),
                                          ),
                                        ),
                                      ]),
                                    ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: canMerge ? _merge : null,
                        icon: const Icon(Symbols.merge_type_rounded),
                        label: Text(s.mergeAction),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                              fontSize: 15.5, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_merging)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: Material(
                      color: cs.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(28),
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 160,
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.all(Radius.circular(8)),
                                child: LinearProgressIndicator(minHeight: 6),
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(s.clipExporting,
                                style: TextStyle(
                                    color: cs.onSurface,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
