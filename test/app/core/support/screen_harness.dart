// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

import '../../../support/getx_test_helpers.dart';
import 'component_harness.dart';

const Size _fallbackFrameSize = Size(360, 760);
const Set<String> _openPencilFontFamilies = {
  'Space Grotesk',
  'Caveat',
  'Space Mono',
  'packages/lucide_icons_flutter/Lucide',
};

bool _openPencilFontsLoaded = false;

Future<void> _loadOpenPencilFonts() async {
  if (_openPencilFontsLoaded) {
    return;
  }
  final manifestJson = await rootBundle.loadString('FontManifest.json');
  final manifest = json.decode(manifestJson) as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!_openPencilFontFamilies.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
  _openPencilFontsLoaded = true;
}

String? _exportsDir() {
  final local = '${Directory.current.path}/docs/local/openpencil/exports';
  if (Directory(local).existsSync()) {
    return local;
  }
  try {
    final result = Process.runSync('git', [
      'rev-parse',
      '--path-format=absolute',
      '--git-common-dir',
    ]);
    if (result.exitCode != 0) {
      return null;
    }
    final commonDir = (result.stdout as String).trim();
    if (commonDir.isEmpty) {
      return null;
    }
    final mainRoot = File(commonDir).parent.path;
    final fromMain = '$mainRoot/docs/local/openpencil/exports';
    return Directory(fromMain).existsSync() ? fromMain : null;
  } on ProcessException {
    return null;
  }
}

TdDayState _dayStateFrom(Object? state) => switch (state) {
  'on' || 'good' => TdDayState.on,
  'off' => TdDayState.off,
  _ => throw FormatException('Unknown OpenPencil day state: $state'),
};

Size _frameSize(Map<String, dynamic> frame) => Size(
  (frame['w'] as num?)?.toDouble() ?? _fallbackFrameSize.width,
  (frame['h'] as num?)?.toDouble() ?? _fallbackFrameSize.height,
);

class _Capture {
  const _Capture(this.stem, this.mode, this.state, this.size);

  final String stem;
  final TdMode mode;
  final TdDayState state;
  final Size size;
}

/// Captures every OpenPencil state of a screen at its export frame size, at dpr 2.
///
/// The surface uses the frame's logical `w` and `h` (many screens are taller
/// than 360x760) and falls back to 360x760 when the export lacks them.
/// [pageRow] mirrors the OpenPencil export folders, e.g. `today/today`; keys in
/// [states] are export stems, e.g. `00-good-morning`. A state is captured only
/// when its export JSON exists, so builders can be added before their OpenPencil
/// frames land. Files go to `build/openpencil_compare/screens/<pageRow>/` for
/// `tool/openpencil_compare_screens.sh`. Tagged `openpencil`, so the normal suite skips
/// them. The builder runs inside each test body, so it may `Get.put` fakes.
/// [beforeCapture] runs after the first frame, for a frame that OpenPencil draws at a
/// scrolled position; the stem lets it act on that state only. [dayState] pins
/// the day's tone when the export's own theme metadata disagrees with the
/// frame, as the sync failed frame does.
void screenCaptureTests(
  String pageRow,
  Map<String, Widget Function()> states, {
  Future<void> Function(WidgetTester tester, String stem)? beforeCapture,
  TdDayState? dayState,
}) {
  final exportsDir = _exportsDir();
  final captures = <_Capture>[];
  if (exportsDir != null) {
    for (final entry in states.entries) {
      for (final fileMode in const ['light', 'dark']) {
        final jsonFile = File(
          '$exportsDir/$pageRow/${entry.key}-$fileMode.json',
        );
        if (!jsonFile.existsSync()) {
          continue;
        }
        final root =
            json.decode(jsonFile.readAsStringSync()) as Map<String, dynamic>;
        // An export without theme metadata is a light or dark frame of the
        // day-on tone, named by its file.
        final theme = root['theme'] as Map<String, dynamic>?;
        captures.add(
          _Capture(
            entry.key,
            TdMode.values.byName((theme?['mode'] ?? fileMode) as String),
            dayState ??
                (theme?['state'] == null
                    ? TdDayState.on
                    : _dayStateFrom(theme!['state'])),
            _frameSize(root),
          ),
        );
      }
    }
  }
  if (captures.isEmpty) {
    return;
  }

  setUpAll(_loadOpenPencilFonts);
  for (final capture in captures) {
    testWidgets(
      '$pageRow/${capture.stem}-${capture.mode.name}',
      tags: ['openpencil'],
      (tester) async {
        tester.view.devicePixelRatio = 2;
        tester.view.physicalSize = capture.size * 2;
        addTearDown(tester.view.reset);
        addTearDown(resetGetx);

        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            // Open design frames are stills: a loader holds its first frame
            // so the capture settles.
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: RepaintBoundary(
              key: boundaryKey,
              child: SizedBox.fromSize(
                size: capture.size,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(TdSize.rScreen),
                  child: themed(
                    capture.mode,
                    capture.state,
                    states[capture.stem]!(),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (beforeCapture != null) {
          await beforeCapture(tester, capture.stem);
          await tester.pumpAndSettle();
        }

        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(boundaryKey),
        );
        final file = File(
          'build/openpencil_compare/screens/$pageRow/'
          '${capture.stem}-${capture.mode.name}.png',
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 2);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          await file.parent.create(recursive: true);
          await file.writeAsBytes(data!.buffer.asUint8List());
        });
      },
    );
  }
}
