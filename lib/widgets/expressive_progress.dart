import 'package:flutter/material.dart';

/// شريط تقدّم للعرض فقط بنمط Material 3 Expressive: مسار سميك مدور
/// + مقبض كبسولة. يعكس اتجاهه تلقائياً في اللغات من اليمين لليسار.
class ExpressiveProgress extends StatelessWidget {
  final double progress;
  final Color color;
  final Color trackColor;
  final double height;

  const ExpressiveProgress({
    super.key,
    required this.progress,
    required this.color,
    required this.trackColor,
    this.height = 16,
  });

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _ExpressiveProgressPainter(
          progress: progress.clamp(0.0, 1.0).toDouble(),
          color: color,
          trackColor: trackColor,
          rtl: rtl,
        ),
      ),
    );
  }
}

class _ExpressiveProgressPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final bool rtl;

  _ExpressiveProgressPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.rtl,
  });

  static const double _gap = 4;
  static const double _thumbW = 4;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final cy = size.height / 2;
    final trackH = size.height < 8 ? size.height : 8.0;
    final x = progress * size.width;
    final half = _thumbW / 2 + _gap;

    RRect pill(double l, double r) => RRect.fromLTRBR(l, cy - trackH / 2, r,
        cy + trackH / 2, Radius.circular(trackH / 2));

    if (x + half < size.width) {
      canvas.drawRRect(
          pill(x + half, size.width), Paint()..color = trackColor);
    }
    if (x - half > 0) {
      canvas.drawRRect(pill(0, x - half), Paint()..color = color);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(x, cy), width: _thumbW, height: size.height),
        const Radius.circular(_thumbW / 2),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _ExpressiveProgressPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.rtl != rtl;
}
