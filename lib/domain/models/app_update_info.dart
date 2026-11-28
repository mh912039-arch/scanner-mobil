/// Informasi rilis terbaru dari GitHub Releases untuk fitur In-App Auto-Updater.
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.apkDownloadUrl,
    required this.releaseNotes,
    required this.htmlUrl,
    this.assetSizeBytes,
    this.publishedAt,
  });

  final String latestVersion;
  final String apkDownloadUrl;
  final String releaseNotes;
  final String htmlUrl;
  final int? assetSizeBytes;
  final DateTime? publishedAt;

  String get formattedSizeMb {
    final bytes = assetSizeBytes;
    if (bytes == null || bytes <= 0) return '';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class AppUpdateCheckResult {
  const AppUpdateCheckResult({
    required this.currentVersion,
    required this.hasUpdate,
    this.updateInfo,
    this.errorMessage,
  });

  final String currentVersion;
  final bool hasUpdate;
  final AppUpdateInfo? updateInfo;
  final String? errorMessage;
}
