import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../domain/models/dtc_info.dart';
import 'dtc_dictionary_seed.dart';

/// Pengelola database SQLite lokal (100% offline) untuk kamus DTC,
/// log sesi perjalanan, profil bengkel, dan riwayat servis per plat nomor.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const String _dbName = 'mobile_car_scanner.db';
  static const int _dbVersion = 2;

  Database? _db;

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) {
      return _db!;
    }
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final databasesPath = await getDatabasesPath();
    final dbPath = p.join(databasesPath, _dbName);

    return openDatabase(
      dbPath,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _createV1Tables(db);
        await _createV2WorkshopTables(db);
        await _seedDtcDictionary(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createV2WorkshopTables(db);
        }
      },
    );
  }

  Future<void> _createV1Tables(Database db) async {
    await db.execute('''
      CREATE TABLE dtc_dictionary (
        code TEXT PRIMARY KEY,
        system_name TEXT NOT NULL,
        description_id TEXT NOT NULL,
        possible_causes TEXT NOT NULL,
        urgency TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE recording_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        started_at TEXT NOT NULL,
        ended_at TEXT,
        connection_mode TEXT NOT NULL,
        protocol_info TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE sensor_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL,
        timestamp TEXT NOT NULL,
        rpm REAL,
        speed_kmh INTEGER,
        coolant_c INTEGER,
        engine_load_pct REAL,
        throttle_pct REAL,
        battery_v REAL,
        active_dtcs TEXT NOT NULL DEFAULT '',
        FOREIGN KEY (session_id) REFERENCES recording_sessions (id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_sensor_logs_session ON sensor_logs (session_id, timestamp)',
    );
  }

  Future<void> _createV2WorkshopTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS workshop_profile (
        id INTEGER PRIMARY KEY,
        name TEXT NOT NULL,
        address TEXT NOT NULL DEFAULT '',
        phone TEXT NOT NULL DEFAULT '',
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS service_reports (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        created_at TEXT NOT NULL,
        plate_number TEXT NOT NULL,
        vehicle_make_model TEXT NOT NULL,
        vehicle_year TEXT NOT NULL DEFAULT '',
        customer_name TEXT NOT NULL DEFAULT '',
        odometer_km TEXT NOT NULL DEFAULT '',
        mechanic_notes TEXT NOT NULL DEFAULT '',
        vin TEXT,
        stored_dtcs TEXT NOT NULL DEFAULT '[]',
        pending_dtcs TEXT NOT NULL DEFAULT '[]',
        permanent_dtcs TEXT NOT NULL DEFAULT '[]',
        freeze_frame_json TEXT,
        im_readiness_json TEXT,
        live_snapshot_json TEXT,
        workshop_name TEXT NOT NULL,
        workshop_address TEXT NOT NULL DEFAULT '',
        workshop_phone TEXT NOT NULL DEFAULT ''
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_service_reports_plate ON service_reports (plate_number, created_at DESC)',
    );
  }

  Future<void> _seedDtcDictionary(Database db) async {
    final batch = db.batch();
    for (final entry in dtcDictionarySeedEntries) {
      batch.insert(
        'dtc_dictionary',
        {
          'code': entry.code,
          'system_name': entry.systemName,
          'description_id': entry.descriptionId,
          'possible_causes': entry.possibleCauses,
          'urgency': entry.urgency.dbValue,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> close() async {
    final db = _db;
    _db = null;
    if (db != null && db.isOpen) {
      await db.close();
    }
  }
}
