import 'dart:convert';

import '../../domain/models/recording_session.dart';
import '../../domain/repositories/logging_repository.dart';
import '../database/app_database.dart';

class SqliteLoggingRepository implements LoggingRepository {
  SqliteLoggingRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  @override
  Future<RecordingSession> createSession({
    required String connectionMode,
    String? protocolInfo,
  }) async {
    final db = await _database.database;
    final startedAt = DateTime.now();

    final id = await db.insert('recording_sessions', {
      'started_at': startedAt.toIso8601String(),
      'connection_mode': connectionMode,
      'protocol_info': protocolInfo,
    });

    return RecordingSession(
      id: id,
      startedAt: startedAt,
      connectionMode: connectionMode,
      protocolInfo: protocolInfo,
    );
  }

  @override
  Future<void> endSession(int sessionId) async {
    final db = await _database.database;
    await db.update(
      'recording_sessions',
      {'ended_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  @override
  Future<void> insertSensorRecord(LoggedSensorRecord record) async {
    final db = await _database.database;
    await db.insert('sensor_logs', {
      'session_id': record.sessionId,
      'timestamp': record.timestamp.toIso8601String(),
      'rpm': record.rpm,
      'speed_kmh': record.speedKmh,
      'coolant_c': record.coolantTempC,
      'engine_load_pct': record.engineLoadPercent,
      'throttle_pct': record.throttlePercent,
      'battery_v': record.batteryVoltage,
      'active_dtcs': jsonEncode(record.activeDtcs),
    });
  }

  @override
  Future<List<RecordingSession>> listSessions() async {
    final db = await _database.database;
    final rows = await db.rawQuery('''
      SELECT s.id,
             s.started_at,
             s.ended_at,
             s.connection_mode,
             s.protocol_info,
             COUNT(l.id) AS sample_count
      FROM recording_sessions s
      LEFT JOIN sensor_logs l ON l.session_id = s.id
      GROUP BY s.id
      ORDER BY s.id DESC
    ''');

    return rows.map((row) {
      final endedAtRaw = row['ended_at'] as String?;
      return RecordingSession(
        id: row['id']! as int,
        startedAt: DateTime.parse(row['started_at']! as String),
        endedAt: endedAtRaw != null ? DateTime.parse(endedAtRaw) : null,
        connectionMode: row['connection_mode']! as String,
        protocolInfo: row['protocol_info'] as String?,
        sampleCount: (row['sample_count'] as int?) ?? 0,
      );
    }).toList();
  }

  @override
  Future<List<LoggedSensorRecord>> getSessionRecords(int sessionId) async {
    final db = await _database.database;
    final rows = await db.query(
      'sensor_logs',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'id ASC',
    );

    return rows.map((row) {
      final dtcRaw = row['active_dtcs'] as String? ?? '[]';
      final decodedDtcs = _decodeDtcList(dtcRaw);

      return LoggedSensorRecord(
        id: row['id'] as int?,
        sessionId: row['session_id']! as int,
        timestamp: DateTime.parse(row['timestamp']! as String),
        rpm: (row['rpm'] as num?)?.toDouble(),
        speedKmh: row['speed_kmh'] as int?,
        coolantTempC: row['coolant_c'] as int?,
        engineLoadPercent: (row['engine_load_pct'] as num?)?.toDouble(),
        throttlePercent: (row['throttle_pct'] as num?)?.toDouble(),
        batteryVoltage: (row['battery_v'] as num?)?.toDouble(),
        activeDtcs: decodedDtcs,
      );
    }).toList();
  }

  @override
  Future<void> deleteSession(int sessionId) async {
    final db = await _database.database;
    await db.delete(
      'recording_sessions',
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  List<String> _decodeDtcList(String raw) {
    if (raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded.map((e) => e.toString()).toList();
      }
    } catch (_) {
      // Fallback jika format dipisahkan koma.
      return raw
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }
}
