import '../models/workshop_models.dart';

/// Kontrak penyimpanan lokal Profil Bengkel dan Riwayat Servis per Plat Nomor.
abstract interface class WorkshopRepository {
  Future<WorkshopProfile> getWorkshopProfile();

  Future<void> saveWorkshopProfile(WorkshopProfile profile);

  Future<ServiceReport> saveServiceReport(ServiceReport report);

  Future<List<ServiceReport>> listServiceReports({String? plateQuery});

  Future<void> deleteServiceReport(int id);
}
