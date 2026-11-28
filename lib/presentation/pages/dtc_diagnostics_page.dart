import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/dtc_info.dart';
import '../../domain/models/freeze_frame_data.dart';
import '../../domain/models/im_readiness_status.dart';
import '../../domain/services/senior_mechanic_advisor.dart';
import '../providers/dashboard_provider.dart';
import '../providers/dtc_provider.dart';
import '../providers/obd_providers.dart';
import '../widgets/workshop_report_sheet.dart';

enum _DiagnosticSubTab {
  stored,
  seniorAdvice,
  pending,
  permanent,
  freezeFrame,
  readiness,
}

/// Halaman Diagnosa DTC Pro (Mode 02, 03, 04, 07, 0A, I/M Readiness 0101, VIN 0902)
/// lengkap dengan Kamus Bahasa Indonesia dan Pembuatan Laporan PDF Bengkel.
class DtcDiagnosticsPage extends ConsumerStatefulWidget {
  const DtcDiagnosticsPage({super.key});

  @override
  ConsumerState<DtcDiagnosticsPage> createState() => _DtcDiagnosticsPageState();
}

class _DtcDiagnosticsPageState extends ConsumerState<DtcDiagnosticsPage> {
  _DiagnosticSubTab _activeTab = _DiagnosticSubTab.stored;

  @override
  Widget build(BuildContext context) {
    final terminalState = ref.watch(obdTerminalProvider);
    final dtcState = ref.watch(dtcProvider);
    final dtcNotifier = ref.read(dtcProvider.notifier);

    final isReady = terminalState.isReadyForCommands;
    final busy = dtcState.isLoading || dtcState.isClearing;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Diagnosa ECU Pro'),
        actions: [
          IconButton(
            tooltip: 'Kamus DTC Offline',
            onPressed: () => _openDictionarySheet(context, dtcNotifier),
            icon: const Icon(Icons.menu_book_outlined),
          ),
          TextButton.icon(
            onPressed: () => showCreateWorkshopReportSheet(context, ref),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('Laporan PDF'),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: SizedBox(
                      height: 44,
                      child: FilledButton.icon(
                        onPressed:
                            (isReady && !busy) ? dtcNotifier.scanDtcs : null,
                        icon: dtcState.isLoading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.search, size: 18),
                        label: Text(
                          dtcState.isLoading
                              ? 'Memindai ECU...'
                              : 'Scan Lengkap ECU',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: (isReady && !busy)
                            ? () => _confirmClearDtcs(context, dtcNotifier)
                            : null,
                        icon: dtcState.isClearing
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.delete_sweep_outlined, size: 18),
                        label: const Text('Reset (04)'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFF87171),
                          side: BorderSide(
                            color: isReady
                                ? const Color(0xFF991B1B)
                                : const Color(0xFF334155),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (dtcState.vin != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF1E293B)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.directions_car_outlined,
                        size: 16,
                        color: Color(0xFF38BDF8),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'VIN (0902): ${dtcState.vin}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFE2E8F0),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (dtcState.errorMessage != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B0F13),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF991B1B)),
                  ),
                  child: Text(
                    dtcState.errorMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFFCA5A5),
                    ),
                  ),
                ),
              ] else if (dtcState.statusMessage != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: dtcState.totalDtcCount == 0
                        ? const Color(0xFF06281E)
                        : const Color(0xFF082032),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: dtcState.totalDtcCount == 0
                          ? const Color(0xFF065F46)
                          : const Color(0xFF0369A1),
                    ),
                  ),
                  child: Text(
                    dtcState.statusMessage!,
                    style: TextStyle(
                      fontSize: 12,
                      color: dtcState.totalDtcCount == 0
                          ? const Color(0xFF34D399)
                          : const Color(0xFF7DD3FC),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _tabChip(
                      tab: _DiagnosticSubTab.stored,
                      label: 'Stored (${dtcState.storedEntries.length})',
                      badgeColor: const Color(0xFFF87171),
                    ),
                    const SizedBox(width: 6),
                    _tabChip(
                      tab: _DiagnosticSubTab.seniorAdvice,
                      label: 'Saran Mekanik',
                      badgeColor: const Color(0xFF38BDF8),
                    ),
                    const SizedBox(width: 6),
                    _tabChip(
                      tab: _DiagnosticSubTab.pending,
                      label: 'Pending (${dtcState.pendingEntries.length})',
                      badgeColor: const Color(0xFFFBBF24),
                    ),
                    const SizedBox(width: 6),
                    _tabChip(
                      tab: _DiagnosticSubTab.permanent,
                      label: 'Permanent (${dtcState.permanentEntries.length})',
                      badgeColor: const Color(0xFF94A3B8),
                    ),
                    const SizedBox(width: 6),
                    _tabChip(
                      tab: _DiagnosticSubTab.freezeFrame,
                      label: 'Freeze Frame (02)',
                      badgeColor: const Color(0xFF38BDF8),
                    ),
                    const SizedBox(width: 6),
                    _tabChip(
                      tab: _DiagnosticSubTab.readiness,
                      label: 'I/M Readiness',
                      badgeColor: const Color(0xFF34D399),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(child: _buildTabContent(dtcState)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabChip({
    required _DiagnosticSubTab tab,
    required String label,
    required Color badgeColor,
  }) {
    final selected = _activeTab == tab;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          color: selected ? Colors.white : const Color(0xFFCBD5E1),
        ),
      ),
      selected: selected,
      selectedColor: badgeColor.withValues(alpha: 0.25),
      side: BorderSide(
        color: selected ? badgeColor : const Color(0xFF334155),
      ),
      visualDensity: VisualDensity.compact,
      onSelected: (_) => setState(() => _activeTab = tab),
    );
  }

  Widget _buildTabContent(DtcState dtcState) {
    if (!dtcState.hasScanned) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Tekan "Scan Lengkap ECU" untuk membaca Stored DTC (03), Pending DTC (07), Permanent DTC (0A), Freeze Frame (02), I/M Readiness (0101), dan VIN (0902).',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF94A3B8), height: 1.45),
          ),
        ),
      );
    }

    final advisor = ref.read(seniorMechanicAdvisorProvider);
    final liveSnapshot = ref.watch(dashboardProvider.select((s) => s.snapshot));
    final advice = advisor.analyze(
      storedDtcs: dtcState.storedEntries,
      pendingDtcs: dtcState.pendingEntries,
      permanentDtcs: dtcState.permanentEntries,
      freezeFrame: dtcState.freezeFrame,
      imReadiness: dtcState.imReadiness,
      liveSnapshot: liveSnapshot,
    );

    return switch (_activeTab) {
      _DiagnosticSubTab.stored => _buildStoredWithSeniorPreview(
          dtcState.storedEntries,
          advice: advice,
        ),
      _DiagnosticSubTab.seniorAdvice => _buildSeniorAdviceView(advice),
      _DiagnosticSubTab.pending => _buildDtcList(
          dtcState.pendingEntries,
          modeTag: 'PENDING (07)',
          emptyText:
              'Tidak ada Pending DTC (kesalahan sementara siklus berkendara).',
        ),
      _DiagnosticSubTab.permanent => _buildDtcList(
          dtcState.permanentEntries,
          modeTag: 'PERMANENT (0A)',
          emptyText: 'Tidak ada Permanent DTC tersimpan.',
        ),
      _DiagnosticSubTab.freezeFrame =>
        _buildFreezeFrameView(dtcState.freezeFrame),
      _DiagnosticSubTab.readiness => _buildReadinessView(dtcState.imReadiness),
    };
  }

  Widget _buildStoredWithSeniorPreview(
    List<DtcEntry> items, {
    required SeniorMechanicAdvice advice,
  }) {
    final previewCard = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF082032),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF0369A1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.engineering,
                size: 18,
                color: Color(0xFF38BDF8),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Saran Mekanik Senior (20 Thn Pengalaman)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF7DD3FC),
                  ),
                ),
              ),
              TextButton(
                onPressed: () =>
                    setState(() => _activeTab = _DiagnosticSubTab.seniorAdvice),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'Detail ->',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            advice.headline,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFFF8FAFC),
              height: 1.35,
            ),
          ),
        ],
      ),
    );

    if (items.isEmpty) {
      return ListView(
        children: [
          previewCard,
          const SizedBox(height: 28),
          const Column(
            children: [
              Icon(
                Icons.verified_outlined,
                size: 44,
                color: Color(0xFF34D399),
              ),
              SizedBox(height: 8),
              Text(
                'Tidak ada Stored DTC aktif pada ECU.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF94A3B8)),
              ),
            ],
          ),
        ],
      );
    }

    return ListView.separated(
      itemCount: items.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index == 0) return previewCard;
        return _DtcDetailCard(
          entry: items[index - 1],
          modeTag: 'STORED (03)',
        );
      },
    );
  }

  Widget _buildSeniorAdviceView(SeniorMechanicAdvice advice) {
    return ListView(
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF111827),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF0369A1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.engineering, color: Color(0xFF38BDF8), size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Analisa & Saran Mekanik Senior',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF38BDF8),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                advice.headline,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFF8FAFC),
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                advice.rootCauseAnalysis,
                style: const TextStyle(
                  fontSize: 13,
                  color: Color(0xFFCBD5E1),
                  height: 1.45,
                ),
              ),
              const Divider(height: 22, color: Color(0xFF1E293B)),
              const Text(
                'Urutan Pengecekan di Bengkel (Termurah -> Utama):',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(height: 8),
              ...List.generate(
                advice.actionSteps.length,
                (index) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 22,
                        height: 22,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0C2D48),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF38BDF8),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          advice.actionSteps[index],
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFFE2E8F0),
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (advice.priorityWarning != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B0F13),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF991B1B)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        size: 18,
                        color: Color(0xFFF87171),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          advice.priorityWarning!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFFFCA5A5),
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDtcList(
    List<DtcEntry> items, {
    required String modeTag,
    required String emptyText,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.verified_outlined,
              size: 44,
              color: Color(0xFF34D399),
            ),
            const SizedBox(height: 8),
            Text(
              emptyText,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF94A3B8)),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _DtcDetailCard(
        entry: items[index],
        modeTag: modeTag,
      ),
    );
  }

  Widget _buildFreezeFrameView(FreezeFrameData? ff) {
    if (ff == null || !ff.hasAnyData) {
      return const Center(
        child: Text(
          'Tidak ada data Freeze Frame (Mode 02) tersimpan di ECU.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF94A3B8)),
        ),
      );
    }

    return ListView(
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF111827),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF1F2937)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Kondisi Mesin Saat DTC Terekam (Mode 02)',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFF8FAFC),
                ),
              ),
              const SizedBox(height: 12),
              _ffRow('Kode Pemicu (020200)', ff.dtcCode ?? '-'),
              _ffRow(
                'Putaran Mesin (020C00)',
                ff.rpm != null ? '${ff.rpm!.round()} RPM' : '-',
              ),
              _ffRow(
                'Kecepatan (020D00)',
                ff.speedKmh != null ? '${ff.speedKmh} km/h' : '-',
              ),
              _ffRow(
                'Suhu Coolant (020500)',
                ff.coolantTempC != null ? '${ff.coolantTempC} °C' : '-',
              ),
              _ffRow(
                'Beban Mesin (020400)',
                ff.engineLoadPercent != null
                    ? '${ff.engineLoadPercent!.toStringAsFixed(1)} %'
                    : '-',
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _ffRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF38BDF8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadinessView(ImReadinessStatus? status) {
    if (status == null) {
      return const Center(
        child: Text(
          'Status I/M Readiness (0101) belum tersedia pada ECU ini.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF94A3B8)),
        ),
      );
    }

    return ListView(
      children: [
        Container(
          padding: const EdgeInsets.all(14),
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
                  Icon(
                    status.milOn
                        ? Icons.warning_amber_rounded
                        : Icons.check_circle_outline,
                    color: status.milOn
                        ? const Color(0xFFF87171)
                        : const Color(0xFF34D399),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status.milOn
                          ? 'Lampu Check Engine (MIL): MENYALA (${status.dtcCount} DTC)'
                          : 'Lampu Check Engine (MIL): MATI',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Tipe Pengapian: ${status.isDiesel ? 'Diesel (Compression)' : 'Bensin (Spark)'} • Monitor Selesai: ${status.completedCount}/${status.supportedCount}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              ),
              const Divider(height: 20, color: Color(0xFF1E293B)),
              ...status.monitors.map((m) {
                final color = !m.supported
                    ? const Color(0xFF64748B)
                    : (m.completed
                        ? const Color(0xFF34D399)
                        : const Color(0xFFFBBF24));
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          m.name,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(color: color.withValues(alpha: 0.5)),
                        ),
                        child: Text(
                          m.statusLabelId,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _confirmClearDtcs(
    BuildContext context,
    DtcNotifier notifier,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Color(0xFFFBBF24)),
              SizedBox(width: 8),
              Expanded(child: Text('Hapus Kode Error (Mode 04)?')),
            ],
          ),
          content: const Text(
            'Tindakan ini akan mereset lampu indikator Check Engine serta membersihkan Stored/Pending DTC dan Freeze Frame.\n\n'
            '• Pastikan kunci kontak pada posisi ON dan MESIN MATI.\n'
            '• Lakukan hanya setelah penyebab kerusakan diperbaiki.',
            style: TextStyle(height: 1.4),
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
              child: const Text('Ya, Hapus Kode Error'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await notifier.clearDtcs();
    }
  }

  void _openDictionarySheet(BuildContext context, DtcNotifier notifier) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0F172A),
      builder: (sheetContext) => _DtcDictionarySheet(notifier: notifier),
    );
  }
}

class _DtcDetailCard extends StatelessWidget {
  const _DtcDetailCard({
    required this.entry,
    required this.modeTag,
  });

  final DtcEntry entry;
  final String modeTag;

  @override
  Widget build(BuildContext context) {
    final isUrgent = entry.urgency == DtcUrgency.segera;
    final badgeBg =
        isUrgent ? const Color(0xFF3B1219) : const Color(0xFF2D1E07);
    final badgeBorder =
        isUrgent ? const Color(0xFF991B1B) : const Color(0xFFB45309);
    final badgeText =
        isUrgent ? const Color(0xFFF87171) : const Color(0xFFFBBF24);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF1F2937)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF0C2D48),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  entry.code,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF38BDF8),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  modeTag,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFCBD5E1),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: badgeBorder),
                ),
                child: Text(
                  entry.urgency.labelId,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: badgeText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            entry.systemName,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFFF8FAFC),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            entry.category.labelId,
            style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 8),
          Text(
            entry.descriptionId,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFFE2E8F0),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF0B1120),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Kemungkinan Penyebab Awal:',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  entry.possibleCauses,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFCBD5E1),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DtcDictionarySheet extends StatefulWidget {
  const _DtcDictionarySheet({required this.notifier});

  final DtcNotifier notifier;

  @override
  State<_DtcDictionarySheet> createState() => _DtcDictionarySheetState();
}

class _DtcDictionarySheetState extends State<_DtcDictionarySheet> {
  final TextEditingController _searchController = TextEditingController();
  List<DtcEntry> _results = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _runSearch('');
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String query) async {
    setState(() => _loading = true);
    final items = await widget.notifier.searchDictionary(query);
    if (mounted) {
      setState(() {
        _results = items;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (_, scrollController) {
        return Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Kamus Kode DTC Offline (Bahasa Indonesia)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchController,
                onChanged: _runSearch,
                decoration: const InputDecoration(
                  hintText:
                      'Cari kode (mis. P0133) atau kata kunci (mis. oksigen)...',
                  prefixIcon: Icon(Icons.search),
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _results.isEmpty
                        ? const Center(
                            child: Text(
                              'Kode tidak ditemukan di kamus lokal.',
                              style: TextStyle(color: Color(0xFF94A3B8)),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            itemCount: _results.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, index) => _DtcDetailCard(
                              entry: _results[index],
                              modeTag: 'KAMUS',
                            ),
                          ),
              ),
            ],
          ),
        );
      },
    );
  }
}
