import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:scanner_mobil/core/errors/obd_exception.dart';
import 'package:scanner_mobil/domain/models/obd_connection_config.dart';
import 'package:scanner_mobil/domain/models/obd_connection_state.dart';
import 'package:scanner_mobil/domain/protocol/obd_command_queue.dart';
import 'package:scanner_mobil/domain/transport/obd_transport.dart';

class FakeObdTransport implements ObdTransport {
  final StreamController<String> _dataController =
      StreamController<String>.broadcast();
  final StreamController<ObdConnectionState> _stateController =
      StreamController<ObdConnectionState>.broadcast();

  ObdConnectionState _state = ObdConnectionState.disconnected;
  final List<String> sentCommands = [];
  void Function(String command, FakeObdTransport transport)? onSend;

  @override
  Stream<String> get onData => _dataController.stream;

  @override
  Stream<ObdConnectionState> get connectionStateStream =>
      _stateController.stream;

  @override
  ObdConnectionState get currentState => _state;

  @override
  bool get isConnected => _state.isActiveConnection;

  void setConnectedForTest() {
    _state = ObdConnectionState.connected;
    _stateController.add(_state);
  }

  void pushChunk(String chunk) {
    _dataController.add(chunk);
  }

  @override
  Future<void> connect(ObdConnectionConfig config) async {
    setConnectedForTest();
  }

  @override
  Future<void> send(String command) async {
    if (!isConnected) {
      throw const ObdNotConnectedException();
    }
    sentCommands.add(command);
    onSend?.call(command, this);
  }

  @override
  Future<void> disconnect() async {
    _state = ObdConnectionState.disconnected;
    _stateController.add(_state);
  }

  @override
  Future<void> dispose() async {
    await disconnect();
    await _dataController.close();
    await _stateController.close();
  }
}

void main() {
  late FakeObdTransport transport;
  late ObdCommandQueue queue;

  setUp(() {
    transport = FakeObdTransport();
    queue = ObdCommandQueue(
      transport,
      defaultTimeout: const Duration(milliseconds: 150),
    );
  });

  tearDown(() async {
    await queue.dispose();
    await transport.dispose();
  });

  test('mengantrekan perintah secara sekuensial tanpa tabrakan buffer',
      () async {
    transport.setConnectedForTest();
    final activeInFlight = <String>[];

    transport.onSend = (cmd, t) async {
      activeInFlight.add(cmd);
      // Pastikan tidak pernah ada >1 perintah berjalan bersamaan.
      expect(activeInFlight.length, 1);

      await Future<void>.delayed(const Duration(milliseconds: 10));
      if (cmd == '010C') {
        // Simulasikan chunk terpecah sebelum delimiter '>'
        t.pushChunk('41 0C ');
        t.pushChunk('1A F8\r\r>');
      } else if (cmd == '010D') {
        t.pushChunk('41 0D 3C\r\r>');
      }
      activeInFlight.remove(cmd);
    };

    final futures = Future.wait([
      queue.enqueue('010C'),
      queue.enqueue('010D'),
    ]);

    final results = await futures;
    expect(transport.sentCommands, ['010C', '010D']);
    expect(results, ['41 0C 1A F8', '41 0D 3C']);
  });

  test('initializeAdapter mengirim urutan wajib ATZ sampai ATSP0', () async {
    transport.setConnectedForTest();
    transport.onSend = (cmd, t) {
      scheduleMicrotask(() {
        if (cmd == 'ATZ') {
          t.pushChunk('ATZ\r\r\nELM327 v1.5\r\n\r\n>');
        } else {
          t.pushChunk('OK\r\r>');
        }
      });
    };

    final steps = await queue.initializeAdapter();

    expect(
      transport.sentCommands,
      ['ATZ', 'ATE0', 'ATL0', 'ATS0', 'ATH0', 'ATSP0'],
    );
    expect(steps.length, 6);
    expect(steps.first.rawResponse, contains('ELM327 v1.5'));
    expect(steps.every((s) => !s.hasAdapterWarning), isTrue);
  });

  test('timeout pada satu perintah tetap memproses perintah antrean berikutnya',
      () async {
    transport.setConnectedForTest();
    transport.onSend = (cmd, t) {
      if (cmd == 'ATI') {
        scheduleMicrotask(() => t.pushChunk('ELM327 v1.5\r\r>'));
      }
      // Sengaja tidak merespons untuk '0100' agar timeout.
    };

    final firstFuture = queue.enqueue('0100');
    final secondFuture = queue.enqueue('ATI');

    await expectLater(
      firstFuture,
      throwsA(isA<ObdCommandTimeoutException>()),
    );
    expect(await secondFuture, 'ELM327 v1.5');
  });

  test('membatalkan antrean saat transport disconnect dan menolak saat terputus',
      () async {
    await expectLater(
      queue.enqueue('ATRV'),
      throwsA(isA<ObdNotConnectedException>()),
    );

    transport.setConnectedForTest();
    final pendingFuture = queue.enqueue('ATRV');
    await transport.disconnect();

    await expectLater(
      pendingFuture,
      throwsA(isA<ObdCommandCancelledException>()),
    );
  });
}
