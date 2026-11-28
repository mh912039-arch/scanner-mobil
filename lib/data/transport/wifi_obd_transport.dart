import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../core/errors/obd_exception.dart';
import '../../domain/models/obd_connection_config.dart';
import '../../domain/models/obd_connection_state.dart';
import 'obd_transport_base.dart';

typedef TcpSocketConnector = Future<Socket> Function(
  String host,
  int port, {
  Duration? timeout,
});

/// Implementasi [ObdTransport] menggunakan TCP Socket (`dart:io`) untuk adaptor ELM327 Wi-Fi.
class WifiObdTransport extends BaseObdTransport {
  WifiObdTransport({TcpSocketConnector? socketConnector})
      : _socketConnector = socketConnector ?? _defaultConnector;

  final TcpSocketConnector _socketConnector;

  Socket? _socket;
  StreamSubscription<Uint8List>? _socketSub;
  bool _manualDisconnect = false;

  static Future<Socket> _defaultConnector(
    String host,
    int port, {
    Duration? timeout,
  }) {
    return Socket.connect(host, port, timeout: timeout);
  }

  @override
  bool get isConnected =>
      _socket != null && currentState.isActiveConnection;

  @override
  Future<void> connect(ObdConnectionConfig config) async {
    if (isDisposed) {
      throw const ObdConnectionException('WifiObdTransport sudah di-dispose.');
    }
    if (config is! WifiConnectionConfig) {
      throw ArgumentError(
        'WifiObdTransport memerlukan WifiConnectionConfig.',
      );
    }

    await disconnect();
    _manualDisconnect = false;
    updateState(ObdConnectionState.connecting);

    try {
      final socket = await _socketConnector(
        config.host,
        config.port,
        timeout: config.timeout,
      );

      // Nonaktifkan Nagle's algorithm agar roundtrip perintah AT/PID cepat.
      socket.setOption(SocketOption.tcpNoDelay, true);
      _socket = socket;

      _socketSub = socket.listen(
        (Uint8List bytes) {
          final decoded = ascii.decode(bytes, allowInvalid: true);
          emitData(decoded);
        },
        onError: (Object error, StackTrace stackTrace) {
          emitDataError(
            ObdConnectionException('Error stream TCP Socket', error),
            stackTrace,
          );
          _cleanupSocket(
            nextState: _manualDisconnect
                ? ObdConnectionState.disconnected
                : ObdConnectionState.error,
          );
        },
        onDone: () {
          _cleanupSocket(
            nextState: ObdConnectionState.disconnected,
          );
        },
        cancelOnError: true,
      );

      updateState(ObdConnectionState.connected);
    } on SocketException catch (e) {
      updateState(ObdConnectionState.error);
      throw ObdConnectionException(
        'Gagal terhubung ke Wi-Fi ELM327 (${config.endpointLabel}). Pastikan HP terhubung ke SSID adaptor.',
        e,
      );
    } on TimeoutException catch (e) {
      updateState(ObdConnectionState.error);
      throw ObdConnectionException(
        'Koneksi Wi-Fi ke ${config.endpointLabel} timeout setelah ${config.timeout.inSeconds} detik.',
        e,
      );
    } catch (e) {
      updateState(ObdConnectionState.error);
      throw ObdConnectionException(
        'Kesalahan tidak terduga saat menghubungkan Wi-Fi ELM327.',
        e,
      );
    }
  }

  @override
  Future<void> send(String command) async {
    final socket = _socket;
    if (socket == null || !isConnected) {
      throw const ObdNotConnectedException(
        'TCP Socket belum terhubung ke adaptor Wi-Fi.',
      );
    }

    try {
      final formatted = normalizeOutgoingCommand(command);
      socket.add(ascii.encode(formatted));
      await socket.flush();
    } catch (e) {
      updateState(ObdConnectionState.error);
      throw ObdConnectionException(
        'Gagal mengirim perintah "$command" melalui Wi-Fi.',
        e,
      );
    }
  }

  @override
  Future<void> disconnect() async {
    _manualDisconnect = true;
    await _cleanupSocket(nextState: ObdConnectionState.disconnected);
  }

  Future<void> _cleanupSocket({
    required ObdConnectionState nextState,
  }) async {
    final sub = _socketSub;
    _socketSub = null;
    await sub?.cancel();

    final socket = _socket;
    _socket = null;
    if (socket != null) {
      try {
        await socket.close();
      } catch (_) {
        socket.destroy();
      }
    }

    updateState(nextState);
  }
}
