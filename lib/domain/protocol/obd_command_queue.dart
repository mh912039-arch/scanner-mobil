import 'dart:async';
import 'dart:collection';

import '../../core/constants/obd_constants.dart';
import '../../core/errors/obd_exception.dart';
import '../models/obd_connection_state.dart';
import '../transport/obd_transport.dart';

/// Jenis event mentah yang dipancarkan [ObdCommandQueue] untuk kebutuhan logging/observasi.
enum ObdQueueLogType {
  tx,
  rx,
  warning,
}

class ObdQueueLogEvent {
  const ObdQueueLogEvent({
    required this.type,
    required this.payload,
  });

  final ObdQueueLogType type;
  final String payload;
}

/// Hasil per langkah pada proses inisialisasi adaptor ELM327 (`ATZ`–`ATSP0`).
class ObdInitStepResult {
  const ObdInitStepResult({
    required this.command,
    required this.rawResponse,
    required this.hasAdapterWarning,
  });

  final String command;
  final String rawResponse;
  final bool hasAdapterWarning;
}

class _QueuedCommand {
  _QueuedCommand({
    required this.command,
    required this.timeout,
    required this.completer,
  });

  final String command;
  final Duration timeout;
  final Completer<String> completer;
}

/// Mengantrekan perintah AT dan PID secara sekuensial (*request-response lock*)
/// agar tidak terjadi tabrakan buffer di adaptor ELM327.
class ObdCommandQueue {
  ObdCommandQueue(
    this._transport, {
    Duration defaultTimeout = ObdConstants.defaultCommandTimeout,
  }) : _defaultTimeout = defaultTimeout {
    _dataSub = _transport.onData.listen(
      _handleIncomingChunk,
      onError: _handleTransportStreamError,
    );
    _stateSub = _transport.connectionStateStream.listen(_handleConnectionState);
  }

  final ObdTransport _transport;
  final Duration _defaultTimeout;

  final Queue<_QueuedCommand> _pendingQueue = Queue<_QueuedCommand>();
  final StringBuffer _rxBuffer = StringBuffer();
  final StreamController<ObdQueueLogEvent> _logController =
      StreamController<ObdQueueLogEvent>.broadcast();

  StreamSubscription<String>? _dataSub;
  StreamSubscription<ObdConnectionState>? _stateSub;

  _QueuedCommand? _activeCommand;
  Timer? _activeTimer;
  bool _isDisposed = false;

  /// Stream event TX/RX/Warning secara real-time untuk Debug Terminal.
  Stream<ObdQueueLogEvent> get logEvents => _logController.stream;

  /// Jumlah perintah yang sedang menunggu atau berjalan.
  int get pendingCount =>
      _pendingQueue.length + (_activeCommand != null ? 1 : 0);

  /// Mengirim satu perintah ke antrean dan menunggu respons lengkap hingga delimiter `>`.
  Future<String> enqueue(
    String rawCommand, {
    Duration? timeout,
  }) {
    if (_isDisposed) {
      return Future.error(
        const ObdNotConnectedException('ObdCommandQueue sudah di-dispose.'),
      );
    }

    final command = rawCommand.trim().toUpperCase();
    if (command.isEmpty) {
      return Future.error(
        ArgumentError.value(rawCommand, 'rawCommand', 'Perintah tidak boleh kosong.'),
      );
    }

    if (!_transport.isConnected) {
      return Future.error(const ObdNotConnectedException());
    }

    final completer = Completer<String>();
    final entry = _QueuedCommand(
      command: command,
      timeout: timeout ??
          (command == 'ATZ'
              ? ObdConstants.resetCommandTimeout
              : _defaultTimeout),
      completer: completer,
    );

    _pendingQueue.addLast(entry);
    _pumpNext();

    return completer.future;
  }

  /// Menjalankan urutan inisialisasi wajib ELM327:
  /// `ATZ` -> `ATE0` -> `ATL0` -> `ATS0` -> `ATH0` -> `ATSP0`.
  Future<List<ObdInitStepResult>> initializeAdapter({
    void Function(ObdInitStepResult step)? onStepCompleted,
  }) async {
    if (!_transport.isConnected) {
      throw const ObdNotConnectedException(
        'Transport belum terhubung sebelum memulai inisialisasi ECU.',
      );
    }

    // Bersihkan sisa byte sampah sebelum memulai handshake ATZ.
    _rxBuffer.clear();

    final results = <ObdInitStepResult>[];

    for (final cmd in ObdConstants.initCommandSequence) {
      final timeout = cmd == 'ATZ'
          ? ObdConstants.resetCommandTimeout
          : _defaultTimeout;

      try {
        final response = await enqueue(cmd, timeout: timeout);
        final upperResp = response.toUpperCase();
        final hasWarning = upperResp.contains('?') || upperResp.contains('ERROR');

        if (hasWarning) {
          _emitLog(
            ObdQueueLogType.warning,
            'Perintah "$cmd" mengembalikan peringatan adaptor: "$response"',
          );
        }

        final step = ObdInitStepResult(
          command: cmd,
          rawResponse: response,
          hasAdapterWarning: hasWarning,
        );
        results.add(step);
        onStepCompleted?.call(step);
      } on ObdException catch (e) {
        if (cmd == 'ATZ') {
          throw ObdInitializationException(
            'Gagal mereset adaptor ELM327 pada langkah ATZ: ${e.message}',
            e,
          );
        }
        rethrow;
      }
    }

    return results;
  }

  /// Membatalkan seluruh perintah yang aktif maupun mengantre dan mengosongkan buffer RX.
  void clearQueue({String reason = 'Antrean dibersihkan.'}) {
    _activeTimer?.cancel();
    _activeTimer = null;

    final active = _activeCommand;
    _activeCommand = null;
    if (active != null && !active.completer.isCompleted) {
      active.completer.completeError(
        ObdCommandCancelledException(active.command),
      );
    }

    while (_pendingQueue.isNotEmpty) {
      final pending = _pendingQueue.removeFirst();
      if (!pending.completer.isCompleted) {
        pending.completer.completeError(
          ObdCommandCancelledException(pending.command),
        );
      }
    }

    _rxBuffer.clear();
  }

  Future<void> _pumpNext() async {
    if (_isDisposed || _activeCommand != null || _pendingQueue.isEmpty) {
      return;
    }

    if (!_transport.isConnected) {
      clearQueue(reason: 'Transport terputus.');
      return;
    }

    final next = _pendingQueue.removeFirst();
    _activeCommand = next;
    _rxBuffer.clear();

    _activeTimer = Timer(next.timeout, () {
      if (_activeCommand == next && !next.completer.isCompleted) {
        _activeCommand = null;
        _rxBuffer.clear();
        next.completer.completeError(
          ObdCommandTimeoutException(next.command, next.timeout),
        );
        _pumpNext();
      }
    });

    try {
      _emitLog(ObdQueueLogType.tx, next.command);
      await _transport.send(next.command);
    } catch (error, stackTrace) {
      _activeTimer?.cancel();
      _activeTimer = null;
      if (_activeCommand == next) {
        _activeCommand = null;
      }
      if (!next.completer.isCompleted) {
        next.completer.completeError(error, stackTrace);
      }
      _pumpNext();
    }
  }

  void _handleIncomingChunk(String chunk) {
    if (_isDisposed || chunk.isEmpty) return;

    _rxBuffer.write(chunk);
    final accumulated = _rxBuffer.toString();

    final promptIndex = accumulated.indexOf(ObdConstants.promptDelimiter);
    if (promptIndex == -1) {
      // Belum menerima prompt '>'; tunggu potongan data berikutnya.
      return;
    }

    final rawBeforePrompt = accumulated.substring(0, promptIndex);
    final remaining = accumulated.substring(promptIndex + 1);

    _rxBuffer
      ..clear()
      ..write(remaining);

    final cleaned = _normalizeResponse(rawBeforePrompt);
    _emitLog(
      ObdQueueLogType.rx,
      cleaned.isEmpty ? '>' : '$cleaned >',
    );

    final active = _activeCommand;
    if (active != null) {
      _activeTimer?.cancel();
      _activeTimer = null;
      _activeCommand = null;

      if (!active.completer.isCompleted) {
        active.completer.complete(cleaned);
      }
      _pumpNext();
    }
  }

  void _handleTransportStreamError(Object error) {
    _emitLog(ObdQueueLogType.warning, 'Stream transport error: $error');
    clearQueue(reason: 'Stream error.');
  }

  void _handleConnectionState(ObdConnectionState state) {
    if (state == ObdConnectionState.disconnected ||
        state == ObdConnectionState.error) {
      clearQueue(reason: 'Transport dalam status ${state.name}.');
    }
  }

  String _normalizeResponse(String raw) {
    return raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .join('\n');
  }

  void _emitLog(ObdQueueLogType type, String payload) {
    if (!_logController.isClosed) {
      _logController.add(ObdQueueLogEvent(type: type, payload: payload));
    }
  }

  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    clearQueue(reason: 'Queue disposed.');
    await _dataSub?.cancel();
    await _stateSub?.cancel();
    await _logController.close();
  }
}
