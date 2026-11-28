import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/obd_constants.dart';
import '../../core/errors/obd_exception.dart';
import '../../domain/models/obd_connection_state.dart';
import '../../domain/models/tb_relearn_models.dart';
import '../../domain/protocol/obd_parser.dart';
import 'dashboard_provider.dart';
import 'dtc_provider.dart';
import 'obd_providers.dart';

class TbRelearnState {
  const TbRelearnState({
    this.selectedBrand = TbRelearnBrand.nissan,
    this.currentStepIndex = 0,
    this.remainingSeconds = 3,
    this.totalStepSeconds = 3,
    this.isTimerRunning = false,
    this.timerCompleted = false,
    this.isPreChecking = false,
    this.isLiveMonitoring = false,
    this.coolantTempC,
    this.batteryVoltage,
    this.throttlePercent,
    this.liveRpm,
    this.preCheckError,
    this.lastCheckedAt,
  });

  final TbRelearnBrand selectedBrand;
  final int currentStepIndex;
  final int remainingSeconds;
  final int totalStepSeconds;
  final bool isTimerRunning;
  final bool timerCompleted;
  final bool isPreChecking;
  final bool isLiveMonitoring;
  final int? coolantTempC;
  final double? batteryVoltage;
  final double? throttlePercent;
  final double? liveRpm;
  final String? preCheckError;
  final DateTime? lastCheckedAt;

  List<TbRelearnStep> get steps => TbRelearnCatalog.stepsFor(selectedBrand);

  TbRelearnStep get currentStep => steps[currentStepIndex];

  bool get hasNextStep => currentStepIndex < steps.length - 1;

  bool get hasPreviousStep => currentStepIndex > 0;

  TbRelearnState copyWith({
    TbRelearnBrand? selectedBrand,
    int? currentStepIndex,
    int? remainingSeconds,
    int? totalStepSeconds,
    bool? isTimerRunning,
    bool? timerCompleted,
    bool? isPreChecking,
    bool? isLiveMonitoring,
    int? coolantTempC,
    double? batteryVoltage,
    double? throttlePercent,
    double? liveRpm,
    String? preCheckError,
    bool clearPreCheckError = false,
    DateTime? lastCheckedAt,
  }) {
    return TbRelearnState(
      selectedBrand: selectedBrand ?? this.selectedBrand,
      currentStepIndex: currentStepIndex ?? this.currentStepIndex,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      totalStepSeconds: totalStepSeconds ?? this.totalStepSeconds,
      isTimerRunning: isTimerRunning ?? this.isTimerRunning,
      timerCompleted: timerCompleted ?? this.timerCompleted,
      isPreChecking: isPreChecking ?? this.isPreChecking,
      isLiveMonitoring: isLiveMonitoring ?? this.isLiveMonitoring,
      coolantTempC: coolantTempC ?? this.coolantTempC,
      batteryVoltage: batteryVoltage ?? this.batteryVoltage,
      throttlePercent: throttlePercent ?? this.throttlePercent,
      liveRpm: liveRpm ?? this.liveRpm,
      preCheckError:
          clearPreCheckError ? null : (preCheckError ?? this.preCheckError),
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    );
  }
}

final tbRelearnProvider =
    StateNotifierProvider<TbRelearnNotifier, TbRelearnState>((ref) {
  final notifier = TbRelearnNotifier(
    ref,
    ref.watch(obdParserProvider),
  );

  ref.listen<ObdConnectionState>(
    obdTerminalProvider.select((s) => s.connectionState),
    (previous, next) {
      if (!next.isActiveConnection) {
        notifier.stopLiveMonitor();
      }
    },
  );

  ref.onDispose(() => notifier.disposeResources());
  return notifier;
});

class TbRelearnNotifier extends StateNotifier<TbRelearnState> {
  TbRelearnNotifier(
    this._ref,
    this._parser, {
    Future<void> Function()? onTimerCompletedHaptic,
  })  : _onTimerCompletedHaptic =
            onTimerCompletedHaptic ?? _defaultHapticFeedback,
        super(const TbRelearnState()) {
    _syncStepTimer(0);
  }

  final Ref _ref;
  final ObdParser _parser;
  final Future<void> Function() _onTimerCompletedHaptic;

  Timer? _countdownTimer;
  bool _monitorLoopActive = false;
  int _monitorGeneration = 0;

  static Future<void> _defaultHapticFeedback() async {
    try {
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 180));
      await HapticFeedback.vibrate();
    } catch (_) {
      // Abaikan pada platform/unit test tanpa haptic hardware.
    }
  }

  void selectBrand(TbRelearnBrand brand) {
    if (state.selectedBrand == brand) return;
    _cancelTimerOnly();
    stopLiveMonitor();
    state = state.copyWith(
      selectedBrand: brand,
      currentStepIndex: 0,
      isTimerRunning: false,
      timerCompleted: false,
    );
    _syncStepTimer(0);
  }

  void goToStep(int index) {
    final steps = state.steps;
    if (index < 0 || index >= steps.length) return;
    _cancelTimerOnly();
    if (!steps[index].showLiveRpmMonitor) {
      stopLiveMonitor();
    }
    _syncStepTimer(index);
  }

  void nextStep() {
    if (state.hasNextStep) {
      goToStep(state.currentStepIndex + 1);
    }
  }

  void previousStep() {
    if (state.hasPreviousStep) {
      goToStep(state.currentStepIndex - 1);
    }
  }

  void _syncStepTimer(int stepIndex) {
    final step = state.steps[stepIndex];
    final secs = step.timerSeconds ?? 0;
    state = state.copyWith(
      currentStepIndex: stepIndex,
      remainingSeconds: secs,
      totalStepSeconds: secs,
      isTimerRunning: false,
      timerCompleted: false,
    );
  }

  void startTimer() {
    if (state.totalStepSeconds <= 0 || state.isTimerRunning) return;
    if (state.remainingSeconds <= 0) {
      state = state.copyWith(
        remainingSeconds: state.totalStepSeconds,
        timerCompleted: false,
      );
    }

    _cancelTimerOnly();
    state = state.copyWith(isTimerRunning: true, timerCompleted: false);
    _countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => tickCountdown(),
    );
  }

  void pauseTimer() {
    _cancelTimerOnly();
    state = state.copyWith(isTimerRunning: false);
  }

  void resetTimer() {
    _cancelTimerOnly();
    state = state.copyWith(
      remainingSeconds: state.totalStepSeconds,
      isTimerRunning: false,
      timerCompleted: false,
    );
  }

  /// Satu detik hitungan mundur (public agar dapat diuji deterministik di unit test).
  void tickCountdown() {
    if (!state.isTimerRunning) return;
    final next = state.remainingSeconds - 1;
    if (next <= 0) {
      _cancelTimerOnly();
      state = state.copyWith(
        remainingSeconds: 0,
        isTimerRunning: false,
        timerCompleted: true,
      );
      unawaited(_onTimerCompletedHaptic());
    } else {
      state = state.copyWith(remainingSeconds: next);
    }
  }

  /// Membaca Suhu Coolant (`0105`), Voltase Aki (`ATRV`), Throttle (`0111`), dan RPM (`010C`)
  /// secara live dari transport aktif untuk memverifikasi syarat awal TB Relearn.
  Future<void> runPreCheck() async {
    if (state.isPreChecking) return;
    final terminalState = _ref.read(obdTerminalProvider);
    if (!terminalState.isReadyForCommands) {
      state = state.copyWith(
        preCheckError:
            'Adaptor ELM327 / Mode Demo belum terhubung. Hubungkan terlebih dahulu untuk membaca syarat live OBD.',
      );
      return;
    }

    state = state.copyWith(isPreChecking: true, clearPreCheckError: true);

    try {
      await _ref.read(dashboardProvider.notifier).runPaused(() async {
        final terminal = _ref.read(obdTerminalProvider.notifier);
        final coolantRaw = await terminal.enqueueCommand(
          ObdConstants.pidCoolantTemp,
        );
        final voltRaw = await terminal.enqueueCommand(
          ObdConstants.cmdBatteryVoltage,
        );
        final throttleRaw = await terminal.enqueueCommand(
          ObdConstants.pidThrottlePos,
        );
        final rpmRaw = await terminal.enqueueCommand(
          ObdConstants.pidEngineRpm,
        );

        state = state.copyWith(
          isPreChecking: false,
          coolantTempC: _parser.parseCoolantTempC(coolantRaw),
          batteryVoltage: _parser.parseBatteryVoltage(voltRaw),
          throttlePercent: _parser.parseThrottlePositionPercent(throttleRaw),
          liveRpm: _parser.parseRpm(rpmRaw),
          lastCheckedAt: DateTime.now(),
        );
      });
    } on ObdException catch (e) {
      state = state.copyWith(isPreChecking: false, preCheckError: e.message);
    } catch (e) {
      state = state.copyWith(
        isPreChecking: false,
        preCheckError: 'Gagal membaca syarat OBD: $e',
      );
    }
  }

  /// Memulai pemantauan RPM (`010C`), Coolant (`0105`), dan Throttle (`0111`) secara live
  /// saat langkah pemanasan / fase idle berlangsung.
  void startLiveMonitor() {
    if (_monitorLoopActive) return;
    if (!_ref.read(obdTerminalProvider).isReadyForCommands) {
      state = state.copyWith(
        preCheckError: 'Hubungkan adaptor ELM327 / Mode Demo untuk memantau RPM live.',
      );
      return;
    }

    _ref.read(dashboardProvider.notifier).stopPolling();
    _monitorLoopActive = true;
    final generation = ++_monitorGeneration;
    state = state.copyWith(isLiveMonitoring: true, clearPreCheckError: true);
    unawaited(_liveMonitorLoop(generation));
  }

  void stopLiveMonitor() {
    _monitorGeneration++;
    _monitorLoopActive = false;
    if (mounted && state.isLiveMonitoring) {
      state = state.copyWith(isLiveMonitoring: false);
    }
  }

  void toggleLiveMonitor() {
    if (state.isLiveMonitoring) {
      stopLiveMonitor();
    } else {
      startLiveMonitor();
    }
  }

  Future<void> _liveMonitorLoop(int generation) async {
    final terminal = _ref.read(obdTerminalProvider.notifier);

    while (_monitorLoopActive && generation == _monitorGeneration && mounted) {
      if (!_ref.read(obdTerminalProvider).isReadyForCommands) {
        stopLiveMonitor();
        break;
      }

      try {
        final rpmRaw = await terminal.enqueueCommand(
          ObdConstants.pidEngineRpm,
          timeout: const Duration(milliseconds: 1500),
        );
        final coolantRaw = await terminal.enqueueCommand(
          ObdConstants.pidCoolantTemp,
          timeout: const Duration(milliseconds: 1500),
        );
        final throttleRaw = await terminal.enqueueCommand(
          ObdConstants.pidThrottlePos,
          timeout: const Duration(milliseconds: 1500),
        );

        if (!_monitorLoopActive ||
            generation != _monitorGeneration ||
            !mounted) {
          break;
        }

        state = state.copyWith(
          liveRpm: _parser.parseRpm(rpmRaw),
          coolantTempC: _parser.parseCoolantTempC(coolantRaw),
          throttlePercent: _parser.parseThrottlePositionPercent(throttleRaw),
          lastCheckedAt: DateTime.now(),
        );
      } on ObdNotConnectedException {
        stopLiveMonitor();
        break;
      } on ObdCommandCancelledException {
        stopLiveMonitor();
        break;
      } catch (_) {
        // Lewati error sesaat selama siklus idle agar monitor tidak langsung mati.
      }

      await Future<void>.delayed(const Duration(milliseconds: 180));
    }
  }

  Future<bool> clearDtcBeforeRelearn() async {
    final wasMonitoring = state.isLiveMonitoring;
    if (wasMonitoring) stopLiveMonitor();

    final ok = await _ref.read(dtcProvider.notifier).clearDtcs();
    if (wasMonitoring && mounted) {
      startLiveMonitor();
    }
    return ok;
  }

  void _cancelTimerOnly() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
  }

  void disposeResources() {
    _cancelTimerOnly();
    stopLiveMonitor();
  }
}
