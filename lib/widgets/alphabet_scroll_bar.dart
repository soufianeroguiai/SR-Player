import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// قائمة قابلة للتمرير مع شريط حروف جانبي للقفز السريع (A-Z / أ-ي / #).
///
/// - الحروف تُستخرج من عناوين العناصر نفسها بترتيب ظهورها.
/// - مع الترتيب حسب الاسم: الحروف بترتيب القائمة. مع ترتيب آخر (تاريخ/حجم/
///   مدة): تُعرض الحروف مرتبة أبجدياً وتقفز لأول عنصر يبدأ بالحرف.
/// - [builder] يستلم الـ controller ودالة [keyFor] التي تُلفّ بها أول عنصر
///   لكل حرف (`KeyedSubtree(key: keyFor(i), child: ...)`) ليدقّق القفز.
class AlphabetIndexedScroll extends StatefulWidget {
  final List<String> titles;
  final Widget Function(
          BuildContext context, ScrollController controller, Key? Function(int) keyFor)
      builder;
  final double topInset;
  final double bottomInset;

  const AlphabetIndexedScroll({
    super.key,
    required this.titles,
    required this.builder,
    this.topInset = 8,
    this.bottomInset = 100,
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
  final ScrollController _controller = ScrollController();
  final Map<String, GlobalKey> _keys = {};
  List<String> _letters = const [];
  Map<String, int> _first = const {};
  bool _alphabetical = false;

  String? _active;
  Timer? _hideTimer;

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _analyze() {
    final order = <String>[];
    final first = <String, int>{};
    var contiguous = true;
    String? prev;
    for (var i = 0; i < widget.titles.length; i++) {
      final l = AlphabetIndexedScroll.labelOf(widget.titles[i]);
      if (l == prev) continue;
      if (first.containsKey(l)) {
        contiguous = false; // الحرف عاد للظهور: القائمة ليست مرتبة أبجدياً
      } else {
        first[l] = i;
        order.add(l);
      }
      prev = l;
    }
    _alphabetical = order.length >= 2;
    _first = _alphabetical ? first : const {};
    if (!_alphabetical) {
      _letters = const [];
      return;
    }
    // مرتبة حسب الاسم: الحروف بترتيب ظهورها. غير ذلك (تاريخ/حجم/مدة):
    // نعرض الحروف مرتبة أبجدياً، والضغط على حرف يقفز لأول عنصر يبدأ به.
    if (!contiguous) {
      order.sort((x, y) {
        if (x == '#') return -1;
        if (y == '#') return 1;
        return x.compareTo(y);
      });
    }
    _letters = order;
  }

  Key? _keyFor(int i) {
    if (!_alphabetical || i >= widget.titles.length) return null;
    final l = AlphabetIndexedScroll.labelOf(widget.titles[i]);
    if (_first[l] != i) return null;
    return _keys.putIfAbsent(l, () => GlobalKey());
  }

  void _jumpTo(String letter) {
    final c = _controller;
    if (!c.hasClients) return;
    final n = widget.titles.length;
    final idx = _first[letter] ?? 0;
    final max = c.position.maxScrollExtent;
    final approx = n <= 1 ? 0.0 : (idx / n * max).clamp(0.0, max).toDouble();
    c.jumpTo(approx);
    // تدقيق: العنصر الأول للحرف صار مبنيًا غالبًا، نُحاذيه لأعلى القائمة.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[letter]?.currentContext;
      if (ctx != null && ctx.mounted) {
        Scrollable.ensureVisible(ctx,
            alignment: 0.0, duration: Duration.zero);
      }
    });
  }

  void _select(String letter) {
    if (_active != letter) {
      HapticFeedback.selectionClick();
      setState(() => _active = letter);
    }
    _jumpTo(letter);
    _hideTimer?.cancel();
  }

  void _release() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _active = null);
    });
  }

  String? _letterAt(double dy, double height) {
    if (_letters.isEmpty || height <= 0) return null;
    final i = (dy / height * _letters.length)
        .floor()
        .clamp(0, _letters.length - 1);
    return _letters[i];
  }

  @override
  Widget build(BuildContext context) {
    _analyze();
    final cs = Theme.of(context).colorScheme;
    final list = widget.builder(context, _controller, _keyFor);
    if (!_alphabetical) return list;

    return Stack(
      children: [
        list,
        PositionedDirectional(
          end: 0,
          top: widget.topInset,
          bottom: widget.bottomInset,
          child: LayoutBuilder(builder: (context, box) {
            final h = box.maxHeight;
            final cell = h / _letters.length;
            final fontSize = cell.clamp(9.0, 14.0).toDouble() - 1;
            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTapDown: (d) {
                final l = _letterAt(d.localPosition.dy, h);
                if (l != null) _select(l);
              },
              onTapUp: (_) => _release(),
              onTapCancel: _release,
              onVerticalDragStart: (d) {
                final l = _letterAt(d.localPosition.dy, h);
                if (l != null) _select(l);
              },
              onVerticalDragUpdate: (d) {
                final l = _letterAt(d.localPosition.dy, h);
                if (l != null) _select(l);
              },
              onVerticalDragEnd: (_) => _release(),
              onVerticalDragCancel: _release,
              child: Container(
                width: 26,
                height: h,
                decoration: BoxDecoration(
                  color: _active != null
                      ? cs.surfaceContainerHighest.withValues(alpha: 0.85)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (final l in _letters)
                      Text(
                        l,
                        style: TextStyle(
                          fontSize: fontSize,
                          height: 1,
                          fontWeight: l == _active
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: l == _active
                              ? cs.primary
                              : cs.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
        ),
        if (_active != null)
          Center(
            child: IgnorePointer(
              child: Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text(
                  _active!,
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    color: cs.onPrimaryContainer,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
