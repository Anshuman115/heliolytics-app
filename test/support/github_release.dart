/// GitHub's `releases/latest` reply, cut down to what the app reads.
Map<String, dynamic> githubRelease({
  String tag = 'v1.0.6',
  bool draft = false,
  bool prerelease = false,
  String? digest = 'sha256:',
}) => {
  'tag_name': tag,
  'draft': draft,
  'prerelease': prerelease,
  'published_at': '2026-12-24T15:22:26Z',
  'html_url': 'https://github.com/o/r/releases/tag/$tag',
  'body':
      "## What's Changed\n"
      '* Faster sync by @someone in https://github.com/o/r/pull/1\n'
      '- Fix the **sleep** page\n'
      '\n'
      '**Full Changelog**: https://github.com/o/r/compare/a...b',
  'assets': [
    for (final (name, fill) in [('arm32', 'b'), ('arm64', 'a')])
      {
        'name': 'heliolytics-$name.apk',
        'size': 29000000,
        'digest': digest == null ? null : '$digest${fill * 64}',
        'browser_download_url':
            'https://github.com/o/r/releases/download/$tag/heliolytics-$name.apk',
      },
  ],
};
