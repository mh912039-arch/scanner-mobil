import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:scanner_mobil/domain/models/dtc_info.dart';
import 'package:scanner_mobil/domain/models/freeze_frame_data.dart';
import 'package:scanner_mobil/domain/models/im_readiness_status.dart';
import 'package:scanner_mobil/domain/models/obd_sensor_snapshot.dart';
import 'package:scanner_mobil/domain/models/workshop_models.dart';
import 'package:scanner_mobil/domain/services/pdf_report_service.dart';

void main() {
  const service = PdfReportService();

  test('buildReportPdfBytes menghasilkan dokumen PDF valid untuk laporan bengkel',
      () async {
    final report = ServiceReport(
      id: 12,
      createdAt: DateTime.utc(2026, 11, 28, 10, 30),
      workshop: const WorkshopProfile(
        name: 'Bengkel Maju Jaya',
        address: 'Jl. Soekarno Hatta No. 88',
        phone: '0812-3456-7890',
      ),
      vehicle: const CustomerVehicleInfo(
        plateNumber: 'B 1234 XYZ',
        vehicleMakeModel: 'Toyota Avanza 1.5 G',
        vehicleYear: '2020',
        customerName: 'Budi Santoso',
        odometerKm: '58400',
        mechanicNotes: 'Perlu bersihkan sensor MAF dan cek soket O2 depan.',
        vin: 'MHKV1BA2JKK012345',
      ),
      storedDtcs: const ['P0133'],
      pendingDtcs: const ['P0420'],
      permanentDtcs: const ['P0133'],
      freezeFrame: const FreezeFrameData(
        dtcCode: 'P0133',
        rpm: 2250,
        speedKmh: 60,
        coolantTempC: 92,
        engineLoadPercent: 47.1,
      ),
      imReadiness: const ImReadinessStatus(
        milOn: true,
        dtcCount: 1,
        isDiesel: false,
        monitors: [
          ReadinessMonitorItem(
            name: 'Catalytic Converter',
            supported: true,
            completed: true,
          ),
          ReadinessMonitorItem(
            name: 'Sistem EVAP',
            supported: true,
            completed: false,
          ),
        ],
      ),
      liveSnapshot: ObdSensorSnapshot(
        timestamp: DateTime.utc(2026, 11, 28, 10, 30),
        rpm: 850,
        speedKmh: 0,
        coolantTempC: 89,
        batteryVoltage: 14.0,
        stftPercent: 1.5,
        ltftPercent: 2.3,
        mapKpa: 34,
        timingAdvanceDeg: 14.5,
        intakeAirTempC: 36,
        mafGramsPerSec: 3.12,
        o2VoltageB1S1: 0.65,
      ),
    );

    const p0133 = DtcEntry(
      code: 'P0133',
      systemName: 'Sensor Oksigen (O2)',
      descriptionId: 'Respons sensor O2 depan lambat.',
      possibleCauses: 'Sensor O2 kotor atau aus.',
      urgency: DtcUrgency.ringan,
    );
    const p0420 = DtcEntry(
      code: 'P0420',
      systemName: 'Catalytic Converter',
      descriptionId: 'Efisiensi katalis di bawah ambang batas.',
      possibleCauses: 'Katalis jenuh atau kebocoran knalpot.',
      urgency: DtcUrgency.ringan,
    );

    final bytes = await service.buildReportPdfBytes(
      report: report,
      storedDetails: const [p0133],
      pendingDetails: const [p0420],
      permanentDetails: const [p0133],
    );

    expect(bytes.length, greaterThan(1000));
    final header = ascii.decode(bytes.sublist(0, 5));
    expect(header, '%PDF-');

    final tempDir = await Directory.systemTemp.createTemp('pdf_name_test_');
    addTearDown(() => tempDir.delete(recursive: true));
    final file = await service.writePdfFile(
      report: report,
      storedDetails: const [p0133],
      pendingDetails: const [p0420],
      permanentDetails: const [p0133],
      targetDirectory: tempDir,
    );
    expect(file.path, contains('Bengkel_Maju_Jaya_B_1234_XYZ_'));
  });
}
