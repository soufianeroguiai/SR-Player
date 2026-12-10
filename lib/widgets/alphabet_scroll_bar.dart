import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AlphabetIndexedScroll extends StatefulWidget {
  final List<String> titles;
  final Widget Function(BuildContext context, ScrollController controller,
      Key? Function(int) keyFor) builder;
  final double topInset;
  final double bottomInset;
  final bool enabled;

  const AlphabetIndexedScroll({
    super.key,
    required this.titles,
    required this.builder,
    this.topInset = 8,
    this.bottomInset = 100,
    this.enabled = true,
  });

  static String labelOf(String title) {
    final t = title.trim();
    if (t.isEmpty) return '#';
    var ch = String.fromCharCode(t.runes.first);
    if ('أإآٱ'.contains(ch)) ch = 'ا';
    if (ch == 'ى') ch = 'ي';
    final up = ch.toUpperCase();
    final c = up.runes.first;
    final isLetter = (c >= 0x41 && c <= 0x5A) ||
        (c >= 0xC0 && c <= 0x24F) ||
        (c >= 0x621 && c <= 0x64A);
    return isLetter ? up : '#';
  }

  @override
  State<AlphabetIndexedScroll> createState() => _AlphabetIndexedScrollState();
}

class _AlphabetIndexedScrollState extends State<AlphabetIndexedScroll> {
  static const double _handleW = 20;
  static const double _handleH = 56;
  static const double _bubbleSize = 64;

  final ScrollController _controller = ScrollController();
  Timer? _hideTimer;
  bool _visible = false;
  bool _dragging = false;
  String _letter = '';
  double _dragFrac = 0;
  double _track = 1;

  List<String> _uniqueLetters = const [];
  Map<String, int> _letterToIndex = const {};

  @override
  void initState() {
    super.initState();
    _rebuildLetterIndex();
    _controller.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant AlphabetIndexedScroll old) {
    super.didUpdateWidget(old);
    if (!identical(old.titles, widget.titles)) {
      _rebuildLetterIndex();
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller.removeListener(_onScroll);
    _controller.dispose();
    super.dispose();
  }

  void _rebuildLetterIndex() {
    final letters = <String>[];
    final map = <String, int>{};
    for (var i = 0; i < widget.titles.length; i++) {
      final letter = AlphabetIndexedScroll.labelOf(widget.titles[i]);
      if (!map.containsKey(letter)) {
        map[letter] = i;
        letters.add(letter);
      }
    }
    _uniqueLetters = letters;
    _letterToIndex = map;
  }

  bool get _scrollable =>
      _controller.hasClients &&
      _controller.position.hasContentDimensions &&
      _controller.position.maxScrollExtent > 1;

  double get _frac {
    if (!_scrollable) return 0;
    final p = _controller.position;
    return (p.pixels / p.maxScrollExtent).clamp(0.0, 1.0).toDouble();
  }

  void _onScroll() {
    if (!_scrollable) return;
    if (!_visible && mounted) setState(() => _visible = true);
    _scheduleHide();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    if (_dragging) return;
    _hideTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted && !_dragging) setState(() => _visible = false);
    });
  }

  String _letterAtFrac(double f) {
    if (_uniqueLetters.isEmpty) return '';
    final idx =
        (f * (_uniqueLetters.length - 1)).round().clamp(0, _uniqueLetters.length - 1);
    return _uniqueLetters[idx];
  }

  void _dragStart() {
    _hideTimer?.cancel();
    _dragFrac = _frac;
    HapticFeedback.selectionClick();
    setState(() {
      _dragging = true;
      _visible = true;
      _letter = _letterAtFrac(_dragFrac);
    });
  }

  void _dragUpdate(double dy) {
    if (!_scrollable) return;
    _dragFrac = (_dragFrac + dy / _track).clamp(0.0, 1.0).toDouble();
    final letter = _letterAtFrac(_dragFrac);
    final targetIdx = _letterToIndex[letter];
    if (targetIdx != null && widget.titles.length > 1) {
      final maxScroll = _controller.position.maxScrollExtent;
      if (maxScroll > 0) {
        final targetFrac = targetIdx / (widget.titles.length - 1);
        _controller.jumpTo(targetFrac * maxScroll);
      }
    }
    if (letter != _letter) {
      HapticFeedback.selectionClick();
      setState(() => _letter = letter);
    }
  }

  void _dragEnd() {
    setState(() => _dragging = false);
    _scheduleHide();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final scaleAlignment =
        AlignmentDirectional.centerEnd.resolve(Directionality.of(context));
    final list = widget.builder(context, _controller, (_) => null);
    if (!widget.enabled || widget.titles.length < 2) return list;

    final show = _visible || _dragging;

    return Stack(
      children: [
        list,
        PositionedDirectional(
          end: 2,
          top: widget.topInset,
          bottom: widget.bottomInset,
          width: _handleW + 8,
          child: LayoutBuilder(builder: (context, box) {
            _track = (box.maxHeight - _handleH).clamp(1.0, double.infinity);
            return AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final y = _frac * _track;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    PositionedDirectional(
                      end: 0,
                      top: y - (_bubbleSize - _handleH) / 2,
                      child: IgnorePointer(
                        ignoring: !show,
                        child: AnimatedOpacity(
                          opacity: show ? 1 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: SizedBox(
                            width: _handleW + 8,
                            height: _bubbleSize,
                            child: OverflowBox(
                              alignment: AlignmentDirectional.centerEnd,
                              minWidth: 0,
                              maxWidth: 200,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IgnorePointer(
                                    child: AnimatedScale(
                                      scale: _dragging ? 1 : 0.4,
                                      alignment: scaleAlignment,
                                      duration: const Duration(
                                          milliseconds: 160),
                                      curve: Curves.easeOutBack,
                                      child: AnimatedOpacity(
                                        opacity: _dragging ? 1 : 0,
                                        duration: const Duration(
                                            milliseconds: 120),
                                        child: Container(
                                          width: _bubbleSize,
                                          height: _bubbleSize,
                                          margin: const EdgeInsetsDirectional
                                              .only(end: 10),
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: cs.primaryContainer,
                                            borderRadius:
                                                const BorderRadiusDirectional
                                                    .only(
                                              topStart: Radius.circular(22),
                                              bottomStart: Radius.circular(22),
                                              topEnd: Radius.circular(22),
                                              bottomEnd: Radius.circular(8),
                                            ),
                                            boxShadow: const [
                                              BoxShadow(
                                                  color: Color(0x40000000),
                                                  blurRadius: 10,
                                                  offset: Offset(0, 3)),
                                            ],
                                          ),
                                          child: Text(
                                            _letter,
                                            style: TextStyle(
                                              fontSize: 32,
                                              height: 1,
                                              fontWeight: FontWeight.w700,
                                              color: cs.onPrimaryContainer,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onVerticalDragStart: (_) => _dragStart(),
                                    onVerticalDragUpdate: (d) =>
                                        _dragUpdate(d.delta.dy),
                                    onVerticalDragEnd: (_) => _dragEnd(),
                                    onVerticalDragCancel: _dragEnd,
                                    child: SizedBox(
                                      width: _handleW + 8,
                                      height: _handleH,
                                      child: Center(
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                              milliseconds: 150),
                                          width: _dragging ? _handleW : 12,
                                          height: _handleH,
                                          decoration: BoxDecoration(
                                            color: cs.primary,
                                            borderRadius:
                                                BorderRadius.circular(
                                                    _handleW / 2),
                                            boxShadow: const [
                                              BoxShadow(
                                                  color: Color(0x33000000),
                                                  blurRadius: 6,
                                                  offset: Offset(0, 2)),
                                            ],
                                          ),
                                          child: _dragging
                                              ? Icon(
                                                  Icons.unfold_more_rounded,
                                                  size: 16,
                                                  color: cs.onPrimary)
                                              : null,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          }),
        ),
      ],
    );
  }
}