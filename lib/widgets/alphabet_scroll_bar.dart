import 'package:flutter/material.dart';

/// غلاف قائمة بشريط تمرير عادي قابل للسحب (للتمرير السريع فقط):
/// يظهر عند التمرير ويختفي، وتسحب مقبضه فتتحرك القائمة. لا حروف ولا فقاعات.
///
/// بقي الاسم والواجهة كما هما كي لا تتغير استدعاءاته؛ و[titles] لم تعد مستعملة.
class AlphabetIndexedScroll extends StatefulWidget {
  final List<String> titles;
  final Widget Function(BuildContext context, ScrollController controller,
      Key? Function(int) keyFor) builder;
  final double topInset;
  final double bottomInset;

  const AlphabetIndexedScroll({
    super.key,
    required this.titles,
    required this.builder,
    this.topInset = 8,
    this.bottomInset = 100,
  });

  @override
  State<AlphabetIndexedScroll> createState() => _AlphabetIndexedScrollState();
}

class _AlphabetIndexedScrollState extends State<AlphabetIndexedScroll> {
  final ScrollController _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final mq = MediaQuery.of(context);
    final list = widget.builder(context, _controller, (_) => null);

    // الهوامش تُضبط عبر MediaQuery كي لا يمتد المقبض تحت الشريط العائم،
    // ثم نعيد الـ MediaQuery الأصلي للقائمة نفسها.
    return MediaQuery(
      data: mq.copyWith(
        padding: mq.padding.copyWith(
          top: widget.topInset,
          bottom: widget.bottomInset,
        ),
      ),
      child: ScrollbarTheme(
        data: ScrollbarThemeData(
          thumbColor:
              WidgetStatePropertyAll(cs.primary.withValues(alpha: 0.75)),
          thickness: const WidgetStatePropertyAll(8),
          radius: const Radius.circular(8),
          minThumbLength: 56,
          crossAxisMargin: 2,
        ),
        child: Scrollbar(
          controller: _controller,
          interactive: true,
          child: MediaQuery(data: mq, child: list),
        ),
      ),
    );
  }
}
