// ignore_for_file: deprecated_member_use

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

void main() {
  test('every family and weight used by tdTheme is registered', () {
    final registered = _registeredFontWeights(
      File('pubspec.yaml').readAsStringSync(),
    );
    expect(registered['Space Grotesk'], <int>{400, 500, 600, 700});
    expect(registered['Caveat'], <int>{400, 500, 600, 700});
    expect(registered['Space Mono'], <int>{400, 700});

    final theme = tdTheme(TdMode.light, TdDayState.on);
    final textTheme = theme.textTheme;
    final used = <String, Set<int>>{};
    for (final style in <TextStyle?>[
      textTheme.displayLarge,
      textTheme.displayMedium,
      textTheme.displaySmall,
      textTheme.headlineLarge,
      textTheme.headlineMedium,
      textTheme.headlineSmall,
      textTheme.titleLarge,
      textTheme.titleMedium,
      textTheme.titleSmall,
      textTheme.bodyLarge,
      textTheme.bodyMedium,
      textTheme.bodySmall,
      textTheme.labelLarge,
      textTheme.labelMedium,
      textTheme.labelSmall,
    ].whereType<TextStyle>()) {
      final family = style.fontFamily ?? TdFont.fontSans;
      final weight = (style.fontWeight ?? FontWeight.w400).value;
      used.putIfAbsent(family, () => <int>{}).add(weight);
    }

    expect(used, isNotEmpty);
    for (final entry in used.entries) {
      expect(
        registered[entry.key],
        containsAll(entry.value),
        reason: '${entry.key} needs weights ${entry.value}',
      );
    }
  });

  test('regenerating leaves the generated file unchanged', () async {
    final file = File('lib/app/core/theme/tokens/td_tokens.g.dart');
    final before = file.readAsStringSync();
    final result = await Process.run(_dartExecutable(), [
      'run',
      'tool/gen_tokens.dart',
    ], workingDirectory: Directory.current.path);

    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(file.readAsStringSync(), before);
  });
}

String _dartExecutable() {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot != null) {
    final dart = File('$flutterRoot/bin/cache/dart-sdk/bin/dart');
    if (dart.existsSync()) return dart.path;
  }
  return 'dart';
}

Map<String, Set<int>> _registeredFontWeights(String pubspec) {
  final families = <String, Set<int>>{};
  String? family;
  var hasAsset = false;
  int? pendingWeight;

  void flush() {
    if (family != null && hasAsset) {
      families[family]!.add(pendingWeight ?? 400);
    }
    hasAsset = false;
    pendingWeight = null;
  }

  for (final raw in pubspec.split('\n')) {
    final line = raw.trim();
    final familyMatch = RegExp(r'^- family:\s*(.+)$').firstMatch(line);
    if (familyMatch != null) {
      flush();
      family = familyMatch.group(1)!.trim();
      families[family] = <int>{};
      continue;
    }
    final assetMatch = RegExp(r'^- asset:\s*(.+)$').firstMatch(line);
    if (assetMatch != null && family != null) {
      flush();
      hasAsset = true;
      continue;
    }
    final weightMatch = RegExp(r'^weight:\s*(\d+)$').firstMatch(line);
    if (weightMatch != null && hasAsset) {
      pendingWeight = int.parse(weightMatch.group(1)!);
    }
  }
  flush();
  return families;
}
