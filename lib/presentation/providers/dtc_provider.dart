import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/obd_constants.dart';
import '../../core/errors/obd_exception.dart';
import '../../domain/models/dtc_info.dart';
import '../../domain/protocol/obd_parser.dart';
import '../../domain/repositories/dtc_repository.dart';
import 'dashboard_provider.dart';
import 'obd_providers.dart';

class DtcState {
  const DtcState({
    this.isLoading = false,
    this.isClearing = false,
    this.hasScanned = false,
    this.entries = const [],
    this.lastRawResponse,
    this.statusMessage,
    this.errorMessage,
  });

  final bool isLoading;
  final bool isClearing;
  final bool hasScanned;
  final List<DtcEntry> entries;
  final String? lastRawResponse;
  final String? statusMessage;
  final String? errorMessage;

  DtcState copyWith({
    bool? isLoading,
    bool? isClearing,
    bool? hasScanned,
    List<DtcEntry>? entries,
    String? lastRawResponse,
    String? statusMessage,
    bool clearStatusMessage = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return DtcState(
      isLoading: isLoading ?? this.isLoading,
      isClearing: isClearing ?? this.isClearing,
      hasScanned: hasScanned ?? this.hasScanned,
      entries: entries ?? this.entries,
      lastRawResponse: lastRawResponse ?? this.lastRawResponse,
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

  /// Membaca kode error aktif melalui OBD-II Mode `03` dan menerjemahkan via SQLite.
  Future<void> scanDtcs() async {
    if (state.isLoading || state.isClearing) return;
    if (!_ref.read(obdTerminalProvider).isReadyForCommands) {
      state = state.copyWith(
        errorMessage: 'Hubungkan adaptor ELM327 terlebih dahulu untuk memindai DTC.',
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
      final raw = await _ref.read(dashboardProvider.notifier).runPaused(() {
        return _ref.read(obdTerminalProvider.notifier).enqueueCommand(
              ObdConstants.cmdReadDtc,
              timeout: ObdConstants.dtcCommandTimeout,
            );
      });

      final codes = _parser.parseDtcResponse(raw);
      final enriched = await _repository.lookupCodes(codes);

      state = state.copyWith(
        isLoading: false,
        hasScanned: true,
        entries: enriched,
        lastRawResponse: raw,
        statusMessage: enriched.isEmpty
            ? 'Tidak ada kode error aktif (ECU normal).'
            : 'Ditemukan ${enriched.length} kode error pada ECU.',
      );
    } on ObdException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.message,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Gagal membaca kode DTC: $e',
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
          lastRawResponse: raw,
          errorMessage:
              'ECU menolak atau gagal menghapus kode error (respons: "$raw"). Pastikan kunci kontak ON dan mesin mati.',
        );
        return false;
      }

      state = state.copyWith(
        isClearing: false,
        entries: const [],
        hasScanned: true,
        lastRawResponse: raw,
        statusMessage:
            'Perintah Reset Check Engine (Mode 04) berhasil dikirim. Kode error telah dihapus.',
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
