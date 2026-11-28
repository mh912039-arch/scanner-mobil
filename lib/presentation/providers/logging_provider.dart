import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/obd_connection_config.dart';
import '../../domain/models/obd_sensor_snapshot.dart';
import '../../domain/models/recording_session.dart';
import '../../domain/repositories/logging_repository.dart';
import '../../domain/services/session_export_service.dart';
import 'obd_providers.dart';

class LoggingState {
  const LoggingState({
    this.activeSession,
    this.activeSampleCount = 0,
    this.sessions = const [],
    this.isLoadingSessions = false,
    this.isExporting = false,
    this.errorMessage,
  });

  final RecordingSession? activeSession;
  final int activeSampleCount;
  final List<RecordingSession> sessions;
  final bool isLoadingSessions;
  final bool isExporting;
  final String? errorMessage;

  bool get isRecording => activeSession != null;

  LoggingState copyWith({
    RecordingSession? activeSession,
    bool clearActiveSession = false,
    int? activeSampleCount,
    List<RecordingSession>? sessions,
    bool? isLoadingSessions,
    bool? isExporting,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return LoggingState(
      activeSession:
          clearActiveSession ? null : (activeSession ?? this.activeSession),
      activeSampleCount: activeSampleCount ?? this.activeSampleCount,
      sessions: sessions ?? this.sessions,
      isLoadingSessions: isLoadingSessions ?? this.isLoadingSessions,
      isExporting: isExporting ?? this.isExporting,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final loggingProvider =
    StateNotifierProvider<LoggingNotifier, LoggingState>((ref) {
  final notifier = LoggingNotifier(
    ref,
    ref.watch(loggingRepositoryProvider),
    ref.watch(sessionExportServiceProvider),
  );
  notifier.loadSessions();
  return notifier;
});

class LoggingNotifier extends StateNotifier<LoggingState> {
  LoggingNotifier(this._ref, this._repository, this._exportService)
      : super(const LoggingState());

  final Ref _ref;
  final LoggingRepository _repository;
  final SessionExportService _exportService;

  Future<void> loadSessions() async {
    state = state.copyWith(isLoadingSessions: true, clearErrorMessage: true);
    try {
      final list = await _repository.listSessions();
      state = state.copyWith(sessions: list, isLoadingSessions: false);
    } catch (e) {
      state = state.copyWith(
        isLoadingSessions: false,
        errorMessage: 'Gagal memuat riwayat sesi: $e',
      );
    }
  }

  Future<void> toggleRecording() async {
    if (state.isRecording) {
      await stopRecording();
    } else {
      await startRecording();
    }
  }

  Future<void> startRecording() async {
    if (state.isRecording) return;

    try {
      final terminalState = _ref.read(obdTerminalProvider);
      final modeLabel = switch (terminalState.mode) {
        ObdTransportMode.wifi =>
          'Wi-Fi (${terminalState.wifiHost}:${terminalState.wifiPort})',
        ObdTransportMode.bluetooth =>
          'Bluetooth (${terminalState.selectedDevice?.name ?? 'SPP'})',
        ObdTransportMode.demo => 'Mode Demo (Simulasi)',
      };

      final session = await _repository.createSession(
        connectionMode: modeLabel,
        protocolInfo: terminalState.activeProtocolDescription,
      );

      state = state.copyWith(
        activeSession: session,
        activeSampleCount: 0,
        clearErrorMessage: true,
      );
      await loadSessions();
    } catch (e) {
      state = state.copyWith(
        errorMessage: 'Gagal memulai perekaman sesi: $e',
      );
    }
  }

  Future<void> stopRecording() async {
    final active = state.activeSession;
    if (active == null) return;

    try {
      await _repository.endSession(active.id);
      state = state.copyWith(
        clearActiveSession: true,
        activeSampleCount: 0,
        clearErrorMessage: true,
      );
      await loadSessions();
    } catch (e) {
      state = state.copyWith(
        errorMessage: 'Gagal menghentikan sesi rekaman: $e',
      );
    }
  }

  Future<void> recordSnapshotIfActive(
    ObdSensorSnapshot snapshot, {
    List<String> activeDtcs = const [],
  }) async {
    final active = state.activeSession;
    if (active == null) return;

    try {
      await _repository.insertSensorRecord(
        LoggedSensorRecord(
          sessionId: active.id,
          timestamp: snapshot.timestamp,
          rpm: snapshot.rpm,
          speedKmh: snapshot.speedKmh,
          coolantTempC: snapshot.coolantTempC,
          engineLoadPercent: snapshot.engineLoadPercent,
          throttlePercent: snapshot.throttlePercent,
          batteryVoltage: snapshot.batteryVoltage,
          activeDtcs: activeDtcs,
        ),
      );
      if (mounted && state.activeSession?.id == active.id) {
        state = state.copyWith(activeSampleCount: state.activeSampleCount + 1);
      }
    } catch (_) {
      // Jangan ganggu loop polling live apabila terjadi error tulis DB sesaat.
    }
  }

  Future<void> deleteSession(int sessionId) async {
    if (state.activeSession?.id == sessionId) {
      await stopRecording();
    }
    await _repository.deleteSession(sessionId);
    await loadSessions();
  }

  Future<List<LoggedSensorRecord>> fetchRecords(int sessionId) {
    return _repository.getSessionRecords(sessionId);
  }

  Future<void> exportSession(
    RecordingSession session,
    ExportFormat format,
  ) async {
    state = state.copyWith(isExporting: true, clearErrorMessage: true);
    try {
      final records = await _repository.getSessionRecords(session.id);
      await _exportService.exportAndShare(session, records, format);
      state = state.copyWith(isExporting: false);
    } catch (e) {
      state = state.copyWith(
        isExporting: false,
        errorMessage: 'Gagal mengekspor sesi: $e',
      );
    }
  }
}
