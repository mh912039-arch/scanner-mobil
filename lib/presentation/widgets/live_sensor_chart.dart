import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../domain/models/obd_sensor_snapshot.dart';

enum ChartSensorMetric {
  rpm('RPM', 'RPM', 0, 7000, Color(0xFF38BDF8)),
  speed('Kecepatan', 'km/h', 0, 180, Color(0xFF34D399)),
  coolant('Coolant', '°C', 0, 120, Color(0xFFF97316)),
  load('Beban', '%', 0, 100, Color(0xFFA78BFA)),
  throttle('Throttle', '%', 0, 100, Color(0xFF2DD4BF)),
  stft('STFT B1', '%', -25, 25, Color(0xFFFBBF24)),
  ltft('LTFT B1', '%', -25, 25, Color(0xFFF59E0B)),
  mapKpa('MAP', 'kPa', 0, 120, Color(0xFF60A5FA)),
  timing('Timing Adv', '°', -10, 50, Color(0xFFC084FC)),
  iat('IAT', '°C', 0, 90, Color(0xFFFB7185)),
  maf('MAF', 'g/s', 0, 60, Color(0xFF4ADE80)),
  o2('O2 B1S1', 'V', 0, 1.0, Color(0xFFF43F5E));

  const ChartSensorMetric(
    this.label,
    this.unit,
    this.minRange,
    this.maxRange,
    this.color,
  );

  final String label;
  final String unit;
  final double minRange;
  final double maxRange;
  final Color color;

  double? extract(ObdSensorSnapshot s) {
    return switch (this) {
      ChartSensorMetric.rpm => s.rpm,
      ChartSensorMetric.speed => s.speedKmh?.toDouble(),
      ChartSensorMetric.coolant => s.coolantTempC?.toDouble(),
      ChartSensorMetric.load => s.engineLoadPercent,
      ChartSensorMetric.throttle => s.throttlePercent,
      ChartSensorMetric.stft => s.stftPercent,
      ChartSensorMetric.ltft => s.ltftPercent,
      ChartSensorMetric.mapKpa => s.mapKpa?.toDouble(),
      ChartSensorMetric.timing => s.timingAdvanceDeg,
      ChartSensorMetric.iat => s.intakeAirTempC?.toDouble(),
      ChartSensorMetric.maf => s.mafGramsPerSec,
      ChartSensorMetric.o2 => s.o2VoltageB1S1,
    };
  }

  String formatValue(double? value) {
    if (value == null) return '--';
    return switch (this) {
      ChartSensorMetric.rpm ||
      ChartSensorMetric.speed ||
      ChartSensorMetric.coolant ||
      ChartSensorMetric.mapKpa ||
      ChartSensorMetric.iat =>
        value.round().toString(),
      ChartSensorMetric.o2 || ChartSensorMetric.maf => value.toStringAsFixed(2),
      _ => value.toStringAsFixed(1),
    };
  }
}

/// Grafik live real-time berbasis `fl_chart` dengan pemilihan hingga 2 sensor mekanik.
class LiveSensorChart extends StatefulWidget {
  const LiveSensorChart({
    super.key,
    required this.history,
  });

  final List<ObdSensorSnapshot> history;

  @override
  State<LiveSensorChart> createState() => _LiveSensorChartState();
}

class _LiveSensorChartState extends State<LiveSensorChart> {
  final List<ChartSensorMetric> _selected = [
    ChartSensorMetric.rpm,
    ChartSensorMetric.o2,
  ];

  void _toggleMetric(ChartSensorMetric metric) {
    setState(() {
      if (_selected.contains(metric)) {
        if (_selected.length > 1) {
          _selected.remove(metric);
        }
      } else {
        if (_selected.length >= 2) {
          _selected.removeAt(0);
        }
        _selected.add(metric);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDual = _selected.length == 2;
    final latest = widget.history.isNotEmpty ? widget.history.last : null;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.show_chart, size: 18, color: Color(0xFF38BDF8)),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Live Sensor Graph (Pilih 1–2 Sensor)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFF8FAFC),
                  ),
                ),
              ),
              if (isDual)
                const Text(
                  'Skala 0–100%',
                  style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 34,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: ChartSensorMetric.values.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, idx) {
                final metric = ChartSensorMetric.values[idx];
                final active = _selected.contains(metric);
                return FilterChip(
                  label: Text(
                    metric.label,
                    style: TextStyle(
                      fontSize: 11,
                      color: active ? Colors.white : const Color(0xFFCBD5E1),
                    ),
                  ),
                  selected: active,
                  selectedColor: metric.color.withValues(alpha: 0.35),
                  checkmarkColor: metric.color,
                  side: BorderSide(
                    color: active ? metric.color : const Color(0xFF334155),
                  ),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  onSelected: (_) => _toggleMetric(metric),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: _selected.map((m) {
              final raw = latest != null ? m.extract(latest) : null;
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: m.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '${m.label}: ${m.formatValue(raw)} ${m.unit}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: m.color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 170,
            child: widget.history.length < 2
                ? const Center(
                    child: Text(
                      'Menunggu minimal 2 sampel data polling untuk menampilkan grafik...',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  )
                : _buildChart(isDual),
          ),
        ],
      ),
    );
  }

  Widget _buildChart(bool isDual) {
    final primary = _selected.first;
    final minY = isDual ? 0.0 : primary.minRange;
    final maxY = isDual ? 100.0 : primary.maxRange;

    final bars = _selected.map((metric) {
      final spots = <FlSpot>[];
      for (var i = 0; i < widget.history.length; i++) {
        final raw = metric.extract(widget.history[i]);
        if (raw == null) continue;
        final y = isDual ? _normalize(raw, metric) : raw.clamp(minY, maxY);
        spots.add(FlSpot(i.toDouble(), y));
      }

      return LineChartBarData(
        spots: spots,
        isCurved: true,
        curveSmoothness: 0.25,
        color: metric.color,
        barWidth: 2.5,
        isStrokeCapRound: true,
        dotData: const FlDotData(show: false),
        belowBarData: BarAreaData(
          show: !isDual,
          color: metric.color.withValues(alpha: 0.14),
        ),
      );
    }).toList();

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (widget.history.length - 1).toDouble().clamp(1.0, 1000.0),
        minY: minY,
        maxY: maxY,
        clipData: const FlClipData.all(),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: (maxY - minY) / 4,
          getDrawingHorizontalGridLine: (_) => const FlLine(
            color: Color(0xFF1E293B),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(
          show: true,
          border: Border.all(color: const Color(0xFF1E293B)),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              interval: (maxY - minY) / 4,
              getTitlesWidget: (value, meta) {
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    isDual
                        ? '${value.round()}%'
                        : primary.formatValue(value),
                    style: const TextStyle(
                      fontSize: 10,
                      color: Color(0xFF64748B),
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: bars,
      ),
      duration: Duration.zero,
    );
  }

  double _normalize(double raw, ChartSensorMetric metric) {
    final span = metric.maxRange - metric.minRange;
    if (span <= 0) return 0;
    return (((raw - metric.minRange) / span) * 100.0).clamp(0.0, 100.0);
  }
}
