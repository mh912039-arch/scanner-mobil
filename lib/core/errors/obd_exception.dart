/// Base exception untuk seluruh error komunikasi OBD-II & ELM327.
sealed class ObdException implements Exception {
  const ObdException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() =>
      cause == null ? message : '$message (detail: $cause)';
}

/// Terjadi ketika koneksi fisik (Bluetooth SPP atau TCP Socket) gagal dibuka atau terputus.
class ObdConnectionException extends ObdException {
  const ObdConnectionException(super.message, [super.cause]);
}

/// Terjadi ketika transport tidak sedang terhubung saat perintah hendak dikirim.
class ObdNotConnectedException extends ObdException {
  const ObdNotConnectedException([
    super.message = 'Adaptor ELM327 belum terhubung.',
  ]);
}

/// Terjadi ketika perintah AT/PID melewati batas waktu tunggu prompt '>'.
class ObdCommandTimeoutException extends ObdException {
  const ObdCommandTimeoutException(
    this.command,
    this.timeout,
  ) : super(
          'Perintah "$command" timeout setelah ${timeout.inMilliseconds} ms tanpa prompt ">".',
        );

  final String command;
  final Duration timeout;
}

/// Terjadi ketika perintah dalam antrean dibatalkan karena koneksi diputus.
class ObdCommandCancelledException extends ObdException {
  const ObdCommandCancelledException(this.command)
      : super('Perintah "$command" dibatalkan karena koneksi ditutup.');

  final String command;
}

/// Terjadi ketika urutan inisialisasi ATZ–ATSP0 gagal pada langkah krusial.
class ObdInitializationException extends ObdException {
  const ObdInitializationException(super.message, [super.cause]);
}

/// Terjadi ketika izin Bluetooth / Lokasi ditolak oleh pengguna.
class ObdPermissionException extends ObdException {
  const ObdPermissionException(
    super.message, {
    this.isPermanentlyDenied = false,
  });

  final bool isPermanentlyDenied;
}

/// Terjadi ketika respons ECU/ELM327 menyatakan kegagalan protokol (mis. UNABLE TO CONNECT).
class ObdProtocolException extends ObdException {
  const ObdProtocolException(super.message, [super.cause]);
}
