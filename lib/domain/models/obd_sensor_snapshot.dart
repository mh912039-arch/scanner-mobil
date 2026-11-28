/// Snapshot pembacaan sensor mesin OBD-II Mode 01 (dasar + parameter mekanik) & ATRV.
class ObdSensorSnapshot {
  const ObdSensorSnapshot({
    required this.timestamp,
    this.rpm,
    this.speedKmh,
    this.coolantTempC,
    this.engineLoadPercent,
    this.throttlePercent,
    this.batteryVoltage,
    this.stftPercent,
    this.ltftPercent,
    this.mapKpa,
    this.timingAdvanceDeg,
    this.intakeAirTempC,
    this.mafGramsPerSec,
    this.o2VoltageB1S1,
  });

  final DateTime timestamp;
  final double? rpm;
  final int? speedKmh;
  final int? coolantTempC;
  final double? engineLoadPercent;
  final double? throttlePercent;
  final double? batteryVoltage;

  // --- Parameter Mekanik Pro ---
  final double? stftPercent;
  final double? ltftPercent;
  final int? mapKpa;
  final double? timingAdvanceDeg;
  final int? intakeAirTempC;
  final double? mafGramsPerSec;
  final double? o2VoltageB1S1;

  ObdSensorSnapshot copyWith({
    DateTime? timestamp,
    double? rpm,
    int? speedKmh,
    int? coolantTempC,
    double? engineLoadPercent,
    double? throttlePercent,
    double? batteryVoltage,
    double? stftPercent,
    double? ltftPercent,
    int? mapKpa,
    double? timingAdvanceDeg,
    int? intakeAirTempC,
    double? mafGramsPerSec,
    double? o2VoltageB1S1,
  }) {
    return ObdSensorSnapshot(
      timestamp: timestamp ?? this.timestamp,
      rpm: rpm ?? this.rpm,
      speedKmh: speedKmh ?? this.speedKmh,
      coolantTempC: coolantTempC ?? this.coolantTempC,
      engineLoadPercent: engineLoadPercent ?? this.engineLoadPercent,
      throttlePercent: throttlePercent ?? this.throttlePercent,
      batteryVoltage: batteryVoltage ?? this.batteryVoltage,
      stftPercent: stftPercent ?? this.stftPercent,
      ltftPercent: ltftPercent ?? this.ltftPercent,
      mapKpa: mapKpa ?? this.mapKpa,
      timingAdvanceDeg: timingAdvanceDeg ?? this.timingAdvanceDeg,
      intakeAirTempC: intakeAirTempC ?? this.intakeAirTempC,
      mafGramsPerSec: mafGramsPerSec ?? this.mafGramsPerSec,
      o2VoltageB1S1: o2VoltageB1S1 ?? this.o2VoltageB1S1,
    );
  }

  Map<String, dynamic> toJson() => {
        'timestamp': timestamp.toIso8601String(),
        'rpm': rpm,
        'speed_kmh': speedKmh,
        'coolant_c': coolantTempC,
        'engine_load_pct': engineLoadPercent,
        'throttle_pct': throttlePercent,
        'battery_v': batteryVoltage,
        'stft_pct': stftPercent,
        'ltft_pct': ltftPercent,
        'map_kpa': mapKpa,
        'timing_deg': timingAdvanceDeg,
        'iat_c': intakeAirTempC,
        'maf_gs': mafGramsPerSec,
        'o2_v': o2VoltageB1S1,
      };

  factory ObdSensorSnapshot.fromJson(Map<String, dynamic> json) {
    return ObdSensorSnapshot(
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.now(),
      rpm: (json['rpm'] as num?)?.toDouble(),
      speedKmh: (json['speed_kmh'] as num?)?.toInt(),
      coolantTempC: (json['coolant_c'] as num?)?.toInt(),
      engineLoadPercent: (json['engine_load_pct'] as num?)?.toDouble(),
      throttlePercent: (json['throttle_pct'] as num?)?.toDouble(),
      batteryVoltage: (json['battery_v'] as num?)?.toDouble(),
      stftPercent: (json['stft_pct'] as num?)?.toDouble(),
      ltftPercent: (json['ltft_pct'] as num?)?.toDouble(),
      mapKpa: (json['map_kpa'] as num?)?.toInt(),
      timingAdvanceDeg: (json['timing_deg'] as num?)?.toDouble(),
      intakeAirTempC: (json['iat_c'] as num?)?.toInt(),
      mafGramsPerSec: (json['maf_gs'] as num?)?.toDouble(),
      o2VoltageB1S1: (json['o2_v'] as num?)?.toDouble(),
    );
  }
}
