/// Snapshot pembacaan sensor mesin OBD-II Mode 01 & ATRV pada satu titik waktu.
class ObdSensorSnapshot {
  const ObdSensorSnapshot({
    required this.timestamp,
    this.rpm,
    this.speedKmh,
    this.coolantTempC,
    this.engineLoadPercent,
    this.throttlePercent,
    this.batteryVoltage,
  });

  final DateTime timestamp;
  final double? rpm;
  final int? speedKmh;
  final int? coolantTempC;
  final double? engineLoadPercent;
  final double? throttlePercent;
  final double? batteryVoltage;

  ObdSensorSnapshot copyWith({
    DateTime? timestamp,
    double? rpm,
    int? speedKmh,
    int? coolantTempC,
    double? engineLoadPercent,
    double? throttlePercent,
    double? batteryVoltage,
  }) {
    return ObdSensorSnapshot(
      timestamp: timestamp ?? this.timestamp,
      rpm: rpm ?? this.rpm,
      speedKmh: speedKmh ?? this.speedKmh,
      coolantTempC: coolantTempC ?? this.coolantTempC,
      engineLoadPercent: engineLoadPercent ?? this.engineLoadPercent,
      throttlePercent: throttlePercent ?? this.throttlePercent,
      batteryVoltage: batteryVoltage ?? this.batteryVoltage,
    );
  }
}
