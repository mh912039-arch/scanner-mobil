import '../models/recording_session.dart';

/// Kontrak penyimpanan lokal untuk perekaman sesi sensor & DTC.
abstract interface class LoggingRepository {
  Future<RecordingSession> createSession({
    required String connectionMode,
    String? protocolInfo,
  });

  Future<void> endSession(int sessionId);

  Future<void> insertSensorRecord(LoggedSensorRecord record);

  Future<List<RecordingSession>> listSessions();

  Future<List<LoggedSensorRecord>> getSessionRecords(int sessionId);

  Future<void> deleteSession(int sessionId);
}
