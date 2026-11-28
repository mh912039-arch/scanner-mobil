import 'dart:convert';
import 'dart:io';

import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/app_update_info.dart';

/// Layanan pengecekan dan instalasi pembaruan APK otomatis via GitHub Releases.
class AppUpdateService {
  AppUpdateService({
    HttpClient Function()? httpClientFactory,
    Future<String> Function()? currentVersionProvider,
  })  : _httpClientFactory = httpClientFactory ?? HttpClient.new,
        _currentVersionProvider =
            currentVersionProvider ?? _defaultCurrentVersion;

  static const String latestReleaseApiUrl =
      'https://api.github.com/repos/mh912039-arch/scanner-mobil/releases/latest';

  final HttpClient Function() _httpClientFactory;
  final Future<String> Function() _currentVersionProvider;

  static Future<String> _defaultCurrentVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  Future<String> getCurrentVersion() => _currentVersionProvider();

  /// Membandingkan dua string versi semantik (mis. `2.1.8` vs `v2.1.10`).
  static bool isVersionNewer(String currentRaw, String latestRaw) {
    final current = _parseVersionParts(currentRaw);
    final latest = _parseVersionParts(latestRaw);
    final maxLen =
        current.length > latest.length ? current.length : latest.length;

    for (var i = 0; i < maxLen; i++) {
      final curPart = i < current.length ? current[i] : 0;
      final latPart = i < latest.length ? latest[i] : 0;
      if (latPart > curPart) return true;
      if (latPart < curPart) return false;
    }
    return false;
  }

  static List<int> _parseVersionParts(String raw) {
    final clean = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
    return clean
        .split('.')
        .map((segment) => int.tryParse(segment.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
  }

  /// Mengurai JSON respons API GitHub `/releases/latest` menjadi [AppUpdateInfo].
  static AppUpdateInfo? parseLatestReleaseJson(Map<String, dynamic> json) {
    final tagName = (json['tag_name'] as String?)?.trim() ?? '';
    if (tagName.isEmpty) return null;

    final assets = (json['assets'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    Map<String, dynamic>? apkAsset;
    for (final asset in assets) {
      final name = (asset['name'] as String? ?? '').toLowerCase();
      if (name.endsWith('.apk')) {
        apkAsset = asset;
        break;
      }
    }

    if (apkAsset == null) return null;
    final downloadUrl = apkAsset['browser_download_url'] as String? ?? '';
    if (downloadUrl.isEmpty) return null;

    return AppUpdateInfo(
      latestVersion: tagName.replaceFirst(RegExp(r'^[vV]'), ''),
      apkDownloadUrl: downloadUrl,
      releaseNotes: (json['body'] as String?)?.trim() ?? '',
      htmlUrl: (json['html_url'] as String?) ?? '',
      assetSizeBytes: (apkAsset['size'] as num?)?.toInt(),
      publishedAt: DateTime.tryParse(json['published_at'] as String? ?? ''),
    );
  }

  Future<AppUpdateCheckResult> checkForUpdate() async {
    final currentVersion = await getCurrentVersion();
    final client = _httpClientFactory()
      ..connectionTimeout = const Duration(seconds: 6);

    try {
      final request = await client.getUrl(Uri.parse(latestReleaseApiUrl));
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      request.headers.set(HttpHeaders.userAgentHeader, 'scanner-mobil-app');

      final response = await request.close().timeout(const Duration(seconds: 8));
      final bodyText = await response.transform(utf8.decoder).join();

      if (response.statusCode == 404) {
        return AppUpdateCheckResult(
          currentVersion: currentVersion,
          hasUpdate: false,
          errorMessage: 'Belum ada rilis APK dipublikasikan di GitHub Releases.',
        );
      }

      if (response.statusCode != 200) {
        return AppUpdateCheckResult(
          currentVersion: currentVersion,
          hasUpdate: false,
          errorMessage: 'Gagal memeriksa pembaruan (HTTP ${response.statusCode}).',
        );
      }

      final decoded = jsonDecode(bodyText) as Map<String, dynamic>;
      final updateInfo = parseLatestReleaseJson(decoded);
      if (updateInfo == null) {
        return AppUpdateCheckResult(
          currentVersion: currentVersion,
          hasUpdate: false,
          errorMessage: 'Rilis terbaru tidak menyertakan file APK.',
        );
      }

      final hasNewer = isVersionNewer(currentVersion, updateInfo.latestVersion);
      return AppUpdateCheckResult(
        currentVersion: currentVersion,
        hasUpdate: hasNewer,
        updateInfo: hasNewer ? updateInfo : null,
      );
    } catch (e) {
      return AppUpdateCheckResult(
        currentVersion: currentVersion,
        hasUpdate: false,
        errorMessage: 'Tidak dapat menghubungi server update (mode offline): $e',
      );
    } finally {
      client.close(force: true);
    }
  }

  /// Mengunduh file APK terbaru dan langsung memicu installer paket Android.
  Future<void> downloadAndInstall(
    AppUpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    if (Platform.isAndroid) {
      final installPerm = await Permission.requestInstallPackages.request();
      if (!installPerm.isGranted) {
        throw const HttpException(
          'Izin "Install unknown apps" diperlukan untuk memasang pembaruan APK.',
        );
      }
    }

    final client = _httpClientFactory()
      ..connectionTimeout = const Duration(seconds: 10);

    try {
      final request = await client.getUrl(Uri.parse(info.apkDownloadUrl));
      request.headers.set(HttpHeaders.userAgentHeader, 'scanner-mobil-app');
      final response = await request.close();

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Gagal mengunduh APK pembaruan (HTTP ${response.statusCode}).',
        );
      }

      final dir = await getTemporaryDirectory();
      final apkFile = File('${dir.path}/scanner_mobil_update.apk');
      if (await apkFile.exists()) {
        await apkFile.delete();
      }

      final totalBytes =
          response.contentLength > 0 ? response.contentLength : (info.assetSizeBytes ?? 0);
      var receivedBytes = 0;

      final sink = apkFile.openWrite();
      try {
        await for (final chunk in response) {
          sink.add(chunk);
          receivedBytes += chunk.length;
          if (totalBytes > 0) {
            onProgress?.call((receivedBytes / totalBytes).clamp(0.0, 1.0));
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      onProgress?.call(1.0);

      final result = await OpenFilex.open(
        apkFile.path,
        type: 'application/vnd.android.package-archive',
      );
      if (result.type != ResultType.done) {
        throw HttpException(
          'Gagal membuka installer APK: ${result.message}',
        );
      }
    } finally {
      client.close(force: true);
    }
  }
}
