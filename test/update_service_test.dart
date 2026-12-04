import 'dart:convert';

import 'package:dompetku/update_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('finds a newer release and its APK download URL', () async {
    final service = GitHubUpdateService(
      client: MockClient((request) async {
        expect(request.url.path, '/repos/amarfizar/dompetku/releases/latest');
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.2.0',
            'html_url':
                'https://github.com/amarfizar/dompetku/releases/tag/v1.2.0',
            'assets': [
              {
                'name': 'app-release.apk',
                'browser_download_url':
                    'https://github.com/amarfizar/dompetku/releases/download/v1.2.0/app-release.apk',
              },
            ],
          }),
          200,
        );
      }),
    );

    final update = await service.checkForUpdate('1.1.9');

    expect(update?.version, 'v1.2.0');
    expect(update?.apkUrl.path, endsWith('/app-release.apk'));
  });

  test('does not offer the same or an older release', () async {
    final service = GitHubUpdateService(
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.2.0',
            'html_url':
                'https://github.com/amarfizar/dompetku/releases/tag/v1.2.0',
            'assets': [],
          }),
          200,
        );
      }),
    );

    expect(await service.checkForUpdate('1.2.0'), isNull);
    expect(await service.checkForUpdate('1.3.0'), isNull);
  });

  test('compares numeric version parts correctly', () async {
    final service = GitHubUpdateService(
      client: MockClient((_) async {
        return http.Response(
          jsonEncode({
            'tag_name': 'v1.10.0',
            'html_url':
                'https://github.com/amarfizar/dompetku/releases/tag/v1.10.0',
            'assets': [
              {
                'name': 'app-release.apk',
                'browser_download_url':
                    'https://github.com/amarfizar/dompetku/releases/download/v1.10.0/app-release.apk',
              },
            ],
          }),
          200,
        );
      }),
    );

    expect((await service.checkForUpdate('1.9.9'))?.version, 'v1.10.0');
    expect(await service.checkForUpdate('1.10.0'), isNull);
  });
}
