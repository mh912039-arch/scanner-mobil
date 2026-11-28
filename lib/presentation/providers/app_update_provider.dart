import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/app_update_info.dart';
import '../../domain/services/app_update_service.dart';

class AppUpdateState {
  const AppUpdateState({
    this.currentVersion = '',
    this.isChecking = false,
    this.isDownloading = false,
    this.downloadProgress = 0,
    this.availableUpdate,
    this.dismissed = false,
    this.statusMessage,
    this.errorMessage,
  });

  final String currentVersion;
  final bool isChecking;
  final bool isDownloading;
  final double downloadProgress;
  final AppUpdateInfo? availableUpdate;
  final bool dismissed;
  final String? statusMessage;
  final String? errorMessage;

  bool get showUpdateBanner => availableUpdate != null && !dismissed;

  AppUpdateState copyWith({
    String? currentVersion,
    bool? isChecking,
    bool? isDownloading,
    double? downloadProgress,
    AppUpdateInfo? availableUpdate,
    bool clearAvailableUpdate = false,
    bool? dismissed,
    String? statusMessage,
    bool clearStatusMessage = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return AppUpdateState(
      currentVersion: currentVersion ?? this.currentVersion,
      isChecking: isChecking ?? this.isChecking,
      isDownloading: isDownloading ?? this.isDownloading,
      downloadProgress: downloadProgress ?? this.downloadProgress,
      availableUpdate: clearAvailableUpdate
          ? null
          : (availableUpdate ?? this.availableUpdate),
      dismissed: dismissed ?? this.dismissed,
      statusMessage:
          clearStatusMessage ? null : (statusMessage ?? this.statusMessage),
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final appUpdateServiceProvider = Provider<AppUpdateService>(
  (ref) => AppUpdateService(),
);

final appUpdateProvider =
    StateNotifierProvider<AppUpdateNotifier, AppUpdateState>((ref) {
  final notifier = AppUpdateNotifier(ref.watch(appUpdateServiceProvider));
  notifier.loadCurrentVersion();
  return notifier;
});

class AppUpdateNotifier extends StateNotifier<AppUpdateState> {
  AppUpdateNotifier(this._service) : super(const AppUpdateState());

  final AppUpdateService _service;

  Future<void> loadCurrentVersion() async {
    try {
      final version = await _service.getCurrentVersion();
      if (mounted) {
        state = state.copyWith(currentVersion: version);
      }
    } catch (_) {}
  }

  Future<void> checkForUpdates({bool silentOnError = false}) async {
    if (state.isChecking || state.isDownloading) return;

    state = state.copyWith(
      isChecking: true,
      clearErrorMessage: true,
      clearStatusMessage: true,
    );

    final result = await _service.checkForUpdate();
    if (!mounted) return;

    if (result.hasUpdate && result.updateInfo != null) {
      state = state.copyWith(
        currentVersion: result.currentVersion,
        isChecking: false,
        availableUpdate: result.updateInfo,
        dismissed: false,
        statusMessage: 'Tersedia versi baru v${result.updateInfo!.latestVersion}.',
      );
      return;
    }

    if (result.errorMessage != null && !silentOnError) {
      state = state.copyWith(
        currentVersion: result.currentVersion,
        isChecking: false,
        errorMessage: result.errorMessage,
      );
      return;
    }

    state = state.copyWith(
      currentVersion: result.currentVersion,
      isChecking: false,
      clearAvailableUpdate: result.errorMessage == null,
      statusMessage: silentOnError
          ? null
          : 'Aplikasi sudah menggunakan versi terbaru (v${result.currentVersion}).',
    );
  }

  Future<void> downloadAndInstall() async {
    final info = state.availableUpdate;
    if (info == null || state.isDownloading) return;

    state = state.copyWith(
      isDownloading: true,
      downloadProgress: 0,
      clearErrorMessage: true,
      statusMessage: 'Mengunduh pembaruan v${info.latestVersion}...',
    );

    try {
      await _service.downloadAndInstall(
        info,
        onProgress: (progress) {
          if (mounted) {
            state = state.copyWith(downloadProgress: progress);
          }
        },
      );
      if (mounted) {
        state = state.copyWith(
          isDownloading: false,
          downloadProgress: 1.0,
          statusMessage: 'Installer pembaruan dibuka. Ikuti konfirmasi Android.',
        );
      }
    } catch (e) {
      if (mounted) {
        state = state.copyWith(
          isDownloading: false,
          errorMessage: 'Gagal memasang pembaruan: $e',
        );
      }
    }
  }

  void dismissBanner() {
    state = state.copyWith(dismissed: true);
  }
}
