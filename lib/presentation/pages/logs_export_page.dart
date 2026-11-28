import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/recording_session.dart';
import '../../domain/services/session_export_service.dart';
import '../providers/logging_provider.dart';

/// Halaman Riwayat Perekaman Data & Ekspor CSV/JSON (FR-4).
class LogsExportPage extends ConsumerWidget {
  const LogsExportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logState = ref.watch(loggingProvider);
    final logNotifier = ref.read(loggingProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat & Ekspor Log'),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang',
            onPressed: logNotifier.loadSessions,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: logState.isRecording
                      ? const Color(0xFF2B0F13)
                      : const Color(0xFF111827),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: logState.isRecording
                        ? const Color(0xFF991B1B)
                        : const Color(0xFF1F2937),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      logState.isRecording
                          ? Icons.radio_button_checked
                          : Icons.fiber_manual_record_outlined,
                      color: logState.isRecording
                          ? const Color(0xFFF87171)
                          : const Color(0xFF94A3B8),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            logState.isRecording
                                ? 'Perekaman Sesi #${logState.activeSession!.id} Aktif'
                                : 'Tidak Sedang Merekam',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            logState.isRecording
                                ? '${logState.activeSampleCount} sampel sensor tersimpan otomatis dari Live Dashboard.'
                                : 'Tekan Rekam Sesi untuk menyimpan data sensor & DTC selama perjalanan.',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: logNotifier.toggleRecording,
                      style: FilledButton.styleFrom(
                        backgroundColor: logState.isRecording
                            ? const Color(0xFFB91C1C)
                            : null,
                      ),
                      child: Text(logState.isRecording ? 'Stop' : 'Rekam'),
                    ),
                  ],
                ),
              ),
              if (logState.errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  logState.errorMessage!,
                  style: const TextStyle(
                    color: Color(0xFFF87171),
                    fontSize: 12.5,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child: logState.isLoadingSessions
                    ? const Center(child: CircularProgressIndicator())
                    : logState.sessions.isEmpty
                        ? const Center(
                            child: Text(
                              'Belum ada sesi rekaman tersimpan.\nAktifkan Rekam Sesi saat memantau Live Dashboard.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Color(0xFF94A3B8),
                                height: 1.4,
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: logState.sessions.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final session = logState.sessions[index];
                              final isActive =
                                  logState.activeSession?.id == session.id;
                              return _SessionCard(
                                session: session,
                                isActive: isActive,
                                isExporting: logState.isExporting,
                                onExportCsv: () => logNotifier.exportSession(
                                  session,
                                  ExportFormat.csv,
                                ),
                                onExportJson: () => logNotifier.exportSession(
                                  session,
                                  ExportFormat.json,
                                ),
                                onPreview: () => _openPreviewSheet(
                                  context,
                                  logNotifier,
                                  session,
                                ),
                                onDelete: () => _confirmDelete(
                                  context,
                                  logNotifier,
                                  session,
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openPreviewSheet(
    BuildContext context,
    LoggingNotifier notifier,
    RecordingSession session,
  ) async {
    final records = await notifier.fetchRecords(session.id);
    if (!context.mounted) return;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0F172A),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (_, scrollController) {
          return Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Pratinjau Data Sesi #${session.id} (${records.length} sampel)',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: records.isEmpty
                      ? const Center(
                          child: Text(
                            'Belum ada sampel sensor pada sesi ini.',
                            style: TextStyle(color: Color(0xFF94A3B8)),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          itemCount: records.length,
                          separatorBuilder: (_, __) =>
                              const Divider(color: Color(0xFF1E293B), height: 1),
                          itemBuilder: (_, idx) {
                            final r = records[idx];
                            final t =
                                '${r.timestamp.hour.toString().padLeft(2, '0')}:${r.timestamp.minute.toString().padLeft(2, '0')}:${r.timestamp.second.toString().padLeft(2, '0')}';
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '$t  |  RPM: ${r.rpm?.round() ?? '-'}  |  Speed: ${r.speedKmh ?? '-'} km/h  |  Coolant: ${r.coolantTempC ?? '-'}°C',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                ),
                              ),
                              subtitle: Text(
                                'Load: ${r.engineLoadPercent?.toStringAsFixed(0) ?? '-'}%  |  Throttle: ${r.throttlePercent?.toStringAsFixed(0) ?? '-'}%  |  Aki: ${r.batteryVoltage?.toStringAsFixed(1) ?? '-'}V${r.activeDtcs.isNotEmpty ? '  |  DTC: ${r.activeDtcs.join(',')}' : ''}',
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    LoggingNotifier notifier,
    RecordingSession session,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Hapus Sesi #${session.id}?'),
        content: const Text(
          'Seluruh data rekaman sensor pada sesi ini akan dihapus permanen dari penyimpanan lokal.',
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
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await notifier.deleteSession(session.id);
    }
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.session,
    required this.isActive,
    required this.isExporting,
    required this.onExportCsv,
    required this.onExportJson,
    required this.onPreview,
    required this.onDelete,
  });

  final RecordingSession session;
  final bool isActive;
  final bool isExporting;
  final VoidCallback onExportCsv;
  final VoidCallback onExportJson;
  final VoidCallback onPreview;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final started = session.startedAt;
    final dateLabel =
        '${started.year}-${started.month.toString().padLeft(2, '0')}-${started.day.toString().padLeft(2, '0')} '
        '${started.hour.toString().padLeft(2, '0')}:${started.minute.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive ? const Color(0xFF991B1B) : const Color(0xFF1F2937),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Sesi #${session.id}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                dateLabel,
                style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Pratinjau Data',
                onPressed: onPreview,
                icon: const Icon(Icons.visibility_outlined, size: 18),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Hapus Sesi',
                onPressed: onDelete,
                icon: const Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: Color(0xFFF87171),
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${session.connectionMode} • ${session.sampleCount} sampel • Durasi ${session.duration.inSeconds} dtk',
            style: const TextStyle(fontSize: 12, color: Color(0xFFCBD5E1)),
          ),
          if (session.protocolInfo != null &&
              session.protocolInfo!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Protokol: ${session.protocolInfo}',
              style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isExporting ? null : onExportCsv,
                  icon: const Icon(Icons.table_chart_outlined, size: 16),
                  label: const Text('Ekspor CSV'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isExporting ? null : onExportJson,
                  icon: const Icon(Icons.data_object, size: 16),
                  label: const Text('Ekspor JSON'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
