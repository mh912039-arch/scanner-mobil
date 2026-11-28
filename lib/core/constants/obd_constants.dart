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

  /// Batas waktu tunggu pembacaan DTC (Mode 03) karena bisa multi-frame.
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

  // --- Mode 01 PIDs & AT Commands (FR-2) ---
  static const String pidEngineRpm = '010C';
  static const String pidVehicleSpeed = '010D';
  static const String pidCoolantTemp = '0105';
  static const String pidEngineLoad = '0104';
  static const String pidThrottlePos = '0111';
  static const String cmdBatteryVoltage = 'ATRV';
  static const String cmdAdapterVersion = 'ATI';
  static const String cmdDescribeProtocol = 'ATDP';

  // --- Mode 03 & Mode 04 DTC (FR-3) ---
  static const String cmdReadDtc = '03';
  static const String cmdClearDtc = '04';

  /// Daftar PID yang dipolling secara berkala pada Live Dashboard.
  static const List<String> dashboardPollingSequence = [
    pidEngineRpm,
    pidVehicleSpeed,
    pidCoolantTemp,
    pidEngineLoad,
    pidThrottlePos,
    cmdBatteryVoltage,
  ];

  /// Pilihan protokol ELM327 untuk mobil tua / non-CAN (Section 7 PRD).
  static const List<ObdProtocolOption> supportedProtocols = [
    ObdProtocolOption(code: '0', label: 'Auto Detect (ATSP0 - Rekomendasi)'),
    ObdProtocolOption(code: '3', label: 'ISO 9141-2 (Mobil Tua < 2008)'),
    ObdProtocolOption(code: '4', label: 'ISO 14230-4 KWP (5 baud init)'),
    ObdProtocolOption(code: '5', label: 'ISO 14230-4 KWP (fast init)'),
    ObdProtocolOption(code: '6', label: 'ISO 15765-4 CAN (11-bit, 500 kbps)'),
    ObdProtocolOption(code: '7', label: 'ISO 15765-4 CAN (29-bit, 500 kbps)'),
    ObdProtocolOption(code: '8', label: 'ISO 15765-4 CAN (11-bit, 250 kbps)'),
  ];

  /// Daftar perintah cepat untuk kebutuhan Debug Terminal.
  static const List<QuickObdCommand> quickDebugCommands = [
    QuickObdCommand(command: 'ATZ', label: 'Reset Adaptor'),
    QuickObdCommand(command: 'ATI', label: 'Versi Firmware'),
    QuickObdCommand(command: 'ATRV', label: 'Voltase Aki'),
    QuickObdCommand(command: 'ATSP0', label: 'Auto Protokol'),
    QuickObdCommand(command: 'ATDP', label: 'Cek Protokol Aktif'),
    QuickObdCommand(command: '0100', label: 'PID Didukung'),
    QuickObdCommand(command: '010C', label: 'Engine RPM'),
    QuickObdCommand(command: '0105', label: 'Suhu Coolant'),
    QuickObdCommand(command: '03', label: 'Baca DTC'),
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
    required this.label,
  });

  final String code;
  final String label;
}
