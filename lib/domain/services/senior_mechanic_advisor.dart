import '../models/dtc_info.dart';
import '../models/freeze_frame_data.dart';
import '../models/im_readiness_status.dart';
import '../models/obd_sensor_snapshot.dart';

/// Hasil analisa ahli ala mekanik senior (20 tahun pengalaman) berbasis aturan offline.
class SeniorMechanicAdvice {
  const SeniorMechanicAdvice({
    required this.headline,
    required this.rootCauseAnalysis,
    required this.actionSteps,
    this.priorityWarning,
  });

  final String headline;
  final String rootCauseAnalysis;
  final List<String> actionSteps;
  final String? priorityWarning;

  /// Ringkasan siap pakai untuk kolom Catatan Mekanik pada Laporan PDF.
  String toMechanicNotesText() {
    final buffer = StringBuffer()
      ..writeln(headline)
      ..writeln(rootCauseAnalysis);
    for (var i = 0; i < actionSteps.length; i++) {
      buffer.writeln('${i + 1}. ${actionSteps[i]}');
    }
    if (priorityWarning != null && priorityWarning!.isNotEmpty) {
      buffer.writeln('Perhatian: $priorityWarning');
    }
    return buffer.toString().trim();
  }
}

/// Mesin analisa diagnosa offline dengan sudut pandang mekanik senior 20 tahun pengalaman.
class SeniorMechanicAdvisor {
  const SeniorMechanicAdvisor();

  SeniorMechanicAdvice analyze({
    required List<DtcEntry> storedDtcs,
    required List<DtcEntry> pendingDtcs,
    required List<DtcEntry> permanentDtcs,
    FreezeFrameData? freezeFrame,
    ImReadinessStatus? imReadiness,
    ObdSensorSnapshot? liveSnapshot,
  }) {
    final allCodes = <String>{
      ...storedDtcs.map((e) => e.code.toUpperCase()),
      ...pendingDtcs.map((e) => e.code.toUpperCase()),
      ...permanentDtcs.map((e) => e.code.toUpperCase()),
    };

    if (allCodes.isEmpty) {
      return _analyzeHealthyEcu(
        imReadiness: imReadiness,
        liveSnapshot: liveSnapshot,
      );
    }

    final steps = <String>[];
    final analysisParts = <String>[];
    String headline =
        'Ditemukan ${allCodes.length} kode gangguan (${allCodes.join(', ')}). Periksa akar masalah secara berurutan sebelum mengganti komponen mahal.';
    String? warning;

    final hasO2Slow = allCodes.any((c) => c == 'P0133' || c == 'P0130');
    final hasMisfire = allCodes.any((c) => c.startsWith('P030'));
    final hasCatEff = allCodes.any((c) => c == 'P0420' || c == 'P0430');
    final hasLean = allCodes.any((c) => c == 'P0171' || c == 'P0174');
    final hasRich = allCodes.any((c) => c == 'P0172' || c == 'P0175');
    final hasIdleOrTps = allCodes.any(
      (c) => c == 'P0505' || c == 'P0507' || c == 'P0120' || c == 'P0122',
    );
    final hasVoltageFault = allCodes.any((c) => c == 'P0562' || c == 'P0563');
    final hasCanLoss = allCodes.any((c) => c.startsWith('U0'));
    final hasCoolantFault = allCodes.any(
      (c) => c == 'P0115' || c == 'P0118' || c == 'P0128',
    );

    // --- Pola Kombinasi Klasik Bengkel ---
    if (hasO2Slow && hasMisfire) {
      headline =
          'Prioritas utama: bereskan Misfire terlebih dulu sebelum mengganti Sensor O2!';
      analysisParts.add(
        'Pengalaman lapangan 20 tahun: saat P0133 (O2 lambat) muncul bareng kode misfire (P030x), pembakaran yang pincang membuang bensin mentah & jelaga ke knalpot sehingga sensor O2 tertutup kerak karbon dan terbaca lambat.',
      );
      steps.addAll([
        'Buka dan cek kondisi busi (celah, kerak basah/hitam, atau retak keramik) serta tukar posisi koil antar silinder untuk memastikan apakah misfire berpindah.',
        'Cek kebocoran selang vakum intake, gasket intake, dan bersihkan Throttle Body + sensor MAF dengan cleaner khusus.',
        'Ukur tekanan pompa bensin (fuel pressure) dan cek semprotan injektor bila busi/koil aman.',
        'Setelah mesin halus, reset DTC (Mode 04), panaskan mesin, lalu pantau grafik Sensor O2 B1S1 (0114): sensor sehat harus berayun cepat 0.1V–0.9V.',
      ]);
      warning =
          'Jangan terus memaksa mobil jalan saat mesin pincang (misfire) karena bensin tidak terbakar akan melelehkan sarang Catalytic Converter.';
    } else if (hasMisfire) {
      headline = 'Fokus cek pengapian (busi/koil), injektor, dan kompresi.';
      analysisParts.add(
        'Kode misfire menandakan satu atau lebih silinder gagal membakar campuran udara-bensin dengan sempurna.',
      );
      steps.addAll([
        'Lakukan tes tukar koil/busi ke silinder lain: jika kode pindah silinder (mis. P0301 ke P0302), berarti koil atau businya lemah.',
        'Periksa soket injektor, kabel harness pengapian dari gigitan tikus/getas panas, dan tes tahanan/semprotan injektor.',
        'Jika pengapian dan bensin normal tetapi tetap pincang saat idle, cek kebocoran vakum & ukur tekanan kompresi silinder.',
      ]);
      warning =
          'Misfire yang dibiarkan berlarut-larut berisiko merusak Catalytic Converter.';
    } else if (hasO2Slow && hasCatEff) {
      headline =
          'Jangan langsung vonis ganti Catalytic Converter (P0420) sebelum Sensor O2 depan beres!';
      analysisParts.add(
        'ECU menilai efisiensi katalis dari perbandingan Sensor O2 depan dan belakang. Bila Sensor O2 depan melenceng/lambat (P0133), kalkulasi katalis ikut terbaca gagal.',
      );
      steps.addAll([
        'Periksa kebocoran knalpot di sambungan manifold/flex pipe sebelum katalis (angin luar yang terisap mengacaukan pembacaan O2).',
        'Cek STFT/LTFT: pastikan tidak ada kebocoran vakum atau injektor kotor.',
        'Perbaiki atau ganti Sensor O2 Bank 1 Sensor 1 terlebih dahulu, lalu uji jalan 2–3 drive cycle.',
      ]);
    } else if (hasCatEff) {
      headline =
          'Cek kebocoran knalpot & trim bahan bakar sebelum ganti Catalytic Converter.';
      analysisParts.add(
        'P0420 sering dipicu kebocoran paking knalpot, bensin tidak terbakar akibat busi tua, atau katalis memang sudah jenuh pada mobil kilometer tinggi.',
      );
      steps.addAll([
        'Periksa paking manifold knalpot dan leher knalpot dari rembesan suara/asap.',
        'Pastikan STFT + LTFT berada di rentang normal (-8% s/d +8%) serta O2 belakang stabil di ~0.6–0.7V saat mesin panas.',
      ]);
    }

    if (hasLean) {
      analysisParts.add(
        'Campuran terlalu kurus (Lean): udara masuk lebih banyak daripada takaran bensin, atau suplai bensin kurang.',
      );
      steps.addAll([
        'Cari kebocoran selang vakum (selang booster rem, selang PCV, karet box filter udara yang sobek).',
        'Bersihkan sensor MAF/MAP dan ukur tekanan pompa bensin di fuel rail.',
      ]);
    }

    if (hasRich) {
      analysisParts.add(
        'Campuran terlalu boros (Rich): bahan bakar berlebih atau udara terhambat.',
      );
      steps.addAll([
        'Cek filter udara (ganti jika mampet), periksa injektor yang menetes/bocor, dan cek katup EVAP purge valve apakah macet terbuka.',
        'Pastikan pembacaan Coolant Temp (0105) wajar saat mesin panas (sensor ECT error membaca dingin membuat ECU menyemprot bensin terus).',
      ]);
    }

    if (hasIdleOrTps) {
      analysisParts.add(
        'Gangguan putaran idle / TPS umumnya disebabkan penumpukan kerak karbon di bibir kupu-kupu Throttle Body atau katup ISC/IAC macet.',
      );
      steps.add(
        'Bersihkan Throttle Body dengan throttle cleaner, cek soket TPS, lalu wajib lakukan prosedur TB Relearn di tab Relearn.',
      );
    }

    if (hasVoltageFault || hasCanLoss) {
      analysisParts.add(
        'Pada sistem kelistrikan modern, aki lemah atau massa (ground) bodi yang berkarat sering memunculkan banyak kode jaringan (U0xxx) palsu.',
      );
      steps.add(
        'Ukur voltase aki kondisi mesin mati (minimal 12.4V) dan saat mesin hidup/beban AC penuh (normal 13.5V–14.4V), serta bersihkan terminal aki & kabel massa mesin.',
      );
      warning ??=
          'Periksa kondisi aki dan pengisian alternator terlebih dahulu sebelum memvonis modul ECU/TCM rusak.';
    }

    if (hasCoolantFault) {
      analysisParts.add(
        'Pembacaan suhu coolant bermasalah memengaruhi pengabutan bensin, kipas radiator, dan kerja thermostat.',
      );
      steps.add(
        'Cek soket sensor ECT, volume air radiator/reservoir, serta kerja thermostat dan motor kipas radiator.',
      );
      warning ??=
          'Pastikan mesin tidak mengalami overheat sebelum kendaraan dipakai perjalanan jauh.';
    }

    // --- Tambahan Analisa Freeze Frame (Mode 02) ---
    if (freezeFrame != null && freezeFrame.hasAnyData) {
      final ffParts = <String>[];
      if (freezeFrame.dtcCode != null) {
        ffParts.add('pemicu ${freezeFrame.dtcCode}');
      }
      if (freezeFrame.rpm != null) {
        final rpm = freezeFrame.rpm!.round();
        final cond = rpm < 1050 ? 'putaran idle' : 'putaran jalan/akselerasi';
        ffParts.add('$rpm RPM ($cond)');
      }
      if (freezeFrame.coolantTempC != null) {
        final temp = freezeFrame.coolantTempC!;
        ffParts.add(
          temp >= 75 ? 'suhu kerja panas ($temp°C)' : 'mesin belum panas ($temp°C)',
        );
      }
      if (freezeFrame.engineLoadPercent != null) {
        ffParts.add(
          'beban ${freezeFrame.engineLoadPercent!.toStringAsFixed(0)}%',
        );
      }
      if (ffParts.isNotEmpty) {
        analysisParts.add(
          'Berdasarkan Freeze Frame (Mode 02), error terjadi saat ${ffParts.join(', ')}.',
        );
      }
    }

    // --- Tambahan Analisa Live Snapshot ---
    if (liveSnapshot != null) {
      _appendLiveSensorHints(liveSnapshot, analysisParts, steps);
    }

    if (steps.isEmpty) {
      steps.addAll([
        'Catat seluruh kode DTC beserta Freeze Frame sebelum menekan Reset (Mode 04).',
        'Periksa kondisi fisik soket, kabel sensor terkait, serta kebersihan konektor dari oli atau air.',
        'Setelah perbaikan, hapus DTC dan lakukan test drive sambil memantau grafik sensor di Live Dashboard.',
      ]);
    }

    return SeniorMechanicAdvice(
      headline: headline,
      rootCauseAnalysis: analysisParts.join(' '),
      actionSteps: steps.toSet().toList(),
      priorityWarning: warning,
    );
  }

  SeniorMechanicAdvice _analyzeHealthyEcu({
    ImReadinessStatus? imReadiness,
    ObdSensorSnapshot? liveSnapshot,
  }) {
    final analysis = <String>[
      'Memori ECU bersih: tidak ada Stored, Pending, maupun Permanent DTC yang tercatat.',
    ];
    final steps = <String>[];

    if (imReadiness != null && imReadiness.incompleteCount > 0) {
      final pendingMonitors = imReadiness.monitors
          .where((m) => m.supported && !m.completed)
          .map((m) => m.name)
          .join(', ');
      analysis.add(
        'Catatan penting: masih ada ${imReadiness.incompleteCount} monitor I/M Readiness yang belum selesai ($pendingMonitors), biasanya karena aki baru dilepas atau DTC baru saja di-reset.',
      );
      steps.add(
        'Lakukan test drive campuran (jalan kota & kecepatan konstan 60–80 km/h selama ±15 menit) agar seluruh monitor emisi selesai menguji diri.',
      );
    }

    if (liveSnapshot != null) {
      _appendLiveSensorHints(liveSnapshot, analysis, steps);
    }

    if (steps.isEmpty) {
      steps.addAll([
        'Jika kendaraan tetap terasa kurang bertenaga atau boros meski tanpa DTC, cek nilai STFT/LTFT di Dashboard dan periksa tekanan bensin serta kebersihan busi/filter udara.',
        'Lakukan servis berkala dan TB Relearn apabila Throttle Body baru saja dibersihkan.',
      ]);
    }

    return SeniorMechanicAdvice(
      headline: 'ECU Bersih (0 DTC) — Lanjutkan pengecekan mekanis & fuel trim.',
      rootCauseAnalysis: analysis.join(' '),
      actionSteps: steps,
    );
  }

  void _appendLiveSensorHints(
    ObdSensorSnapshot s,
    List<String> analysisParts,
    List<String> steps,
  ) {
    if (s.stftPercent != null && s.ltftPercent != null) {
      final totalTrim = s.stftPercent! + s.ltftPercent!;
      if (totalTrim > 10.0) {
        analysisParts.add(
          'Total Fuel Trim terbaca +${totalTrim.toStringAsFixed(1)}% (ECU menambah semprotan bensin cukup besar).',
        );
        steps.add(
          'Periksa kebocoran udara/vakum intake dan bersihkan sensor MAF untuk menormalkan Fuel Trim mendekati 0%.',
        );
      } else if (totalTrim < -10.0) {
        analysisParts.add(
          'Total Fuel Trim terbaca ${totalTrim.toStringAsFixed(1)}% (ECU mengurangi bensin karena campuran terlalu kaya).',
        );
      }
    }

    if (s.batteryVoltage != null && s.batteryVoltage! < 12.1) {
      analysisParts.add(
        'Voltase aki saat ini rendah (${s.batteryVoltage!.toStringAsFixed(1)}V).',
      );
      steps.add(
        'Charge atau tes beban aki sebelum melakukan diagnosa lanjutan maupun TB Relearn.',
      );
    }

    if (s.coolantTempC != null && s.coolantTempC! >= 103) {
      analysisParts.add(
        'Suhu air radiator tinggi (${s.coolantTempC}°C) — waspadai gejala overheat.',
      );
      steps.add(
        'Periksa putaran ekstra fan/kipas radiator, tutup radiator, dan sirkulasi air pendingin.',
      );
    }
  }
}
