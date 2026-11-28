import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/obd_constants.dart';
import '../../core/errors/obd_exception.dart';
import '../../domain/models/dtc_info.dart';
import '../../domain/models/freeze_frame_data.dart';
import '../../domain/models/im_readiness_status.dart';
import '../../domain/protocol/obd_parser.dart';
import '../../domain/repositories/dtc_repository.dart';
import 'dashboard_provider.dart';
import 'obd_providers.dart';

class DtcState {
  const DtcState({
    this.isLoading = false,
    this.isClearing = false,
    this.hasScanned = false,
    this.storedEntries = const [],
    this.pendingEntries = const [],
    this.permanentEntries = const [],
    this.freezeFrame,
    this.imReadiness,
    this.vin,
    this.statusMessage,
    this.errorMessage,
  });

  final bool isLoading;
  final bool isClearing;
  final bool hasScanned;
  final List<DtcEntry> storedEntries;
  final List<DtcEntry> pendingEntries;
  final List<DtcEntry> permanentEntries;
  final FreezeFrameData? freezeFrame;
  final ImReadinessStatus? imReadiness;
  final String? vin;
  final String? statusMessage;
  final String? errorMessage;

  List<DtcEntry> get entries => storedEntries;

  int get totalDtcCount =>
      storedEntries.length + pendingEntries.length + permanentEntries.length;

  DtcState copyWith({
    bool? isLoading,
    bool? isClearing,
    bool? hasScanned,
    List<DtcEntry>? storedEntries,
    List<DtcEntry>? pendingEntries,
    List<DtcEntry>? permanentEntries,
    FreezeFrameData? freezeFrame,
    bool clearFreezeFrame = false,
    ImReadinessStatus? imReadiness,
    bool clearImReadiness = false,
    String? vin,
    bool clearVin = false,
    String? statusMessage,
    bool clearStatusMessage = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return DtcState(
      isLoading: isLoading ?? this.isLoading,
      isClearing: isClearing ?? this.isClearing,
      hasScanned: hasScanned ?? this.hasScanned,
      storedEntries: storedEntries ?? this.storedEntries,
      pendingEntries: pendingEntries ?? this.pendingEntries,
      permanentEntries: permanentEntries ?? this.permanentEntries,
      freezeFrame:
          clearFreezeFrame ? null : (freezeFrame ?? this.freezeFrame),
      imReadiness:
          clearImReadiness ? null : (imReadiness ?? this.imReadiness),
      vin: clearVin ? null : (vin ?? this.vin),
      statusMessage:
          clearStatusMessage ? null : (statusMessage ?? this.statusMessage),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final dtcProvider = StateNotifierProvider<DtcNotifier, DtcState>((ref) {
  return DtcNotifier(
    ref,
    ref.watch(obdParserProvider),
    ref.watch(dtcRepositoryProvider),
  );
});

class DtcNotifier extends StateNotifier<DtcState> {
  DtcNotifier(this._ref, this._parser, this._repository)
      : super(const DtcState());

  final Ref _ref;
  final ObdParser _parser;
  final DtcRepository _repository;

  /// Menjalankan scan lengkap bengkel:
  /// Stored (`03`), Pending (`07`), Permanent (`0A`), Freeze Frame (`02`),
  /// I/M Readiness (`0101`), dan VIN (`0902`).
  Future<void> scanDtcs() async {
    if (state.isLoading || state.isClearing) return;
    if (!_ref.read(obdTerminalProvider).isReadyForCommands) {
      state = state.copyWith(
        errorMessage:
            'Hubungkan adaptor ELM327 atau Mode Demo terlebih dahulu untuk memindai DTC.',
        clearStatusMessage: true,
      );
      return;
    }

    state = state.copyWith(
      isLoading: true,
      clearErrorMessage: true,
      clearStatusMessage: true,
    );

    try {
      final result = await _ref.read(dashboardProvider.notifier).runPaused(() async {
        final terminal = _ref.read(obdTerminalProvider.notifier);

        // 1. Stored DTC (Mode 03) - wajib sukses atau lempar error koneksi/protokol
        final rawStored = await terminal.enqueueCommand(
          ObdConstants.cmdReadStoredDtc,
          timeout: ObdConstants.dtcCommandTimeout,
        );
        final storedCodes = _parser.parseDtcResponse(rawStored);
        final storedDetails = await _repository.lookupCodes(storedCodes);

        // 2. Pending DTC (Mode 07)
        List<DtcEntry> pendingDetails = const [];
        try {
          final rawPending = await terminal.enqueueCommand(
            ObdConstants.cmdReadPendingDtc,
            timeout: ObdConstants.dtcCommandTimeout,
          );
          final pendingCodes = _parser.parsePendingDtcResponse(rawPending);
          pendingDetails = await _repository.lookupCodes(pendingCodes);
        } catch (_) {}

        // 3. Permanent DTC (Mode 0A - sebagian mobil tua belum mendukung)
        List<DtcEntry> permanentDetails = const [];
        try {
          final rawPermanent = await terminal.enqueueCommand(
            ObdConstants.cmdReadPermanentDtc,
            timeout: ObdConstants.dtcCommandTimeout,
          );
          final permanentCodes =
              _parser.parsePermanentDtcResponse(rawPermanent);
          permanentDetails = await _repository.lookupCodes(permanentCodes);
        } catch (_) {}

        // 4. Freeze Frame Data (Mode 02)
        FreezeFrameData? freezeFrame;
        try {
          final ffDtcRaw = await terminal.enqueueCommand(
            ObdConstants.cmdFreezeFrameDtc,
          );
          final ffRpmRaw = await terminal.enqueueCommand(
            ObdConstants.cmdFreezeFrameRpm,
          );
          final ffSpeedRaw = await terminal.enqueueCommand(
            ObdConstants.cmdFreezeFrameSpeed,
          );
          final ffCoolantRaw = await terminal.enqueueCommand(
            ObdConstants.cmdFreezeFrameCoolant,
          );
          final ffLoadRaw = await terminal.enqueueCommand(
            ObdConstants.cmdFreezeFrameLoad,
          );

          final candidate = FreezeFrameData(
            dtcCode: _parser.parseFreezeFrameDtc(ffDtcRaw),
            rpm: _parser.parseFreezeFrameRpm(ffRpmRaw),
            speedKmh: _parser.parseFreezeFrameSpeed(ffSpeedRaw),
            coolantTempC: _parser.parseFreezeFrameCoolant(ffCoolantRaw),
            engineLoadPercent: _parser.parseFreezeFrameLoad(ffLoadRaw),
          );
          if (candidate.hasAnyData) {
            freezeFrame = candidate;
          }
        } catch (_) {}

        // 5. I/M Readiness Status (0101)
        ImReadinessStatus? imReadiness;
        try {
          final rawReadiness = await terminal.enqueueCommand(
            ObdConstants.pidImReadiness,
          );
          imReadiness = _parser.parseImReadiness(rawReadiness);
        } catch (_) {}

        // 6. VIN (Mode 0902)
        String? vin;
        try {
          final rawVin = await terminal.enqueueCommand(
            ObdConstants.cmdReadVin,
            timeout: ObdConstants.dtcCommandTimeout,
          );
          vin = _parser.parseVinResponse(rawVin);
        } catch (_) {}

        return (
          storedDetails: storedDetails,
          pendingDetails: pendingDetails,
          permanentDetails: permanentDetails,
          freezeFrame: freezeFrame,
          imReadiness: imReadiness,
          vin: vin,
        );
      });

      final totalFound = result.storedDetails.length +
          result.pendingDetails.length +
          result.permanentDetails.length;

      state = state.copyWith(
        isLoading: false,
        hasScanned: true,
        storedEntries: result.storedDetails,
        pendingEntries: result.pendingDetails,
        permanentEntries: result.permanentDetails,
        freezeFrame: result.freezeFrame,
        clearFreezeFrame: result.freezeFrame == null,
        imReadiness: result.imReadiness,
        clearImReadiness: result.imReadiness == null,
        vin: result.vin,
        clearVin: result.vin == null,
        statusMessage: totalFound == 0
            ? 'Tidak ada kode error aktif/pending/permanen (ECU normal).'
            : 'Scan selesai: ${result.storedDetails.length} Stored, ${result.pendingDetails.length} Pending, ${result.permanentDetails.length} Permanent.',
      );
    } on ObdException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal membaca diagnosa ECU: $e',
      );
    }
  }

  /// Menghapus kode error / reset lampu Check Engine melalui OBD-II Mode `04`.
  Future<bool> clearDtcs() async {
    if (state.isLoading || state.isClearing) return false;
    if (!_ref.read(obdTerminalProvider).isReadyForCommands) {
      state = state.copyWith(
        errorMessage: 'Adaptor ELM327 belum terhubung.',
      );
      return false;
    }

    state = state.copyWith(
      isClearing: true,
      clearErrorMessage: true,
      clearStatusMessage: true,
    );

    try {
      final raw = await _ref.read(dashboardProvider.notifier).runPaused(() {
        return _ref.read(obdTerminalProvider.notifier).enqueueCommand(
              ObdConstants.cmdClearDtc,
              timeout: ObdConstants.dtcCommandTimeout,
            );
      });

      final success = _parser.isClearDtcSuccess(raw);
      if (!success) {
        state = state.copyWith(
          isClearing: false,
          errorMessage:
              'ECU menolak atau gagal menghapus kode error (respons: "$raw"). Pastikan kunci kontak ON dan mesin mati.',
        );
        return false;
      }

      // Segarkan status readiness & permanent DTC setelah Mode 04 berhasil.
      await scanDtcs();
      state = state.copyWith(
        isClearing: false,
        statusMessage:
            'Reset Check Engine (Mode 04) berhasil. Stored & Pending DTC telah dibersihkan.',
      );
      return true;
    } on ObdException catch (e) {
      state = state.copyWith(
        isClearing: false,
        errorMessage: e.message,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isClearing: false,
        errorMessage: 'Gagal menghapus DTC: $e',
      );
      return false;
    }
  }

  Future<List<DtcEntry>> searchDictionary(String query) {
    return _repository.searchDictionary(query);
  }
}
