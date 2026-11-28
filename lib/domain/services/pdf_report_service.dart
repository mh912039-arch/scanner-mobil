import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/dtc_info.dart';
import '../models/workshop_models.dart';
import 'senior_mechanic_advisor.dart';

/// Menghasilkan file PDF laporan diagnosa bengkel profesional (A4)
/// dan membagikannya melalui Android Share Sheet (WhatsApp, Email, dll.).
class PdfReportService {
  const PdfReportService({
    SeniorMechanicAdvisor advisor = const SeniorMechanicAdvisor(),
  }) : _advisor = advisor;

  final SeniorMechanicAdvisor _advisor;

  Future<Uint8List> buildReportPdfBytes({
    required ServiceReport report,
    required List<DtcEntry> storedDetails,
    required List<DtcEntry> pendingDetails,
    required List<DtcEntry> permanentDetails,
  }) async {
    final pdf = pw.Document();
    final created = report.createdAt;
    final dateStr =
        '${created.day.toString().padLeft(2, '0')}/${created.month.toString().padLeft(2, '0')}/${created.year} '
        '${created.hour.toString().padLeft(2, '0')}:${created.minute.toString().padLeft(2, '0')}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => _buildHeader(report, dateStr),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 10),
          child: pw.Text(
            'Mobile Car Scanner Pro • Halaman ${context.pageNumber} / ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey600),
          ),
        ),
        build: (context) => [
          _buildVehicleCustomerBox(report),
          pw.SizedBox(height: 12),
          _buildSummaryChips(report),
          pw.SizedBox(height: 14),
          _buildDtcSection('1. Stored DTC (Mode 03 - Aktif)', storedDetails),
          pw.SizedBox(height: 10),
          _buildDtcSection('2. Pending DTC (Mode 07 - Sementara)', pendingDetails),
          pw.SizedBox(height: 10),
          _buildDtcSection('3. Permanent DTC (Mode 0A - Permanen)', permanentDetails),
          if (report.freezeFrame != null && report.freezeFrame!.hasAnyData) ...[
            pw.SizedBox(height: 12),
            _buildFreezeFrameSection(report),
          ],
          if (report.imReadiness != null) ...[
            pw.SizedBox(height: 12),
            _buildReadinessSection(report),
          ],
          if (report.liveSnapshot != null) ...[
            pw.SizedBox(height: 12),
            _buildLiveSnapshotSection(report),
          ],
          pw.SizedBox(height: 12),
          _buildSeniorAdviceSection(
            _advisor.analyze(
              storedDtcs: storedDetails,
              pendingDtcs: pendingDetails,
              permanentDtcs: permanentDetails,
              freezeFrame: report.freezeFrame,
              imReadiness: report.imReadiness,
              liveSnapshot: report.liveSnapshot,
            ),
          ),
          pw.SizedBox(height: 14),
          _buildMechanicNotesSection(report),
          pw.SizedBox(height: 22),
          _buildSignatureRow(),
        ],
      ),
    );

    return pdf.save();
  }

  Future<File> writePdfFile({
    required ServiceReport report,
    required List<DtcEntry> storedDetails,
    required List<DtcEntry> pendingDetails,
    required List<DtcEntry> permanentDetails,
    Directory? targetDirectory,
  }) async {
    final bytes = await buildReportPdfBytes(
      report: report,
      storedDetails: storedDetails,
      pendingDetails: pendingDetails,
      permanentDetails: permanentDetails,
    );
    final dir = targetDirectory ?? await getTemporaryDirectory();
    final safeWorkshop = report.workshop.name
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final workshopPrefix =
        safeWorkshop.isEmpty ? 'Laporan_Bengkel' : safeWorkshop;
    final safePlate = report.vehicle.plateNumber
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final platePart = safePlate.isEmpty ? 'Kendaraan' : safePlate;
    final stamp = report.createdAt
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final fileName = '${workshopPrefix}_${platePart}_$stamp.pdf';
    final file = File('${dir.path}/$fileName');
    return file.writeAsBytes(bytes, flush: true);
  }

  Future<ShareResult> generateAndSharePdf({
    required ServiceReport report,
    required List<DtcEntry> storedDetails,
    required List<DtcEntry> pendingDetails,
    required List<DtcEntry> permanentDetails,
  }) async {
    final file = await writePdfFile(
      report: report,
      storedDetails: storedDetails,
      pendingDetails: pendingDetails,
      permanentDetails: permanentDetails,
    );

    final plate = report.vehicle.plateNumber.trim().isEmpty
        ? 'Kendaraan'
        : report.vehicle.plateNumber.trim().toUpperCase();

    return SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject:
            '${report.workshop.name} - Laporan Diagnosa OBD-II ($plate)',
        text:
            'Berikut laporan hasil scan ECU / OBD-II kendaraan $plate dari ${report.workshop.name}.',
      ),
    );
  }

  pw.Widget _buildHeader(ServiceReport report, String dateStr) {
    final w = report.workshop;
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 14),
      padding: const pw.EdgeInsets.only(bottom: 10),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: PdfColors.blueGrey700, width: 1.5),
        ),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  w.name.trim().isEmpty ? 'Bengkel Mobil' : w.name.trim(),
                  style: pw.TextStyle(
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.blueGrey900,
                  ),
                ),
                if (w.address.trim().isNotEmpty)
                  pw.Text(
                    w.address.trim(),
                    style: const pw.TextStyle(
                      fontSize: 9.5,
                      color: PdfColors.grey700,
                    ),
                  ),
                if (w.phone.trim().isNotEmpty)
                  pw.Text(
                    'Telp/WA: ${w.phone.trim()}',
                    style: const pw.TextStyle(
                      fontSize: 9.5,
                      color: PdfColors.grey700,
                    ),
                  ),
              ],
            ),
          ),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'LAPORAN DIAGNOSA OBD-II',
                style: pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue800,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Tanggal: $dateStr',
                style: const pw.TextStyle(
                  fontSize: 9.5,
                  color: PdfColors.grey700,
                ),
              ),
              if (report.id != null)
                pw.Text(
                  'No. Ref: #SRV-${report.id}',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey600,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildVehicleCustomerBox(ServiceReport report) {
    final v = report.vehicle;
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(4),
        border: pw.Border.all(color: PdfColors.grey400, width: 0.6),
      ),
      child: pw.Column(
        children: [
          pw.Row(
            children: [
              pw.Expanded(
                child: _kv('Plat Nomor', v.plateNumber.isEmpty ? '-' : v.plateNumber.toUpperCase()),
              ),
              pw.Expanded(
                child: _kv('Merek / Tipe', v.vehicleMakeModel.isEmpty ? '-' : v.vehicleMakeModel),
              ),
              pw.Expanded(
                child: _kv('Tahun', v.vehicleYear.isEmpty ? '-' : v.vehicleYear),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Row(
            children: [
              pw.Expanded(
                child: _kv('Pelanggan', v.customerName.isEmpty ? '-' : v.customerName),
              ),
              pw.Expanded(
                child: _kv('Odometer', v.odometerKm.isEmpty ? '-' : '${v.odometerKm} km'),
              ),
              pw.Expanded(
                child: _kv('VIN (Mode 09)', v.vin == null || v.vin!.isEmpty ? '-' : v.vin!),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _buildSummaryChips(ServiceReport report) {
    final readiness = report.imReadiness;
    final milText = readiness == null
        ? 'Tidak dipindai'
        : (readiness.milOn ? 'Check Engine ON' : 'Check Engine OFF');

    return pw.Row(
      children: [
        _summaryBox('Stored DTC', '${report.storedDtcs.length}', PdfColors.red700),
        pw.SizedBox(width: 8),
        _summaryBox('Pending DTC', '${report.pendingDtcs.length}', PdfColors.amber800),
        pw.SizedBox(width: 8),
        _summaryBox('Permanent DTC', '${report.permanentDtcs.length}', PdfColors.blueGrey700),
        pw.SizedBox(width: 8),
        _summaryBox('Status MIL', milText, readiness?.milOn == true ? PdfColors.red700 : PdfColors.green800),
      ],
    );
  }

  pw.Widget _summaryBox(String label, String value, PdfColor accent) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: accent, width: 0.8),
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
                color: accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget _buildDtcSection(String title, List<DtcEntry> items) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            fontSize: 11,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blueGrey900,
          ),
        ),
        pw.SizedBox(height: 4),
        if (items.isEmpty)
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(7),
            decoration: pw.BoxDecoration(
              color: PdfColors.green50,
              borderRadius: pw.BorderRadius.circular(3),
            ),
            child: pw.Text(
              'Tidak ada kode kerusakan terdeteksi.',
              style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.green900),
            ),
          )
        else
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
            columnWidths: const {
              0: pw.FixedColumnWidth(54),
              1: pw.FlexColumnWidth(2.1),
              2: pw.FlexColumnWidth(2.4),
              3: pw.FixedColumnWidth(70),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
                children: [
                  _cellHeader('Kode'),
                  _cellHeader('Sistem & Penjelasan'),
                  _cellHeader('Kemungkinan Penyebab'),
                  _cellHeader('Urgensi'),
                ],
              ),
              ...items.map(
                (e) => pw.TableRow(
                  children: [
                    _cellText(e.code, bold: true),
                    _cellText('${e.systemName}\n${e.descriptionId}'),
                    _cellText(e.possibleCauses),
                    _cellText(e.urgency.labelId),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }

  pw.Widget _buildFreezeFrameSection(ServiceReport report) {
    final ff = report.freezeFrame!;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          '4. Freeze Frame Data (Mode 02)',
          style: pw.TextStyle(
            fontSize: 11,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blueGrey900,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [
                _cellHeader('Pemicu DTC', dark: true),
                _cellHeader('RPM', dark: true),
                _cellHeader('Kecepatan', dark: true),
                _cellHeader('Suhu Coolant', dark: true),
                _cellHeader('Beban Mesin', dark: true),
              ],
            ),
            pw.TableRow(
              children: [
                _cellText(ff.dtcCode ?? '-'),
                _cellText(ff.rpm != null ? '${ff.rpm!.round()} RPM' : '-'),
                _cellText(ff.speedKmh != null ? '${ff.speedKmh} km/h' : '-'),
                _cellText(ff.coolantTempC != null ? '${ff.coolantTempC} °C' : '-'),
                _cellText(
                  ff.engineLoadPercent != null
                      ? '${ff.engineLoadPercent!.toStringAsFixed(1)} %'
                      : '-',
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _buildReadinessSection(ServiceReport report) {
    final readiness = report.imReadiness!;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          '5. I/M Readiness Status (Mode 0101) — Selesai ${readiness.completedCount}/${readiness.supportedCount} Monitor',
          style: pw.TextStyle(
            fontSize: 11,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blueGrey900,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Wrap(
          spacing: 6,
          runSpacing: 4,
          children: readiness.monitors
              .where((m) => m.supported)
              .map(
                (m) => pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  decoration: pw.BoxDecoration(
                    color: m.completed ? PdfColors.green50 : PdfColors.amber50,
                    border: pw.Border.all(
                      color: m.completed ? PdfColors.green700 : PdfColors.amber700,
                      width: 0.5,
                    ),
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Text(
                    '${m.name}: ${m.statusLabelId}',
                    style: const pw.TextStyle(fontSize: 8.5),
                  ),
                ),
              )
              .toList(),
        ),
      ],
    );
  }

  pw.Widget _buildLiveSnapshotSection(ServiceReport report) {
    final s = report.liveSnapshot!;
    final pairs = <(String, String)>[
      ('RPM', s.rpm != null ? '${s.rpm!.round()} RPM' : '-'),
      ('Kecepatan', s.speedKmh != null ? '${s.speedKmh} km/h' : '-'),
      ('Coolant', s.coolantTempC != null ? '${s.coolantTempC} °C' : '-'),
      ('Beban Mesin', s.engineLoadPercent != null ? '${s.engineLoadPercent!.toStringAsFixed(1)} %' : '-'),
      ('Throttle', s.throttlePercent != null ? '${s.throttlePercent!.toStringAsFixed(1)} %' : '-'),
      ('Voltase Aki', s.batteryVoltage != null ? '${s.batteryVoltage!.toStringAsFixed(1)} V' : '-'),
      ('STFT B1', s.stftPercent != null ? '${s.stftPercent!.toStringAsFixed(1)} %' : '-'),
      ('LTFT B1', s.ltftPercent != null ? '${s.ltftPercent!.toStringAsFixed(1)} %' : '-'),
      ('MAP', s.mapKpa != null ? '${s.mapKpa} kPa' : '-'),
      ('Timing Adv', s.timingAdvanceDeg != null ? '${s.timingAdvanceDeg!.toStringAsFixed(1)} °' : '-'),
      ('IAT', s.intakeAirTempC != null ? '${s.intakeAirTempC} °C' : '-'),
      ('MAF', s.mafGramsPerSec != null ? '${s.mafGramsPerSec!.toStringAsFixed(2)} g/s' : '-'),
      ('O2 B1S1', s.o2VoltageB1S1 != null ? '${s.o2VoltageB1S1!.toStringAsFixed(2)} V' : '-'),
    ];

    final rows = <pw.TableRow>[];
    for (var i = 0; i < pairs.length; i += 3) {
      final cells = <pw.Widget>[];
      for (var j = 0; j < 3; j++) {
        if (i + j < pairs.length) {
          final item = pairs[i + j];
          cells.add(_cellText('${item.$1}: ${item.$2}'));
        } else {
          cells.add(_cellText(''));
        }
      }
      rows.add(pw.TableRow(children: cells));
    }

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          '6. Snapshot Parameter Sensor Mesin',
          style: pw.TextStyle(
            fontSize: 11,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.blueGrey900,
          ),
        ),
        pw.SizedBox(height: 4),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
          children: rows,
        ),
      ],
    );
  }

  pw.Widget _buildSeniorAdviceSection(SeniorMechanicAdvice advice) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.blue50,
        border: pw.Border.all(color: PdfColors.blue700, width: 0.7),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            '7. Analisa & Rekomendasi Mekanik Senior',
            style: pw.TextStyle(
              fontSize: 10.5,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.blue900,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            advice.headline,
            style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            advice.rootCauseAnalysis,
            style: const pw.TextStyle(fontSize: 9, lineSpacing: 1.5),
          ),
          pw.SizedBox(height: 4),
          ...List.generate(
            advice.actionSteps.length,
            (idx) => pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 2),
              child: pw.Text(
                '${idx + 1}. ${advice.actionSteps[idx]}',
                style: const pw.TextStyle(fontSize: 8.5, lineSpacing: 1.4),
              ),
            ),
          ),
          if (advice.priorityWarning != null) ...[
            pw.SizedBox(height: 3),
            pw.Text(
              'PERHATIAN: ${advice.priorityWarning!}',
              style: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.red800,
              ),
            ),
          ],
        ],
      ),
    );
  }

  pw.Widget _buildMechanicNotesSection(ServiceReport report) {
    final notes = report.vehicle.mechanicNotes.trim();
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey500, width: 0.6),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'Catatan & Rekomendasi Mekanik:',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            notes.isEmpty ? 'Tidak ada catatan tambahan.' : notes,
            style: const pw.TextStyle(fontSize: 9.5, lineSpacing: 2),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildSignatureRow() {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Column(
          children: [
            pw.Text('Diterima Pelanggan,', style: const pw.TextStyle(fontSize: 9.5)),
            pw.SizedBox(height: 34),
            pw.Text('(________________________)', style: const pw.TextStyle(fontSize: 9.5)),
          ],
        ),
        pw.Column(
          children: [
            pw.Text('Mekanik Pemeriksa,', style: const pw.TextStyle(fontSize: 9.5)),
            pw.SizedBox(height: 34),
            pw.Text('(________________________)', style: const pw.TextStyle(fontSize: 9.5)),
          ],
        ),
      ],
    );
  }

  pw.Widget _kv(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          label,
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
        ),
      ],
    );
  }

  pw.Widget _cellHeader(String text, {bool dark = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: pw.FontWeight.bold,
          color: dark ? PdfColors.blueGrey900 : PdfColors.white,
        ),
      ),
    );
  }

  pw.Widget _cellText(String text, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          lineSpacing: 1.5,
        ),
      ),
    );
  }
}
