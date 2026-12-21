import '../widgets/expressive_header.dart';
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart' hide Playlist;
import 'package:media_kit_video/media_kit_video.dart';
import 'package:provider/provider.dart';
import '../l10n/stream_strings.dart';
import '../providers/music_provider.dart';
import '../services/audio_tools.dart';
import '../services/clip_export_service.dart';

/// video: قص فيديو · gif: استخراج GIF · audio: قص أغنية أو تحويل فيديو إلى
/// موسيقى · ringtone: قص جزء من أغنية وتعيينه نغمة رنين/إشعار/منبّه.
enum ClipMode { video, gif, audio, ringtone }

/// شاشة معاينة وقص: تعاين الملف، تختار نقطتين (بداية ونهاية)، ثم تحفظ.
class ClipEditorScreen extends StatefulWidget {
  final String path;
  final String name;
  final ClipMode mode;

  /// المصدر ملف صوتي (أغنية) لا فيديو: لا نعرض الفيديو وننسخ الصوت دون
  /// إعادة ترميز متى أمكن.
  final bool sourceIsAudio;

  const ClipEditorScreen({
    super.key,
    required this.path,
    required this.name,
    required this.mode,
    this.sourceIsAudio = false,
  });

  @override
  State<ClipEditorScreen> createState() => _ClipEditorScreenState();
}

class _ClipEditorScreenState extends State<ClipEditorScreen> {
  static const double _minMs = 300;
  static const _gifFps = [8, 12, 15];
  static const _gifWidths = [320, 480, 640];
  static const _kbps = [128, 192, 256];
  static const _ringKinds = ['ringtone', 'notification', 'alarm'];

  late final Player _player;
  late final VideoController _vc;
  final List<StreamSubscription> _subs = [];

  double _durMs = 0;
  double _posMs = 0;
  bool _playing = false;
  bool _ready = false;
  RangeValues _range = const RangeValues(0, 1);
  bool _accurate = false;
  int _gifQuality = 1;
  int _kbpsIdx = 1;
  int _ringIdx = 0;
  bool _exporting = false;

  ClipMode get _mode => widget.mode;
  bool get _audioOut => _mode == ClipMode.audio || _mode == ClipMode.ringtone;
  double get _maxMs => switch (_mode) {
        ClipMode.gif => 15000,
        ClipMode.ringtone => 40000,
        _ => double.infinity,
      };

  @override
  void initState() {
    super.initState();
    _player = Player();
    _vc = VideoController(_player);
    _subs.add(_player.stream.duration.listen((d) {
      final ms = d.inMilliseconds.toDouble();
      if (ms <= 0 || !mounted) return;
      setState(() {
        _durMs = ms;
        if (!_ready) {
          _ready = true;
          final end = switch (_mode) {
            ClipMode.gif => math.min(ms, 5000.0),
            ClipMode.ringtone => math.min(ms, 30000.0),
            _ => ms,
          };
          _range = RangeValues(0, end);
        }
      });
    }));
    _subs.add(_player.stream.position.listen((p) {
      if (!mounted) return;
      _posMs = p.inMilliseconds.toDouble();
      // أثناء المعاينة: نكرر المقطع المحدد
      if (_playing && _ready && _posMs >= _range.end) {
        _player.seek(Duration(milliseconds: _range.start.round()));
      }
      setState(() {});
    }));
    _subs.add(_player.stream.playing.listen((v) {
      if (!mounted) return;
      setState(() => _playing = v);
    }));
    _player.open(Media(widget.path), play: false);
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  String _fmt(double ms) {
    final total = ms.round();
    final h = total ~/ 3600000;
    final m = (total % 3600000) ~/ 60000;
    final s = (total % 60000) ~/ 1000;
    final t = (total % 1000) ~/ 100;
    final mm = h > 0 ? m.toString().padLeft(2, '0') : m.toString();
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss.$t' : '$mm:$ss.$t';
  }

  void _seek(double ms) =>
      _player.seek(Duration(milliseconds: ms.clamp(0, _durMs).round()));

  void _togglePlay() {
    if (_playing) {
      _player.pause();
      return;
    }
    if (_posMs < _range.start || _posMs >= _range.end - 50) {
      _seek(_range.start);
    }
    _player.play();
  }

  void _onRange(RangeValues v) {
    var s = v.start, e = v.end;
    final startMoved = s != _range.start;
    if (e - s < _minMs) {
      if (startMoved) {
        s = math.max(0, e - _minMs);
      } else {
        e = math.min(_durMs, s + _minMs);
      }
    }
    if (e - s > _maxMs) {
      if (startMoved) {
        e = s + _maxMs;
      } else {
        s = e - _maxMs;
      }
    }
    setState(() => _range = RangeValues(s, e));
    _seek(startMoved ? s : e); // معاينة عند المقبض المتحرك
  }

  void _setStartHere() {
    final s = _posMs.clamp(0, _durMs - _minMs).toDouble();
    var e = _range.end;
    if (e - s < _minMs) e = math.min(_durMs, s + _minMs);
    if (e - s > _maxMs) e = s + _maxMs;
    setState(() => _range = RangeValues(s, e));
  }

  void _setEndHere() {
    final e = _posMs.clamp(_minMs, _durMs).toDouble();
    var s = _range.start;
    if (e - s < _minMs) s = math.max(0, e - _minMs);
    if (e - s > _maxMs) s = e - _maxMs;
    setState(() => _range = RangeValues(s, e));
  }

  Future<void> _askWriteSettings(StreamStrings s) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.permTitle),
        content: Text(s.permBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(s.openSettings)),
        ],
      ),
    );
    if (go == true) await AudioTools.requestWriteSettings();
  }

  Future<void> _export() async {
    if (_exporting || !_ready) return;
    final s = StreamStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);

    if (_mode == ClipMode.ringtone && !await AudioTools.canWriteSettings()) {
      if (mounted) await _askWriteSettings(s);
      return;
    }

    _player.pause();
    setState(() => _exporting = true);
    final start = Duration(milliseconds: _range.start.round());
    final len = Duration(milliseconds: (_range.end - _range.start).round());
    var ok = false;
    var message = s.clipFailed;

    try {
      if (_mode == ClipMode.video || _mode == ClipMode.gif) {
        final gif = _mode == ClipMode.gif;
        ok = await ClipExportService.export(
          input: widget.path,
          name: widget.name,
          start: start,
          length: len,
          gif: gif,
          gifFps: _gifFps[_gifQuality],
          gifWidth: _gifWidths[_gifQuality],
          accurate: _accurate,
        );
        message = ok ? (gif ? s.clipSavedGif : s.clipSavedVideo) : s.clipFailed;
      } else {
        final cut = await ClipExportService.cutAudio(
          input: widget.path,
          start: start,
          length: len,
          kbps: _kbps[_kbpsIdx],
          preferCopy: widget.sourceIsAudio,
        );
        if (cut != null) {
          final isRing = _mode == ClipMode.ringtone;
          final kind = isRing ? _ringKinds[_ringIdx] : 'music';
          final folder = switch (kind) {
            'ringtone' => 'Ringtones',
            'notification' => 'Notifications',
            'alarm' => 'Alarms',
            _ => 'Music/SR Player',
          };
          final ts = DateTime.now().millisecondsSinceEpoch % 100000;
          final suffix = isRing ? 'ring' : (widget.sourceIsAudio ? 'cut' : 'audio');
          final fileName =
              '${ClipExportService.safeBase(widget.name)}_${suffix}_$ts.${cut.ext}';
          final uri = await AudioTools.saveToStore(
            path: cut.path,
            displayName: fileName,
            mime: ClipExportService.audioMime(cut.ext),
            folder: folder,
            kind: kind,
          );
          try {
            await File(cut.path).delete();
          } catch (_) {}
          if (uri != null) {
            ok = isRing ? await AudioTools.setDefaultRingtone(uri, kind) : true;
          }
          message = ok
              ? (isRing ? s.ringtoneDone : s.savedToMusic)
              : (isRing ? s.ringtoneFailed : s.clipFailed);
        }
      }
    } catch (_) {
      ok = false;
    }

    if (!mounted) return;
    setState(() => _exporting = false);
    if (ok && _mode == ClipMode.audio) {
      try {
        unawaited(context.read<MusicProvider>().scan());
      } catch (_) {}
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  String _title(StreamStrings s) => switch (_mode) {
        ClipMode.video => s.menuCut,
        ClipMode.gif => s.menuGif,
        ClipMode.audio => widget.sourceIsAudio ? s.menuTrimAudio : s.menuToMusic,
        ClipMode.ringtone => s.menuRingtone,
      };

  String _exportLabel(StreamStrings s) => switch (_mode) {
        ClipMode.video || ClipMode.gif => s.saveToGallery,
        ClipMode.audio => s.saveToMusic,
        ClipMode.ringtone => s.setAs(_ringKinds[_ringIdx]),
      };

  IconData get _exportIcon => switch (_mode) {
        ClipMode.video => Icons.content_cut_rounded,
        ClipMode.gif => Icons.gif_box_rounded,
        ClipMode.audio => Icons.library_music_rounded,
        ClipMode.ringtone => Icons.notifications_active_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final s = StreamStrings.of(context);
    final cs = Theme.of(context).colorScheme;
    final lenMs = _range.end - _range.start;
    final maxPos = math.max(_durMs, 1.0);
    final showVideo = !widget.sourceIsAudio;

    final hint = switch (_mode) {
      ClipMode.gif => s.gifMaxHint,
      ClipMode.ringtone => s.ringtoneHint,
      _ => '',
    };

    return PopScope(
      canPop: !_exporting,
      child: Scaffold(
        appBar: ExpressiveAppBar(title: _title(s)),
        body: Stack(
          children: [
            SafeArea(
              child: Column(
                children: [
                  // ── المعاينة ──
                  Expanded(
                    child: Container(
                      color: Colors.black,
                      width: double.infinity,
                      child: GestureDetector(
                        onTap: _togglePlay,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (showVideo)
                              Video(controller: _vc, controls: NoVideoControls)
                            else
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.music_note_rounded,
                                      size: 96, color: Colors.white24),
                                  const SizedBox(height: 12),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 32),
                                    child: Text(widget.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 15)),
                                  ),
                                ],
                              ),
                            if (!_playing)
                              Positioned(
                                bottom: showVideo ? null : 24,
                                child: Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                  child: const Icon(Icons.play_arrow_rounded,
                                      size: 40, color: Colors.white),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // ── أدوات التحكم ──
                  ConstrainedBox(
                    constraints: BoxConstraints(
                        maxHeight: MediaQuery.of(context).size.height * 0.55),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(children: [
                            Text(_fmt(_posMs),
                                style: Theme.of(context).textTheme.labelMedium),
                            Expanded(
                              child: Slider(
                                value: _posMs.clamp(0, maxPos).toDouble(),
                                max: maxPos,
                                onChanged: _ready ? _seek : null,
                              ),
                            ),
                            Text(_fmt(_durMs),
                                style: Theme.of(context).textTheme.labelMedium),
                          ]),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.replay_5_rounded),
                                onPressed: () => _seek(_posMs - 5000),
                              ),
                              IconButton.filled(
                                iconSize: 32,
                                icon: Icon(_playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded),
                                onPressed: _ready ? _togglePlay : null,
                              ),
                              IconButton(
                                icon: const Icon(Icons.forward_5_rounded),
                                onPressed: () => _seek(_posMs + 5000),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          RangeSlider(
                            values: RangeValues(
                              _range.start.clamp(0, maxPos).toDouble(),
                              _range.end.clamp(0, maxPos).toDouble(),
                            ),
                            max: maxPos,
                            onChanged: _ready ? _onRange : null,
                          ),
                          Row(children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: _ready ? _setStartHere : null,
                                icon: const Icon(Icons.flag_rounded, size: 18),
                                label: Text(
                                    '${s.setStartHere}\n${_fmt(_range.start)}',
                                    textAlign: TextAlign.center),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                onPressed: _ready ? _setEndHere : null,
                                icon: const Icon(Icons.sports_score_rounded,
                                    size: 18),
                                label: Text(
                                    '${s.setEndHere}\n${_fmt(_range.end)}',
                                    textAlign: TextAlign.center),
                              ),
                            ),
                          ]),
                          const SizedBox(height: 8),
                          Center(
                            child: Text(
                              '${s.lengthLabel}: ${_fmt(lenMs)}'
                              '${hint.isEmpty ? '' : '  ·  $hint'}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ),
                          const SizedBox(height: 8),

                          // ── خيارات حسب الوضع ──
                          if (_mode == ClipMode.gif)
                            _optionRow(
                                s.gifQuality,
                                [s.qLow, s.qMid, s.qHigh],
                                _gifQuality,
                                (v) => setState(() => _gifQuality = v))
                          else if (_mode == ClipMode.video)
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(s.accurateCut),
                              subtitle: Text(s.accurateHint),
                              value: _accurate,
                              onChanged: (v) => setState(() => _accurate = v),
                            )
                          else if (_mode == ClipMode.audio && !widget.sourceIsAudio)
                            _optionRow(s.audioQuality, const ['128k', '192k', '256k'],
                                _kbpsIdx, (v) => setState(() => _kbpsIdx = v))
                          else if (_mode == ClipMode.ringtone)
                            _optionRow(
                                '',
                                [s.typeRingtone, s.typeNotification, s.typeAlarm],
                                _ringIdx,
                                (v) => setState(() => _ringIdx = v)),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            onPressed: _ready && !_exporting ? _export : null,
                            icon: Icon(_exportIcon),
                            label: Text(_exportLabel(s)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_exporting)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                                width: 160, child: LinearProgressIndicator()),
                            const SizedBox(height: 16),
                            Text(s.clipExporting),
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

  Widget _optionRow(
      String label, List<String> items, int selected, ValueChanged<int> onChanged) {
    return Row(children: [
      if (label.isNotEmpty) ...[Text(label), const SizedBox(width: 12)],
      Expanded(
        child: SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            for (var i = 0; i < items.length; i++)
              ButtonSegment(value: i, label: Text(items[i])),
          ],
          selected: {selected},
          onSelectionChanged: (v) => onChanged(v.first),
        ),
      ),
    ]);
  }
}
