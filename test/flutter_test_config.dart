import 'dart:async';
import 'dart:io';

import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_settings.dart';

/// A golden image is rendered by the engine build of the machine that compares
/// it, and that build rounds antialiased edges a fraction of a pixel
/// differently on macOS/arm64 than on the Linux/x64 image CI runs. The same
/// gallery therefore differs by 0.5 % to 0.9 % of its pixels between a
/// developer Mac and CI, even with the text obscured by the `CI` variant.
///
/// So the tracked masters in `test/app/core/components/goldens/ci/` are
/// generated on the Linux image CI runs, by the `component-goldens` input of
/// `.github/workflows/ci.yml`, and never on a Mac. Linux compares them
/// exactly. A Mac compares the same masters with a cap of 1.5 % of pixels: the
/// thirteen component galleries measured 0.34 % to 0.84 % between the two
/// machines on 2026-12-10, and the cap only covers that rounding, not a layout,
/// colour or size change, which moves whole shapes. There is one set of
/// masters, so [PlatformGoldensConfig] stays off.
const _nonLinuxDiffThreshold = 0.015;

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  setUp(() async => testSettings = await openMemorySettings());
  final onLinux = Platform.isLinux;
  if (!onLinux && autoUpdateGoldenFiles) {
    throw StateError(
      'The component goldens are generated on Linux, not on macOS: run the ci '
      'workflow on the branch with the component-goldens input, download the '
      'component-goldens artifact, and commit the images. Writing them here '
      'would replace every master with Mac-rendered pixels and fail CI.',
    );
  }
  return AlchemistConfig.runWithConfig(
    config: AlchemistConfig(
      ciGoldensConfig: CiGoldensConfig(
        diffThreshold: onLinux ? 0 : _nonLinuxDiffThreshold,
      ),
      platformGoldensConfig: const PlatformGoldensConfig(enabled: false),
    ),
    run: testMain,
  );
}
