import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/workshop_models.dart';
import '../../domain/repositories/dtc_repository.dart';
import '../../domain/repositories/workshop_repository.dart';
import '../../domain/services/pdf_report_service.dart';
import 'dashboard_provider.dart';
import 'dtc_provider.dart';
import 'obd_providers.dart';

class WorkshopState {
  const WorkshopState({
    this.profile = const WorkshopProfile(),
    this.reports = const [],
    this.plateFilter = '',
    this.isLoading = false,
    this.isGeneratingPdf = false,
    this.errorMessage,
    this.statusMessage,
  });

  final WorkshopProfile profile;
  final List<ServiceReport> reports;
  final String plateFilter;
  final bool isLoading;
  final bool isGeneratingPdf;
  final String? errorMessage;
  final String? statusMessage;

  WorkshopState copyWith({
    WorkshopProfile? profile,
    List<ServiceReport>? reports,
    String? plateFilter,
    bool? isLoading,
    bool? isGeneratingPdf,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? statusMessage,
    bool clearStatusMessage = false,
  }) {
    return WorkshopState(
      profile: profile ?? this.profile,
      reports: reports ?? this.reports,
      plateFilter: plateFilter ?? this.plateFilter,
      isLoading: isLoading ?? this.isLoading,
      isGeneratingPdf: isGeneratingPdf ?? this.isGeneratingPdf,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      statusMessage:
          clearStatusMessage ? null : (statusMessage ?? this.statusMessage),
    );
  }
}

final workshopProvider =
    StateNotifierProvider<WorkshopNotifier, WorkshopState>((ref) {
  final notifier = WorkshopNotifier(
    ref,
    ref.watch(workshopRepositoryProvider),
    ref.watch(dtcRepositoryProvider),
    ref.watch(pdfReportServiceProvider),
  );
  notifier.loadInitialData();
  return notifier;
});

class WorkshopNotifier extends StateNotifier<WorkshopState> {
  WorkshopNotifier(
    this._ref,
    this._workshopRepo,
    this._dtcRepo,
    this._pdfService,
  ) : super(const WorkshopState());

  final Ref _ref;
  final WorkshopRepository _workshopRepo;
  final DtcRepository _dtcRepo;
  final PdfReportService _pdfService;

  Future<void> loadInitialData() async {
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final profile = await _workshopRepo.getWorkshopProfile();
      final reports = await _workshopRepo.listServiceReports(
        plateQuery: state.plateFilter,
      );
      state = state.copyWith(
        profile: profile,
        reports: reports,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal memuat data bengkel: $e',
      );
    }
  }

  Future<void> saveProfile(WorkshopProfile profile) async {
    try {
      await _workshopRepo.saveWorkshopProfile(profile);
      final saved = await _workshopRepo.getWorkshopProfile();
      state = state.copyWith(
        profile: saved,
        statusMessage: 'Profil bengkel tersimpan.',
        clearErrorMessage: true,
      );
    } catch (e) {
      state = state.copyWith(
        errorMessage: 'Gagal menyimpan profil bengkel: $e',
      );
    }
  }

  Future<void> searchByPlate(String plateQuery) async {
    state = state.copyWith(plateFilter: plateQuery, isLoading: true);
    try {
      final reports = await _workshopRepo.listServiceReports(
        plateQuery: plateQuery,
      );
      state = state.copyWith(reports: reports, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal mencari riwayat plat nomor: $e',
      );
    }
  }

  /// Menyimpan hasil diagnosa aktif + data kendaraan pelanggan ke SQLite,
  /// lalu opsional langsung menghasilkan dan membagikan PDF laporan bengkel.
  Future<ServiceReport?> saveCurrentReport(
    CustomerVehicleInfo vehicle, {
    bool sharePdfImmediately = false,
  }) async {
    if (vehicle.plateNumber.trim().isEmpty) {
      state = state.copyWith(
        errorMessage: 'Plat nomor kendaraan wajib diisi.',
      );
      return null;
    }

    final dtcState = _ref.read(dtcProvider);
    final dashState = _ref.read(dashboardProvider);
    final latestProfile = await _workshopRepo.getWorkshopProfile();

    final report = ServiceReport(
      createdAt: DateTime.now(),
      vehicle: vehicle.copyWith(
        vin: (vehicle.vin == null || vehicle.vin!.trim().isEmpty)
            ? dtcState.vin
            : vehicle.vin,
      ),
      workshop: latestProfile,
      storedDtcs: dtcState.storedEntries.map((e) => e.code).toList(),
      pendingDtcs: dtcState.pendingEntries.map((e) => e.code).toList(),
      permanentDtcs: dtcState.permanentEntries.map((e) => e.code).toList(),
      freezeFrame: dtcState.freezeFrame,
      imReadiness: dtcState.imReadiness,
      liveSnapshot: dashState.snapshot,
    );

    try {
      final saved = await _workshopRepo.saveServiceReport(report);
      final updatedReports = await _workshopRepo.listServiceReports(
        plateQuery: state.plateFilter,
      );
      state = state.copyWith(
        reports: updatedReports,
        statusMessage:
            'Laporan servis ${saved.vehicle.plateNumber} disimpan ke riwayat.',
        clearErrorMessage: true,
      );

      if (sharePdfImmediately) {
        await shareReportPdf(saved);
      }
      return saved;
    } catch (e) {
      state = state.copyWith(
        errorMessage: 'Gagal menyimpan laporan servis: $e',
      );
      return null;
    }
  }

  Future<void> shareReportPdf(ServiceReport report) async {
    state = state.copyWith(isGeneratingPdf: true, clearErrorMessage: true);
    try {
      final latestProfile = await _workshopRepo.getWorkshopProfile();
      final reportWithCurrentWorkshop = report.copyWith(workshop: latestProfile);

      final stored = await _dtcRepo.lookupCodes(reportWithCurrentWorkshop.storedDtcs);
      final pending = await _dtcRepo.lookupCodes(reportWithCurrentWorkshop.pendingDtcs);
      final permanent = await _dtcRepo.lookupCodes(reportWithCurrentWorkshop.permanentDtcs);

      await _pdfService.generateAndSharePdf(
        report: reportWithCurrentWorkshop,
        storedDetails: stored,
        pendingDetails: pending,
        permanentDetails: permanent,
      );
      state = state.copyWith(
        profile: latestProfile,
        isGeneratingPdf: false,
      );
    } catch (e) {
      state = state.copyWith(
        isGeneratingPdf: false,
        errorMessage: 'Gagal membuat/membagikan PDF: $e',
      );
    }
  }

  Future<void> deleteReport(int id) async {
    await _workshopRepo.deleteServiceReport(id);
    await searchByPlate(state.plateFilter);
  }
}
