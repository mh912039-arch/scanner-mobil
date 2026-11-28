import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/workshop_models.dart';
import '../providers/dashboard_provider.dart';
import '../providers/dtc_provider.dart';
import '../providers/obd_providers.dart';
import '../providers/workshop_provider.dart';

/// Dialog/Sheet untuk mengedit Profil Bengkel (tersimpan lokal di SQLite).
Future<void> showWorkshopProfileDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final current = ref.read(workshopProvider).profile;
  final nameCtrl = TextEditingController(text: current.name);
  final addressCtrl = TextEditingController(text: current.address);
  final phoneCtrl = TextEditingController(text: current.phone);

  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.storefront_outlined, color: Color(0xFF38BDF8)),
            SizedBox(width: 8),
            Text('Profil Bengkel'),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Bengkel',
                  hintText: 'Mis. Bengkel Jaya Motor',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: addressCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Alamat Bengkel',
                  hintText: 'Jl. Raya Otomotif No. 12',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'No. HP / WhatsApp',
                  hintText: '0812-xxxx-xxxx',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () async {
              await ref.read(workshopProvider.notifier).saveProfile(
                    WorkshopProfile(
                      name: nameCtrl.text.trim(),
                      address: addressCtrl.text.trim(),
                      phone: phoneCtrl.text.trim(),
                    ),
                  );
              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      );
    },
  );

  nameCtrl.dispose();
  addressCtrl.dispose();
  phoneCtrl.dispose();
}

/// Bottom sheet Form Data Kendaraan Pelanggan untuk simpan riwayat & ekspor PDF.
Future<void> showCreateWorkshopReportSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final dtcState = ref.read(dtcProvider);
  final plateCtrl = TextEditingController();
  final modelCtrl = TextEditingController();
  final yearCtrl = TextEditingController();
  final customerCtrl = TextEditingController();
  final odometerCtrl = TextEditingController();
  final notesCtrl = TextEditingController();
  final vinCtrl = TextEditingController(text: dtcState.vin ?? '');

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF0F172A),
    builder: (sheetContext) {
      return Consumer(
        builder: (_, innerRef, __) {
          final activeWorkshop = innerRef.watch(workshopProvider).profile;

          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.picture_as_pdf_outlined,
                        color: Color(0xFF38BDF8),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Data Kendaraan & Laporan Bengkel',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Bengkel: ${activeWorkshop.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF38BDF8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () =>
                            showWorkshopProfileDialog(sheetContext, innerRef),
                        icon: const Icon(Icons.storefront, size: 16),
                        label: const Text('Profil'),
                      ),
                    ],
                  ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: plateCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Plat Nomor *',
                        hintText: 'B 1234 XYZ',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: yearCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Tahun',
                        hintText: '2019',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: modelCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Merek / Tipe Mobil',
                  hintText: 'Toyota Avanza 1.5 G',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: customerCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Nama Pelanggan',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: odometerCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Odometer (km)',
                        hintText: '65400',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: vinCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'VIN (Otomatis dari Mode 0902 jika ada)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Catatan & Rekomendasi Mekanik',
                      style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      final advisor = innerRef.read(seniorMechanicAdvisorProvider);
                      final snap = innerRef.read(dashboardProvider).snapshot;
                      final advice = advisor.analyze(
                        storedDtcs: dtcState.storedEntries,
                        pendingDtcs: dtcState.pendingEntries,
                        permanentDtcs: dtcState.permanentEntries,
                        freezeFrame: dtcState.freezeFrame,
                        imReadiness: dtcState.imReadiness,
                        liveSnapshot: snap,
                      );
                      notesCtrl.text = advice.toMechanicNotesText();
                    },
                    icon: const Icon(Icons.engineering, size: 15),
                    label: const Text(
                      'Isi Saran Mekanik',
                      style: TextStyle(fontSize: 11.5),
                    ),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
              TextField(
                controller: notesCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText:
                      'Contoh: Sensor O2 depan kotor/lambat, sarankan ganti & bersihkan throttle body.',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final vehicle = CustomerVehicleInfo(
                          plateNumber: plateCtrl.text.trim().toUpperCase(),
                          vehicleMakeModel: modelCtrl.text.trim(),
                          vehicleYear: yearCtrl.text.trim(),
                          customerName: customerCtrl.text.trim(),
                          odometerKm: odometerCtrl.text.trim(),
                          mechanicNotes: notesCtrl.text.trim(),
                          vin: vinCtrl.text.trim().isEmpty
                              ? null
                              : vinCtrl.text.trim().toUpperCase(),
                        );
                        final saved = await ref
                            .read(workshopProvider.notifier)
                            .saveCurrentReport(vehicle);
                        if (saved != null && sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                      },
                      icon: const Icon(Icons.save_outlined, size: 17),
                      label: const Text('Simpan Saja'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: () async {
                        final vehicle = CustomerVehicleInfo(
                          plateNumber: plateCtrl.text.trim().toUpperCase(),
                          vehicleMakeModel: modelCtrl.text.trim(),
                          vehicleYear: yearCtrl.text.trim(),
                          customerName: customerCtrl.text.trim(),
                          odometerKm: odometerCtrl.text.trim(),
                          mechanicNotes: notesCtrl.text.trim(),
                          vin: vinCtrl.text.trim().isEmpty
                              ? null
                              : vinCtrl.text.trim().toUpperCase(),
                        );
                        final saved = await ref
                            .read(workshopProvider.notifier)
                            .saveCurrentReport(
                              vehicle,
                              sharePdfImmediately: true,
                            );
                        if (saved != null && sheetContext.mounted) {
                          Navigator.of(sheetContext).pop();
                        }
                      },
                      icon: const Icon(Icons.share, size: 17),
                      label: const Text('Simpan & Bagikan PDF'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        );
      },
    );
    },
  );

  plateCtrl.dispose();
  modelCtrl.dispose();
  yearCtrl.dispose();
  customerCtrl.dispose();
  odometerCtrl.dispose();
  notesCtrl.dispose();
  vinCtrl.dispose();
}
