import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Gauge busur RPM bergaya otomotif dengan zona redline dan angka tabular.
class RpmGaugeWidget extends StatelessWidget {
  const RpmGaugeWidget({
    super.key,
    required this.rpm,
    this.maxRpm = 8000,
    this.redlineRpm = 6500,
  });

  final double? rpm;
  final double maxRpm;
  final double redlineRpm;

  @override
  Widget build(BuildContext context) {
    final safeRpm = (rpm ?? 0).clamp(0.0, maxRpm);
    final isRedline = safeRpm >= redlineRpm;
    final displayText = rpm != null ? rpm!.round().toString() : '--';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isRedline
              ? const Color(0xFFEF4444)
              : const Color(0xFF1F2937),
        ),
      ),
      child: SizedBox(
        height: 176,
        child: CustomPaint(
          painter: _RpmArcPainter(
            value: safeRpm,
            maxValue: maxRpm,
            redlineValue: redlineRpm,
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 26),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    displayText,
                    style: TextStyle(
                      fontSize: 38,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isRedline
                          ? const Color(0xFFF87171)
                          : const Color(0xFFF8FAFC),
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'ENGINE RPM',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RpmArcPainter extends CustomPainter {
  const _RpmArcPainter({
    required this.value,
    required this.maxValue,
    required this.redlineValue,
  });

  final double value;
  final double maxValue;
  final double redlineValue;

  @override
  void paint(Canvas canvas, Size size) {
    const startAngle = math.pi * 0.78;
    const totalSweep = math.pi * 1.44;
    const strokeWidth = 14.0;

    final center = Offset(size.width / 2, size.height * 0.56);
    final radius = math.min(size.width, size.height) * 0.44;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Track latar
    final trackPaint = Paint()
      ..color = const Color(0xFF1E293B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, startAngle, totalSweep, false, trackPaint);

    // Zona redline tipis di sisi kanan
    final redlineRatio = (redlineValue / maxValue).clamp(0.0, 1.0);
    final redlinePaint = Paint()
      ..color = const Color(0x55EF4444)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      rect,
      startAngle + totalSweep * redlineRatio,
      totalSweep * (1.0 - redlineRatio),
      false,
      redlinePaint,
    );

    // Nilai aktif
    final ratio = (value / maxValue).clamp(0.0, 1.0);
    if (ratio > 0) {
      final activeColor = value >= redlineValue
          ? const Color(0xFFEF4444)
          : const Color(0xFF38BDF8);
      final activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, totalSweep * ratio, false, activePaint);
    }

    // Tick label 0..8
    const tickCount = 8;
    final tickPaint = Paint()
      ..color = const Color(0xFF64748B)
      ..strokeWidth = 1.5;
    for (var i = 0; i <= tickCount; i++) {
      final t = i / tickCount;
      final angle = startAngle + totalSweep * t;
      final inner = Offset(
        center.dx + (radius - 16) * math.cos(angle),
        center.dy + (radius - 16) * math.sin(angle),
      );
      final outer = Offset(
        center.dx + (radius - 9) * math.cos(angle),
        center.dy + (radius - 9) * math.sin(angle),
      );
      canvas.drawLine(inner, outer, tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RpmArcPainter oldDelegate) {
    return oldDelegate.value != value ||
        oldDelegate.maxValue != maxValue ||
        oldDelegate.redlineValue != redlineValue;
  }
}
