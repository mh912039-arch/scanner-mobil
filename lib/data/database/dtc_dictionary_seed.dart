import '../../domain/models/dtc_info.dart';

/// Seed kamus kode kerusakan standar SAE J2012 dalam Bahasa Indonesia yang awam-friendly.
const List<DtcEntry> dtcDictionarySeedEntries = [
  // --- P01xx: Fuel & Air Metering ---
  DtcEntry(
    code: 'P0100',
    systemName: 'Sensor Aliran Udara (MAF)',
    descriptionId:
        'Sinyal sirkuit sensor Mass Air Flow (MAF) bermasalah atau tidak terbaca ECU.',
    possibleCauses:
        'Sensor MAF kotor/rusak, soket sensor kendor, atau kebocoran selang udara masuk.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0101',
    systemName: 'Sensor Aliran Udara (MAF)',
    descriptionId:
        'Pembacaan sensor MAF berada di luar rentang kerja normal mesin.',
    possibleCauses:
        'Filter udara sangat kotor, sensor MAF berdebu, atau kebocoran vakum intake.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0105',
    systemName: 'Sensor Tekanan Intake (MAP)',
    descriptionId:
        'Sirkuit sensor Manifold Absolute Pressure (MAP) bermasalah.',
    possibleCauses:
        'Selang vakum MAP retak/terlepas, soket sensor oksidasi, atau sensor MAP rusak.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0107',
    systemName: 'Sensor Tekanan Intake (MAP)',
    descriptionId: 'Tegangan sinyal sensor MAP terlalu rendah.',
    possibleCauses:
        'Kabel sinyal putus/korslet ke massa, atau sensor MAP rusak.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0110',
    systemName: 'Sensor Suhu Udara Masuk (IAT)',
    descriptionId: 'Sirkuit sensor Intake Air Temperature (IAT) bermasalah.',
    possibleCauses: 'Kabel sensor IAT putus atau soket tidak menempel rapat.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0113',
    systemName: 'Sensor Suhu Udara Masuk (IAT)',
    descriptionId:
        'Tegangan sinyal sensor IAT terlalu tinggi (terbaca sangat dingin).',
    possibleCauses: 'Soket sensor IAT terlepas, kabel putus, atau sensor rusak.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0115',
    systemName: 'Sensor Suhu Mesin (ECT)',
    descriptionId:
        'Sirkuit sensor Engine Coolant Temperature (ECT) mengalami malfungsi.',
    possibleCauses:
        'Sensor suhu radiator rusak, kabel putus, atau soket berkarat.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0118',
    systemName: 'Sensor Suhu Mesin (ECT)',
    descriptionId: 'Tegangan input sensor suhu air radiator terlalu tinggi.',
    possibleCauses:
        'Konektor sensor ECT lepas/putus sehingga kipas radiator bisa menyala terus.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0120',
    systemName: 'Sensor Posisi Throttle (TPS)',
    descriptionId:
        'Sirkuit sensor posisi bukaan gas (Throttle Position Sensor A) bermasalah.',
    possibleCauses:
        'TPS aus/rusak, kabel putus, atau throttle body sangat kotor.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0122',
    systemName: 'Sensor Posisi Throttle (TPS)',
    descriptionId: 'Tegangan sinyal sensor TPS A terlalu rendah.',
    possibleCauses: 'Korsleting kabel TPS ke massa atau sensor TPS rusak.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0128',
    systemName: 'Sistem Pendingin / Thermostat',
    descriptionId:
        'Suhu mesin tidak kunjung mencapai suhu kerja normal (terlalu dingin).',
    possibleCauses:
        'Thermostat macet dalam kondisi terbuka atau cairan coolant kurang.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0130',
    systemName: 'Sensor Oksigen (O2) Bank 1 Sensor 1',
    descriptionId:
        'Sirkuit sensor oksigen depan (sebelum catalytic converter) bermasalah.',
    possibleCauses:
        'Sensor O2 tua/rusak, kabel terbakar knalpot, atau kebocoran knalpot.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0133',
    systemName: 'Sensor Oksigen (O2) Bank 1 Sensor 1',
    descriptionId:
        'Respons sensor oksigen (O2) depan lambat membaca perubahan campuran udara-bensin.',
    possibleCauses:
        'Sensor O2 tertutup kerak karbon/aus, kebocoran knalpot sebelum sensor, atau tekanan bensin tidak stabil.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0135',
    systemName: 'Pemanas Sensor Oksigen (O2 Heater)',
    descriptionId:
        'Sirkuit pemanas internal sensor oksigen Bank 1 Sensor 1 bermasalah.',
    possibleCauses:
        'Elemen pemanas di dalam sensor O2 putus atau sekring pemanas putus.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0141',
    systemName: 'Pemanas Sensor Oksigen Belakang',
    descriptionId:
        'Sirkuit pemanas sensor oksigen Bank 1 Sensor 2 (setelah katalis) bermasalah.',
    possibleCauses:
        'Sensor O2 belakang rusak atau kabel terkena cipratan/putus di kolong.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0171',
    systemName: 'Campuran Bahan Bakar (Terlalu Kurus / Lean)',
    descriptionId:
        'Campuran udara dan bensin di ruang bakar terlalu banyak udara / kurang bensin (Bank 1).',
    possibleCauses:
        'Kebocoran selang vakum, filter/pompa bensin melemah, injektor mampet, atau sensor MAF kotor.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0172',
    systemName: 'Campuran Bahan Bakar (Terlalu Kaya / Rich)',
    descriptionId:
        'Campuran bensin terlalu boros / kebanyakan bahan bakar (Bank 1).',
    possibleCauses:
        'Injektor bocor/menetes, regulator tekanan bensin rusak, filter udara mampet, atau sensor O2 error.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0190',
    systemName: 'Sensor Tekanan Rel Bahan Bakar',
    descriptionId: 'Sirkuit sensor tekanan fuel rail bermasalah.',
    possibleCauses: 'Soket sensor tekanan bensin longgar atau sensor rusak.',
    urgency: DtcUrgency.segera,
  ),

  // --- P02xx: Fuel Injector & Turbo ---
  DtcEntry(
    code: 'P0201',
    systemName: 'Injektor Bahan Bakar Silinder 1',
    descriptionId: 'Sirkuit kelistrikan injektor silinder 1 terbuka/bermasalah.',
    possibleCauses: 'Soket injektor 1 kendor, kabel putus, atau kumparan injektor mati.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0202',
    systemName: 'Injektor Bahan Bakar Silinder 2',
    descriptionId: 'Sirkuit kelistrikan injektor silinder 2 terbuka/bermasalah.',
    possibleCauses: 'Soket injektor 2 kendor, kabel putus, atau kumparan injektor mati.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0203',
    systemName: 'Injektor Bahan Bakar Silinder 3',
    descriptionId: 'Sirkuit kelistrikan injektor silinder 3 terbuka/bermasalah.',
    possibleCauses: 'Soket injektor 3 kendor, kabel putus, atau kumparan injektor mati.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0204',
    systemName: 'Injektor Bahan Bakar Silinder 4',
    descriptionId: 'Sirkuit kelistrikan injektor silinder 4 terbuka/bermasalah.',
    possibleCauses: 'Soket injektor 4 kendor, kabel putus, atau kumparan injektor mati.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0230',
    systemName: 'Pompa Bahan Bakar (Fuel Pump)',
    descriptionId: 'Sirkuit primer relay pompa bensin bermasalah.',
    possibleCauses: 'Relay pompa bensin rusak, sekring putus, atau kabel fuel pump bermasalah.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0299',
    systemName: 'Turbocharger / Supercharger',
    descriptionId: 'Tekanan boost turbo lebih rendah dari target ECU (Underboost).',
    possibleCauses:
        'Selang intercooler sobek/lepas, aktuator wastegate macet, atau kebocoran boost.',
    urgency: DtcUrgency.segera,
  ),

  // --- P03xx: Ignition & Misfire ---
  DtcEntry(
    code: 'P0300',
    systemName: 'Pembakaran Tidak Sempurna (Random Misfire)',
    descriptionId:
        'Mesin pincang / gagal membakar secara acak di beberapa silinder.',
    possibleCauses:
        'Busi aus, koil pengapian melemah, injektor kotor, kebocoran vakum, atau kompresi rendah.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0301',
    systemName: 'Misfire Silinder 1',
    descriptionId: 'Terjadi gagal pembakaran (mesin pincang) pada silinder 1.',
    possibleCauses: 'Busi silinder 1 mati, koil pengapian rusak, atau injektor 1 tersumbat.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0302',
    systemName: 'Misfire Silinder 2',
    descriptionId: 'Terjadi gagal pembakaran (mesin pincang) pada silinder 2.',
    possibleCauses: 'Busi silinder 2 mati, koil pengapian rusak, atau injektor 2 tersumbat.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0303',
    systemName: 'Misfire Silinder 3',
    descriptionId: 'Terjadi gagal pembakaran (mesin pincang) pada silinder 3.',
    possibleCauses: 'Busi silinder 3 mati, koil pengapian rusak, atau injektor 3 tersumbat.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0304',
    systemName: 'Misfire Silinder 4',
    descriptionId: 'Terjadi gagal pembakaran (mesin pincang) pada silinder 4.',
    possibleCauses: 'Busi silinder 4 mati, koil pengapian rusak, atau injektor 4 tersumbat.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0325',
    systemName: 'Sensor Knock (Detonasi)',
    descriptionId: 'Sirkuit sensor ketukan mesin (Knock Sensor 1) bermasalah.',
    possibleCauses: 'Sensor knock retak/rusak, kabel putus, atau baut pengikat kendur.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0335',
    systemName: 'Sensor Posisi Poros Engkol (CKP)',
    descriptionId:
        'Sinyal Crankshaft Position Sensor hilang atau tidak terbaca ECU.',
    possibleCauses:
        'Sensor CKP rusak (sering menyebabkan mesin susah hidup/mati mendadak) atau kabel putus.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0340',
    systemName: 'Sensor Posisi Noken As (CMP)',
    descriptionId: 'Sirkuit Camshaft Position Sensor (Bank 1) bermasalah.',
    possibleCauses:
        'Sensor CMP rusak, soket kotor oli, atau rantai/belt timing melompat.',
    urgency: DtcUrgency.segera,
  ),

  // --- P04xx: Emission, Catalytic & EVAP ---
  DtcEntry(
    code: 'P0401',
    systemName: 'Sistem EGR (Exhaust Gas Recirculation)',
    descriptionId: 'Aliran gas buang pada katup EGR terlalu kecil / tersumbat.',
    possibleCauses: 'Saluran atau katup EGR penuh kerak karbon sehingga macet.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0420',
    systemName: 'Catalytic Converter (Bank 1)',
    descriptionId:
        'Efisiensi penyaringan gas buang oleh Catalytic Converter berada di bawah ambang batas.',
    possibleCauses:
        'Catalytic converter sudah jenuh/rusak, kebocoran knalpot, atau sensor O2 belakang error.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0440',
    systemName: 'Sistem Penguapan Bensin (EVAP)',
    descriptionId: 'Terdapat gangguan umum pada sistem kontrol uap bahan bakar.',
    possibleCauses: 'Tutup tangki bensin kurang rapat atau selang EVAP bocor.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0442',
    systemName: 'Sistem EVAP (Kebocoran Kecil)',
    descriptionId: 'Terdeteksi kebocoran uap bahan bakar skala kecil.',
    possibleCauses: 'Karet seal tutup tangki bensin getas atau selang canister retak halus.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0455',
    systemName: 'Sistem EVAP (Kebocoran Besar)',
    descriptionId: 'Terdeteksi kebocoran besar pada sistem uap tangki bensin.',
    possibleCauses: 'Tutup tangki lupa dipasang rapat setelah isi bensin atau selang terlepas.',
    urgency: DtcUrgency.ringan,
  ),

  // --- P05xx: Vehicle Speed, Idle & Voltage ---
  DtcEntry(
    code: 'P0500',
    systemName: 'Sensor Kecepatan Kendaraan (VSS)',
    descriptionId: 'Sinyal Vehicle Speed Sensor tidak terbaca oleh ECU.',
    possibleCauses:
        'Sensor VSS di transmisi rusak, kabel putus, atau sensor ABS roda bermasalah.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0505',
    systemName: 'Kontrol Putaran Idle (IAC)',
    descriptionId: 'Sistem pengatur RPM stasioner (Idle Air Control) bermasalah.',
    possibleCauses:
        'Katup ISC/IAC kotor penuh kerak karbon, throttle body kotor, atau kebocoran vakum.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0507',
    systemName: 'Kontrol Putaran Idle (RPM Terlalu Tinggi)',
    descriptionId: 'Putaran mesin saat stasioner lebih tinggi dari target standar ECU.',
    possibleCauses: 'Kebocoran udara masuk (vakum) atau throttle body gagal menutup rapat.',
    urgency: DtcUrgency.ringan,
  ),
  DtcEntry(
    code: 'P0562',
    systemName: 'Sistem Tegangan Aki / Pengisian',
    descriptionId: 'Tegangan sistem kelistrikan yang diterima ECU terlalu rendah.',
    possibleCauses:
        'Aki sudah lemah/soak, alternator tidak mengisi optimal, atau kepala aki kotor/kendor.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0563',
    systemName: 'Sistem Tegangan Aki / Pengisian',
    descriptionId: 'Tegangan sistem kelistrikan terlalu tinggi (Overvoltage).',
    possibleCauses: 'Regulator / IC alternator rusak sehingga pengisian berlebih.',
    urgency: DtcUrgency.segera,
  ),

  // --- P06xx: ECU & Output Circuits ---
  DtcEntry(
    code: 'P0606',
    systemName: 'Prosesor Internal ECU / PCM',
    descriptionId: 'Terdeteksi kesalahan prosesor internal pada unit ECU.',
    possibleCauses:
        'Gangguan tegangan aki ekstrem, massa bodi/ECU buruk, atau kerusakan modul ECU.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0685',
    systemName: 'Relay Utama ECU (Main Relay)',
    descriptionId: 'Sirkuit kontrol relay utama catu daya ECU terbuka/bermasalah.',
    possibleCauses: 'Main relay rusak atau soket kotak sekring mesin berkarat.',
    urgency: DtcUrgency.segera,
  ),

  // --- P07xx: Transmission ---
  DtcEntry(
    code: 'P0700',
    systemName: 'Sistem Kontrol Transmisi (TCM)',
    descriptionId:
        'Modul transmisi matik melaporkan adanya kode kerusakan kepada ECU mesin.',
    possibleCauses:
        'Sensor kecepatan/solenoid transmisi bermasalah atau oli ATF kurang/kotor.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0715',
    systemName: 'Sensor Kecepatan Input Transmisi',
    descriptionId: 'Sirkuit Input/Turbine Speed Sensor transmisi bermasalah.',
    possibleCauses: 'Sensor putaran input transmisi rusak atau kabel konektor putus.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'P0720',
    systemName: 'Sensor Kecepatan Output Transmisi',
    descriptionId: 'Sirkuit Output Shaft Speed Sensor transmisi bermasalah.',
    possibleCauses: 'Sensor output transmisi rusak atau gangguan kabel harness.',
    urgency: DtcUrgency.segera,
  ),

  // --- C0xxx: Chassis ---
  DtcEntry(
    code: 'C0035',
    systemName: 'Sensor Kecepatan Roda Depan Kiri',
    descriptionId: 'Sirkuit sensor kecepatan roda (ABS) depan kiri bermasalah.',
    possibleCauses: 'Sensor ABS kotor serbuk besi, kabel sensor putus, atau bearing roda aus.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'C0040',
    systemName: 'Sensor Kecepatan Roda Depan Kanan',
    descriptionId: 'Sirkuit sensor kecepatan roda (ABS) depan kanan bermasalah.',
    possibleCauses: 'Sensor ABS kotor, kabel terjepit, atau konektor longgar.',
    urgency: DtcUrgency.segera,
  ),

  // --- B0xxx: Body ---
  DtcEntry(
    code: 'B0001',
    systemName: 'Sistem Kantung Udara (Airbag Pengemudi)',
    descriptionId: 'Gangguan sirkuit tahap 1 modul airbag sisi pengemudi.',
    possibleCauses: 'Kabel spiral setir (clock spring) putus atau soket airbag kendur.',
    urgency: DtcUrgency.segera,
  ),

  // --- U0xxx: Network / CAN Bus ---
  DtcEntry(
    code: 'U0100',
    systemName: 'Komunikasi Jaringan CAN Bus (ECU/ECM)',
    descriptionId: 'Kehilangan komunikasi jaringan data dengan modul ECU utama.',
    possibleCauses:
        'Tegangan aki drop, sekring modul putus, atau kabel jaringan CAN putus/korslet.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'U0101',
    systemName: 'Komunikasi Jaringan CAN Bus (TCM)',
    descriptionId: 'Kehilangan komunikasi dengan modul transmisi (TCM).',
    possibleCauses: 'Konektor kabel ke TCM kotor/terlepas atau gangguan jaringan CAN.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'U0121',
    systemName: 'Komunikasi Jaringan CAN Bus (ABS)',
    descriptionId: 'Kehilangan komunikasi dengan modul rem ABS.',
    possibleCauses: 'Sekring modul ABS putus, soket modul ABS lembap, atau kabel CAN bermasalah.',
    urgency: DtcUrgency.segera,
  ),
  DtcEntry(
    code: 'U0155',
    systemName: 'Komunikasi Panel Instrumen (Speedometer)',
    descriptionId: 'Kehilangan komunikasi dengan modul panel instrumen / cluster.',
    possibleCauses: 'Gangguan soket belakang speedometer atau drop tegangan aki.',
    urgency: DtcUrgency.ringan,
  ),
];

/// Menghasilkan penjelasan fallback dalam Bahasa Indonesia berdasarkan kode SAE J2012
/// apabila kode spesifik pabrikan (mis. `P1xxx`) belum tercantum di tabel seed.
DtcEntry buildFallbackDtcEntry(String rawCode) {
  final code = rawCode.trim().toUpperCase();
  if (code.length < 5) {
    return DtcEntry(
      code: code,
      systemName: 'Kode Diagnostik Tidak Standar',
      descriptionId:
          'Kode error "$code" diterima dari ECU namun tidak mengikuti format 5 karakter SAE J2012.',
      possibleCauses: 'Periksa manual servis resmi pabrikan kendaraan.',
      urgency: DtcUrgency.ringan,
      isFromDictionary: false,
    );
  }

  final prefix = code[0];
  final digit2 = code[1];
  final digit3 = code[2];
  final isManufacturerSpecific = digit2 == '1' || digit2 == '2' || digit2 == '3';
  final scopeLabel = isManufacturerSpecific
      ? 'Kode Khusus Pabrikan (Manufacturer-Specific)'
      : 'Kode Standar SAE J2012';

  if (prefix == 'P') {
    final subsystem = switch (digit3) {
      '0' || '1' || '2' => 'Sistem Bahan Bakar & Metering Udara',
      '3' => 'Sistem Pengapian atau Pembakaran (Misfire)',
      '4' => 'Sistem Kontrol Emisi Gas Buang / EVAP',
      '5' => 'Kontrol Kecepatan, Putaran Idle & Input Tambahan',
      '6' => 'Komputer ECU & Sirkuit Output',
      '7' || '8' || '9' => 'Sistem Transmisi & Penggerak',
      _ => 'Sistem Powertrain / Mesin',
    };
    return DtcEntry(
      code: code,
      systemName: '$subsystem ($scopeLabel)',
      descriptionId:
          'ECU mendeteksi gangguan pada $subsystem dengan kode $code.',
      possibleCauses:
          'Sensor terkait bermasalah, soket/kabel harness longgar, atau komponen mekanis terkait perlu diperiksa sesuai manual pabrikan.',
      urgency: (digit3 == '3' || digit3 == '6' || digit3 == '7')
          ? DtcUrgency.segera
          : DtcUrgency.ringan,
      isFromDictionary: false,
    );
  }

  final categoryName = switch (prefix) {
    'C' => 'Sistem Chassis (ABS, Rem, Kemudi, Suspensi)',
    'B' => 'Sistem Body (Airbag, AC, Power Window, Kelistrikan Kabin)',
    'U' => 'Jaringan Komunikasi Antar-Modul (CAN Bus)',
    _ => 'Sistem Kendaraan',
  };

  return DtcEntry(
    code: code,
    systemName: '$categoryName ($scopeLabel)',
    descriptionId:
        'Terdeteksi gangguan pada $categoryName dengan kode $code.',
    possibleCauses:
        'Periksa sekring, soket kabel modul terkait, atau kondisi tegangan aki kendaraan.',
    urgency: DtcUrgency.segera,
    isFromDictionary: false,
  );
}
