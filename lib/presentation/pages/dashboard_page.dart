import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/obd_connection_state.dart';
import '../providers/dashboard_provider.dart';
import '../providers/logging_provider.dart';
import '../providers/obd_providers.dart';
import '../widgets/connection_status_banner.dart';
import '../widgets/rpm_gauge_widget.dart';
import '../widgets/sensor_metric_card.dart';

/// Halaman Live Sensor Dashboard (Mode 01 + ATRV) dengan polling sekuensial 3-5 Hz.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({
    super.key,
    required this.onGoToConnectionTab,
  });

  final VoidCallback onGoToConnectionTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final terminalState = ref.watch(obdTerminalProvider);
    final terminalNotifier = ref.read(obdTerminalProvider.notifier);
    final dashState = ref.watch(dashboardProvider);
    final dashNotifier = ref.read(dashboardProvider.notifier);
    final logState = ref.watch(loggingProvider);
    final logNotifier = ref.read(loggingProvider.notifier);

    final snapshot = dashState.snapshot;
    final isReady = terminalState.isReadyForCommands;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Live Dashboard'),
        actions: [
          if (dashState.isPolling)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF06281E),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF065F46)),
                  ),
                  child: Text(
                    '${dashState.refreshRateHz.toStringAsFixed(1)} PID/s',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF34D399),
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            ConnectionStatusBanner(
              connectionState: terminalState.connectionState,
              lastError: dashState.pollingError ?? terminalState.lastError,
              canReconnect: terminalState.hasSavedConfigForReconnect,
              permissionPermanentlyDenied:
                  terminalState.permissionPermanentlyDenied,
              isDemoMode: terminalState.isDemoModeActive,
              onReconnect: terminalNotifier.reconnect,
              onOpenSettings: terminalNotifier.openAppPermissionSettings,
            ),
            if (terminalState.isSuspectedCloneV21) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF2D1E07),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFD97706)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: Color(0xFFFBBF24),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Terdeteksi adaptor ${terminalState.adapterVersion ?? 'ELM327 v2.1'}. Dongle v2.1 kloning sering mengalami NO DATA atau macet. Gunakan ELM327 v1.5 (chip PIC18F25K80) untuk hasil terbaik.',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFFDE68A),
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: FilledButton.icon(
                      onPressed: isReady
                          ? dashNotifier.togglePolling
                          : onGoToConnectionTab,
                      icon: Icon(
                        !isReady
                            ? Icons.cable
                            : (dashState.isPolling
                                ? Icons.pause
                                : Icons.play_arrow),
                      ),
                      label: Text(
                        !isReady
                            ? 'Hubungkan Dongle'
                            : (dashState.isPolling
                                ? 'Jeda Polling'
                                : 'Mulai Live Monitor'),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: dashState.isPolling
                            ? const Color(0xFF0369A1)
                            : null,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: (isReady || logState.isRecording)
                        ? logNotifier.toggleRecording
                        : null,
                    icon: Icon(
                      logState.isRecording
                          ? Icons.stop_circle
                          : Icons.fiber_manual_record,
                      size: 18,
                      color: logState.isRecording
                          ? const Color(0xFFF87171)
                          : const Color(0xFFEF4444),
                    ),
                    label: Text(
                      logState.isRecording
                          ? 'Stop (${logState.activeSampleCount})'
                          : 'Rekam Sesi',
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: logState.isRecording
                            ? const Color(0xFFEF4444)
                            : const Color(0xFF334155),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            RpmGaugeWidget(rpm: snapshot?.rpm),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.35,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                SensorMetricCard(
                  title: 'Kecepatan',
                  valueText: snapshot?.speedKmh?.toString() ?? '--',
                  unit: 'km/h',
                  icon: Icons.speed,
                  accentColor: const Color(0xFF38BDF8),
                  statusNote: snapshot?.speedKmh != null
                      ? ((snapshot!.speedKmh! == 0)
                          ? 'Kendaraan berhenti'
                          : 'Sedang melaju')
                      : 'PID 010D',
                ),
                _buildCoolantCard(snapshot?.coolantTempC),
                SensorMetricCard(
                  title: 'Beban Mesin',
                  valueText: snapshot?.engineLoadPercent != null
                      ? snapshot!.engineLoadPercent!.toStringAsFixed(0)
                      : '--',
                  unit: '%',
                  icon: Icons.engineering,
                  accentColor: const Color(0xFFA78BFA),
                  progressRatio: snapshot?.engineLoadPercent != null
                      ? snapshot!.engineLoadPercent! / 100.0
                      : 0,
                ),
                SensorMetricCard(
                  title: 'Posisi Throttle',
                  valueText: snapshot?.throttlePercent != null
                      ? snapshot!.throttlePercent!.toStringAsFixed(0)
                      : '--',
                  unit: '%',
                  icon: Icons.tune,
                  accentColor: const Color(0xFF2DD4BF),
                  progressRatio: snapshot?.throttlePercent != null
                      ? snapshot!.throttlePercent! / 100.0
                      : 0,
                ),
              ],
            ),
            const SizedBox(height: 10),
            _buildBatteryCard(snapshot?.batteryVoltage),
            if (terminalState.connectionState ==
                    ObdConnectionState.initialized &&
                terminalState.activeProtocolDescription != null) ...[
              const SizedBox(height: 12),
              Text(
                'Protokol ECU: ${terminalState.activeProtocolDescription}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCoolantCard(int? tempC) {
    Color color = const Color(0xFF34D399);
    String note = 'PID 0105';
    if (tempC != null) {
      if (tempC >= 105) {
        color = const Color(0xFFF87171);
        note = 'Peringatan Overheat!';
      } else if (tempC < 65) {
        color = const Color(0xFF60A5FA);
        note = 'Mesin masih dingin';
      } else {
        color = const Color(0xFF34D399);
        note = 'Suhu kerja normal';
      }
    }

    return SensorMetricCard(
      title: 'Suhu Coolant',
      valueText: tempC?.toString() ?? '--',
      unit: '°C',
      icon: Icons.thermostat,
      accentColor: color,
      statusNote: note,
    );
  }

  Widget _buildBatteryCard(double? voltage) {
    Color color = const Color(0xFF34D399);
    String note = 'Perintah ATRV (Aki / Alternator)';
    if (voltage != null) {
      if (voltage < 11.8) {
        color = const Color(0xFFF87171);
        note = 'Tegangan aki lemah (< 11.8 V)';
      } else if (voltage >= 13.2 && voltage <= 14.8) {
        color = const Color(0xFF34D399);
        note = 'Pengisian alternator normal';
      } else if (voltage > 14.9) {
        color = const Color(0xFFFBBF24);
        note = 'Tegangan pengisian tinggi';
      } else {
        color = const Color(0xFF38BDF8);
        note = 'Tegangan standby normal';
      }
    }

    return SensorMetricCard(
      title: 'Voltase Aki',
      valueText: voltage != null ? voltage.toStringAsFixed(1) : '--',
      unit: 'V',
      icon: Icons.battery_charging_full,
      accentColor: color,
      statusNote: note,
    );
  }
}
