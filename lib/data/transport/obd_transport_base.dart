import 'dart:async';

import '../../core/constants/obd_constants.dart';
import '../../domain/models/obd_connection_state.dart';
import '../../domain/transport/obd_transport.dart';

/// Base class bersama untuk implementasi [ObdTransport] agar manajemen stream
/// dan normalisasi terminator perintah `\r` tidak terduplikasi.
abstract class BaseObdTransport implements ObdTransport {
  final StreamController<String> _dataController =
      StreamController<String>.broadcast();
  final StreamController<ObdConnectionState> _stateController =
      StreamController<ObdConnectionState>.broadcast();

  ObdConnectionState _currentState = ObdConnectionState.disconnected;
  bool _isDisposed = false;

  @override
  Stream<String> get onData => _dataController.stream;

  @override
  Stream<ObdConnectionState> get connectionStateStream =>
      _stateController.stream;

  @override
  ObdConnectionState get currentState => _currentState;

  bool get isDisposed => _isDisposed;

  void updateState(ObdConnectionState newState) {
    if (_isDisposed || _currentState == newState) return;
    _currentState = newState;
    if (!_stateController.isClosed) {
      _stateController.add(newState);
    }
  }

  void emitData(String chunk) {
    if (_isDisposed || chunk.isEmpty || _dataController.isClosed) return;
    _dataController.add(chunk);
  }

  void emitDataError(Object error, [StackTrace? stackTrace]) {
    if (_isDisposed || _dataController.isClosed) return;
    _dataController.addError(error, stackTrace);
  }

  /// Memastikan setiap perintah ELM327 diakhiri dengan `\r` tunggal.
  String normalizeOutgoingCommand(String command) {
    final trimmed = command.replaceAll(RegExp(r'[\r\n]+$'), '').trim();
    return '$trimmed${ObdConstants.commandTerminator}';
  }

  @override
  Future<void> dispose() async {
    if (_isDisposed) return;
    await disconnect();
    _isDisposed = true;
    await _dataController.close();
    await _stateController.close();
  }
}
