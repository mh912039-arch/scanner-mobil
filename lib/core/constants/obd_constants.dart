/// Konstanta protokol OBD-II dan konfigurasi default adaptor ELM327.
abstract final class ObdConstants {
  /// Host IP default adaptor ELM327 Wi-Fi.
  static const String defaultWifiHost = '192.168.0.10';

  /// Port TCP default adaptor ELM327 Wi-Fi.
  static const int defaultWifiPort = 35000;

  /// Batas waktu koneksi transport maksimal sesuai PRD (5 detik).
  static const Duration defaultConnectionTimeout = Duration(seconds: 5);

  /// Batas waktu tunggu respons per perintah AT/PID normal.
  static const Duration defaultCommandTimeout = Duration(seconds: 3);

  /// Batas waktu tunggu khusus perintah reset adaptor (ATZ).
  static const Duration resetCommandTimeout = Duration(seconds: 4);

  /// Batas waktu tunggu pembacaan DTC / VIN multi-frame.
  static const Duration dtcCommandTimeout = Duration(seconds: 5);

  /// Delimiter akhir respons dari ELM327.
  static const String promptDelimiter = '>';

  /// Akhiran baris perintah standar ELM327 (Carriage Return).
  static const String commandTerminator = '\r';

  /// Urutan wajib inisialisasi adaptor ELM327 sesuai FR-1 PRD:
  /// 1. ATZ  - Reset adaptor
  /// 2. ATE0 - Matikan echo
  /// 3. ATL0 - Matikan linefeeds
  /// 4. ATS0 - Hapus spasi pada respons hex
  /// 5. ATH0 - Sembunyikan header CAN
  /// 6. ATSP0 - Deteksi protokol ECU otomatis
  static const List<String> initCommandSequence = [
    'ATZ',
    'ATE0',
    'ATL0',
    'ATS0',
    'ATH0',
    'ATSP0',
  ];

  // --- Mode 01 PIDs & AT Commands ---
  static const String pidImReadiness = '0101';
  static const String pidEngineLoad = '0104';
  static const String pidCoolantTemp = '0105';
  static const String pidStftBank1 = '0106';
  static const String pidLtftBank1 = '0107';
  static const String pidMapKpa = '010B';
  static const String pidEngineRpm = '010C';
  static const String pidVehicleSpeed = '010D';
  static const String pidTimingAdvance = '010E';
  static const String pidIntakeAirTemp = '010F';
  static const String pidMafRate = '0110';
  static const String pidThrottlePos = '0111';
  static const String pidO2VoltageB1S1 = '0114';

  static const String cmdBatteryVoltage = 'ATRV';
  static const String cmdAdapterVersion = 'ATI';
  static const String cmdDescribeProtocol = 'ATDP';

  // --- Mode 02 Freeze Frame ---
  static const String cmdFreezeFrameDtc = '020200';
  static const String cmdFreezeFrameLoad = '020400';
  static const String cmdFreezeFrameCoolant = '020500';
  static const String cmdFreezeFrameRpm = '020C00';
  static const String cmdFreezeFrameSpeed = '020D00';

  // --- Mode 03, 04, 07, 0A, 09 ---
  static const String cmdReadStoredDtc = '03';
  static const String cmdReadDtc = cmdReadStoredDtc;
  static const String cmdClearDtc = '04';
  static const String cmdReadPendingDtc = '07';
  static const String cmdReadPermanentDtc = '0A';
  static const String cmdReadVin = '0902';

  /// Daftar PID dasar yang dipolling pada Dashboard.
  static const List<String> coreDashboardPids = [
    pidEngineRpm,
    pidVehicleSpeed,
    pidCoolantTemp,
    pidEngineLoad,
    pidThrottlePos,
  ];

  /// Daftar PID mekanik tambahan untuk Mode Bengkel Pro.
  static const List<String> mechanicDashboardPids = [
    pidStftBank1,
    pidLtftBank1,
    pidMapKpa,
    pidTimingAdvance,
    pidIntakeAirTemp,
    pidMafRate,
    pidO2VoltageB1S1,
  ];

  /// Pilihan preset protokol ELM327 termasuk dukungan mobil Jepang keluaran lama.
  static const List<ObdProtocolOption> supportedProtocols = [
    ObdProtocolOption(
      code: '0',
      shortLabel: 'Auto (ATSP0)',
      label: 'Auto Detect (ATSP0 - Rekomendasi)',
    ),
    ObdProtocolOption(
      code: '6',
      shortLabel: 'CAN 500k (ATSP6)',
      label: 'ISO 15765-4 CAN 11-bit 500kbps (ATSP6 - Mobil >= 2008)',
    ),
    ObdProtocolOption(
      code: '5',
      shortLabel: 'KWP Fast (ATSP5)',
      label: 'ISO 14230-4 KWP Fast (ATSP5 - Mobil Jepang Lama)',
    ),
    ObdProtocolOption(
      code: '3',
      shortLabel: 'ISO 9141 (ATSP3)',
      label: 'ISO 9141-2 (ATSP3 - Mobil Jepang < 2008)',
    ),
  ];

  /// Daftar perintah cepat untuk Debug Terminal.
  static const List<QuickObdCommand> quickDebugCommands = [
    QuickObdCommand(command: 'ATZ', label: 'Reset Adaptor'),
    QuickObdCommand(command: 'ATI', label: 'Versi Firmware'),
    QuickObdCommand(command: 'ATRV', label: 'Voltase Aki'),
    QuickObdCommand(command: 'ATDP', label: 'Protokol Aktif'),
    QuickObdCommand(command: '0101', label: 'I/M Readiness'),
    QuickObdCommand(command: '0902', label: 'Baca VIN'),
    QuickObdCommand(command: '010C', label: 'Engine RPM'),
    QuickObdCommand(command: '0106', label: 'STFT'),
    QuickObdCommand(command: '0110', label: 'MAF'),
    QuickObdCommand(command: '03', label: 'Stored DTC'),
    QuickObdCommand(command: '07', label: 'Pending DTC'),
    QuickObdCommand(command: '0A', label: 'Permanent DTC'),
  ];
}

class QuickObdCommand {
  const QuickObdCommand({
    required this.command,
    required this.label,
  });

  final String command;
  final String label;
}

class ObdProtocolOption {
  const ObdProtocolOption({
    required this.code,
    required this.shortLabel,
    required this.label,
  });

  final String code;
  final String shortLabel;
  final String label;
}
