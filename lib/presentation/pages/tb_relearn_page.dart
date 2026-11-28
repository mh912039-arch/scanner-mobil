import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/tb_relearn_models.dart';
import '../providers/dtc_provider.dart';
import '../providers/obd_providers.dart';
import '../providers/tb_relearn_provider.dart';

/// Halaman Asisten TB Relearn (Kalibrasi Throttle Body Manual + Timer + Monitor RPM Live).
class TbRelearnPage extends ConsumerWidget {
  const TbRelearnPage({
    super.key,
    required this.onGoToConnectionTab,
  });

  final VoidCallback onGoToConnectionTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final terminalState = ref.watch(obdTerminalProvider);
    final dtcState = ref.watch(dtcProvider);
    final state = ref.watch(tbRelearnProvider);
    final notifier = ref.read(tbRelearnProvider.notifier);

    final isConnected = terminalState.isReadyForCommands;
    final storedDtcCount = dtcState.storedEntries.length;

    final preCheck = TbPreCheckResult(
      coolantTempC: state.coolantTempC,
      batteryVoltage: state.batteryVoltage,
      throttlePercent: state.throttlePercent,
      storedDtcCount: storedDtcCount,
    );

    final currentStep = state.currentStep;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Asisten TB Relearn'),
        actions: [
          if (!isConnected)
            TextButton.icon(
              onPressed: onGoToConnectionTab,
              icon: const Icon(Icons.cable, size: 17),
              label: const Text('Hubungkan'),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            _buildBrandSelector(state, notifier),
            const SizedBox(height: 12),
            _buildPreCheckCard(
              context,
              ref,
              state: state,
              notifier: notifier,
              preCheck: preCheck,
              isConnected: isConnected,
              isClearingDtc: dtcState.isClearing,
            ),
            const SizedBox(height: 12),
            _buildStepperCard(
              context,
              ref,
              state: state,
              notifier: notifier,
              step: currentStep,
              isConnected: isConnected,
              isClearingDtc: dtcState.isClearing,
            ),
            if (currentStep.showLiveRpmMonitor) ...[
              const SizedBox(height: 12),
              _buildLiveRpmMonitorCard(
                state: state,
                notifier: notifier,
                step: currentStep,
                isConnected: isConnected,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBrandSelector(
    TbRelearnState state,
    TbRelearnNotifier notifier,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pilih Merek Kendaraan',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFFE2E8F0),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: TbRelearnBrand.values.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, index) {
                final brand = TbRelearnBrand.values[index];
                final selected = brand == state.selectedBrand;
                return ChoiceChip(
                  label: Text(
                    brand.shortName,
                    style: const TextStyle(fontSize: 12),
                  ),
                  selected: selected,
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => notifier.selectBrand(brand),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Text(
            state.selectedBrand.fullName,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF38BDF8),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            state.selectedBrand.subtitle,
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
          ),
        ],
      ),
    );
  }

  Widget _buildPreCheckCard(
    BuildContext context,
    WidgetRef ref, {
    required TbRelearnState state,
    required TbRelearnNotifier notifier,
    required TbPreCheckResult preCheck,
    required bool isConnected,
    required bool isClearingDtc,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.fact_check_outlined,
                size: 18,
                color: Color(0xFF38BDF8),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Cek Syarat Otomatis (Live OBD)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: (isConnected && !state.isPreChecking)
                    ? notifier.runPreCheck
                    : null,
                icon: state.isPreChecking
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync, size: 16),
                label: Text(state.isPreChecking ? 'Cek...' : 'Cek Syarat'),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          if (state.preCheckError != null) ...[
            const SizedBox(height: 8),
            Text(
              state.preCheckError!,
              style: const TextStyle(fontSize: 12, color: Color(0xFFF87171)),
            ),
          ],
          if (!isConnected) ...[
            const SizedBox(height: 6),
            const Text(
              'Hubungkan ELM327 atau Mode Demo untuk cek otomatis suhu coolant, aki, & throttle.',
              style: TextStyle(fontSize: 11.5, color: Color(0xFF94A3B8)),
            ),
          ],
          const SizedBox(height: 10),
          _PreCheckRow(
            label: 'Suhu Coolant (>= 70°C)',
            valueText: preCheck.hasCoolantData
                ? '${preCheck.coolantTempC} °C'
                : 'Belum dicek',
            passed: preCheck.isCoolantReady,
            hasData: preCheck.hasCoolantData,
          ),
          const SizedBox(height: 6),
          _PreCheckRow(
            label: 'Voltase Aki (>= 12.2V)',
            valueText: preCheck.hasBatteryData
                ? '${preCheck.batteryVoltage!.toStringAsFixed(1)} V'
                : 'Belum dicek',
            passed: preCheck.isBatteryReady,
            hasData: preCheck.hasBatteryData,
          ),
          const SizedBox(height: 6),
          _PreCheckRow(
            label: 'Throttle Idle (<= 20%) & Beban Mati',
            valueText: preCheck.hasThrottleData
                ? '${preCheck.throttlePercent!.toStringAsFixed(0)}%'
                : 'Belum dicek',
            passed: preCheck.isThrottleIdle,
            hasData: preCheck.hasThrottleData,
          ),
          const SizedBox(height: 6),
          const Text(
            'Pengingat: Matikan AC, lampu besar, kipas kabin, dan audio sebelum memulai.',
            style: TextStyle(fontSize: 11.5, color: Color(0xFFFBBF24)),
          ),
          if (preCheck.hasStoredDtcs) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF2B0F13),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF991B1B)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: Color(0xFFF87171),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Terdeteksi ${preCheck.storedDtcCount} Stored DTC. Hapus error dulu agar relearn tidak gagal.',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFFFCA5A5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: (isConnected && !isClearingDtc)
                        ? () => _confirmClearDtc(context, notifier)
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFB91C1C),
                      foregroundColor: Colors.white,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text(
                      'Hapus DTC',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStepperCard(
    BuildContext context,
    WidgetRef ref, {
    required TbRelearnState state,
    required TbRelearnNotifier notifier,
    required TbRelearnStep step,
    required bool isConnected,
    required bool isClearingDtc,
  }) {
    final steps = state.steps;
    final progress = (state.currentStepIndex + 1) / steps.length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF0C2D48),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'Langkah ${step.stepNumber} / ${steps.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF38BDF8),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: const Color(0xFF1E293B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            step.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFFF8FAFC),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            step.instruction,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFFCBD5E1),
              height: 1.45,
            ),
          ),
          if (step.offerClearDtcAction) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: (isConnected && !isClearingDtc)
                  ? () => _confirmClearDtc(context, notifier)
                  : null,
              icon: isClearingDtc
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.delete_sweep_outlined, size: 18),
              label: const Text('Hapus DTC Dulu (Mode 04)'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFF87171),
                side: const BorderSide(color: Color(0xFF991B1B)),
              ),
            ),
          ],
          if (step.timerSeconds != null) ...[
            const SizedBox(height: 14),
            _buildCountdownBox(state, notifier),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      state.hasPreviousStep ? notifier.previousStep : null,
                  icon: const Icon(Icons.arrow_back, size: 17),
                  label: const Text('Sebelumnya'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: state.hasNextStep ? notifier.nextStep : null,
                  icon: const Icon(Icons.arrow_forward, size: 17),
                  label: Text(
                    state.hasNextStep ? 'Langkah Berikut' : 'Langkah Akhir',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCountdownBox(
    TbRelearnState state,
    TbRelearnNotifier notifier,
  ) {
    final total = state.totalStepSeconds;
    final remaining = state.remainingSeconds;
    final mins = (remaining ~/ 60).toString().padLeft(2, '0');
    final secs = (remaining % 60).toString().padLeft(2, '0');
    final ratio = total > 0 ? remaining / total : 0.0;

    final borderColor = state.timerCompleted
        ? const Color(0xFF059669)
        : (state.isTimerRunning
            ? const Color(0xFF0284C7)
            : const Color(0xFF334155));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: state.timerCompleted
            ? const Color(0xFF06281E)
            : const Color(0xFF090D16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            '$mins:$secs',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 48,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: state.timerCompleted
                  ? const Color(0xFF34D399)
                  : const Color(0xFFF8FAFC),
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: const Color(0xFF1E293B),
              valueColor: AlwaysStoppedAnimation<Color>(
                state.timerCompleted
                    ? const Color(0xFF34D399)
                    : const Color(0xFF38BDF8),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (state.timerCompleted)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Waktu selesai! Lanjut ke langkah berikutnya.',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF34D399),
                ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: state.isTimerRunning
                      ? notifier.pauseTimer
                      : notifier.startTimer,
                  icon: Icon(
                    state.isTimerRunning ? Icons.pause : Icons.play_arrow,
                    size: 18,
                  ),
                  label: Text(state.isTimerRunning ? 'Jeda' : 'Mulai Timer'),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: notifier.resetTimer,
                icon: const Icon(Icons.replay, size: 17),
                label: const Text('Reset'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLiveRpmMonitorCard({
    required TbRelearnState state,
    required TbRelearnNotifier notifier,
    required TbRelearnStep step,
    required bool isConnected,
  }) {
    final rpm = state.liveRpm;
    final coolant = state.coolantTempC;
    final inRange = TbRelearnCatalog.isRpmInTargetRange(
      rpm,
      minRpm: step.targetRpmMin,
      maxRpm: step.targetRpmMax,
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: inRange ? const Color(0xFF059669) : const Color(0xFF1F2937),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.speed, size: 18, color: Color(0xFF38BDF8)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Monitor RPM & Suhu Live',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: isConnected ? notifier.toggleLiveMonitor : null,
                icon: Icon(
                  state.isLiveMonitoring ? Icons.stop : Icons.play_arrow,
                  size: 17,
                ),
                label: Text(
                  state.isLiveMonitoring ? 'Stop Monitor' : 'Monitor Live',
                ),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF090D16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'ENGINE RPM (010C)',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Color(0xFF94A3B8),
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rpm != null ? rpm.round().toString() : '--',
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: inRange
                              ? const Color(0xFF34D399)
                              : const Color(0xFFF8FAFC),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF090D16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'COOLANT (0105)',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Color(0xFF94A3B8),
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        coolant != null ? '$coolant°C' : '--',
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                          color: Color(0xFF38BDF8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: inRange
                  ? const Color(0xFF06281E)
                  : const Color(0xFF1E293B),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              inRange
                  ? 'STABIL (${step.targetRpmMin.round()}–${step.targetRpmMax.round()} RPM) — Target Tercapai!'
                  : step.targetRpmLabel,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: inRange
                    ? const Color(0xFF34D399)
                    : const Color(0xFFCBD5E1),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmClearDtc(
    BuildContext context,
    TbRelearnNotifier notifier,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Kode Error (Mode 04)?'),
        content: const Text(
          'Pastikan kunci kontak pada posisi ON dan mesin MATI sebelum mengirim Mode 04.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB91C1C),
              foregroundColor: Colors.white,
            ),
            child: const Text('Ya, Hapus DTC'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await notifier.clearDtcBeforeRelearn();
    }
  }
}

class _PreCheckRow extends StatelessWidget {
  const _PreCheckRow({
    required this.label,
    required this.valueText,
    required this.passed,
    required this.hasData,
  });

  final String label;
  final String valueText;
  final bool passed;
  final bool hasData;

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    final Color color;
    if (!hasData) {
      icon = Icons.radio_button_unchecked;
      color = const Color(0xFF64748B);
    } else if (passed) {
      icon = Icons.check_circle;
      color = const Color(0xFF34D399);
    } else {
      icon = Icons.warning_amber_rounded;
      color = const Color(0xFFFBBF24);
    }

    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFFE2E8F0)),
          ),
        ),
        Text(
          valueText,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}
