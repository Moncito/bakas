import 'dart:async';
import 'dart:io';

import 'package:alchemist/alchemist.dart';

/// Golden test setup (alchemist). Each set is compared exactly, on the
/// platform that generated it:
///
/// * CI goldens (`goldens/ci`, text drawn as blocks) are generated on Linux
///   by the "Update CI goldens" workflow and checked on CI only — macOS
///   anti-aliases strokes and rounded corners differently.
/// * Platform goldens (`goldens/macos`, real fonts) are generated and checked
///   locally only. CI sets `CI=true`.
///
/// After an intended UI change: `flutter test --update-goldens` locally, then
/// `gh workflow run update-goldens.yml --ref <branch>` (see README).
Future<void> testExecutable(FutureOr<void> Function() testMain) {
  final onCi = Platform.environment.containsKey('CI');
  return AlchemistConfig.runWithConfig(
    config: AlchemistConfig(
      ciGoldensConfig: CiGoldensConfig(enabled: onCi),
      platformGoldensConfig: PlatformGoldensConfig(enabled: !onCi),
    ),
    run: () async => testMain(),
  );
}
