import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scanner_mobil/data/transport/mock_obd_transport.dart';
import 'package:scanner_mobil/domain/models/obd_connection_config.dart';
import 'package:scanner_mobil/domain/models/tb_relearn_models.dart';
import 'package:scanner_mobil/presentation/providers/obd_providers.dart';
import 'package:scanner_mobil/presentation/providers/tb_relearn_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TbPreCheckResult & TbRelearnCatalog', () {
    test(
        'mengevaluasi syarat suhu coolant >= 70C, aki >= 12.2V, throttle idle, & DTC',
        () {
      const passed = TbPreCheckResult(
        coolantTempC: 85,
        batteryVoltage: 12.6,
        throttlePercent: 14.0,
        storedDtcCount: 0,
      );
      expect(passed.isCoolantReady, isTrue);
      expect(passed.isBatteryReady, isTrue);
      expect(passed.isThrottleIdle, isTrue);
      expect(passed.hasStoredDtcs, isFalse);
      expect(passed.allObdChecksPassed, isTrue);

      const failed = TbPreCheckResult(
        coolantTempC: 55,
        batteryVoltage: 11.8,
        throttlePercent: 35.0,
        storedDtcCount: 2,
      );
      expect(failed.isCoolantReady, isFalse);
      expect(failed.isBatteryReady, isFalse);
      expect(failed.isThrottleIdle, isFalse);
      expect(failed.hasStoredDtcs, isTrue);
      expect(failed.allObdChecksPassed, isFalse);
    });

    test('seluruh 4 merek tersedia dengan langkah dan monitor idle akhir', () {
      for (final brand in TbRelearnBrand.values) {
        final steps = TbRelearnCatalog.stepsFor(brand);
        expect(steps, isNotEmpty);
        expect(steps.last.showLiveRpmMonitor, isTrue);
      }

      expect(TbRelearnCatalog.stepsFor(TbRelearnBrand.nissan).length, 6);
      expect(
        TbRelearnCatalog.isRpmInTargetRange(750),
        isTrue,
      );
      expect(
        TbRelearnCatalog.isRpmInTargetRange(1100),
        isFalse,
      );
      expect(
        TbRelearnCatalog.isRpmInTargetRange(
          3000,
          minRpm: 2800,
          maxRpm: 3200,
        ),
        isTrue,
      );
    });
  });

  group('TbRelearnNotifier timer & live pre-check', () {
    test('countdown timer menghitung mundur hingga 0 dan memicu haptic callback',
        () {
      var hapticTriggered = false;
      final container = ProviderContainer(
        overrides: [
          tbRelearnProvider.overrideWith((ref) {
            final notifier = TbRelearnNotifier(
              ref,
              ref.watch(obdParserProvider),
              onTimerCompletedHaptic: () async {
                hapticTriggered = true;
              },
            );
            ref.onDispose(notifier.disposeResources);
            return notifier;
          }),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(tbRelearnProvider.notifier);

      // Nissan langkah 1: 3 detik
      expect(container.read(tbRelearnProvider).remainingSeconds, 3);
      notifier.startTimer();
      expect(container.read(tbRelearnProvider).isTimerRunning, isTrue);

      notifier.tickCountdown();
      expect(container.read(tbRelearnProvider).remainingSeconds, 2);
      notifier.tickCountdown();
      expect(container.read(tbRelearnProvider).remainingSeconds, 1);
      notifier.tickCountdown();

      final endState = container.read(tbRelearnProvider);
      expect(endState.remainingSeconds, 0);
      expect(endState.isTimerRunning, isFalse);
      expect(endState.timerCompleted, isTrue);
      expect(hapticTriggered, isTrue);

      // Pindah ke langkah 2 (5 detik) dan merek Toyota/Daihatsu
      notifier.nextStep();
      expect(container.read(tbRelearnProvider).remainingSeconds, 5);
      notifier.selectBrand(TbRelearnBrand.toyotaDaihatsu);
      expect(container.read(tbRelearnProvider).currentStepIndex, 0);
      expect(container.read(tbRelearnProvider).totalStepSeconds, 0);
    });

    test('runPreCheck membaca data live dari MockObdTransport', () async {
      final mockTransport = MockObdTransport(
        fixedResponseDelay: const Duration(milliseconds: 5),
      );

      final container = ProviderContainer(
        overrides: [
          mockTransportProvider.overrideWithValue(mockTransport),
        ],
      );
      addTearDown(container.dispose);

      final terminal = container.read(obdTerminalProvider.notifier);
      terminal.setMode(ObdTransportMode.demo);
      await terminal.connectAndInitialize();

      await container.read(tbRelearnProvider.notifier).runPreCheck();
      final state = container.read(tbRelearnProvider);

      expect(state.preCheckError, isNull);
      expect(state.coolantTempC, greaterThanOrEqualTo(70));
      expect(state.batteryVoltage, greaterThanOrEqualTo(12.2));
      expect(state.throttlePercent, isNotNull);
      expect(state.liveRpm, isNotNull);
    });
  });
}
