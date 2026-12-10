// ignore_for_file: deprecated_member_use

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

typedef _ColorGetter = Color Function(TdColors colors);

void main() {
  final design = File('DESIGN.md').readAsStringSync();
  final lines = design.split('\n');
  final rows = _tableRows(design);

  final colorGetters = <String, _ColorGetter>{
    'ac': (colors) => colors.ac,
    'acx': (colors) => colors.acx,
    'bg': (colors) => colors.bg,
    'card': (colors) => colors.card,
    'df': (colors) => colors.df,
    'dg': (colors) => colors.dg,
    'dim': (colors) => colors.dim,
    'dl': (colors) => colors.dl,
    'ink': (colors) => colors.ink,
    'line': (colors) => colors.line,
    'mut': (colors) => colors.mut,
    'nav': (colors) => colors.nav,
    'navon': (colors) => colors.navon,
    'onac': (colors) => colors.onac,
    'well': (colors) => colors.well,
  };

  group('colours match DESIGN.md', () {
    final modeRows = rows.where((row) {
      final token = _token(row[0]);
      return row.length == 4 &&
          token != null &&
          _color(row[2]) != null &&
          _color(row[3]) != null;
    }).toList();

    test('the mode table has every mode colour', () {
      final tokens = modeRows.map((row) => _token(row[0])!).toSet();
      expect(tokens, containsAll(<String>['bg', 'card', 'well', 'line']));
      expect(tokens, contains('onac'));
      expect(tokens.length, greaterThanOrEqualTo(13));
    });

    test('every mode colour equals the generated value', () {
      for (final row in modeRows) {
        final token = _token(row[0])!;
        final get = colorGetters[token];
        expect(get, isNotNull, reason: '$token has no generated field');
        final light = _color(row[2])!;
        final dark = _color(row[3])!;
        expect(get!(TdColors.lightOn), light, reason: '$token light');
        expect(get(TdColors.lightOff), light, reason: '$token light off day');
        expect(get(TdColors.darkOn), dark, reason: '$token dark');
        expect(get(TdColors.darkOff), dark, reason: '$token dark off day');
      }
    });

    test('every accent equals the generated value by column position', () {
      final accentRows = rows.where((row) {
        final token = _token(row[0]);
        return row.length == 6 &&
            (token == 'ac' || token == 'acx') &&
            _color(row[2]) != null;
      }).toList();
      expect(accentRows.map((row) => _token(row[0])), ['ac', 'acx']);

      for (final row in accentRows) {
        final token = _token(row[0])!;
        final get = colorGetters[token]!;
        final onLight = _color(row[2])!;
        final onDark = _color(row[3])!;
        final offLight = _color(row[4])!;
        final offDark = _color(row[5])!;

        expect(get(TdColors.lightOn), onLight, reason: '$token on light');
        expect(get(TdColors.darkOn), onDark, reason: '$token on dark');
        expect(get(TdColors.lightOff), offLight, reason: '$token off light');
        expect(get(TdColors.darkOff), offDark, reason: '$token off dark');
      }
    });

    test('DESIGN.md names every generated colour field', () {
      final documented = <String>{
        ...modeRows.map((row) => _token(row[0])!),
        'ac',
        'acx',
      };
      expect(colorGetters.keys.toSet(), documented);
    });
  });

  group('sizes match DESIGN.md', () {
    final expected = _expectedSizes(lines, rows);
    final generated = <String, double>{
      'fs-body': TdSize.fsBody,
      'fs-body-lg': TdSize.fsBodyLg,
      'fs-caption': TdSize.fsCaption,
      'fs-display': TdSize.fsDisplay,
      'fs-display-sm': TdSize.fsDisplaySm,
      'fs-display-xs': TdSize.fsDisplayXs,
      'fs-h1': TdSize.fsH1,
      'fs-h2': TdSize.fsH2,
      'fs-h3': TdSize.fsH3,
      'fs-hand': TdSize.fsHand,
      'fs-hero': TdSize.fsHero,
      'fs-label': TdSize.fsLabel,
      'fs-label-plus': TdSize.fsLabelPlus,
      'fs-micro': TdSize.fsMicro,
      'fs-num-28': TdSize.fsNum28,
      'fs-num-30': TdSize.fsNum30,
      'fs-num-34': TdSize.fsNum34,
      'fs-num-36': TdSize.fsNum36,
      'fs-num-38': TdSize.fsNum38,
      'fs-num-44': TdSize.fsNum44,
      'fs-num-46': TdSize.fsNum46,
      'fs-num-48': TdSize.fsNum48,
      'fs-num-52': TdSize.fsNum52,
      'fs-num-54': TdSize.fsNum54,
      'fs-num-56': TdSize.fsNum56,
      'fs-num-58': TdSize.fsNum58,
      'fs-num-60': TdSize.fsNum60,
      'fs-num-62': TdSize.fsNum62,
      'fs-num-68': TdSize.fsNum68,
      'fs-num-72': TdSize.fsNum72,
      'fs-num-76': TdSize.fsNum76,
      'fs-num-80': TdSize.fsNum80,
      'fs-num-84': TdSize.fsNum84,
      'fs-num-92': TdSize.fsNum92,
      'fs-sm': TdSize.fsSm,
      'fs-tiny': TdSize.fsTiny,
      'fs-title': TdSize.fsTitle,
      'fs-title-sm': TdSize.fsTitleSm,
      'fs-value': TdSize.fsValue,
      'fs-value-lg': TdSize.fsValueLg,
      'fs-verdict': TdSize.fsVerdict,
      'fs-xs': TdSize.fsXs,
      'ls-caps': TdSize.lsCaps,
      'r-11': TdSize.r11,
      'r-15': TdSize.r15,
      'r-17': TdSize.r17,
      'r-22': TdSize.r22,
      'r-24': TdSize.r24,
      'r-30': TdSize.r30,
      'r-5': TdSize.r5,
      'r-7': TdSize.r7,
      'r-8': TdSize.r8,
      'r-9': TdSize.r9,
      'r-bar': TdSize.rBar,
      'r-bar-lg': TdSize.rBarLg,
      'r-button': TdSize.rButton,
      'r-card': TdSize.rCard,
      'r-chip': TdSize.rChip,
      'r-hair': TdSize.rHair,
      'r-lg': TdSize.rLg,
      'r-md': TdSize.rMd,
      'r-pill': TdSize.rPill,
      'r-screen': TdSize.rScreen,
      'r-sm': TdSize.rSm,
      'r-tile': TdSize.rTile,
      'r-toggle': TdSize.rToggle,
      'r-xl': TdSize.rXl,
      'r-xs': TdSize.rXs,
      'sp-1': TdSize.sp1,
      'sp-10': TdSize.sp10,
      'sp-11': TdSize.sp11,
      'sp-12': TdSize.sp12,
      'sp-13': TdSize.sp13,
      'sp-14': TdSize.sp14,
      'sp-15': TdSize.sp15,
      'sp-16': TdSize.sp16,
      'sp-18': TdSize.sp18,
      'sp-2': TdSize.sp2,
      'sp-20': TdSize.sp20,
      'sp-22': TdSize.sp22,
      'sp-24': TdSize.sp24,
      'sp-26': TdSize.sp26,
      'sp-28': TdSize.sp28,
      'sp-3': TdSize.sp3,
      'sp-32': TdSize.sp32,
      'sp-4': TdSize.sp4,
      'sp-40': TdSize.sp40,
      'sp-5': TdSize.sp5,
      'sp-6': TdSize.sp6,
      'sp-64': TdSize.sp64,
      'sp-7': TdSize.sp7,
      'sp-8': TdSize.sp8,
      'sp-9': TdSize.sp9,
    };

    test('DESIGN.md documents every generated size token', () {
      expect(expected.keys.toSet(), generated.keys.toSet());
    });

    test('every size equals the generated value', () {
      for (final entry in expected.entries) {
        expect(
          generated[entry.key],
          entry.value,
          reason: '${entry.key} in DESIGN.md',
        );
      }
    });
  });

  test('fonts and weights match DESIGN.md', () {
    final fontRows = rows.where((row) {
      final token = _token(row[0]);
      return row.length == 3 && token != null && token.startsWith('font-');
    }).toList();
    final fonts = <String, String>{
      'font-hand': TdFont.fontHand,
      'font-mono': TdFont.fontMono,
      'font-sans': TdFont.fontSans,
    };
    expect(fontRows.map((row) => _token(row[0])).toSet(), fonts.keys.toSet());
    for (final row in fontRows) {
      final token = _token(row[0])!;
      expect(fonts[token], row[1].replaceAll('`', ''), reason: token);
    }

    final weightsLine = lines.firstWhere((line) => line.contains('`fw-light`'));
    final weights = <String, FontWeight>{
      'fw-bold': TdWeight.fwBold,
      'fw-light': TdWeight.fwLight,
      'fw-medium': TdWeight.fwMedium,
      'fw-regular': TdWeight.fwRegular,
      'fw-semibold': TdWeight.fwSemibold,
    };
    for (final entry in weights.entries) {
      final match = RegExp('`${entry.key}` (\\w+)').firstMatch(weightsLine)!;
      expect(entry.value, _fontWeight(match.group(1)!), reason: entry.key);
    }
  });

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

Map<String, double> _expectedSizes(
  List<String> lines,
  List<List<String>> rows,
) {
  final expected = <String, double>{};

  for (final row in rows) {
    if (row.length != 3) continue;
    final token = _token(row[0]);
    if (token == null) continue;
    if (token.startsWith('fs-')) {
      final value = double.tryParse(row[1]);
      if (value != null) expected[token] = value;
    } else if (token.startsWith('r-')) {
      expected[token] = row[1] == 'full' ? 999 : double.parse(row[1]);
    }
  }

  final numberSizesLine = lines.firstWhere(
    (line) => line.contains('`fs-num-<px>`'),
  );
  final numberSizes = numberSizesLine.split(':').last;
  for (final match in RegExp(r'\d+').allMatches(numberSizes)) {
    final pixels = match.group(0)!;
    expected['fs-num-$pixels'] = double.parse(pixels);
  }

  final extraRadiiLine = lines.firstWhere(
    (line) => line.contains('hold the exact radii'),
  );
  for (final match in RegExp(r'`r-(\d+)`').allMatches(extraRadiiLine)) {
    final pixels = match.group(1)!;
    expected['r-$pixels'] = double.parse(pixels);
  }

  final spacingLine = lines.firstWhere(
    (line) => line.contains('Gap and padding steps'),
  );
  final range = RegExp(
    r'`sp-(\d+)` through `sp-(\d+)`',
  ).firstMatch(spacingLine);
  if (range != null) {
    final first = int.parse(range.group(1)!);
    final last = int.parse(range.group(2)!);
    for (var value = first; value <= last; value++) {
      expected['sp-$value'] = value.toDouble();
    }
  }
  for (final match in RegExp(r'`sp-(\d+)`').allMatches(spacingLine)) {
    final pixels = match.group(1)!;
    expected['sp-$pixels'] = double.parse(pixels);
  }

  final capsLine = lines.firstWhere((line) => line.contains('`ls-caps`'));
  final caps = RegExp(r'`ls-caps` \((\d+(?:\.\d+)?)\)').firstMatch(capsLine)!;
  expected['ls-caps'] = double.parse(caps.group(1)!);

  return expected;
}

List<List<String>> _tableRows(String text) {
  final rows = <List<String>>[];
  for (final line in text.split('\n')) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('|') || !trimmed.endsWith('|')) continue;
    final cells = trimmed
        .substring(1, trimmed.length - 1)
        .split('|')
        .map((cell) => cell.trim())
        .toList();
    if (cells.every((cell) => RegExp(r'^-+$').hasMatch(cell))) continue;
    rows.add(cells);
  }
  return rows;
}

String? _token(String cell) {
  return RegExp(r'^`([^`]+)`$').firstMatch(cell)?.group(1);
}

Color? _color(String cell) {
  final match = RegExp(r'^`#([0-9A-Fa-f]{6})`$').firstMatch(cell);
  if (match == null) return null;
  return Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
}

FontWeight _fontWeight(String value) {
  if (value == 'normal') return FontWeight.normal;
  switch (int.parse(value)) {
    case 300:
      return FontWeight.w300;
    case 500:
      return FontWeight.w500;
    case 600:
      return FontWeight.w600;
    case 700:
      return FontWeight.w700;
  }
  throw StateError('Unsupported font weight $value');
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
