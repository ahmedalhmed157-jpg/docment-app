import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../config/app_config.dart';

class AppUpdateInfo {
  final String currentVersion;
  final int currentBuild;
  final String latestVersion;
  final int latestBuild;
  final String downloadUrl;
  final String notes;
  final bool mandatory;

  const AppUpdateInfo({
    required this.currentVersion,
    required this.currentBuild,
    required this.latestVersion,
    required this.latestBuild,
    required this.downloadUrl,
    required this.notes,
    required this.mandatory,
  });

  bool get hasUpdate {
    if (latestBuild != currentBuild) return latestBuild > currentBuild;
    return _compareVersions(latestVersion, currentVersion) > 0;
  }

  static int _compareVersions(String a, String b) {
    List<int> parts(String v) => v
        .split('+')
        .first
        .split('.')
        .map((p) => int.tryParse(p.trim()) ?? 0)
        .toList();
    final aa = parts(a);
    final bb = parts(b);
    final len = aa.length > bb.length ? aa.length : bb.length;
    for (var i = 0; i < len; i++) {
      final av = i < aa.length ? aa[i] : 0;
      final bv = i < bb.length ? bb[i] : 0;
      if (av != bv) return av.compareTo(bv);
    }
    return 0;
  }
}

class AppUpdateService {
  const AppUpdateService();

  Future<AppUpdateInfo?> check() async {
    // Web is already updated by redeploying; no APK install flow.
    if (kIsWeb) return null;
    final manifestUrl = AppConfig.appUpdateManifestUrl.trim();
    if (manifestUrl.isEmpty) return null;

    final response = await http.get(Uri.parse(manifestUrl));
    if (response.statusCode != 200) {
      throw Exception('update_manifest_${response.statusCode}');
    }
    final data = jsonDecode(response.body);
    if (data is! Map) throw Exception('invalid_manifest');

    final package = await PackageInfo.fromPlatform();
    final currentVersion = package.version.isNotEmpty
        ? package.version
        : AppConfig.appVersion;
    final currentBuild =
        int.tryParse(package.buildNumber) ?? AppConfig.appBuildNumber;

    final latestVersion = (data['version'] ?? currentVersion).toString();
    final latestBuild = _asInt(data['build']) ?? currentBuild;
    final downloadUrl = (data['url'] ?? AppConfig.appDownloadUrl).toString();
    final notes = (data['notes'] ?? '').toString();
    final mandatory = data['mandatory'] == true;

    return AppUpdateInfo(
      currentVersion: currentVersion,
      currentBuild: currentBuild,
      latestVersion: latestVersion,
      latestBuild: latestBuild,
      downloadUrl: downloadUrl,
      notes: notes,
      mandatory: mandatory,
    );
  }

  int? _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return null;
  }
}
