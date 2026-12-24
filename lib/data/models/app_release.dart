import 'package:json_annotation/json_annotation.dart';
import 'package:pub_semver/pub_semver.dart';

part 'app_release.g.dart';

/// The newest GitHub release, with the APK picked for this phone.
@JsonSerializable(includeIfNull: false)
class AppRelease {
  const AppRelease({
    required this.version,
    this.notes = const <String>[],
    this.publishedAt,
    this.pageUrl,
    this.apkUrl,
    this.sizeBytes,
    this.sha256,
  });

  /// Without a leading `v`, such as `1.0.10`.
  final String version;
  final List<String> notes;
  final DateTime? publishedAt;
  final String? pageUrl;
  final String? apkUrl;
  final int? sizeBytes;

  /// 64 lowercase hex characters.
  final String? sha256;

  /// True when there is an APK for this phone that can be checked.
  bool get canInstall => apkUrl != null && sizeBytes != null && sha256 != null;

  /// False when either version does not parse.
  bool isNewerThan(String installed) {
    final latest = _parseVersion(version);
    final current = _parseVersion(installed);
    if (latest == null || current == null) return false;
    return latest > current;
  }

  static Version? _parseVersion(String raw) {
    try {
      return Version.parse(_withoutV(raw.trim()));
    } on FormatException {
      return null;
    }
  }

  static String _withoutV(String text) =>
      text.startsWith('v') || text.startsWith('V') ? text.substring(1) : text;

  /// The asset the release workflow publishes for each Android ABI.
  static const Map<String, String> apkNames = {
    'arm64-v8a': 'heliolytics-arm64.apk',
    'armeabi-v7a': 'heliolytics-arm32.apk',
  };

  /// Reads GitHub's release reply; null for a draft or a prerelease. Throws
  /// when the reply is not a release.
  static AppRelease? fromGitHub(
    Map<String, dynamic> json, {
    required String? abi,
  }) {
    if (json['draft'] == true || json['prerelease'] == true) return null;
    final version = _withoutV((json['tag_name'] as String).trim());
    Version.parse(version);
    final name = apkNames[abi];
    final asset = (json['assets'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .where((asset) => asset['name'] == name)
        .firstOrNull;
    return AppRelease(
      version: version,
      notes: _plainNotes(json['body'] as String? ?? ''),
      publishedAt: DateTime.tryParse(json['published_at'] as String? ?? ''),
      pageUrl: json['html_url'] as String?,
      apkUrl: asset?['browser_download_url'] as String?,
      sizeBytes: asset?['size'] as int?,
      sha256: _sha256(asset?['digest'] as String?),
    );
  }

  static final RegExp _digest = RegExp(r'^sha256:([0-9a-fA-F]{64})$');

  static String? _sha256(String? digest) =>
      _digest.firstMatch(digest ?? '')?.group(1)!.toLowerCase();

  static final RegExp _marker = RegExp(r'^(#+|[*-])\s+');
  static final RegExp _author = RegExp(r'\s+by @\S+ in https?://\S+$');

  /// The release notes without Markdown marks, headings or the compare link.
  static List<String> _plainNotes(String body) => [
    for (final raw in body.split('\n'))
      if (raw.trim() case final line
          when line.isNotEmpty &&
              !line.startsWith('#') &&
              !line.startsWith('**Full Changelog**'))
        line
            .replaceFirst(_marker, '')
            .replaceFirst(_author, '')
            .replaceAll('**', '')
            .replaceAll('`', ''),
  ];

  factory AppRelease.fromJson(Map<String, dynamic> json) =>
      _$AppReleaseFromJson(json);

  Map<String, dynamic> toJson() => _$AppReleaseToJson(this);
}
