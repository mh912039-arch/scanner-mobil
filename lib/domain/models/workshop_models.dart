import 'freeze_frame_data.dart';
import 'im_readiness_status.dart';
import 'obd_sensor_snapshot.dart';

/// Profil bengkel yang disimpan secara lokal untuk header laporan PDF.
class WorkshopProfile {
  const WorkshopProfile({
    this.name = 'Bengkel Mobil Mandiri',
    this.address = '',
    this.phone = '',
  });

  final String name;
  final String address;
  final String phone;

  WorkshopProfile copyWith({
    String? name,
    String? address,
    String? phone,
  }) {
    return WorkshopProfile(
      name: name ?? this.name,
      address: address ?? this.address,
      phone: phone ?? this.phone,
    );
  }
}

/// Informasi kendaraan dan pelanggan untuk laporan diagnosa bengkel.
class CustomerVehicleInfo {
  const CustomerVehicleInfo({
    required this.plateNumber,
    required this.vehicleMakeModel,
    this.vehicleYear = '',
    this.customerName = '',
    this.odometerKm = '',
    this.mechanicNotes = '',
    this.vin,
  });

  final String plateNumber;
  final String vehicleMakeModel;
  final String vehicleYear;
  final String customerName;
  final String odometerKm;
  final String mechanicNotes;
  final String? vin;

  CustomerVehicleInfo copyWith({
    String? plateNumber,
    String? vehicleMakeModel,
    String? vehicleYear,
    String? customerName,
    String? odometerKm,
    String? mechanicNotes,
    String? vin,
  }) {
    return CustomerVehicleInfo(
      plateNumber: plateNumber ?? this.plateNumber,
      vehicleMakeModel: vehicleMakeModel ?? this.vehicleMakeModel,
      vehicleYear: vehicleYear ?? this.vehicleYear,
      customerName: customerName ?? this.customerName,
      odometerKm: odometerKm ?? this.odometerKm,
      mechanicNotes: mechanicNotes ?? this.mechanicNotes,
      vin: vin ?? this.vin,
    );
  }
}

/// Laporan diagnosa lengkap bengkel yang tersimpan per plat nomor di SQLite.
class ServiceReport {
  const ServiceReport({
    this.id,
    required this.createdAt,
    required this.vehicle,
    required this.workshop,
    this.storedDtcs = const [],
    this.pendingDtcs = const [],
    this.permanentDtcs = const [],
    this.freezeFrame,
    this.imReadiness,
    this.liveSnapshot,
  });

  final int? id;
  final DateTime createdAt;
  final CustomerVehicleInfo vehicle;
  final WorkshopProfile workshop;
  final List<String> storedDtcs;
  final List<String> pendingDtcs;
  final List<String> permanentDtcs;
  final FreezeFrameData? freezeFrame;
  final ImReadinessStatus? imReadiness;
  final ObdSensorSnapshot? liveSnapshot;

  int get totalDtcCount =>
      storedDtcs.length + pendingDtcs.length + permanentDtcs.length;

  ServiceReport copyWith({
    int? id,
    DateTime? createdAt,
    CustomerVehicleInfo? vehicle,
    WorkshopProfile? workshop,
    List<String>? storedDtcs,
    List<String>? pendingDtcs,
    List<String>? permanentDtcs,
    FreezeFrameData? freezeFrame,
    ImReadinessStatus? imReadiness,
    ObdSensorSnapshot? liveSnapshot,
  }) {
    return ServiceReport(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      vehicle: vehicle ?? this.vehicle,
      workshop: workshop ?? this.workshop,
      storedDtcs: storedDtcs ?? this.storedDtcs,
      pendingDtcs: pendingDtcs ?? this.pendingDtcs,
      permanentDtcs: permanentDtcs ?? this.permanentDtcs,
      freezeFrame: freezeFrame ?? this.freezeFrame,
      imReadiness: imReadiness ?? this.imReadiness,
      liveSnapshot: liveSnapshot ?? this.liveSnapshot,
    );
  }
}
