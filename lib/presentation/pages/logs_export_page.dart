import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/recording_session.dart';
import '../../domain/models/workshop_models.dart';
import '../../domain/services/session_export_service.dart';
import '../providers/logging_provider.dart';
import '../providers/workshop_provider.dart';
import '../widgets/workshop_report_sheet.dart';

/// Halaman Riwayat Bengkel (per Plat Nomor + Laporan PDF) dan Log Perjalanan CSV/JSON.
class LogsExportPage extends ConsumerWidget {
  const LogsExportPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Riwayat & Laporan'),
          actions: [
            IconButton(
              tooltip: 'Profil Bengkel',
              onPressed: () => showWorkshopProfileDialog(context, ref),
              icon: const Icon(Icons.storefront_outlined),
            ),
            IconButton(
              tooltip: 'Muat Ulang',
              onPressed: () {
                ref.read(workshopProvider.notifier).loadInitialData();
                ref.read(loggingProvider.notifier).loadSessions();
              },
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(
                icon: Icon(Icons.assignment_outlined, size: 18),
                text: 'Riwayat Servis (Plat)',
              ),
              Tab(
                icon: Icon(Icons.timeline, size: 18),
                text: 'Log Sensor (CSV/JSON)',
              ),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _WorkshopHistoryTab(),
            _SensorLogsTab(),
          ],
        ),
      ),
    );
  }
}

class _WorkshopHistoryTab extends ConsumerWidget {
  const _WorkshopHistoryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workshopState = ref.watch(workshopProvider);
    final workshopNotifier = ref.read(workshopProvider.notifier);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    textCapitalization: TextCapitalization.characters,
                    onChanged: workshopNotifier.searchByPlate,
                    decoration: const InputDecoration(
                      hintText: 'Cari Plat Nomor, Mobil, atau Pelanggan...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 44,
                  child: FilledButton.icon(
                    onPressed: () =>
                        showCreateWorkshopReportSheet(context, ref),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Buat'),
                  ),
                ),
              ],
            ),
            if (workshopState.errorMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                workshopState.errorMessage!,
                style: const TextStyle(color: Color(0xFFF87171), fontSize: 12),
              ),
            ],
            const SizedBox(height: 10),
            Expanded(
              child: workshopState.isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : workshopState.reports.isEmpty
                      ? const Center(
                          child: Text(
                            'Belum ada riwayat servis kendaraan.\nScan mobil lalu tekan "Laporan PDF" atau tombol "+ Buat".',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(0xFF94A3B8),
                              height: 1.4,
                            ),
                          ),
                        )
                      : ListView.separated(
                          itemCount: workshopState.reports.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final report = workshopState.reports[index];
                            return _ServiceReportCard(
                              report: report,
                              isGeneratingPdf: workshopState.isGeneratingPdf,
                              onSharePdf: () =>
                                  workshopNotifier.shareReportPdf(report),
                              onDelete: () => _confirmDeleteReport(
                                context,
                                workshopNotifier,
                                report,
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteReport(
    BuildContext context,
    WorkshopNotifier notifier,
    ServiceReport report,
  ) async {
    final id = report.id;
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Hapus Riwayat ${report.vehicle.plateNumber}?'),
        content: const Text(
          'Laporan servis kendaraan ini akan dihapus permanen dari database lokal.',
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
      await notifier.deleteReport(id);
    }
  }
}

class _ServiceReportCard extends StatelessWidget {
  const _ServiceReportCard({
    required this.report,
    required this.isGeneratingPdf,
    required this.onSharePdf,
    required this.onDelete,
  });

  final ServiceReport report;
  final bool isGeneratingPdf;
  final VoidCallback onSharePdf;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final d = report.createdAt;
    final dateStr =
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                  report.vehicle.plateNumber.isEmpty
                      ? 'TANPA PLAT'
                      : report.vehicle.plateNumber,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF38BDF8),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  dateStr,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Hapus Laporan',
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
          const SizedBox(height: 8),
          Text(
            [
              if (report.vehicle.vehicleMakeModel.isNotEmpty)
                report.vehicle.vehicleMakeModel,
              if (report.vehicle.vehicleYear.isNotEmpty)
                '(${report.vehicle.vehicleYear})',
              if (report.vehicle.customerName.isNotEmpty)
                '• ${report.vehicle.customerName}',
            ].join(' '),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFFF8FAFC),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Stored: ${report.storedDtcs.length} • Pending: ${report.pendingDtcs.length} • Permanent: ${report.permanentDtcs.length}'
            '${report.vehicle.odometerKm.isNotEmpty ? ' • ${report.vehicle.odometerKm} km' : ''}',
            style: const TextStyle(fontSize: 12, color: Color(0xFFCBD5E1)),
          ),
          if (report.vehicle.mechanicNotes.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Catatan: ${report.vehicle.mechanicNotes}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: isGeneratingPdf ? null : onSharePdf,
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
              label: const Text('Generate & Bagikan PDF (WhatsApp)'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SensorLogsTab extends ConsumerWidget {
  const _SensorLogsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logState = ref.watch(loggingProvider);
    final logNotifier = ref.read(loggingProvider.notifier);

    return SafeArea(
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
                              : 'Tekan Rekam untuk menyimpan data sensor & DTC selama test drive.',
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
                      backgroundColor:
                          logState.isRecording ? const Color(0xFFB91C1C) : null,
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
                          separatorBuilder: (_, __) => const Divider(
                            color: Color(0xFF1E293B),
                            height: 1,
                          ),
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
