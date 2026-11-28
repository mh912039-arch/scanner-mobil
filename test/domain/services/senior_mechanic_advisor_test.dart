import 'package:flutter_test/flutter_test.dart';
import 'package:scanner_mobil/domain/models/dtc_info.dart';
import 'package:scanner_mobil/domain/models/freeze_frame_data.dart';
import 'package:scanner_mobil/domain/models/obd_sensor_snapshot.dart';
import 'package:scanner_mobil/domain/services/senior_mechanic_advisor.dart';

void main() {
  const advisor = SeniorMechanicAdvisor();

  DtcEntry dtc(String code) => DtcEntry(
        code: code,
        systemName: code,
        descriptionId: code,
        possibleCauses: code,
        urgency: DtcUrgency.segera,
      );

  test('memberikan saran bereskan misfire dulu saat P0133 muncul bersama P0300',
      () {
    final advice = advisor.analyze(
      storedDtcs: [dtc('P0133'), dtc('P0300')],
      pendingDtcs: [dtc('P0420')],
      permanentDtcs: [dtc('P0133')],
      freezeFrame: const FreezeFrameData(
        dtcCode: 'P0133',
        rpm: 2250,
        coolantTempC: 92,
        engineLoadPercent: 47,
      ),
      liveSnapshot: ObdSensorSnapshot(
        timestamp: DateTime.utc(2026, 11, 28),
        stftPercent: 8.5,
        ltftPercent: 4.5,
      ),
    );

    expect(advice.headline.toLowerCase(), contains('misfire'));
    expect(advice.rootCauseAnalysis, contains('2250 RPM'));
    expect(advice.rootCauseAnalysis, contains('Total Fuel Trim'));
    expect(advice.actionSteps, isNotEmpty);
    expect(advice.priorityWarning, isNotNull);
  });

  test('memberikan panduan preventif ketika 0 DTC terdeteksi', () {
    final advice = advisor.analyze(
      storedDtcs: const [],
      pendingDtcs: const [],
      permanentDtcs: const [],
    );

    expect(advice.headline, contains('0 DTC'));
    expect(advice.actionSteps, isNotEmpty);
  });
}
