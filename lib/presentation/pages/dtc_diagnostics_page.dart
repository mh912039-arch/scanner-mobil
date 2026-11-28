import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/dtc_info.dart';
import '../providers/dtc_provider.dart';
import '../providers/obd_providers.dart';

/// Halaman Diagnosa Kode Error (DTC Mode 03 & Mode 04) beserta Kamus Bahasa Indonesia.
class DtcDiagnosticsPage extends ConsumerWidget {
  const DtcDiagnosticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final terminalState = ref.watch(obdTerminalProvider);
    final dtcState = ref.watch(dtcProvider);
    final dtcNotifier = ref.read(dtcProvider.notifier);

    final isReady = terminalState.isReadyForCommands;
    final busy = dtcState.isLoading || dtcState.isClearing;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Diagnosa DTC'),
        actions: [
          TextButton.icon(
            onPressed: () => _openDictionarySheet(context, dtcNotifier),
            icon: const Icon(Icons.menu_book_outlined, size: 18),
            label: const Text('Kamus DTC'),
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
                    child: SizedBox(
                      height: 46,
                      child: FilledButton.icon(
                        onPressed: (isReady && !busy)
                            ? dtcNotifier.scanDtcs
                            : null,
                        icon: dtcState.isLoading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.search),
                        label: Text(
                          dtcState.isLoading
                              ? 'Memindai ECU...'
                              : 'Baca Kode Error (Mode 03)',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 42,
                child: OutlinedButton.icon(
                  onPressed: (isReady && !busy)
                      ? () => _confirmClearDtcs(context, dtcNotifier)
                      : null,
                  icon: dtcState.isClearing
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.delete_sweep_outlined, size: 18),
                  label: const Text('Hapus Kode Error / Reset Check Engine'),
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
              if (!isReady) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Hubungkan adaptor ELM327 terlebih dahulu di tab Terminal agar dapat membaca atau menghapus kode error ECU.',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFFCBD5E1)),
                  ),
                ),
              ],
              if (dtcState.errorMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B0F13),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF991B1B)),
                  ),
                  child: Text(
                    dtcState.errorMessage!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFFFCA5A5),
                    ),
                  ),
                ),
              ] else if (dtcState.statusMessage != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: dtcState.entries.isEmpty
                        ? const Color(0xFF06281E)
                        : const Color(0xFF082032),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: dtcState.entries.isEmpty
                          ? const Color(0xFF065F46)
                          : const Color(0xFF0369A1),
                    ),
                  ),
                  child: Text(
                    dtcState.statusMessage!,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: dtcState.entries.isEmpty
                          ? const Color(0xFF34D399)
                          : const Color(0xFF7DD3FC),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Expanded(
                child: _buildBody(dtcState),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBody(DtcState dtcState) {
    if (!dtcState.hasScanned) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Putar kunci kontak ke posisi ON (atau hidupkan mesin), lalu tekan "Baca Kode Error (Mode 03)" untuk memeriksa memori kesalahan ECU.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF94A3B8), height: 1.4),
          ),
        ),
      );
    }

    if (dtcState.entries.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: const [
            Icon(
              Icons.verified_outlined,
              size: 48,
              color: Color(0xFF34D399),
            ),
            SizedBox(height: 10),
            Text(
              'Tidak Ada Kode Error Aktif',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Color(0xFFF8FAFC),
              ),
            ),
            SizedBox(height: 4),
            Text(
              'ECU tidak melaporkan gangguan pada pemindaian Mode 03.',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF94A3B8)),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: dtcState.entries.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        return _DtcDetailCard(entry: dtcState.entries[index]);
      },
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
            'Tindakan ini akan mereset lampu indikator Check Engine dan menghapus data adaptasi sementara ECU.\n\n'
            '• Pastikan kunci kontak pada posisi ON dan MESIN MATI.\n'
            '• Penghapusan kode error idealnya hanya dilakukan setelah penyebab kerusakan diperbaiki.',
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
  const _DtcDetailCard({required this.entry});

  final DtcEntry entry;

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
                  entry.code,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF38BDF8),
                  ),
                ),
              ),
              const SizedBox(width: 8),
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
              const Spacer(),
              Text(
                entry.isFromDictionary ? 'Kamus Lokal' : 'Umum SAE',
                style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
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
                  hintText: 'Cari kode (mis. P0133) atau kata kunci (mis. oksigen)...',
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
                            itemBuilder: (_, index) =>
                                _DtcDetailCard(entry: _results[index]),
                          ),
              ),
            ],
          ),
        );
      },
    );
  }
}
