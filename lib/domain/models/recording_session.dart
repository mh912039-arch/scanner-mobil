/// Ringkasan satu sesi perekaman data sensor & DTC.
class RecordingSession {
  const RecordingSession({
    required this.id,
    required this.startedAt,
    this.endedAt,
    required this.connectionMode,
    this.protocolInfo,
    this.sampleCount = 0,
  });

  final int id;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String connectionMode;
  final String? protocolInfo;
  final int sampleCount;

  Duration get duration {
    final end = endedAt ?? DateTime.now();
    return end.difference(startedAt);
  }
}

/// Satu baris sampel log sensor & daftar DTC aktif yang direkam ke SQLite.
class LoggedSensorRecord {
  const LoggedSensorRecord({
    this.id,
    required this.sessionId,
    required this.timestamp,
    this.rpm,
    this.speedKmh,
    this.coolantTempC,
    this.engineLoadPercent,
    this.throttlePercent,
    this.batteryVoltage,
    this.activeDtcs = const [],
  });

  final int? id;
  final int sessionId;
  final DateTime timestamp;
  final double? rpm;
  final int? speedKmh;
  final int? coolantTempC;
  final double? engineLoadPercent;
  final double? throttlePercent;
  final double? batteryVoltage;
  final List<String> activeDtcs;
}
