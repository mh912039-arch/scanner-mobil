/// Merek kendaraan populer Indonesia untuk panduan kalibrasi ulang Throttle Body (TB Relearn).
enum TbRelearnBrand {
  nissan(
    shortName: 'Nissan',
    fullName: 'Nissan (Livina / X-Trail / March)',
    subtitle: 'Prosedur Pedal Dance IAVL (Idle Air Volume Learning)',
  ),
  toyotaDaihatsu(
    shortName: 'Toyota / Daihatsu',
    fullName: 'Toyota / Daihatsu (Avanza / Xenia / Rush)',
    subtitle: 'Reset ECU + Kalibrasi Idle Tanpa Beban Listrik',
  ),
  honda(
    shortName: 'Honda',
    fullName: 'Honda (Brio / Jazz / HR-V)',
    subtitle: 'Hapus DTC + Tahan 3.000 RPM Hingga Kipas Menyala + Idle',
  ),
  suzuki(
    shortName: 'Suzuki',
    fullName: 'Suzuki (Ertiga / Swift / Baleno)',
    subtitle: 'Siklus Kontak ON/OFF 10 Detik + Kalibrasi Idle',
  );

  const TbRelearnBrand({
    required this.shortName,
    required this.fullName,
    required this.subtitle,
  });

  final String shortName;
  final String fullName;
  final String subtitle;
}

/// Satu langkah panduan interaktif TB Relearn.
class TbRelearnStep {
  const TbRelearnStep({
    required this.stepNumber,
    required this.title,
    required this.instruction,
    this.timerSeconds,
    this.showLiveRpmMonitor = false,
    this.targetRpmMin = 650,
    this.targetRpmMax = 850,
    this.targetRpmLabel = 'Target Idle Stabil: 650–850 RPM',
    this.offerClearDtcAction = false,
  });

  final int stepNumber;
  final String title;
  final String instruction;
  final int? timerSeconds;
  final bool showLiveRpmMonitor;
  final double targetRpmMin;
  final double targetRpmMax;
  final String targetRpmLabel;
  final bool offerClearDtcAction;
}

/// Hasil evaluasi syarat awal TB Relearn berdasarkan data OBD-II live.
class TbPreCheckResult {
  const TbPreCheckResult({
    this.coolantTempC,
    this.batteryVoltage,
    this.throttlePercent,
    this.storedDtcCount = 0,
  });

  final int? coolantTempC;
  final double? batteryVoltage;
  final double? throttlePercent;
  final int storedDtcCount;

  bool get hasCoolantData => coolantTempC != null;
  bool get isCoolantReady =>
      coolantTempC != null &&
      coolantTempC! >= TbRelearnCatalog.minCoolantTempC;

  bool get hasBatteryData => batteryVoltage != null;
  bool get isBatteryReady =>
      batteryVoltage != null &&
      batteryVoltage! >= TbRelearnCatalog.minBatteryVoltage;

  bool get hasThrottleData => throttlePercent != null;
  bool get isThrottleIdle =>
      throttlePercent != null &&
      throttlePercent! <= TbRelearnCatalog.maxIdleThrottlePercent;

  bool get hasStoredDtcs => storedDtcCount > 0;

  bool get allObdChecksPassed =>
      isCoolantReady && isBatteryReady && isThrottleIdle && !hasStoredDtcs;
}

/// Katalog prosedur TB Relearn per merek dan helper evaluasi syarat/RPM stabil.
abstract final class TbRelearnCatalog {
  static const int minCoolantTempC = 70;
  static const double minBatteryVoltage = 12.2;
  static const double maxIdleThrottlePercent = 20.0;

  static bool isRpmInTargetRange(
    double? rpm, {
    double minRpm = 650,
    double maxRpm = 850,
  }) {
    if (rpm == null) return false;
    return rpm >= minRpm && rpm <= maxRpm;
  }

  static List<TbRelearnStep> stepsFor(TbRelearnBrand brand) {
    return switch (brand) {
      TbRelearnBrand.nissan => const [
          TbRelearnStep(
            stepNumber: 1,
            title: 'Kunci Kontak ON (3 Detik)',
            instruction:
                'Pastikan pedal gas tidak diinjak, AC/lampu/audio mati. Putar kunci kontak ke ON (mesin mati) lalu tekan Mulai timer 3 detik.',
            timerSeconds: 3,
          ),
          TbRelearnStep(
            stepNumber: 2,
            title: 'Injak & Lepas Gas Penuh 5x (5 Detik)',
            instruction:
                'Dalam waktu 5 detik, injak pedal gas sampai mentok lalu lepas penuh sebanyak 5 kali berturut-turut, akhiri dalam posisi pedal dilepas.',
            timerSeconds: 5,
          ),
          TbRelearnStep(
            stepNumber: 3,
            title: 'Tunggu 7 Detik',
            instruction:
                'Biarkan pedal gas terlepas penuh dan tunggu tepat 7 detik sebelum menginjak gas kembali.',
            timerSeconds: 7,
          ),
          TbRelearnStep(
            stepNumber: 4,
            title: 'Tahan Gas Penuh (10–20 Detik)',
            instruction:
                'Injak & tahan pedal gas penuh sampai lampu Check Engine (MIL) berkedip cepat lalu menyala diam (±10–20 detik).',
            timerSeconds: 20,
          ),
          TbRelearnStep(
            stepNumber: 5,
            title: 'Lepas Gas Dalam 3 Detik',
            instruction:
                'Segera setelah lampu Check Engine menyala diam, lepas pedal gas sepenuhnya dalam waktu maksimal 3 detik.',
            timerSeconds: 3,
          ),
          TbRelearnStep(
            stepNumber: 6,
            title: 'Nyalakan Mesin & Pantau Idle (20 Detik)',
            instruction:
                'Starter mesin tanpa menginjak gas dan biarkan idle selama minimal 20 detik. Pantau RPM stabil di kisaran 650–850 RPM.',
            timerSeconds: 20,
            showLiveRpmMonitor: true,
          ),
        ],
      TbRelearnBrand.toyotaDaihatsu => const [
          TbRelearnStep(
            stepNumber: 1,
            title: 'Reset Memori ECU (Sekring EFI / Aki)',
            instruction:
                'Putar kunci kontak OFF. Lepas sekring EFI atau kabel negatif aki selama ±1–2 menit untuk menghapus memori adaptasi lama, lalu pasang kembali.',
          ),
          TbRelearnStep(
            stepNumber: 2,
            title: 'Kontak ON Tanpa Starter (10 Detik)',
            instruction:
                'Putar kunci kontak ke posisi ON tanpa menyalakan mesin agar motor Throttle Body melakukan kalibrasi posisi nol, tunggu 10 detik.',
            timerSeconds: 10,
          ),
          TbRelearnStep(
            stepNumber: 3,
            title: 'Nyalakan Mesin & Idle 10 Menit',
            instruction:
                'Pastikan AC, lampu, dan audio MATI total. Nyalakan mesin dan biarkan idle selama 10 menit hingga RPM turun stabil di 650–850 RPM.',
            timerSeconds: 600,
            showLiveRpmMonitor: true,
          ),
        ],
      TbRelearnBrand.honda => const [
          TbRelearnStep(
            stepNumber: 1,
            title: 'Hapus Kode Error (Mode 04)',
            instruction:
                'Pastikan kunci kontak ON (mesin mati), lalu hapus kode error ECU terlebih dahulu untuk mereset nilai adaptasi idle.',
            offerClearDtcAction: true,
          ),
          TbRelearnStep(
            stepNumber: 2,
            title: 'Tahan 3.000 RPM Hingga Kipas Menyala',
            instruction:
                'Nyalakan mesin tanpa beban listrik (AC/lampu mati). Tahan pedal gas di sekitar 3.000 RPM hingga kipas radiator menyala otomatis (coolant >= 90°C).',
            showLiveRpmMonitor: true,
            targetRpmMin: 2800,
            targetRpmMax: 3200,
            targetRpmLabel: 'Target Pemanasan: 2.800–3.200 RPM',
          ),
          TbRelearnStep(
            stepNumber: 3,
            title: 'Lepas Gas & Idle 5 Menit',
            instruction:
                'Lepas pedal gas sepenuhnya. Biarkan mesin idle selama 5 menit (tidak termasuk waktu nyala kipas radiator) hingga RPM stabil di 650–850 RPM.',
            timerSeconds: 300,
            showLiveRpmMonitor: true,
          ),
        ],
      TbRelearnBrand.suzuki => const [
          TbRelearnStep(
            stepNumber: 1,
            title: 'Kontak ON (Mesin Mati) 10 Detik',
            instruction:
                'Pastikan AC, lampu, dan audio mati. Putar kunci kontak ke ON (mesin tidak distarter) selama 10 detik untuk inisialisasi katup TB.',
            timerSeconds: 10,
          ),
          TbRelearnStep(
            stepNumber: 2,
            title: 'Kontak OFF 10 Detik',
            instruction:
                'Putar kunci kontak ke OFF dan tunggu minimal 10 detik agar ECU menyimpan posisi dasar throttle.',
            timerSeconds: 10,
          ),
          TbRelearnStep(
            stepNumber: 3,
            title: 'Nyalakan Mesin & Idle 5–10 Menit',
            instruction:
                'Nyalakan mesin tanpa beban listrik (AC/lampu mati). Biarkan idle 5–10 menit hingga suhu kerja tercapai dan RPM stabil di 650–850 RPM.',
            timerSeconds: 300,
            showLiveRpmMonitor: true,
          ),
        ],
    };
  }
}
