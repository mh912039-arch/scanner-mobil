import '../../core/constants/obd_constants.dart';

/// Mode koneksi transport menuju adaptor ELM327.
enum ObdTransportMode {
  wifi,
  bluetooth,
  demo,
}

/// Konfigurasi abstrak untuk membuka koneksi [ObdTransport].
sealed class ObdConnectionConfig {
  const ObdConnectionConfig({
    this.timeout = ObdConstants.defaultConnectionTimeout,
  });

  final Duration timeout;
}

/// Konfigurasi koneksi Wi-Fi (TCP Socket) ke adaptor ELM327.
class WifiConnectionConfig extends ObdConnectionConfig {
  const WifiConnectionConfig({
    this.host = ObdConstants.defaultWifiHost,
    this.port = ObdConstants.defaultWifiPort,
    super.timeout,
  });

  final String host;
  final int port;

  String get endpointLabel => '$host:$port';
}

/// Konfigurasi koneksi Bluetooth Classic (SPP/RFCOMM) ke adaptor ELM327.
class BluetoothConnectionConfig extends ObdConnectionConfig {
  const BluetoothConnectionConfig({
    required this.address,
    this.deviceName,
    super.timeout,
  });

  final String address;
  final String? deviceName;

  String get displayLabel =>
      (deviceName != null && deviceName!.trim().isNotEmpty)
          ? '$deviceName ($address)'
          : address;
}

/// Konfigurasi koneksi Mode Simulasi / Demo bawaan tanpa hardware ELM327.
class DemoConnectionConfig extends ObdConnectionConfig {
  const DemoConnectionConfig({
    super.timeout,
  });
}
