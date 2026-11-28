import '../models/dtc_info.dart';

/// Kontrak penyimpanan dan pencarian kamus kode DTC lokal (Bahasa Indonesia).
abstract interface class DtcRepository {
  /// Mencari detail kode DTC (mis. `P0133`). Jika tidak ada di tabel khusus,
  /// mengembalikan fallback penjelasan berdasarkan kategori SAE J2012.
  Future<DtcEntry> lookupCode(String code);

  /// Mencari banyak kode DTC sekaligus dengan urutan yang sama.
  Future<List<DtcEntry>> lookupCodes(List<String> codes);

  /// Mencari kamus berdasarkan kata kunci kode atau deskripsi Bahasa Indonesia.
  Future<List<DtcEntry>> searchDictionary(String query, {int limit = 60});

  /// Jumlah total entri kamus tersimpan di database lokal.
  Future<int> countDictionaryEntries();
}
