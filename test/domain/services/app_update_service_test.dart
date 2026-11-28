import 'package:flutter_test/flutter_test.dart';
import 'package:scanner_mobil/domain/services/app_update_service.dart';

void main() {
  group('AppUpdateService version comparison & GitHub release parsing', () {
    test('isVersionNewer membandingkan versi semantik dengan benar', () {
      expect(AppUpdateService.isVersionNewer('2.0.0', 'v2.1.8'), isTrue);
      expect(AppUpdateService.isVersionNewer('2.1.8+8', 'v2.1.9'), isTrue);
      expect(AppUpdateService.isVersionNewer('2.1.9', 'v2.1.10'), isTrue);
      expect(AppUpdateService.isVersionNewer('2.1.10', 'v2.1.10'), isFalse);
      expect(AppUpdateService.isVersionNewer('2.2.0', 'v2.1.99'), isFalse);
    });

    test('parseLatestReleaseJson mengekstrak tag, catatan rilis, dan URL APK', () {
      final info = AppUpdateService.parseLatestReleaseJson({
        'tag_name': 'v2.1.12',
        'body': 'Menambahkan Mode Demo dan TB Relearn.',
        'html_url': 'https://github.com/mh912039-arch/scanner-mobil/releases/tag/v2.1.12',
        'published_at': '2026-11-28T12:00:00Z',
        'assets': [
          {
            'name': 'checksums.txt',
            'browser_download_url': 'https://example.com/checksums.txt',
            'size': 128,
          },
          {
            'name': 'scanner-mobil-v2.1.12.apk',
            'browser_download_url':
                'https://github.com/mh912039-arch/scanner-mobil/releases/download/v2.1.12/scanner-mobil-v2.1.12.apk',
            'size': 25165824,
          },
        ],
      });

      expect(info, isNotNull);
      expect(info!.latestVersion, '2.1.12');
      expect(info.apkDownloadUrl, endsWith('scanner-mobil-v2.1.12.apk'));
      expect(info.formattedSizeMb, '24.0 MB');
      expect(info.releaseNotes, contains('TB Relearn'));
    });

    test('parseLatestReleaseJson mengembalikan null jika tidak ada aset .apk', () {
      final info = AppUpdateService.parseLatestReleaseJson({
        'tag_name': 'v2.1.12',
        'assets': [
          {'name': 'notes.txt', 'browser_download_url': 'https://example.com/notes.txt'},
        ],
      });
      expect(info, isNull);
    });
  });
}
