import 'package:flutter_test/flutter_test.dart';
import 'package:magique_core/magique_core.dart';

void main() {
  group('AppReleasesCatalog', () {
    test('parses live API release catalog payload cleanly', () {
      final catalog = AppReleasesCatalog.fromJson({
        'environment': 'Staging',
        'channel': 'staging',
        'updatedAtUtc': '2026-12-02T08:45:00Z',
        'publicMediaBaseUrl': 'https://magique-media.joberthix.xyz',
        'apps': [
          {
            'appId': 'magique-pos',
            'name': 'Magique POS',
            'subtitle': 'Hospitality Bar Counter',
            'packageId': 'com.magiquegroup.pos',
            'version': '2.1.0+12',
            'sizeBytes': 31457280,
            'sha256': '0123456789abcdef0123456789abcdef',
            'downloadUrl': 'https://staging.api/api/v1/downloads/apk/magique-pos',
            'webUrl': 'https://staging.magique-business-os.pages.dev',
            'roles': ['Cashier'],
            'minAndroidSdk': 21,
            'available': true,
          },
        ],
      });

      expect(catalog.environment, 'Staging');
      expect(catalog.channel, 'staging');
      expect(catalog.isFromFallback, isFalse);

      final pos = catalog.findApp('magique-pos');
      expect(pos, isNotNull);
      expect(pos!.available, isTrue);
      expect(pos.formattedSize, '30.0 MB');
      expect(pos.shortSha256, '01234567...cdef');
      expect(pos.isNewerThan('2.0.0'), isTrue);
      expect(pos.isNewerThan('2.1.0+12'), isFalse);
      expect(pos.isNewerThan('2.2.0'), isFalse);
    });

    test('fallbackForBaseUrl preserves all 3 apps pointing to environment API', () {
      final fallback = AppReleasesCatalog.fallbackForBaseUrl(
        'https://magique-api-staging.whiteplant-3e2a9819.uaenorth.azurecontainerapps.io/',
      );

      expect(fallback.isFromFallback, isTrue);
      expect(fallback.channel, 'staging');
      expect(fallback.apps, hasLength(3));
      expect(
        fallback.findApp('magique-ops')?.downloadUrl,
        'https://magique-api-staging.whiteplant-3e2a9819.uaenorth.azurecontainerapps.io/api/v1/downloads/apk/magique-ops',
      );
      expect(
        fallback.findApp('magique-client')?.webUrl,
        'https://staging.magique-client-portal.pages.dev',
      );
    });
  });
}
