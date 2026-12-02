import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class AppUpdate {
  final String version;
  final Uri releaseUrl;
  final Uri apkUrl;

  const AppUpdate({
    required this.version,
    required this.releaseUrl,
    required this.apkUrl,
  });
}

class GitHubUpdateService {
  GitHubUpdateService({
    http.Client? client,
    this.owner = 'amarfizar',
    this.repository = 'dompetku',
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String owner;
  final String repository;

  Future<AppUpdate?> checkForUpdate(String currentVersion) async {
    final response = await _client
        .get(
          Uri.https(
            'api.github.com',
            '/repos/$owner/$repository/releases/latest',
          ),
          headers: const {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'DompetKU-Android',
          },
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'GitHub release check returned HTTP ${response.statusCode}.',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('GitHub release response is invalid.');
    }

    final tag = decoded['tag_name'];
    final htmlUrl = decoded['html_url'];
    final assets = decoded['assets'];
    if (tag is! String || htmlUrl is! String || assets is! List) {
      throw const FormatException('GitHub release is missing required fields.');
    }

    if (_compareVersions(tag, currentVersion) <= 0) return null;

    Uri? apkUrl;
    for (final asset in assets) {
      if (asset is Map<String, dynamic> &&
          asset['name'] == 'app-release.apk' &&
          asset['browser_download_url'] is String) {
        apkUrl = Uri.tryParse(asset['browser_download_url'] as String);
        break;
      }
    }
    if (apkUrl == null || apkUrl.scheme != 'https') {
      throw const FormatException(
        'Rilis GitHub terbaru tidak memiliki asset APK yang valid.',
      );
    }

    final releaseUrl = Uri.tryParse(htmlUrl);
    if (releaseUrl == null || releaseUrl.scheme != 'https') {
      throw const FormatException('URL rilis GitHub tidak valid.');
    }

    return AppUpdate(version: tag, releaseUrl: releaseUrl, apkUrl: apkUrl);
  }

  static int _compareVersions(String first, String second) {
    final firstParts = _versionParts(first);
    final secondParts = _versionParts(second);
    for (var index = 0; index < firstParts.length; index++) {
      final result = firstParts[index].compareTo(secondParts[index]);
      if (result != 0) return result;
    }
    return 0;
  }

  static List<int> _versionParts(String value) {
    final match = RegExp(
      r'^[vV]?(\d+)\.(\d+)\.(\d+)(?:[-+].*)?$',
    ).firstMatch(value.trim());
    if (match == null) {
      throw FormatException('Versi aplikasi tidak valid: $value');
    }
    return [
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    ];
  }
}
