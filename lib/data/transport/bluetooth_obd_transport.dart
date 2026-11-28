import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_bluetooth_serial_plus/flutter_bluetooth_serial_plus.dart';

import '../../core/errors/obd_exception.dart';
import '../../core/permissions/bluetooth_permission_service.dart';
import '../../domain/models/obd_connection_config.dart';
import '../../domain/models/obd_connection_state.dart';
import '../../domain/models/obd_device.dart';
import 'obd_transport_base.dart';

/// Implementasi [ObdTransport] menggunakan Bluetooth Classic (SPP/RFCOMM)
/// via `flutter_bluetooth_serial_plus`.
class BluetoothObdTransport extends BaseObdTransport {
  BluetoothObdTransport({
    FlutterBluetoothSerial? bluetooth,
    BluetoothPermissionService? permissionService,
  })  : _bluetooth = bluetooth ?? FlutterBluetoothSerial.instance,
        _permissionService =
            permissionService ?? const BluetoothPermissionService();

  final FlutterBluetoothSerial _bluetooth;
  final BluetoothPermissionService _permissionService;

  BluetoothConnection? _connection;
  StreamSubscription<Uint8List>? _inputSub;
  bool _manualDisconnect = false;

  @override
  bool get isConnected =>
      (_connection?.isConnected ?? false) && currentState.isActiveConnection;

  /// Memastikan izin Bluetooth tersedia dan adapter Bluetooth perangkat aktif.
  Future<bool> ensureReady() async {
    await _permissionService.ensureBluetoothPermissions();
    final enabled = await _bluetooth.isEnabled ?? false;
    if (!enabled) {
      final requested = await _bluetooth.requestEnable() ?? false;
      return requested;
    }
    return true;
  }

  /// Mengambil daftar perangkat Bluetooth yang sudah di-pair (bonded) di Android.
  Future<List<ObdDevice>> getBondedDevices() async {
    final ready = await ensureReady();
    if (!ready) {
      throw const ObdConnectionException('Bluetooth pada perangkat belum aktif.');
    }

    final bonded = await _bluetooth.getBondedDevices();
    final devices = bonded
        .map(
          (d) => ObdDevice(
            address: d.address,
            name: d.name ?? 'Perangkat Tanpa Nama',
            isBonded: true,
          ),
        )
        .toList();

    // Prioritaskan perangkat OBD/ELM di urutan atas.
    devices.sort((a, b) {
      if (a.looksLikeObdAdapter == b.looksLikeObdAdapter) {
        return a.name.compareTo(b.name);
      }
      return a.looksLikeObdAdapter ? -1 : 1;
    });

    return devices;
  }

  /// Memulai discovery perangkat Bluetooth Classic di sekitar.
  Stream<ObdDevice> startDiscovery() async* {
    final ready = await ensureReady();
    if (!ready) {
      throw const ObdConnectionException('Bluetooth pada perangkat belum aktif.');
    }

    yield* _bluetooth.startDiscovery().map(
          (result) => ObdDevice(
            address: result.device.address,
            name: result.device.name ?? 'Perangkat Tanpa Nama',
            isBonded: result.device.isBonded,
          ),
        );
  }

  Future<void> cancelDiscovery() => _bluetooth.cancelDiscovery();

  @override
  Future<void> connect(ObdConnectionConfig config) async {
    if (isDisposed) {
      throw const ObdConnectionException(
        'BluetoothObdTransport sudah di-dispose.',
      );
    }
    if (config is! BluetoothConnectionConfig) {
      throw ArgumentError(
        'BluetoothObdTransport memerlukan BluetoothConnectionConfig.',
      );
    }

    await disconnect();
    _manualDisconnect = false;
    updateState(ObdConnectionState.connecting);

    try {
      final ready = await ensureReady();
      if (!ready) {
        updateState(ObdConnectionState.error);
        throw const ObdConnectionException(
          'Bluetooth harus diaktifkan untuk terhubung ke adaptor OBD-II.',
        );
      }

      // Pastikan tidak ada discovery aktif karena memperlambat handshake RFCOMM.
      await _bluetooth.cancelDiscovery();

      final connection = await BluetoothConnection.toAddress(config.address)
          .timeout(config.timeout);

      final input = connection.input;
      if (input == null) {
        await connection.close();
        updateState(ObdConnectionState.error);
        throw const ObdConnectionException(
          'Stream input SPP tidak tersedia pada perangkat Bluetooth ini.',
        );
      }

      _connection = connection;
      _inputSub = input.listen(
        (Uint8List bytes) {
          final decoded = ascii.decode(bytes, allowInvalid: true);
          emitData(decoded);
        },
        onError: (Object error, StackTrace stackTrace) {
          emitDataError(
            ObdConnectionException('Error stream Bluetooth SPP', error),
            stackTrace,
          );
          _cleanupConnection(
            nextState: _manualDisconnect
                ? ObdConnectionState.disconnected
                : ObdConnectionState.error,
          );
        },
        onDone: () {
          _cleanupConnection(nextState: ObdConnectionState.disconnected);
        },
        cancelOnError: true,
      );

      updateState(ObdConnectionState.connected);
    } on ObdException {
      updateState(ObdConnectionState.error);
      rethrow;
    } on TimeoutException catch (e) {
      updateState(ObdConnectionState.error);
      throw ObdConnectionException(
        'Koneksi Bluetooth ke ${config.displayLabel} timeout setelah ${config.timeout.inSeconds} detik.',
        e,
      );
    } catch (e) {
      updateState(ObdConnectionState.error);
      throw ObdConnectionException(
        'Gagal membuka socket RFCOMM ke ${config.displayLabel}. Pastikan adaptor menyala dan berada dalam jangkauan.',
        e,
      );
    }
  }

  @override
  Future<void> send(String command) async {
    final connection = _connection;
    if (connection == null || !isConnected) {
      throw const ObdNotConnectedException(
        'Bluetooth SPP belum terhubung ke adaptor ELM327.',
      );
    }

    try {
      final formatted = normalizeOutgoingCommand(command);
      connection.output.add(Uint8List.fromList(ascii.encode(formatted)));
      await connection.output.allSent;
    } catch (e) {
      updateState(ObdConnectionState.error);
      throw ObdConnectionException(
        'Gagal mengirim perintah "$command" melalui Bluetooth.',
        e,
      );
    }
  }

  @override
  Future<void> disconnect() async {
    _manualDisconnect = true;
    await _cleanupConnection(nextState: ObdConnectionState.disconnected);
  }

  Future<void> _cleanupConnection({
    required ObdConnectionState nextState,
  }) async {
    final sub = _inputSub;
    _inputSub = null;
    await sub?.cancel();

    final connection = _connection;
    _connection = null;
    if (connection != null) {
      try {
        await connection.close();
      } catch (_) {
        connection.dispose();
      }
    }

    updateState(nextState);
  }
}
