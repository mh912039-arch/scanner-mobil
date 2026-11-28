/// Status siklus hidup koneksi antara aplikasi dan adaptor ELM327 / ECU.
enum ObdConnectionState {
  disconnected,
  connecting,
  connected,
  initializing,
  initialized,
  error,
}

extension ObdConnectionStateX on ObdConnectionState {
  bool get isActiveConnection =>
      this == ObdConnectionState.connected ||
      this == ObdConnectionState.initializing ||
      this == ObdConnectionState.initialized;

  String get labelId {
    switch (this) {
      case ObdConnectionState.disconnected:
        return 'Terputus';
      case ObdConnectionState.connecting:
        return 'Menghubungkan...';
      case ObdConnectionState.connected:
        return 'Socket Terhubung';
      case ObdConnectionState.initializing:
        return 'Inisialisasi ECU (ATZ–ATSP0)...';
      case ObdConnectionState.initialized:
        return 'Terhubung & Siap';
      case ObdConnectionState.error:
        return 'Koneksi Bermasalah';
    }
  }
}
