// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

/// The four OpenPencil themes: mode crossed with day state.
const List<(TdMode, TdDayState)> tdThemes = [
  (TdMode.light, TdDayState.on),
  (TdMode.light, TdDayState.off),
  (TdMode.dark, TdDayState.on),
  (TdMode.dark, TdDayState.off),
];

/// The suffix OpenPencil uses in master file names, e.g. `light-on`.
String themeSuffix(TdMode mode, TdDayState state) =>
    '${mode.name}-${state.name}';

/// Wraps [child] in the design system theme and a transparent Material.
Widget themed(TdMode mode, TdDayState state, Widget child) {
  final theme = tdTheme(mode, state);
  return Theme(
    data: theme,
    child: Material(
      type: MaterialType.transparency,
      child: DefaultTextStyle(
        style: theme.textTheme.bodyMedium!.copyWith(
          color: TdColors.of(mode, state).ink,
        ),
        child: child,
      ),
    ),
  );
}

Widget themeWithoutMaterial(TdMode mode, TdDayState state, Widget child) =>
    Theme(data: tdTheme(mode, state), child: child);

/// Golden-tests every variant in every OpenPencil theme, four themes per row.
void componentGolden(String fileName, Map<String, Widget Function()> variants) {
  goldenTest(
    fileName,
    fileName: fileName,
    builder: () => GoldenTestGroup(
      columns: 4,
      children: [
        for (final entry in variants.entries)
          for (final (mode, state) in tdThemes)
            GoldenTestScenario(
              name: '${entry.key} ${themeSuffix(mode, state)}',
              child: ColoredBox(
                color: TdColors.of(mode, state).bg,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: themed(mode, state, entry.value()),
                ),
              ),
            ),
      ],
    ),
  );
}

const Set<String> _openPencilFontFamilies = {
  'Space Grotesk',
  'Caveat',
  'Space Mono',
};

final Set<String> _loadedFontFamilies = {};

/// Loads the fonts the OpenPencil exports use, so text measures like the design.
///
/// [extraFamilies] adds families beyond the three OpenPencil ones.
Future<void> loadOpenPencilFonts({Set<String> extraFamilies = const {}}) async {
  final wanted = {..._openPencilFontFamilies, ...extraFamilies}
    ..removeAll(_loadedFontFamilies);
  if (wanted.isEmpty) {
    return;
  }
  final manifestJson = await rootBundle.loadString('FontManifest.json');
  final manifest = json.decode(manifestJson) as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!wanted.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
    _loadedFontFamilies.add(family);
  }
}

/// Captures transparent-background PNGs that match OpenPencil masters.
///
/// Files land in `build/openpencil_compare/<component>/<slug>-<mode>-<state>.png`
/// for `tool/openpencil_compare.sh`. Tagged `openpencil`, so the normal suite skips them.
void openPencilCaptureTests(
  String component,
  Map<String, Widget Function()> variantsBySlug,
) {
  setUpAll(loadOpenPencilFonts);
  for (final entry in variantsBySlug.entries) {
    for (final (mode, state) in tdThemes) {
      final suffix = themeSuffix(mode, state);
      testWidgets(
        'openpencil $component/${entry.key}-$suffix',
        tags: ['openpencil'],
        (tester) async {
          tester.view.devicePixelRatio = 2;
          tester.view.physicalSize = const Size(2400, 1600);
          addTearDown(tester.view.reset);

          final boundaryKey = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              home: Align(
                alignment: Alignment.topLeft,
                child: RepaintBoundary(
                  key: boundaryKey,
                  child: themed(mode, state, entry.value()),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(boundaryKey),
          );
          final file = File(
            'build/openpencil_compare/$component/${entry.key}-$suffix.png',
          );
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 2);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            await file.parent.create(recursive: true);
            await file.writeAsBytes(data!.buffer.asUint8List());
          });
        },
      );
    }
  }
}
