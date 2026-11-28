enum DtcUrgency {
  ringan,
  segera,
}

extension DtcUrgencyX on DtcUrgency {
  String get dbValue => this == DtcUrgency.segera ? 'segera' : 'ringan';

  String get labelId =>
      this == DtcUrgency.segera ? 'Perlu Segera Dicek' : 'Ringan';

  static DtcUrgency fromDb(String? value) {
    return value?.toLowerCase() == 'segera'
        ? DtcUrgency.segera
        : DtcUrgency.ringan;
  }
}

enum DtcCategory {
  powertrain,
  chassis,
  body,
  network,
}

extension DtcCategoryX on DtcCategory {
  String get labelId {
    switch (this) {
      case DtcCategory.powertrain:
        return 'Powertrain (Mesin & Transmisi)';
      case DtcCategory.chassis:
        return 'Chassis (Rangka & Rem)';
      case DtcCategory.body:
        return 'Body (Kabin & Kelistrikan Bodi)';
      case DtcCategory.network:
        return 'Network (Jaringan Komunikasi CAN)';
    }
  }

  static DtcCategory fromCode(String code) {
    if (code.isEmpty) return DtcCategory.powertrain;
    switch (code[0].toUpperCase()) {
      case 'C':
        return DtcCategory.chassis;
      case 'B':
        return DtcCategory.body;
      case 'U':
        return DtcCategory.network;
      case 'P':
      default:
        return DtcCategory.powertrain;
    }
  }
}

/// Informasi lengkap kode kerusakan (Diagnostic Trouble Code) dalam Bahasa Indonesia.
class DtcEntry {
  const DtcEntry({
    required this.code,
    required this.systemName,
    required this.descriptionId,
    required this.possibleCauses,
    required this.urgency,
    this.isFromDictionary = true,
  });

  final String code;
  final String systemName;
  final String descriptionId;
  final String possibleCauses;
  final DtcUrgency urgency;
  final bool isFromDictionary;

  DtcCategory get category => DtcCategoryX.fromCode(code);
}
