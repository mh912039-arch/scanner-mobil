import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:scanner_mobil/domain/models/recording_session.dart';
import 'package:scanner_mobil/domain/services/session_export_service.dart';

void main() {
  const service = SessionExportService();

  final session = RecordingSession(
    id: 7,
    startedAt: DateTime.utc(2026, 11, 28, 10, 0, 0),
    endedAt: DateTime.utc(2026, 11, 28, 10, 5, 0),
    connectionMode: 'Wi-Fi (192.168.0.10:35000)',
    protocolInfo: 'AUTO, ISO 15765-4 (CAN 11/500)',
    sampleCount: 1,
  );

  final records = [
    LoggedSensorRecord(
      id: 1,
      sessionId: 7,
      timestamp: DateTime.utc(2026, 11, 28, 10, 0, 1),
      rpm: 1500.0,
      speedKmh: 45,
      coolantTempC: 88,
      engineLoadPercent: 32.5,
      throttlePercent: 18.2,
      batteryVoltage: 14.1,
      activeDtcs: const ['P0133', 'P0420'],
    ),
  ];

  test('buildCsv menghasilkan header dan baris nilai sensor yang valid', () {
    final csv = service.buildCsv(session, records);
    final lines = csv.trim().split('\n');

    expect(lines.length, 2);
    expect(
      lines.first,
      'session_id,timestamp,rpm,speed_kmh,coolant_c,engine_load_pct,throttle_pct,battery_v,active_dtcs',
    );
    expect(
      lines.last,
      '7,2026-11-28T10:00:01.000Z,1500.0,45,88,32.5,18.2,14.10,P0133;P0420',
    );
  });

  test('buildJson menghasilkan struktur metadata sesi dan records yang valid', () {
    final jsonString = service.buildJson(session, records);
    final decoded = jsonDecode(jsonString) as Map<String, dynamic>;

    expect(decoded['session']['id'], 7);
    expect(decoded['session']['sample_count'], 1);
    expect((decoded['records'] as List).length, 1);
    expect(decoded['records'][0]['rpm'], 1500.0);
    expect(decoded['records'][0]['active_dtcs'], ['P0133', 'P0420']);
  });
}
