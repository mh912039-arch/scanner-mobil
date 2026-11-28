import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../domain/models/freeze_frame_data.dart';
import '../../domain/models/im_readiness_status.dart';
import '../../domain/models/obd_sensor_snapshot.dart';
import '../../domain/models/workshop_models.dart';
import '../../domain/repositories/workshop_repository.dart';
import '../database/app_database.dart';

class SqliteWorkshopRepository implements WorkshopRepository {
  SqliteWorkshopRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  @override
  Future<WorkshopProfile> getWorkshopProfile() async {
    final db = await _database.database;
    final rows = await db.query(
      'workshop_profile',
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );

    if (rows.isEmpty) {
      return const WorkshopProfile();
    }

    final row = rows.first;
    return WorkshopProfile(
      name: (row['name'] as String?) ?? 'Bengkel Mobil Mandiri',
      address: (row['address'] as String?) ?? '',
      phone: (row['phone'] as String?) ?? '',
    );
  }

  @override
  Future<void> saveWorkshopProfile(WorkshopProfile profile) async {
    final db = await _database.database;
    await db.insert(
      'workshop_profile',
      {
        'id': 1,
        'name': profile.name.trim().isEmpty
            ? 'Bengkel Mobil Mandiri'
            : profile.name.trim(),
        'address': profile.address.trim(),
        'phone': profile.phone.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<ServiceReport> saveServiceReport(ServiceReport report) async {
    final db = await _database.database;
    final normalizedPlate = report.vehicle.plateNumber.trim().toUpperCase();

    final id = await db.insert('service_reports', {
      'created_at': report.createdAt.toIso8601String(),
      'plate_number': normalizedPlate,
      'vehicle_make_model': report.vehicle.vehicleMakeModel.trim(),
      'vehicle_year': report.vehicle.vehicleYear.trim(),
      'customer_name': report.vehicle.customerName.trim(),
      'odometer_km': report.vehicle.odometerKm.trim(),
      'mechanic_notes': report.vehicle.mechanicNotes.trim(),
      'vin': report.vehicle.vin?.trim(),
      'stored_dtcs': jsonEncode(report.storedDtcs),
      'pending_dtcs': jsonEncode(report.pendingDtcs),
      'permanent_dtcs': jsonEncode(report.permanentDtcs),
      'freeze_frame_json': report.freezeFrame != null
          ? jsonEncode(report.freezeFrame!.toJson())
          : null,
      'im_readiness_json': report.imReadiness != null
          ? jsonEncode(report.imReadiness!.toJson())
          : null,
      'live_snapshot_json': report.liveSnapshot != null
          ? jsonEncode(report.liveSnapshot!.toJson())
          : null,
      'workshop_name': report.workshop.name,
      'workshop_address': report.workshop.address,
      'workshop_phone': report.workshop.phone,
    });

    return report.copyWith(
      id: id,
      vehicle: report.vehicle.copyWith(plateNumber: normalizedPlate),
    );
  }

  @override
  Future<List<ServiceReport>> listServiceReports({String? plateQuery}) async {
    final db = await _database.database;
    final query = plateQuery?.trim() ?? '';

    final rows = query.isEmpty
        ? await db.query(
            'service_reports',
            orderBy: 'id DESC',
          )
        : await db.query(
            'service_reports',
            where:
                'plate_number LIKE ? OR vehicle_make_model LIKE ? OR customer_name LIKE ?',
            whereArgs: ['%$query%', '%$query%', '%$query%'],
            orderBy: 'id DESC',
          );

    return rows.map(_mapReport).toList();
  }

  @override
  Future<void> deleteServiceReport(int id) async {
    final db = await _database.database;
    await db.delete(
      'service_reports',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  ServiceReport _mapReport(Map<String, Object?> row) {
    final ffRaw = row['freeze_frame_json'] as String?;
    final imRaw = row['im_readiness_json'] as String?;
    final snapRaw = row['live_snapshot_json'] as String?;

    return ServiceReport(
      id: row['id'] as int?,
      createdAt: DateTime.parse(row['created_at']! as String),
      vehicle: CustomerVehicleInfo(
        plateNumber: (row['plate_number'] as String?) ?? '',
        vehicleMakeModel: (row['vehicle_make_model'] as String?) ?? '',
        vehicleYear: (row['vehicle_year'] as String?) ?? '',
        customerName: (row['customer_name'] as String?) ?? '',
        odometerKm: (row['odometer_km'] as String?) ?? '',
        mechanicNotes: (row['mechanic_notes'] as String?) ?? '',
        vin: row['vin'] as String?,
      ),
      workshop: WorkshopProfile(
        name: (row['workshop_name'] as String?) ?? 'Bengkel Mobil Mandiri',
        address: (row['workshop_address'] as String?) ?? '',
        phone: (row['workshop_phone'] as String?) ?? '',
      ),
      storedDtcs: _decodeStringList(row['stored_dtcs'] as String?),
      pendingDtcs: _decodeStringList(row['pending_dtcs'] as String?),
      permanentDtcs: _decodeStringList(row['permanent_dtcs'] as String?),
      freezeFrame: ffRaw != null
          ? FreezeFrameData.fromJson(jsonDecode(ffRaw) as Map<String, dynamic>)
          : null,
      imReadiness: imRaw != null
          ? ImReadinessStatus.fromJson(jsonDecode(imRaw) as Map<String, dynamic>)
          : null,
      liveSnapshot: snapRaw != null
          ? ObdSensorSnapshot.fromJson(jsonDecode(snapRaw) as Map<String, dynamic>)
          : null,
    );
  }

  List<String> _decodeStringList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded.map((e) => e.toString()).toList();
    }
    return const [];
  }
}
