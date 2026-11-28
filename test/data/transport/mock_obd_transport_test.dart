import 'package:flutter_test/flutter_test.dart';
import 'package:scanner_mobil/data/transport/mock_obd_transport.dart';
import 'package:scanner_mobil/domain/models/obd_connection_config.dart';
import 'package:scanner_mobil/domain/protocol/obd_command_queue.dart';
import 'package:scanner_mobil/domain/protocol/obd_parser.dart';

void main() {
  const parser = ObdParser();

  test('MockObdTransport menjalankan inisialisasi ATZ–ATSP0 dan ATI v1.5',
      () async {
    final transport = MockObdTransport(
      fixedResponseDelay: const Duration(milliseconds: 5),
    );
    final queue = ObdCommandQueue(transport);

    await transport.connect(const DemoConnectionConfig());
    final steps = await queue.initializeAdapter();
    final version = await queue.enqueue('ATI');

    expect(steps.length, 6);
    expect(steps.first.rawResponse, contains('ELM327 v1.5'));
    expect(steps.every((s) => !s.hasAdapterWarning), isTrue);
    expect(version, 'ELM327 v1.5');

    await queue.dispose();
    await transport.dispose();
  });

  test('MockObdTransport menghasilkan ATRV dan PID Mode 01 dinamis yang valid',
      () async {
    var simulatedSeconds = 0.0;
    final transport = MockObdTransport(
      fixedResponseDelay: const Duration(milliseconds: 5),
      elapsedSecondsProvider: () => simulatedSeconds,
    );
    final queue = ObdCommandQueue(transport);

    await transport.connect(const DemoConnectionConfig());
    await queue.initializeAdapter();

    final volt1 = parser.parseBatteryVoltage(await queue.enqueue('ATRV'));
    final rpm1 = parser.parseRpm(await queue.enqueue('010C'));
    final speed1 = parser.parseSpeedKmh(await queue.enqueue('010D'));
    final coolant1 = parser.parseCoolantTempC(await queue.enqueue('0105'));
    final load1 = parser.parseEngineLoadPercent(await queue.enqueue('0104'));
    final throttle1 =
        parser.parseThrottlePositionPercent(await queue.enqueue('0111'));

    expect(volt1, inInclusiveRange(13.6, 14.1));
    expect(rpm1, inInclusiveRange(800.0, 4300.0));
    expect(speed1, inInclusiveRange(0, 100));
    expect(coolant1, inInclusiveRange(80, 100));
    expect(load1, inInclusiveRange(15.0, 90.0));
    expect(throttle1, inInclusiveRange(10.0, 80.0));

    // Geser waktu simulasi untuk memastikan nilai berubah mulus.
    simulatedSeconds = 3.5;
    final rpm2 = parser.parseRpm(await queue.enqueue('010C'));
    expect(rpm2, isNot(equals(rpm1)));

    await queue.dispose();
    await transport.dispose();
  });

  test(
      'Mode 03 mengembalikan P0133 & P0300, terhapus oleh Mode 04, dan reset saat reconnect',
      () async {
    final transport = MockObdTransport(
      fixedResponseDelay: const Duration(milliseconds: 5),
    );
    final queue = ObdCommandQueue(transport);

    await transport.connect(const DemoConnectionConfig());
    await queue.initializeAdapter();

    final dtcsBefore = parser.parseDtcResponse(await queue.enqueue('03'));
    expect(dtcsBefore, ['P0133', 'P0300']);

    final clearResp = await queue.enqueue('04');
    expect(parser.isClearDtcSuccess(clearResp), isTrue);

    final dtcsAfterClear = parser.parseDtcResponse(await queue.enqueue('03'));
    expect(dtcsAfterClear, isEmpty);

    // Putus lalu sambungkan kembali: DTC simulasi kembali tersedia.
    await transport.disconnect();
    await transport.connect(const DemoConnectionConfig());
    final dtcsAfterReconnect =
        parser.parseDtcResponse(await queue.enqueue('03'));
    expect(dtcsAfterReconnect, ['P0133', 'P0300']);

    await queue.dispose();
    await transport.dispose();
  });
}
