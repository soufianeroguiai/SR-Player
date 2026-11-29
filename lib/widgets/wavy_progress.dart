import 'dart:math' as math;
import 'package:flutter/material.dart';

/// شريط تقدّم متموّج ثابت (Material 3 Expressive) للعرض فقط: الجزء المنجز
/// موجة، والباقي خط مستقيم. يعكس اتجاهه تلقائياً في اللغات من اليمين لليسار.
class WavyProgress extends StatelessWidget {
  final double progress;
  final Color color;
  final Color trackColor;
  final double height;

  const WavyProgress({
    super.key,
    required this.progress,
    required this.color,
    required this.trackColor,
    this.height = 12,
  });

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _WavyProgressPainter(
          progress: progress.clamp(0.0, 1.0).toDouble(),
          color: color,
          trackColor: trackColor,
          rtl: rtl,
        ),
      ),
    );
  }
}

class _WavyProgressPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final bool rtl;

  _WavyProgressPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.rtl,
  });

  static const double _stroke = 3.5;
  static const double _wavelength = 18;
  static const double _amplitude = 2.4;
  static const double _gap = 5;

  @override
  void paint(Canvas canvas, Size size) {
    if (rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    final cy = size.height / 2;
    final x = progress * size.width;

    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;
    final active = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke
      ..strokeCap = StrokeCap.round;

    final restStart = x + _gap;
    final restEnd = size.width - _stroke / 2;
    if (restStart < restEnd) {
      canvas.drawLine(Offset(restStart, cy), Offset(restEnd, cy), track);
    }

    final waveEnd = x - _gap;
    if (waveEnd > _stroke / 2) {
      final path = Path()..moveTo(_stroke / 2, cy);
      for (double px = _stroke / 2; px <= waveEnd; px += 2) {
        path.lineTo(
            px, cy + _amplitude * math.sin(2 * math.pi * px / _wavelength));
      }
      canvas.drawPath(path, active);
    }
  }

  @override
  bool shouldRepaint(covariant _WavyProgressPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.rtl != rtl;
}
