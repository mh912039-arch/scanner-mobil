import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/obd_constants.dart';
import '../../core/errors/obd_exception.dart';
import '../../domain/models/obd_connection_state.dart';
import '../../domain/models/obd_sensor_snapshot.dart';
import '../../domain/protocol/obd_parser.dart';
import 'dtc_provider.dart';
import 'logging_provider.dart';
import 'obd_providers.dart';

class DashboardState {
  const DashboardState({
    this.isPolling = false,
    this.includeMechanicPids = true,
    this.snapshot,
    this.history = const [],
    this.refreshRateHz = 0,
    this.pollingError,
    this.cycleCount = 0,
  });

  final bool isPolling;
  final bool includeMechanicPids;
  final ObdSensorSnapshot? snapshot;
  final List<ObdSensorSnapshot> history;
  final double refreshRateHz;
  final String? pollingError;
  final int cycleCount;

  DashboardState copyWith({
    bool? isPolling,
    bool? includeMechanicPids,
    ObdSensorSnapshot? snapshot,
    List<ObdSensorSnapshot>? history,
    double? refreshRateHz,
    String? pollingError,
    bool clearPollingError = false,
    int? cycleCount,
  }) {
    return DashboardState(
      isPolling: isPolling ?? this.isPolling,
      includeMechanicPids: includeMechanicPids ?? this.includeMechanicPids,
      snapshot: snapshot ?? this.snapshot,
      history: history ?? this.history,
      refreshRateHz: refreshRateHz ?? this.refreshRateHz,
      pollingError:
          clearPollingError ? null : (pollingError ?? this.pollingError),
      cycleCount: cycleCount ?? this.cycleCount,
    );
  }
}

final dashboardProvider =
    StateNotifierProvider<DashboardNotifier, DashboardState>((ref) {
  final notifier = DashboardNotifier(ref, ref.watch(obdParserProvider));

  ref.listen<ObdConnectionState>(
    obdTerminalProvider.select((s) => s.connectionState),
    (previous, next) {
      if (!next.isActiveConnection) {
        notifier.stopPolling();
      }
    },
  );

  ref.onDispose(() => notifier.stopPolling());
  return notifier;
});

class DashboardNotifier extends StateNotifier<DashboardState> {
  DashboardNotifier(this._ref, this._parser) : super(const DashboardState());

  final Ref _ref;
  final ObdParser _parser;

  static const int _maxHistoryLength = 60;

  bool _loopRunning = false;
  int _loopGeneration = 0;

  void setIncludeMechanicPids(bool enabled) {
    state = state.copyWith(includeMechanicPids: enabled);
  }

  void clearHistory() {
    state = state.copyWith(history: const []);
  }

  void startPolling() {
    final terminalState = _ref.read(obdTerminalProvider);
    if (!terminalState.isReadyForCommands) {
      state = state.copyWith(
        pollingError:
            'Hubungkan adaptor ELM327 atau Mode Demo terlebih dahulu untuk memulai Live Dashboard.',
      );
      return;
    }
    if (_loopRunning) return;

    _loopRunning = true;
    final generation = ++_loopGeneration;
    state = state.copyWith(isPolling: true, clearPollingError: true);
    unawaited(_pollLoop(generation));
  }

  void stopPolling() {
    _loopGeneration++;
    _loopRunning = false;
    if (mounted) {
      state = state.copyWith(isPolling: false, refreshRateHz: 0);
    }
  }

  void togglePolling() {
    if (state.isPolling) {
      stopPolling();
    } else {
      startPolling();
    }
  }

  Future<T> runPaused<T>(Future<T> Function() action) async {
    final wasPolling = state.isPolling;
    if (wasPolling) {
      stopPolling();
    }
    try {
      return await action();
    } finally {
      if (wasPolling &&
          mounted &&
          _ref.read(obdTerminalProvider).isReadyForCommands) {
        startPolling();
      }
    }
  }

  Future<void> _pollLoop(int generation) async {
    final terminalNotifier = _ref.read(obdTerminalProvider.notifier);

    while (_loopRunning && generation == _loopGeneration && mounted) {
      final tState = _ref.read(obdTerminalProvider);
      if (!tState.isReadyForCommands) {
        stopPolling();
        break;
      }

      final cycleStart = DateTime.now();
      var current = state.snapshot ?? ObdSensorSnapshot(timestamp: cycleStart);
      var hadFatalError = false;
      var consecutiveTimeouts = 0;

      final shouldPollVoltage = state.cycleCount % 5 == 0;
      final includePro = state.includeMechanicPids;

      // Untuk menjaga responsivitas RPM/Speed tetap tinggi di adaptor asli,
      // parameter suhu/trim lambat (Coolant, IAT, LTFT) bisa tetap dipoll tiap siklus di Pro
      // karena antrean sekuensial sudah mencegah tabrakan buffer.
      final pidsToPoll = <String>[
        ...ObdConstants.coreDashboardPids,
        if (includePro) ...ObdConstants.mechanicDashboardPids,
        if (shouldPollVoltage) ObdConstants.cmdBatteryVoltage,
      ];

      for (final cmd in pidsToPoll) {
        if (!_loopRunning || generation != _loopGeneration || !mounted) {
          break;
        }
        try {
          final raw = await terminalNotifier.enqueueCommand(
            cmd,
            timeout: const Duration(milliseconds: 1500),
          );

          current = switch (cmd) {
            ObdConstants.pidEngineRpm => current.copyWith(
                rpm: _parser.parseRpm(raw),
              ),
            ObdConstants.pidVehicleSpeed => current.copyWith(
                speedKmh: _parser.parseSpeedKmh(raw),
              ),
            ObdConstants.pidCoolantTemp => current.copyWith(
                coolantTempC: _parser.parseCoolantTempC(raw),
              ),
            ObdConstants.pidEngineLoad => current.copyWith(
                engineLoadPercent: _parser.parseEngineLoadPercent(raw),
              ),
            ObdConstants.pidThrottlePos => current.copyWith(
                throttlePercent: _parser.parseThrottlePositionPercent(raw),
              ),
            ObdConstants.pidStftBank1 => current.copyWith(
                stftPercent: _parser.parseStftPercent(raw),
              ),
            ObdConstants.pidLtftBank1 => current.copyWith(
                ltftPercent: _parser.parseLtftPercent(raw),
              ),
            ObdConstants.pidMapKpa => current.copyWith(
                mapKpa: _parser.parseMapKpa(raw),
              ),
            ObdConstants.pidTimingAdvance => current.copyWith(
                timingAdvanceDeg: _parser.parseTimingAdvanceDeg(raw),
              ),
            ObdConstants.pidIntakeAirTemp => current.copyWith(
                intakeAirTempC: _parser.parseIntakeAirTempC(raw),
              ),
            ObdConstants.pidMafRate => current.copyWith(
                mafGramsPerSec: _parser.parseMafGramsPerSec(raw),
              ),
            ObdConstants.pidO2VoltageB1S1 => current.copyWith(
                o2VoltageB1S1: _parser.parseO2VoltageB1S1(raw),
              ),
            ObdConstants.cmdBatteryVoltage => current.copyWith(
                batteryVoltage: _parser.parseBatteryVoltage(raw),
              ),
            _ => current,
          };
          consecutiveTimeouts = 0;
        } on ObdNotConnectedException catch (e) {
          hadFatalError = true;
          state = state.copyWith(pollingError: e.message);
          break;
        } on ObdCommandCancelledException {
          hadFatalError = true;
          break;
        } on ObdCommandTimeoutException catch (e) {
          consecutiveTimeouts++;
          if (consecutiveTimeouts >= 3) {
            state = state.copyWith(
              pollingError: 'ECU lambat/tidak merespons (${e.command}).',
            );
          }
        } catch (e) {
          state = state.copyWith(pollingError: e.toString());
        }
      }

      if (hadFatalError ||
          !_loopRunning ||
          generation != _loopGeneration ||
          !mounted) {
        stopPolling();
        break;
      }

      final cycleEnd = DateTime.now();
      final elapsedMs = cycleEnd.difference(cycleStart).inMilliseconds;
      final pidsPerSecond =
          elapsedMs > 0 ? (pidsToPoll.length * 1000.0) / elapsedMs : 0.0;

      final completedSnapshot = current.copyWith(timestamp: cycleEnd);
      final updatedHistory = List<ObdSensorSnapshot>.from(state.history)
        ..add(completedSnapshot);
      if (updatedHistory.length > _maxHistoryLength) {
        updatedHistory.removeRange(0, updatedHistory.length - _maxHistoryLength);
      }

      state = state.copyWith(
        snapshot: completedSnapshot,
        history: updatedHistory,
        refreshRateHz: pidsPerSecond,
        cycleCount: state.cycleCount + 1,
        clearPollingError: consecutiveTimeouts == 0,
      );

      final activeDtcs =
          _ref.read(dtcProvider).entries.map((e) => e.code).toList();
      unawaited(
        _ref.read(loggingProvider.notifier).recordSnapshotIfActive(
              completedSnapshot,
              activeDtcs: activeDtcs,
            ),
      );

      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  }
}
