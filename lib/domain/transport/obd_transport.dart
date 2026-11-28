import '../models/obd_connection_config.dart';
import '../models/obd_connection_state.dart';

/// Abstraksi jalur komunikasi serial menuju adaptor ELM327 (Bluetooth SPP atau Wi-Fi TCP).
abstract interface class ObdTransport {
  /// Stream potongan data mentah ASCII yang diterima dari adaptor ELM327.
  Stream<String> get onData;

  /// Stream perubahan status koneksi fisik transport.
  Stream<ObdConnectionState> get connectionStateStream;

  /// Status koneksi saat ini.
  ObdConnectionState get currentState;

  /// Bernilai `true` apabila jalur socket/RFCOMM aktif dan siap kirim/terima data.
  bool get isConnected;

  /// Membuka koneksi menggunakan [config] ([WifiConnectionConfig] atau [BluetoothConnectionConfig]).
  Future<void> connect(ObdConnectionConfig config);

  /// Mengirim perintah mentah ke adaptor (implementasi memastikan terminator `\r`).
  Future<void> send(String command);

  /// Menutup koneksi aktif dengan aman tanpa membuang objek transport.
  Future<void> disconnect();

  /// Membersihkan seluruh stream & resource internal transport.
  Future<void> dispose();
}
