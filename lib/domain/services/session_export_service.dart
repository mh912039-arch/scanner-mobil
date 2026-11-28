import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/recording_session.dart';

enum ExportFormat {
  csv,
  json,
}

/// Menghasilkan konten CSV/JSON dari sesi rekaman dan membagikannya melalui Share Sheet.
class SessionExportService {
  const SessionExportService();

  /// Membangun string CSV standar (RFC 4180) untuk dibuka di Excel / Google Sheets.
  String buildCsv(
    RecordingSession session,
    List<LoggedSensorRecord> records,
  ) {
    final buffer = StringBuffer();
    buffer.writeln(
      'session_id,timestamp,rpm,speed_kmh,coolant_c,engine_load_pct,throttle_pct,battery_v,active_dtcs',
    );

    for (final r in records) {
      final dtcsJoined = r.activeDtcs.join(';');
      final fields = [
        session.id.toString(),
        r.timestamp.toIso8601String(),
        r.rpm?.toStringAsFixed(1) ?? '',
        r.speedKmh?.toString() ?? '',
        r.coolantTempC?.toString() ?? '',
        r.engineLoadPercent?.toStringAsFixed(1) ?? '',
        r.throttlePercent?.toStringAsFixed(1) ?? '',
        r.batteryVoltage?.toStringAsFixed(2) ?? '',
        _escapeCsvField(dtcsJoined),
      ];
      buffer.writeln(fields.join(','));
    }

    return buffer.toString();
  }

  /// Membangun string JSON terstruktur lengkap dengan metadata sesi dan sampel sensor.
  String buildJson(
    RecordingSession session,
    List<LoggedSensorRecord> records,
  ) {
    final payload = {
      'session': {
        'id': session.id,
        'started_at': session.startedAt.toIso8601String(),
        'ended_at': session.endedAt?.toIso8601String(),
        'connection_mode': session.connectionMode,
        'protocol_info': session.protocolInfo,
        'sample_count': records.length,
      },
      'records': records
          .map(
            (r) => {
              'timestamp': r.timestamp.toIso8601String(),
              'rpm': r.rpm,
              'speed_kmh': r.speedKmh,
              'coolant_c': r.coolantTempC,
              'engine_load_pct': r.engineLoadPercent,
              'throttle_pct': r.throttlePercent,
              'battery_v': r.batteryVoltage,
              'active_dtcs': r.activeDtcs,
            },
          )
          .toList(),
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<File> writeExportFile(
    RecordingSession session,
    List<LoggedSensorRecord> records,
    ExportFormat format, {
    Directory? targetDirectory,
  }) async {
    final dir = targetDirectory ?? await getTemporaryDirectory();
    final ext = format == ExportFormat.csv ? 'csv' : 'json';
    final stamp = session.startedAt
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final file = File('${dir.path}/obd_session_${session.id}_$stamp.$ext');
    final content = format == ExportFormat.csv
        ? buildCsv(session, records)
        : buildJson(session, records);

    return file.writeAsString(content, flush: true);
  }

  Future<ShareResult> exportAndShare(
    RecordingSession session,
    List<LoggedSensorRecord> records,
    ExportFormat format,
  ) async {
    final file = await writeExportFile(session, records, format);
    final label = format == ExportFormat.csv ? 'CSV' : 'JSON';

    return SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'Log Data OBD-II Sesi #${session.id} ($label)',
        text: 'Ekspor data sensor & DTC OBD-II (Sesi #${session.id}).',
      ),
    );
  }

  String _escapeCsvField(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      final escaped = value.replaceAll('"', '""');
      return '"$escaped"';
    }
    return value;
  }
}
