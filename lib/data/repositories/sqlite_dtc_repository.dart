import '../../domain/models/dtc_info.dart';
import '../../domain/repositories/dtc_repository.dart';
import '../database/app_database.dart';
import '../database/dtc_dictionary_seed.dart';

class SqliteDtcRepository implements DtcRepository {
  SqliteDtcRepository({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  @override
  Future<DtcEntry> lookupCode(String code) async {
    final normalized = code.trim().toUpperCase();
    final db = await _database.database;

    final rows = await db.query(
      'dtc_dictionary',
      where: 'code = ?',
      whereArgs: [normalized],
      limit: 1,
    );

    if (rows.isEmpty) {
      return buildFallbackDtcEntry(normalized);
    }

    return _mapRow(rows.first);
  }

  @override
  Future<List<DtcEntry>> lookupCodes(List<String> codes) async {
    if (codes.isEmpty) return const [];
    final results = <DtcEntry>[];
    for (final code in codes) {
      results.add(await lookupCode(code));
    }
    return results;
  }

  @override
  Future<List<DtcEntry>> searchDictionary(
    String query, {
    int limit = 60,
  }) async {
    final db = await _database.database;
    final trimmed = query.trim();

    final rows = trimmed.isEmpty
        ? await db.query(
            'dtc_dictionary',
            orderBy: 'code ASC',
            limit: limit,
          )
        : await db.query(
            'dtc_dictionary',
            where:
                'code LIKE ? OR system_name LIKE ? OR description_id LIKE ?',
            whereArgs: ['%$trimmed%', '%$trimmed%', '%$trimmed%'],
            orderBy: 'code ASC',
            limit: limit,
          );

    return rows.map(_mapRow).toList();
  }

  @override
  Future<int> countDictionaryEntries() async {
    final db = await _database.database;
    final rows = await db.rawQuery('SELECT COUNT(*) AS cnt FROM dtc_dictionary');
    return (rows.first['cnt'] as int?) ?? 0;
  }

  DtcEntry _mapRow(Map<String, Object?> row) {
    return DtcEntry(
      code: row['code']! as String,
      systemName: row['system_name']! as String,
      descriptionId: row['description_id']! as String,
      possibleCauses: row['possible_causes']! as String,
      urgency: DtcUrgencyX.fromDb(row['urgency'] as String?),
      isFromDictionary: true,
    );
  }
}
