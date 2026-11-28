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

  test('MockObdTransport menghasilkan PID dasar & 7 PID mekanik dinamis yang valid',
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

    final stft1 = parser.parseStftPercent(await queue.enqueue('0106'));
    final ltft1 = parser.parseLtftPercent(await queue.enqueue('0107'));
    final map1 = parser.parseMapKpa(await queue.enqueue('010B'));
    final timing1 = parser.parseTimingAdvanceDeg(await queue.enqueue('010E'));
    final iat1 = parser.parseIntakeAirTempC(await queue.enqueue('010F'));
    final maf1 = parser.parseMafGramsPerSec(await queue.enqueue('0110'));
    final o21 = parser.parseO2VoltageB1S1(await queue.enqueue('0114'));

    expect(volt1, inInclusiveRange(13.6, 14.1));
    expect(rpm1, inInclusiveRange(800.0, 4300.0));
    expect(speed1, inInclusiveRange(0, 100));
    expect(coolant1, inInclusiveRange(80, 100));
    expect(load1, inInclusiveRange(15.0, 90.0));
    expect(throttle1, inInclusiveRange(10.0, 80.0));

    expect(stft1, inInclusiveRange(-10.0, 12.0));
    expect(ltft1, inInclusiveRange(-5.0, 10.0));
    expect(map1, inInclusiveRange(25, 110));
    expect(timing1, inInclusiveRange(5.0, 35.0));
    expect(iat1, inInclusiveRange(30, 50));
    expect(maf1, inInclusiveRange(2.0, 35.0));
    expect(o21, inInclusiveRange(0.05, 0.95));

    simulatedSeconds = 3.5;
    final rpm2 = parser.parseRpm(await queue.enqueue('010C'));
    expect(rpm2, isNot(equals(rpm1)));

    await queue.dispose();
    await transport.dispose();
  });

  test(
      'Mode 03, 07, 0A, Freeze Frame (02), Readiness (0101), VIN (0902), dan Mode 04 reset',
      () async {
    final transport = MockObdTransport(
      fixedResponseDelay: const Duration(milliseconds: 5),
    );
    final queue = ObdCommandQueue(transport);

    await transport.connect(const DemoConnectionConfig());
    await queue.initializeAdapter();

    expect(parser.parseDtcResponse(await queue.enqueue('03')), ['P0133', 'P0300']);
    expect(
      parser.parsePendingDtcResponse(await queue.enqueue('07')),
      ['P0420'],
    );
    expect(
      parser.parsePermanentDtcResponse(await queue.enqueue('0A')),
      ['P0133'],
    );
    expect(
      parser.parseFreezeFrameDtc(await queue.enqueue('020200')),
      'P0133',
    );
    expect(
      parser.parseFreezeFrameRpm(await queue.enqueue('020C00')),
      closeTo(2250.0, 0.1),
    );
    expect(
      parser.parseVinResponse(await queue.enqueue('0902')),
      'MHKV1BA2JKK012345',
    );

    final readinessBefore =
        parser.parseImReadiness(await queue.enqueue('0101'));
    expect(readinessBefore?.milOn, isTrue);

    final clearResp = await queue.enqueue('04');
    expect(parser.isClearDtcSuccess(clearResp), isTrue);

    expect(parser.parseDtcResponse(await queue.enqueue('03')), isEmpty);
    expect(parser.parsePendingDtcResponse(await queue.enqueue('07')), isEmpty);
    expect(
      parser.parsePermanentDtcResponse(await queue.enqueue('0A')),
      ['P0133'],
    );
    expect(parser.parseFreezeFrameDtc(await queue.enqueue('020200')), isNull);

    final readinessAfter =
        parser.parseImReadiness(await queue.enqueue('0101'));
    expect(readinessAfter?.milOn, isFalse);

    // Putus lalu sambungkan kembali: seluruh kondisi simulasi kembali awal.
    await transport.disconnect();
    await transport.connect(const DemoConnectionConfig());
    expect(parser.parseDtcResponse(await queue.enqueue('03')), ['P0133', 'P0300']);

    await queue.dispose();
    await transport.dispose();
  });
}
